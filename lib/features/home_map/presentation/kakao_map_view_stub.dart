import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:findy_app/core/utils/locker_locations.dart';
import 'package:findy_app/features/shared/domain/entities.dart';

Widget buildKakaoMapView({
  required double latitude,
  required double longitude,
  required List<LostFoundItemEntity> items,
  List<StorageLockerEntity> lockers = const [],
  Function(String itemId)? onMarkerTap,
  Function(String lockerId)? onLockerTap,
  bool interactive = true,
  String mapProvider = 'kakao',
}) {
  return _KakaoMapMobileView(
    latitude: latitude,
    longitude: longitude,
    items: items,
    lockers: lockers,
    onMarkerTap: onMarkerTap,
    onLockerTap: onLockerTap,
    interactive: interactive,
    mapProvider: mapProvider,
  );
}

class _KakaoMapMobileView extends StatefulWidget {
  final double latitude;
  final double longitude;
  final List<LostFoundItemEntity> items;
  final List<StorageLockerEntity> lockers;
  final Function(String itemId)? onMarkerTap;
  final Function(String lockerId)? onLockerTap;
  final bool interactive;
  final String mapProvider;

  const _KakaoMapMobileView({
    required this.latitude,
    required this.longitude,
    required this.items,
    this.lockers = const [],
    this.onMarkerTap,
    this.onLockerTap,
    this.interactive = true,
    this.mapProvider = 'kakao',
  });

  @override
  State<_KakaoMapMobileView> createState() => _KakaoMapMobileViewState();
}

class _KakaoMapMobileViewState extends State<_KakaoMapMobileView> {
  late final WebViewController _controller;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..addJavaScriptChannel(
        'FindyApp',
        onMessageReceived: (JavaScriptMessage message) {
          try {
            final data = jsonDecode(message.message);
            if (data['type'] == 'markerTap' && widget.onMarkerTap != null) {
              widget.onMarkerTap!(data['id'].toString());
            } else if (data['type'] == 'lockerTap' && widget.onLockerTap != null) {
              widget.onLockerTap!(data['id'].toString());
            }
          } catch (e) {
            debugPrint('Error handling JS message: $e');
          }
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (String url) {
            if (mounted) {
              setState(() => _isLoading = false);
            }
          },
        ),
      );

    _loadMap();
  }

  void _loadMap() {
    final markersJson = jsonEncode(
      widget.items
          .map((item) => {
                'id': item.id,
                'title': item.title,
                'lat': item.latitude,
                'lng': item.longitude,
                'type': item.type == ItemType.found ? 'found' : 'lost',
                'custody': item.custodyType.label,
                'loc': item.custodyLocation.isNotEmpty ? item.custodyLocation : item.locationName,
                'foundLoc': item.locationName,
                'user': item.userName,
                'img': (item.imageUrl != null &&
                        (item.imageUrl!.startsWith('http') || item.imageUrl!.startsWith('data:image')))
                    ? item.imageUrl!
                    : '',
              })
          .toList(),
    );

    final lockersJson = jsonEncode(
      widget.lockers
          .map((locker) => {
                'id': locker.id,
                'name': locker.name,
                'category': locker.category,
                'address': locker.address,
                'lat': locker.latitude,
                'lng': locker.longitude,
                'hours': locker.operatingHours,
                'slots': locker.availableSlots,
                'emoji': locker.iconEmoji,
                'color': locker.colorHex,
              })
          .toList(),
    );
    final initialProvider = widget.mapProvider == 'google' ? 'google' : 'kakao';

    final htmlContent = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
  <link rel="stylesheet" href="https://unpkg.com/leaflet@1.9.4/dist/leaflet.css" />
  <script src="https://unpkg.com/leaflet@1.9.4/dist/leaflet.js"></script>
  <style>
    html, body, #map { width: 100%; height: 100%; margin: 0; padding: 0; overflow: hidden; background: #e8eef5; font-family: -apple-system, BlinkMacSystemFont, "Malgun Gothic", sans-serif; }
    .leaflet-div-icon { background: transparent !important; border: none !important; }
    .kakao-tile-mode .leaflet-tile-pane { filter: saturate(1.15) contrast(1.03) hue-rotate(-6deg); }
  </style>
</head>
<body>
  <div id="map"></div>
  <script>
    var lat = ${widget.latitude};
    var lng = ${widget.longitude};
    var markersData = $markersJson;
    var lockersData = $lockersJson;
    var currentProvider = '$initialProvider';

    function buildMarkerCardHtml(item) {
      var isLost = item.type === 'lost';
      var bgColor = isLost ? '#E53935' : '#2E7D32';
      var badgeText = isLost ? '🚨 잊어버린 물건' : '📸 발견·보관중';
      var placeLabel = (isLost ? '분실: ' : '발견: ') + (item.foundLoc || item.loc || '');
      var userLabel = item.user || (isLost ? '분실자' : '습득자');
      var imgHtml = item.img
        ? '<img src="' + item.img + '" style="width:52px;height:52px;border-radius:50%;object-fit:cover;border:3px solid ' + bgColor + ';box-shadow:0 4px 10px rgba(0,0,0,0.28);flex-shrink:0;background:#f3f4f6;" onerror="this.style.display=\\'none\\'" />'
        : '<div style="width:52px;height:52px;border-radius:50%;background:#f3f4f6;border:3px solid ' + bgColor + ';display:flex;align-items:center;justify-content:center;font-size:22px;flex-shrink:0;">📦</div>';

      return '<div style="display:inline-flex;flex-direction:column;align-items:center;cursor:pointer;">' +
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

    function buildLockerIconHtml(locker) {
      var color = locker.color || '#0284C7';
      var emoji = locker.emoji || '🔐';
      return '<div style="display:inline-flex;flex-direction:column;align-items:center;cursor:pointer;">' +
        '<div style="width:44px;height:44px;border-radius:50%;background:' + color + ';border:3px solid white;box-shadow:0 4px 12px rgba(0,0,0,0.35);display:flex;align-items:center;justify-content:center;font-size:21px;">' +
          emoji +
        '</div>' +
        '<div style="margin-top:2px;background:rgba(15,23,42,0.92);color:#FFFFFF;padding:2px 8px;border-radius:10px;font-size:10px;font-weight:800;white-space:nowrap;box-shadow:0 2px 6px rgba(0,0,0,0.25);border:1px solid ' + color + ';">' +
          '보관함 · ' + locker.name +
        '</div>' +
        '<div style="width:0;height:0;border-left:6px solid transparent;border-right:6px solid transparent;border-top:7px solid rgba(15,23,42,0.92);margin-top:-1px;"></div>' +
      '</div>';
    }

    var mapInitialized = false;
    function initMap() {
      if (mapInitialized) return;
      if (!window.L) {
        setTimeout(initMap, 80);
        return;
      }
      mapInitialized = true;
      var mapEl = document.getElementById('map');
      if (mapEl && currentProvider === 'kakao') mapEl.classList.add('kakao-tile-mode');

      var map = L.map('map', { center: [lat, lng], zoom: 14, zoomControl: false });
      var googleKrLayer = L.tileLayer('https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}&hl=ko&gl=KR', { maxZoom: 20 }).addTo(map);
      googleKrLayer.on('tileerror', function () {
        L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', { maxZoom: 19 }).addTo(map);
      });
      L.control.zoom({ position: 'bottomright' }).addTo(map);

      var userIcon = L.divIcon({
        className: 'user-loc-icon',
        html: '<div style="background:#2979FF;color:white;padding:6px 12px;border-radius:20px;font-size:11.5px;font-weight:900;box-shadow:0 4px 12px rgba(41,121,255,0.55);display:inline-flex;align-items:center;gap:6px;border:2.5px solid white;white-space:nowrap;"><span style="display:inline-block;width:9px;height:9px;background:#fff;border-radius:50%;"></span>내 현재 위치</div>',
        iconSize: [120, 32],
        iconAnchor: [60, 16]
      });
      L.marker([lat, lng], { icon: userIcon, zIndexOffset: 2000 }).addTo(map);

      lockersData.forEach(function (locker) {
        var lIcon = L.divIcon({
          className: 'locker-pin-marker',
          html: buildLockerIconHtml(locker),
          iconSize: [180, 74],
          iconAnchor: [90, 72]
        });
        var lm = L.marker([locker.lat, locker.lng], { icon: lIcon, zIndexOffset: 1500 }).addTo(map);
        lm.on('click', function () {
          map.flyTo([locker.lat, locker.lng], 15, { duration: 0.4 });
          if (window.FindyApp) {
            window.FindyApp.postMessage(JSON.stringify({ type: 'lockerTap', id: locker.id }));
          }
        });
      });

      markersData.forEach(function (item) {
        var icon = L.divIcon({
          className: 'item-photo-marker',
          html: buildMarkerCardHtml(item),
          iconSize: [245, 76],
          iconAnchor: [122, 74]
        });
        var m = L.marker([item.lat, item.lng], { icon: icon, zIndexOffset: item.type === 'lost' ? 1200 : 1000 }).addTo(map);
        m.on('click', function () {
          map.flyTo([item.lat, item.lng], 15, { duration: 0.45 });
          if (window.FindyApp) {
            window.FindyApp.postMessage(JSON.stringify({ type: 'markerTap', id: item.id }));
          }
        });
      });
      setTimeout(function () { map.invalidateSize(); }, 150);
    }

    window.addEventListener('load', initMap);
    setTimeout(initMap, 50);
  </script>
</body>
</html>
''';
    _controller.loadHtmlString(htmlContent);
  }

  @override
  void didUpdateWidget(covariant _KakaoMapMobileView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.latitude != widget.latitude ||
        oldWidget.longitude != widget.longitude ||
        oldWidget.items != widget.items ||
        oldWidget.lockers.length != widget.lockers.length ||
        oldWidget.mapProvider != widget.mapProvider) {
      _loadMap();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        IgnorePointer(
          ignoring: !widget.interactive,
          child: WebViewWidget(controller: _controller),
        ),
        if (_isLoading)
          const Center(
            child: CircularProgressIndicator(),
          ),
      ],
    );
  }
}
