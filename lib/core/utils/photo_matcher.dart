import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:findy_app/core/utils/location_service.dart';
import 'package:findy_app/features/shared/domain/entities.dart';

/// 실물 사진의 색상 분포(3x3x3 RGB 히스토그램), 8x8 밝기 구조, 대표 색상을 담는 시각 특징 시그니처
class PhotoSignature {
  final List<double> colorHist; // 27 bins
  final List<double> gridLuma; // 64 bins
  final String dominantColorName;
  final double aspectRatio;

  const PhotoSignature({
    required this.colorHist,
    required this.gridLuma,
    required this.dominantColorName,
    required this.aspectRatio,
  });
}

/// 사진 기반 매칭 결과 모델
class PhotoMatchResult {
  final LostFoundItemEntity item;
  final int scorePercent;
  final bool isRealPhotoMatch;
  final String matchedColorLabel;
  final double? distanceMeters;

  const PhotoMatchResult({
    required this.item,
    required this.scorePercent,
    required this.isRealPhotoMatch,
    required this.matchedColorLabel,
    this.distanceMeters,
  });
}

/// 순수 Dart/Flutter(`dart:ui`) 기반 실물 사진 픽셀 유사도 분석 및 랭킹 엔진
class PhotoMatcher {
  PhotoMatcher._();

  static const int _maxCacheEntries = 50;
  static final Map<String, PhotoSignature> _sigCache = <String, PhotoSignature>{};

  static bool isUserRealPhoto(String? imageUrl) {
    if (imageUrl == null) return false;
    return imageUrl.trim().startsWith('data:image');
  }

  static Future<PhotoSignature?> extractFromDataUri(String dataUri) async {
    final trimmed = dataUri.trim();
    if (!trimmed.startsWith('data:image')) return null;

    final commaIdx = trimmed.indexOf(',');
    if (commaIdx == -1 || commaIdx + 1 >= trimmed.length) return null;

    final headEnd = (commaIdx + 25).clamp(commaIdx + 1, trimmed.length);
    final tailStart = (trimmed.length - 16).clamp(commaIdx + 1, trimmed.length);
    final cacheKey =
        '${trimmed.length}:${trimmed.hashCode}:${trimmed.substring(commaIdx + 1, headEnd)}:${trimmed.substring(tailStart)}';

    final cached = _sigCache.remove(cacheKey);
    if (cached != null) {
      _sigCache[cacheKey] = cached;
      return cached;
    }

    try {
      final bytes = base64Decode(trimmed.substring(commaIdx + 1));
      final sig = await extractFromBytes(bytes);
      if (sig != null) {
        if (_sigCache.length >= _maxCacheEntries) {
          _sigCache.remove(_sigCache.keys.first);
        }
        _sigCache[cacheKey] = sig;
      }
      return sig;
    } catch (_) {
      return null;
    }
  }

  static Future<PhotoSignature?> extractFromBytes(Uint8List bytes) async {
    if (bytes.isEmpty) return null;
    ui.Image? image;
    try {
      final completer = Completer<ui.Image>();
      ui.decodeImageFromList(bytes, (ui.Image decoded) {
        if (!completer.isCompleted) completer.complete(decoded);
      });
      image = await completer.future.timeout(const Duration(seconds: 3));
      final w = image.width;
      final h = image.height;
      if (w <= 0 || h <= 0) return null;

      final byteData = await image
          .toByteData(format: ui.ImageByteFormat.rawRgba)
          .timeout(const Duration(seconds: 3));
      if (byteData == null) return null;

      final rgba = byteData.buffer.asUint8List();
      final colorHist = List<double>.filled(27, 0.0);
      final gridSum = List<double>.filled(64, 0.0);
      final gridCount = List<int>.filled(64, 0);

      final stepX = math.max(1, w ~/ 48);
      final stepY = math.max(1, h ~/ 48);

      double sumR = 0;
      double sumG = 0;
      double sumB = 0;
      int totalSamples = 0;

      for (int y = 0; y < h; y += stepY) {
        final gy = ((y * 8) ~/ h).clamp(0, 7);
        for (int x = 0; x < w; x += stepX) {
          final idx = (y * w + x) * 4;
          if (idx + 3 >= rgba.length) continue;
          final a = rgba[idx + 3];
          if (a < 32) continue;

          final r = rgba[idx];
          final g = rgba[idx + 1];
          final b = rgba[idx + 2];

          final binR = (r * 3 ~/ 256).clamp(0, 2);
          final binG = (g * 3 ~/ 256).clamp(0, 2);
          final binB = (b * 3 ~/ 256).clamp(0, 2);
          colorHist[binR * 9 + binG * 3 + binB] += 1.0;

          final gx = ((x * 8) ~/ w).clamp(0, 7);
          final cell = gy * 8 + gx;
          final luma = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0;
          gridSum[cell] += luma;
          gridCount[cell] += 1;

          sumR += r;
          sumG += g;
          sumB += b;
          totalSamples += 1;
        }
      }

      if (totalSamples == 0) return null;

      // Normalize color histogram (L2)
      double histNormSq = 0;
      for (final v in colorHist) {
        histNormSq += v * v;
      }
      final histNorm = math.sqrt(histNormSq);
      if (histNorm > 0) {
        for (int i = 0; i < colorHist.length; i++) {
          colorHist[i] /= histNorm;
        }
      }

      // Compute & normalize 8x8 luma grid (zero-mean L2 for lighting invariance)
      final gridLuma = List<double>.filled(64, 0.0);
      double meanLuma = 0;
      for (int i = 0; i < 64; i++) {
        gridLuma[i] = gridCount[i] > 0 ? gridSum[i] / gridCount[i] : 0.5;
        meanLuma += gridLuma[i];
      }
      meanLuma /= 64.0;
      double lumaNormSq = 0;
      for (int i = 0; i < 64; i++) {
        gridLuma[i] -= meanLuma;
        lumaNormSq += gridLuma[i] * gridLuma[i];
      }
      final lumaNorm = math.sqrt(lumaNormSq);
      if (lumaNorm > 1e-6) {
        for (int i = 0; i < 64; i++) {
          gridLuma[i] /= lumaNorm;
        }
      }

      final avgR = (sumR / totalSamples).round().clamp(0, 255);
      final avgG = (sumG / totalSamples).round().clamp(0, 255);
      final avgB = (sumB / totalSamples).round().clamp(0, 255);

      return PhotoSignature(
        colorHist: colorHist,
        gridLuma: gridLuma,
        dominantColorName: _classifyKoreanColor(avgR, avgG, avgB),
        aspectRatio: w / h,
      );
    } catch (_) {
      return null;
    } finally {
      image?.dispose();
    }
  }

  static String _classifyKoreanColor(int r, int g, int b) {
    final rn = r / 255.0;
    final gn = g / 255.0;
    final bn = b / 255.0;
    final maxC = math.max(rn, math.max(gn, bn));
    final minC = math.min(rn, math.min(gn, bn));
    final delta = maxC - minC;
    final sat = maxC == 0 ? 0.0 : delta / maxC;

    if (maxC < 0.22) return '블랙';
    if (sat < 0.16) {
      if (maxC > 0.78) return '화이트';
      return '그레이';
    }

    double hue;
    if (delta == 0) {
      hue = 0;
    } else if (maxC == rn) {
      hue = 60 * (((gn - bn) / delta) % 6);
    } else if (maxC == gn) {
      hue = 60 * (((bn - rn) / delta) + 2);
    } else {
      hue = 60 * (((rn - gn) / delta) + 4);
    }
    if (hue < 0) hue += 360;

    if (hue < 18 || hue >= 335) return '레드';
    if (hue < 45) return '오렌지·브라운';
    if (hue < 72) return '옐로우';
    if (hue < 165) return '그린';
    if (hue < 255) return '블루·네이비';
    return '퍼플';
  }

  static double computeVisualSimilarity(PhotoSignature a, PhotoSignature b) {
    double histDot = 0;
    for (int i = 0; i < a.colorHist.length; i++) {
      histDot += a.colorHist[i] * b.colorHist[i];
    }
    histDot = histDot.clamp(0.0, 1.0);

    double gridDot = 0;
    for (int i = 0; i < a.gridLuma.length; i++) {
      gridDot += a.gridLuma[i] * b.gridLuma[i];
    }
    final gridSim = ((gridDot + 1.0) * 0.5).clamp(0.0, 1.0);

    final maxAr = math.max(a.aspectRatio, b.aspectRatio);
    final minAr = math.min(a.aspectRatio, b.aspectRatio);
    final aspectSim = maxAr > 0 ? (minAr / maxAr).clamp(0.0, 1.0) : 1.0;

    return (0.60 * histDot + 0.30 * gridSim + 0.10 * aspectSim).clamp(0.0, 1.0);
  }

  static bool _colorKeywordMatches(String dominantColor, LostFoundItemEntity item) {
    final text = '${item.aiFeature?.primaryColor ?? ''} ${item.title} ${item.description} ${(item.aiFeature?.tags ?? const []).join(' ')}'.toLowerCase();
    switch (dominantColor) {
      case '블랙':
        return text.contains('블랙') || text.contains('검정') || text.contains('까만') || text.contains('black') || text.contains('다크');
      case '화이트':
        return text.contains('화이트') || text.contains('하양') || text.contains('흰색') || text.contains('실버') || text.contains('아이보리') || text.contains('white');
      case '그레이':
        return text.contains('그레이') || text.contains('회색') || text.contains('실버') || text.contains('gray') || text.contains('스페이스');
      case '레드':
        return text.contains('레드') || text.contains('빨강') || text.contains('핑크') || text.contains('red');
      case '오렌지·브라운':
        return text.contains('브라운') || text.contains('갈색') || text.contains('베이지') || text.contains('오렌지') || text.contains('가죽');
      case '옐로우':
        return text.contains('옐로우') || text.contains('노랑') || text.contains('골드');
      case '그린':
        return text.contains('그린') || text.contains('초록') || text.contains('민트');
      case '블루·네이비':
        return text.contains('블루') || text.contains('네이비') || text.contains('파랑') || text.contains('blue');
      case '퍼플':
        return text.contains('퍼플') || text.contains('보라') || text.contains('바이올렛');
      default:
        return false;
    }
  }

  /// 사용자가 업로드한 쿼리 사진 바이트를 전체 등록 물품과 비교해 일치율 순으로 정렬합니다.
  static Future<List<PhotoMatchResult>> rankItemsByPhoto({
    required Uint8List queryBytes,
    required List<LostFoundItemEntity> items,
    LocationData? userLocation,
    String? excludeItemId,
  }) async {
    final querySig = await extractFromBytes(queryBytes);
    if (querySig == null) return [];

    final results = <PhotoMatchResult>[];

    for (final item in items) {
      if (excludeItemId != null && item.id == excludeItemId) continue;

      double? distanceMeters;
      if (userLocation != null) {
        distanceMeters = LocationService.getDistanceBetween(
          userLocation.latitude,
          userLocation.longitude,
          item.latitude,
          item.longitude,
        );
      }
      final nearBonus = (distanceMeters != null && distanceMeters <= 200.0) ? 5.0 : 0.0;

      if (isUserRealPhoto(item.imageUrl)) {
        final targetSig = await extractFromDataUri(item.imageUrl!);
        if (targetSig != null) {
          final visualSim = computeVisualSimilarity(querySig, targetSig);
          final sameColorBonus = querySig.dominantColorName == targetSig.dominantColorName ? 6.0 : 0.0;
          final rawScore = (visualSim * 90.0 + sameColorBonus + nearBonus).round().clamp(15, 99);
          results.add(
            PhotoMatchResult(
              item: item,
              scorePercent: rawScore,
              isRealPhotoMatch: true,
              matchedColorLabel: targetSig.dominantColorName,
              distanceMeters: distanceMeters,
            ),
          );
          continue;
        }
      }

      final colorMatch = _colorKeywordMatches(querySig.dominantColorName, item);
      final baseScore = colorMatch ? 66.0 : 42.0;
      final score = (baseScore + nearBonus).round().clamp(20, 95);
      results.add(
        PhotoMatchResult(
          item: item,
          scorePercent: score,
          isRealPhotoMatch: false,
          matchedColorLabel: item.aiFeature?.primaryColor ?? querySig.dominantColorName,
          distanceMeters: distanceMeters,
        ),
      );
    }

    results.sort((a, b) {
      if (a.isRealPhotoMatch != b.isRealPhotoMatch) {
        return a.isRealPhotoMatch ? -1 : 1;
      }
      final scoreCmp = b.scorePercent.compareTo(a.scorePercent);
      if (scoreCmp != 0) return scoreCmp;
      final da = a.distanceMeters ?? double.infinity;
      final db = b.distanceMeters ?? double.infinity;
      return da.compareTo(db);
    });

    return results;
  }
}

