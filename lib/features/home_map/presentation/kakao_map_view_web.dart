import 'dart:convert';
import 'package:flutter/material.dart';
import 'dart:js_interop' as js_interop;
import 'dart:js_interop_unsafe' as js_interop_unsafe;
import 'dart:ui_web' as ui_web;
import 'package:web/web.dart' as web;
import 'package:findy_app/features/shared/domain/entities.dart';

Widget buildKakaoMapView({
  required double latitude,
  required double longitude,
  required List<LostFoundItemEntity> items,
  Function(String itemId)? onMarkerTap,
}) {
  return _KakaoMapWebWidget(
    latitude: latitude,
    longitude: longitude,
    items: items,
    onMarkerTap: onMarkerTap,
  );
}

class _KakaoMapWebWidget extends StatefulWidget {
  final double latitude;
  final double longitude;
  final List<LostFoundItemEntity> items;
  final Function(String itemId)? onMarkerTap;

  const _KakaoMapWebWidget({
    required this.latitude,
    required this.longitude,
    required this.items,
    this.onMarkerTap,
  });

  @override
  State<_KakaoMapWebWidget> createState() => _KakaoMapWebWidgetState();
}

class _KakaoMapWebWidgetState extends State<_KakaoMapWebWidget> {
  late final String _viewId;
  late final web.HTMLIFrameElement _iframe;

  @override
  void initState() {
    super.initState();
    _viewId = 'google-map-${DateTime.now().millisecondsSinceEpoch}';
    _iframe = web.document.createElement('iframe') as web.HTMLIFrameElement;

    _registerViewFactory();
    _setupMarkerClickListener();
  }

  void _setupMarkerClickListener() {
    try {
      final window = js_interop.globalContext;
      final callback = ((js_interop.JSString id) {
        final idStr = id.toDart;
        if (widget.onMarkerTap != null) {
          widget.onMarkerTap!(idStr);
        }
      }).toJS;
      window.setProperty('onGoogleMarkerClick'.toJS, callback);
      window.setProperty('onKakaoMarkerClick'.toJS, callback);

      web.window.addEventListener(
        'message',
        ((web.Event event) {
          try {
            final msgEvent = event as web.MessageEvent;
            final dataStr = msgEvent.data?.toString() ?? '';
            if (dataStr.contains('markerTap')) {
              final decoded = jsonDecode(dataStr);
              if (decoded is Map && decoded['type'] == 'markerTap' && widget.onMarkerTap != null) {
                widget.onMarkerTap!(decoded['id'].toString());
              }
            }
          } catch (_) {}
        }).toJS,
      );
    } catch (e) {
      debugPrint('Marker click listener error: $e');
    }
  }

  void _registerViewFactory() {
    ui_web.platformViewRegistry.registerViewFactory(_viewId, (int viewId) {
      _iframe.id = _viewId;
      _iframe.style.width = '100%';
      _iframe.style.height = '100%';
      _iframe.style.border = 'none';
      _iframe.style.position = 'absolute';
      _iframe.style.top = '0';
      _iframe.style.left = '0';
      _iframe.src = _buildMapUrl();
      return _iframe;
    });
  }

  String _buildMapUrl() {
    final compactList = widget.items.take(15).map((item) {
      final rawImg = item.imageUrl?.trim() ?? '';
      final safeImg = rawImg.startsWith('http') ? rawImg : '';
      return {
        'id': item.id,
        'title': item.title,
        'lat': item.latitude,
        'lng': item.longitude,
        'type': item.type == ItemType.found ? 'found' : 'lost',
        'custody': item.custodyType.label,
        'loc': item.custodyLocation.isNotEmpty ? item.custodyLocation : item.locationName,
        'foundLoc': item.locationName,
        'user': item.userName,
        'img': safeImg,
      };
    }).toList();

    final encodedMarkers = Uri.encodeComponent(jsonEncode(compactList));
    return '/kakao_map.html?lat=${widget.latitude}&lng=${widget.longitude}&m=$encodedMarkers';
  }
  @override
  void didUpdateWidget(covariant _KakaoMapWebWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.latitude != widget.latitude ||
        oldWidget.longitude != widget.longitude ||
        oldWidget.items != widget.items) {
      _iframe.src = _buildMapUrl();
    }
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewId);
  }
}
