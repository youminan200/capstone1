import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';

/// Base64 데이터 URI, 일반 네트워크 URL, 깨진 로컬 경로 등을 모두 자연스럽게 렌더링하는 실물 이미지 위젯
class AppItemImage extends StatelessWidget {
  static const int _maxDecodedCacheEntries = 40;
  static final Map<String, Uint8List> _decodedCache = <String, Uint8List>{};
  final String? imageUrl;
  final String? category;
  final double? width;
  final double? height;
  final BoxFit fit;

  const AppItemImage({
    super.key,
    required this.imageUrl,
    this.category,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  IconData _categoryIcon() {
    final cat = category ?? '';
    if (cat.contains('지갑') || cat.contains('카드')) return Icons.account_balance_wallet_outlined;
    if (cat.contains('가방')) return Icons.backpack_outlined;
    if (cat.contains('의류')) return Icons.checkroom_outlined;
    if (cat.contains('귀금속') || cat.contains('액세서리')) return Icons.watch_outlined;
    if (cat.contains('전자') || cat.contains('스마트폰') || cat.contains('음향')) return Icons.devices_other_outlined;
    return Icons.inventory_2_outlined;
  }

  Widget _buildPlaceholder() {
    return Container(
      width: width,
      height: height,
      color: const Color(0xFFF3F4F6),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(_categoryIcon(), color: const Color(0xFF6B7280), size: (height != null && height! < 90) ? 26 : 42),
          if (height == null || height! >= 90) ...[
            const SizedBox(height: 6),
            Text(
              category ?? '실물 사진 미첨부',
              style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280), fontWeight: FontWeight.w500),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim() ?? '';
    if (url.isEmpty || url.startsWith('file:///') || url.startsWith('content://')) {
      return _buildPlaceholder();
    }

    if (url.startsWith('assets/')) {
      return Image.asset(
        url,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, _, _) => _buildPlaceholder(),
      );
    }

    if (url.startsWith('data:image')) {
      try {
        final commaIdx = url.indexOf(',');
        if (commaIdx != -1 && commaIdx + 1 < url.length) {
          final tailStart = (url.length - 16).clamp(commaIdx + 1, url.length);
          final headEnd = (commaIdx + 25).clamp(commaIdx + 1, url.length);
          final cacheKey =
              '${url.length}:${url.hashCode}:${url.substring(commaIdx + 1, headEnd)}:${url.substring(tailStart)}';
          var bytes = _decodedCache.remove(cacheKey);
          if (bytes == null) {
            bytes = base64Decode(url.substring(commaIdx + 1));
            if (_decodedCache.length >= _maxDecodedCacheEntries) {
              _decodedCache.remove(_decodedCache.keys.first);
            }
          }
          _decodedCache[cacheKey] = bytes;
          return Image.memory(
            bytes,
            width: width,
            height: height,
            fit: fit,
            gaplessPlayback: true,
            cacheWidth: 420,
            errorBuilder: (_, _, _) => _buildPlaceholder(),
          );
        }
      } catch (_) {
        return _buildPlaceholder();
      }
    }

    return Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      gaplessPlayback: true,
      cacheWidth: 420,
      errorBuilder: (_, _, _) => _buildPlaceholder(),
    );
  }
}

/// 앱 전역에서 공통으로 쓰이는 프라이머리/세컨더리 버튼
class AppButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isOutlined;
  final IconData? icon;
  final Color? backgroundColor;
  final Color? textColor;
  final double? height;

  const AppButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.isOutlined = false,
    this.icon,
    this.backgroundColor,
    this.textColor,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    if (isOutlined) {
      return SizedBox(
        width: double.infinity,
        height: height,
        child: OutlinedButton(
          onPressed: isLoading ? null : onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: textColor,
            side: backgroundColor != null ? BorderSide(color: backgroundColor!) : null,
          ),
          child: _buildChild(context, textColor ?? Theme.of(context).colorScheme.primary),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      height: height,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor,
          foregroundColor: textColor,
        ),
        child: _buildChild(context, textColor ?? Colors.white),
      ),
    );
  }

  Widget _buildChild(BuildContext context, Color color) {
    if (isLoading) {
      return SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          valueColor: AlwaysStoppedAnimation<Color>(color),
        ),
      );
    }

    if (icon != null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 8),
          Text(text, style: TextStyle(color: color)),
        ],
      );
    }

    return Text(text, style: TextStyle(color: color));
  }
}

/// 공통 텍스트 입력 필드
class AppTextField extends StatelessWidget {
  final TextEditingController? controller;
  final String? labelText;
  final String? hintText;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final bool obscureText;
  final TextInputType keyboardType;
  final int maxLines;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final bool readOnly;
  final VoidCallback? onTap;

  const AppTextField({
    super.key,
    this.controller,
    this.labelText,
    this.hintText,
    this.prefixIcon,
    this.suffixIcon,
    this.obscureText = false,
    this.keyboardType = TextInputType.text,
    this.maxLines = 1,
    this.validator,
    this.onChanged,
    this.readOnly = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (labelText != null) ...[
          Text(
            labelText!,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF374151),
            ),
          ),
          const SizedBox(height: 6),
        ],
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          maxLines: maxLines,
          validator: validator,
          onChanged: onChanged,
          readOnly: readOnly,
          onTap: onTap,
          decoration: InputDecoration(
            hintText: hintText,
            prefixIcon: prefixIcon != null ? Icon(prefixIcon, color: const Color(0xFF9CA3AF)) : null,
            suffixIcon: suffixIcon,
          ),
        ),
      ],
    );
  }
}

/// AI 태그 및 상태 뱃지 위젯
class AppBadge extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color textColor;
  final IconData? icon;

  const AppBadge({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.textColor,
    this.icon,
  });

  factory AppBadge.ai(String label) {
    return AppBadge(
      label: label,
      backgroundColor: const Color(0xFFEDE7F6),
      textColor: const Color(0xFF673AB7),
      icon: Icons.auto_awesome,
    );
  }

  factory AppBadge.lost() {
    return const AppBadge(
      label: '분실물',
      backgroundColor: Color(0xFFFFEBEE),
      textColor: Color(0xFFE53935),
    );
  }

  factory AppBadge.found() {
    return const AppBadge(
      label: '습득물',
      backgroundColor: Color(0xFFE8F5E9),
      textColor: Color(0xFF43A047),
    );
  }

  factory AppBadge.status(String status) {
    Color bg = const Color(0xFFF3F4F6);
    Color fg = const Color(0xFF4B5563);
    if (status == '매칭중' || status == '보관중') {
      bg = const Color(0xFFE0F2FE);
      fg = const Color(0xFF0284C7);
    } else if (status == '수령신청') {
      bg = const Color(0xFFFFF7ED);
      fg = const Color(0xFFEA580C);
    } else if (status == '반환완료') {
      bg = const Color(0xFFDCFCE7);
      fg = const Color(0xFF16A34A);
    }
    return AppBadge(label: status, backgroundColor: bg, textColor: fg);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: textColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
