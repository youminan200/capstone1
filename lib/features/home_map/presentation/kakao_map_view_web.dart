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
  bool interactive = true,
}) {
  return _KakaoMapWebWidget(
    latitude: latitude,
    longitude: longitude,
    items: items,
    onMarkerTap: onMarkerTap,
    interactive: interactive,
  );
}

class _KakaoMapWebWidget extends StatefulWidget {
  final double latitude;
  final double longitude;
  final List<LostFoundItemEntity> items;
  final Function(String itemId)? onMarkerTap;
  final bool interactive;

  const _KakaoMapWebWidget({
    required this.latitude,
    required this.longitude,
    required this.items,
    this.onMarkerTap,
    this.interactive = true,
  });

  @override
  State<_KakaoMapWebWidget> createState() => _KakaoMapWebWidgetState();
}

class _KakaoMapWebWidgetState extends State<_KakaoMapWebWidget> {
  late final String _viewId;
  late final web.HTMLIFrameElement _iframe;
  web.EventListener? _messageListener;
  DateTime? _lastTapTime;

  @override
  void initState() {
    super.initState();
    _viewId = 'findy-live-map-${DateTime.now().millisecondsSinceEpoch}';
    _iframe = web.document.createElement('iframe') as web.HTMLIFrameElement;

    _registerViewFactory();
    _setupMarkerClickListener();
  }

  void _handleMarkerTap(String id) {
    if (!widget.interactive) return;
    final now = DateTime.now();
    if (_lastTapTime != null && now.difference(_lastTapTime!) < const Duration(milliseconds: 350)) {
      return;
    }
    _lastTapTime = now;
    widget.onMarkerTap?.call(id);
  }

  void _setupMarkerClickListener() {
    try {
      final window = js_interop.globalContext;
      final callback = ((js_interop.JSString id) {
        _handleMarkerTap(id.toDart);
      }).toJS;
      window.setProperty('onGoogleMarkerClick'.toJS, callback);
      window.setProperty('onKakaoMarkerClick'.toJS, callback);

      _messageListener = ((web.Event event) {
        try {
          final msgEvent = event as web.MessageEvent;
          final dataStr = msgEvent.data?.toString() ?? '';
          if (dataStr.contains('markerTap')) {
            final decoded = jsonDecode(dataStr);
            if (decoded is Map && decoded['type'] == 'markerTap') {
              _handleMarkerTap(decoded['id'].toString());
            }
          }
        } catch (_) {}
      }).toJS;
      web.window.addEventListener('message', _messageListener);
    } catch (e) {
      debugPrint('Marker click listener error: $e');
    }
  }

  @override
  void dispose() {
    if (_messageListener != null) {
      try {
        web.window.removeEventListener('message', _messageListener);
      } catch (_) {}
    }
    super.dispose();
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
      _iframe.style.pointerEvents = widget.interactive ? 'auto' : 'none';
      _iframe.srcdoc = _buildMapHtml().toJS;
      return _iframe;
    });
  }

  String _buildMapHtml() {
    final compactList = widget.items.take(25).map((item) {
      final rawImg = item.imageUrl?.trim() ?? '';
      final safeImg = (rawImg.startsWith('http') || rawImg.startsWith('data:image')) ? rawImg : '';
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

    final markersJson = jsonEncode(compactList);

    return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
  <link rel="stylesheet" href="https://unpkg.com/leaflet@1.9.4/dist/leaflet.css" />
  <script src="https://unpkg.com/leaflet@1.9.4/dist/leaflet.js"></script>
  <style>
    html, body, #map {
      width: 100%;
      height: 100%;
      margin: 0;
      padding: 0;
      overflow: hidden;
      background: #e8eef5;
      font-family: -apple-system, BlinkMacSystemFont, "Malgun Gothic", "Apple SD Gothic Neo", sans-serif;
    }
    .leaflet-div-icon {
      background: transparent !important;
      border: none !important;
    }
    .photo-pin-card {
      transition: transform 0.18s ease;
    }
    .photo-pin-card:hover {
      transform: scale(1.06) translateY(-2px);
    }
    @keyframes pulseRing {
      0% { box-shadow: 0 0 0 0 rgba(229, 57, 53, 0.55); }
      70% { box-shadow: 0 0 0 12px rgba(229, 57, 53, 0); }
      100% { box-shadow: 0 0 0 0 rgba(229, 57, 53, 0); }
    }
  </style>
</head>
<body>
  <div id="map"></div>
  <script>
    var lat = ${widget.latitude};
    var lng = ${widget.longitude};
    var markers = $markersJson;

    function buildMarkerCardHtml(item) {
      var isLost = item.type === 'lost';
      var bgColor = isLost ? '#E53935' : '#2E7D32';
      var badgeText = isLost ? '🚨 잊어버린 물건' : '📸 발견·보관중';
      var placeLabel = (isLost ? '분실: ' : '발견: ') + (item.foundLoc || item.loc || '');
      var userLabel = item.user || (isLost ? '분실자' : '습득자');
      var imgHtml = item.img
        ? '<img src="' + item.img + '" style="width:52px;height:52px;border-radius:50%;object-fit:cover;border:3px solid ' + bgColor + ';box-shadow:0 4px 10px rgba(0,0,0,0.28);flex-shrink:0;background:#f3f4f6;" onerror="this.style.display=\\'none\\'" />'
        : '<div style="width:52px;height:52px;border-radius:50%;background:#f3f4f6;border:3px solid ' + bgColor + ';display:flex;align-items:center;justify-content:center;font-size:22px;flex-shrink:0;">📦</div>';

      return '<div class="photo-pin-card" style="display:inline-flex;flex-direction:column;align-items:center;cursor:pointer;">' +
        '<div style="background:white;color:#1E1E24;padding:6px 11px;border-radius:30px;box-shadow:0 6px 18px rgba(0,0,0,0.32);border:2.5px solid ' + bgColor + ';display:inline-flex;align-items:center;gap:9px;min-width:210px;max-width:265px;">' +
          imgHtml +
          '<div style="display:flex;flex-direction:column;gap:2px;overflow:hidden;">' +
            '<div style="display:flex;align-items:center;gap:4px;">' +
              '<span style="background:' + bgColor + ';color:white;padding:1.5px 6px;border-radius:7px;font-size:9.5px;font-weight:bold;flex-shrink:0;">' + badgeText + '</span>' +
              '<span style="font-size:12px;font-weight:900;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">' + item.title + '</span>' +
            '</div>' +
            '<div style="font-size:10.5px;color:#374151;font-weight:700;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">📍 ' + placeLabel + '</div>' +
            '<div style="font-size:10px;color:#673AB7;font-weight:900;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">🤝 등록자(' + userLabel + ') 클릭 시 1:1 매칭</div>' +
          '</div>' +
        '</div>' +
        '<div style="width:0;height:0;border-left:9px solid transparent;border-right:9px solid transparent;border-top:11px solid ' + bgColor + ';margin-top:-1px;"></div>' +
      '</div>';
    }

    function notifyTap(id) {
      try {
        if (window.parent && window.parent.onGoogleMarkerClick) {
          window.parent.onGoogleMarkerClick(id);
        } else if (window.parent && window.parent.onKakaoMarkerClick) {
          window.parent.onKakaoMarkerClick(id);
        } else if (window.parent && window.parent.postMessage) {
          window.parent.postMessage(JSON.stringify({ type: 'markerTap', id: id }), '*');
        }
      } catch (e) {}
    }

    var mapInitialized = false;
    function initMap() {
      if (mapInitialized) return;
      if (!window.L) {
        setTimeout(initMap, 80);
        return;
      }
      mapInitialized = true;
      var map = L.map('map', {
        center: [lat, lng],
        zoom: 14,
        zoomControl: false
      });

      // 1차 한국어 도로명 지도 타일 (Google KR) + 2차 OpenStreetMap 폴백
      var googleKrLayer = L.tileLayer('https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}&hl=ko&gl=KR', {
        maxZoom: 20,
        attribution: 'Findy Map'
      }).addTo(map);

      googleKrLayer.on('tileerror', function () {
        L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
          maxZoom: 19
        }).addTo(map);
      });

      L.control.zoom({ position: 'bottomright' }).addTo(map);

      var userIcon = L.divIcon({
        className: 'user-loc-icon',
        html: '<div style="background:#2979FF;color:white;padding:6px 12px;border-radius:20px;font-size:11.5px;font-weight:900;box-shadow:0 4px 12px rgba(41,121,255,0.55);display:inline-flex;align-items:center;gap:6px;border:2.5px solid white;white-space:nowrap;"><span style="display:inline-block;width:9px;height:9px;background:#fff;border-radius:50%;"></span>내 현재 위치</div>',
        iconSize: [120, 32],
        iconAnchor: [60, 16]
      });
      L.marker([lat, lng], { icon: userIcon, zIndexOffset: 2000 }).addTo(map);

      markers.forEach(function (item) {
        var icon = L.divIcon({
          className: 'item-photo-marker',
          html: buildMarkerCardHtml(item),
          iconSize: [245, 76],
          iconAnchor: [122, 74]
        });
        var m = L.marker([item.lat, item.lng], {
          icon: icon,
          zIndexOffset: item.type === 'lost' ? 1200 : 1000
        }).addTo(map);

        m.on('click', function () {
          map.flyTo([item.lat, item.lng], 15, { duration: 0.45 });
          notifyTap(item.id);
        });
      });

      setTimeout(function () {
        map.invalidateSize();
      }, 150);
    }

    window.addEventListener('load', initMap);
    setTimeout(initMap, 50);
  </script>
</body>
</html>
''';
  }

  @override
  void didUpdateWidget(covariant _KakaoMapWebWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.interactive != widget.interactive) {
      _iframe.style.pointerEvents = widget.interactive ? 'auto' : 'none';
    }

    if (oldWidget.latitude != widget.latitude ||
        oldWidget.longitude != widget.longitude ||
        oldWidget.items != widget.items) {
      _iframe.srcdoc = _buildMapHtml().toJS;
    }
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewId);
  }
}
