import 'package:flutter/foundation.dart';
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
  static final Map<String, web.HTMLDivElement> _elements = {};

  @override
  void initState() {
    super.initState();
    _viewId = 'kakao-map-${DateTime.now().millisecondsSinceEpoch}';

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
      window.setProperty('onKakaoMarkerClick'.toJS, callback);
    } catch (e) {
      debugPrint('Marker click listener error: $e');
    }
  }

  void _registerViewFactory() {
    ui_web.platformViewRegistry.registerViewFactory(_viewId, (int viewId) {
      final div = web.document.createElement('div') as web.HTMLDivElement;
      div.id = _viewId;
      div.style.width = '100%';
      div.style.height = '100%';
      div.style.position = 'absolute';
      div.style.top = '0';
      div.style.left = '0';
      div.style.zIndex = '0';

      _elements[_viewId] = div;

      Future.delayed(const Duration(milliseconds: 150), () {
        _initMap();
      });

      return div;
    });
  }

  void _initMap() {
    try {
      final window = js_interop.globalContext;
      if (window.hasProperty('initKakaoMap'.toJS).toDart) {
        window.callMethod(
          'initKakaoMap'.toJS,
          _viewId.toJS,
          widget.latitude.toJS,
          widget.longitude.toJS,
          4.toJS,
        );

        _updateMarkers();
      }
    } catch (e) {
      debugPrint('Error initKakaoMap: $e');
    }
  }

  void _updateMarkers() {
    try {
      final window = js_interop.globalContext;
      if (window.hasProperty('setKakaoMapMarkers'.toJS).toDart) {
        final jsArray = js_interop.JSArray();
        for (final item in widget.items) {
          final jsItem = js_interop.JSObject();
          jsItem.setProperty('id'.toJS, item.id.toJS);
          jsItem.setProperty('title'.toJS, item.title.toJS);
          jsItem.setProperty('lat'.toJS, item.latitude.toJS);
          jsItem.setProperty('lng'.toJS, item.longitude.toJS);
          jsItem.setProperty('type'.toJS, (item.type == ItemType.found ? 'found' : 'lost').toJS);
          jsArray.callMethod('push'.toJS, jsItem);
        }

        window.callMethod('setKakaoMapMarkers'.toJS, _viewId.toJS, jsArray);
      }
    } catch (e) {
      debugPrint('Error setting kakao markers: $e');
    }
  }

  @override
  void didUpdateWidget(covariant _KakaoMapWebWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.latitude != widget.latitude || oldWidget.longitude != widget.longitude) {
      try {
        final window = js_interop.globalContext;
        if (window.hasProperty('updateKakaoMapCenter'.toJS).toDart) {
          window.callMethod(
            'updateKakaoMapCenter'.toJS,
            _viewId.toJS,
            widget.latitude.toJS,
            widget.longitude.toJS,
          );
        }
      } catch (e) {
        debugPrint('Error updateKakaoMapCenter: $e');
      }
    }

    if (oldWidget.items != widget.items) {
      _updateMarkers();
    }
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewId);
  }
}
