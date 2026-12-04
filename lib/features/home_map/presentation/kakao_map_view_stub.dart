import 'dart:async';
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
  int initialZoom = 14,
  double? radarRadiusMeters,
  double? userLatitude,
  double? userLongitude,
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
    initialZoom: initialZoom,
    radarRadiusMeters: radarRadiusMeters,
    userLatitude: userLatitude,
    userLongitude: userLongitude,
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
  final int initialZoom;
  final double? radarRadiusMeters;
  final double? userLatitude;
  final double? userLongitude;

  const _KakaoMapMobileView({
    required this.latitude,
    required this.longitude,
    required this.items,
    this.lockers = const [],
    this.onMarkerTap,
    this.onLockerTap,
    this.interactive = true,
    this.mapProvider = 'kakao',
    this.initialZoom = 14,
    this.radarRadiusMeters,
    this.userLatitude,
    this.userLongitude,
  });

  @override
  State<_KakaoMapMobileView> createState() => _KakaoMapMobileViewState();
}

class _KakaoMapMobileViewState extends State<_KakaoMapMobileView> {
  late final WebViewController _controller;
  bool _isLoading = true;
  Timer? _loadFallbackTimer;
  String _lastMapSignature = '';

  @override
  void initState() {
    super.initState();
    _lastMapSignature = _computeMapSignature();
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
            _loadFallbackTimer?.cancel();
            if (mounted) {
              setState(() => _isLoading = false);
            }
          },
          onWebResourceError: (WebResourceError error) {
            _loadFallbackTimer?.cancel();
            if (mounted) {
              setState(() => _isLoading = false);
            }
          },
        ),
      );

    _loadMap();
  }

  @override
  void dispose() {
    _loadFallbackTimer?.cancel();
    super.dispose();
  }

  void _loadMap() {
    _lastMapSignature = _computeMapSignature();
    _loadFallbackTimer?.cancel();
    _loadFallbackTimer = Timer(const Duration(seconds: 6), () {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    });

    final markersJson = jsonEncode(
      widget.items
          .take(100)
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
    ).replaceAll('</', '<\\/');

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
    ).replaceAll('</', '<\\/');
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
    #zoom-hint-banner {
      position: absolute;
      top: 12px;
      left: 50%;
      transform: translateX(-50%);
      z-index: 2500;
      display: none;
      align-items: center;
      gap: 8px;
      background: rgba(15, 23, 42, 0.93);
      color: #FFFFFF;
      padding: 8px 12px;
      border-radius: 20px;
      border: 1.5px solid #38BDF8;
      white-space: nowrap;
      font-size: 11px;
      font-weight: 700;
    }
    #zoom-in-cta {
      border: none;
      background: #38BDF8;
      color: #0F172A;
      font-weight: 900;
      font-size: 10.5px;
      padding: 4px 8px;
      border-radius: 12px;
    }
  </style>
</head>
<body>
  <div id="map"></div>
  <div id="zoom-hint-banner">
    <span>🔍 확대(Zoom 13+) 시 분실물·보관함 표시</span>
    <button id="zoom-in-cta" onclick="if(window._findyMap)window._findyMap.setZoom(14)">확대하기</button>
  </div>
  <script>
    var lat = ${widget.latitude};
    var lng = ${widget.longitude};
    var radarLat = ${widget.userLatitude ?? widget.latitude};
    var radarLng = ${widget.userLongitude ?? widget.longitude};
    var radarRadiusMeters = ${widget.radarRadiusMeters ?? 0};
    var initialZoom = ${widget.initialZoom};
    var markersData = $markersJson;
    var lockersData = $lockersJson;
    var currentProvider = '$initialProvider';
    var DETAIL_MIN_ZOOM = 13;

    var koreaRegionHubs = [
      { name: '서울권', lat: 37.5400, lng: 126.9900, r: 0.25 },
      { name: '경기/인천', lat: 37.3800, lng: 126.7800, r: 0.35 },
      { name: '강원 영서(원주·춘천)', lat: 37.6000, lng: 127.8200, r: 0.42 },
      { name: '강원 영동(강릉·동해·삼척·태백)', lat: 37.4500, lng: 129.0200, r: 0.42 },
      { name: '충북(청주·충주·제천)', lat: 36.9200, lng: 127.8800, r: 0.42 },
      { name: '대전/세종', lat: 36.3800, lng: 127.3500, r: 0.28 },
      { name: '충남(천안·아산·공주)', lat: 36.6500, lng: 126.9000, r: 0.42 },
      { name: '전북(전주·군산·익산·정읍·남원)', lat: 35.7800, lng: 127.0500, r: 0.45 },
      { name: '광주/전남', lat: 35.0200, lng: 126.9500, r: 0.48 },
      { name: '경북 북부(안동·영주·문경·울진)', lat: 36.6800, lng: 128.7800, r: 0.48 },
      { name: '경북 서부(구미·김천·상주·칠곡)', lat: 36.1800, lng: 128.2800, r: 0.35 },
      { name: '경북 동해안(포항·영덕·경주)', lat: 36.1200, lng: 129.3200, r: 0.38 },
      { name: '대구권', lat: 35.8650, lng: 128.6000, r: 0.25 },
      { name: '울산/부산', lat: 35.2800, lng: 129.1500, r: 0.35 },
      { name: '경남(창원·진주·김해)', lat: 35.2000, lng: 128.5500, r: 0.45 },
      { name: '제주도', lat: 33.4996, lng: 126.5312, r: 0.45 }
    ];

    function escapeHtml(s) {
      return String(s || '')
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;')
        .replace(/'/g, '&#39;');
    }

    function escapeImgUrl(u) {
      var str = String(u || '').trim();
      if (!/^https?:\\/\\//i.test(str) && !/^data:image\\/(png|jpeg|jpg|webp);base64,/i.test(str)) {
        return '';
      }
      return str.replace(/["'<>]/g, '');
    }

    function buildMarkerCardHtml(item) {
      var isLost = item.type === 'lost';
      var bgColor = isLost ? '#E53935' : '#15803D';
      var shortBadge = isLost ? '분실' : '습득';
      var safeImg = escapeImgUrl(item.img);
      var imgHtml = safeImg
        ? '<img src="' + safeImg + '" style="width:46px;height:46px;border-radius:50%;object-fit:cover;display:block;background:#f3f4f6;" onerror="this.style.display=\\'none\\';if(this.nextElementSibling)this.nextElementSibling.style.display=\\'flex\\';" />' +
          '<div style="width:46px;height:46px;border-radius:50%;background:#f3f4f6;display:none;align-items:center;justify-content:center;font-size:20px;">📦</div>'
        : '<div style="width:46px;height:46px;border-radius:50%;background:#f3f4f6;display:flex;align-items:center;justify-content:center;font-size:20px;">📦</div>';

      return '<div style="position:relative;width:50px;height:54px;display:flex;flex-direction:column;align-items:center;cursor:pointer;">' +
        '<div style="width:50px;height:50px;border-radius:50%;padding:2px;background:#FFFFFF;border:3px solid ' + bgColor + ';box-shadow:0 4px 12px rgba(0,0,0,0.32);box-sizing:border-box;overflow:hidden;display:flex;align-items:center;justify-content:center;">' +
          imgHtml +
        '</div>' +
        '<span style="position:absolute;bottom:0;left:50%;transform:translateX(-50%);background:' + bgColor + ';color:#FFFFFF;border:1.5px solid #FFFFFF;padding:1px 6px;border-radius:999px;font-size:9.5px;font-weight:900;line-height:1.1;white-space:nowrap;box-shadow:0 2px 6px rgba(0,0,0,0.28);">' +
          shortBadge +
        '</span>' +
      '</div>';
    }

    function buildLockerIconHtml(locker) {
      var color = /^#[0-9a-fA-F]{3,8}\$/.test(String(locker.color || '')) ? locker.color : '#0284C7';
      var emoji = escapeHtml(locker.emoji || '🔐');
      return '<div style="display:inline-flex;flex-direction:column;align-items:center;cursor:pointer;">' +
        '<div style="width:38px;height:38px;border-radius:50%;background:' + color + ';border:2.5px solid #FFFFFF;box-shadow:0 4px 10px rgba(0,0,0,0.32);display:flex;align-items:center;justify-content:center;font-size:18px;">' +
          emoji +
        '</div>' +
      '</div>';
    }

    var mapInitialized = false;
    var initRetries = 0;
    function initMap() {
      if (mapInitialized) return;
      if (!window.L) {
        initRetries += 1;
        if (initRetries > 40) {
          var offlineEl = document.getElementById('map');
          if (offlineEl) {
            offlineEl.innerHTML = '<div style="display:flex;height:100%;align-items:center;justify-content:center;color:#475569;font-size:13px;font-weight:700;">네트워크 연결을 확인하면 지도가 표시됩니다.</div>';
          }
          return;
        }
        setTimeout(initMap, 80);
        return;
      }
      mapInitialized = true;
      var mapEl = document.getElementById('map');
      if (mapEl && currentProvider === 'kakao') mapEl.classList.add('kakao-tile-mode');

      var map = L.map('map', { center: [lat, lng], zoom: initialZoom, zoomControl: false });
      window._findyMap = map;
      var osmFallbackAdded = false;
      var googleKrLayer = L.tileLayer('https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}&hl=ko&gl=KR', { maxZoom: 20 }).addTo(map);
      googleKrLayer.on('tileerror', function () {
        if (osmFallbackAdded) return;
        osmFallbackAdded = true;
        L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', { maxZoom: 19 }).addTo(map);
      });
      L.control.zoom({ position: 'bottomright' }).addTo(map);

      var userIcon = L.divIcon({
        className: 'user-loc-icon',
        html: '<div style="background:#2979FF;color:white;padding:6px 12px;border-radius:20px;font-size:11.5px;font-weight:900;box-shadow:0 4px 12px rgba(41,121,255,0.55);display:inline-flex;align-items:center;gap:6px;border:2.5px solid white;white-space:nowrap;"><span style="display:inline-block;width:9px;height:9px;background:#fff;border-radius:50%;"></span>기준 GPS 위치</div>',
        iconSize: [130, 32],
        iconAnchor: [65, 16]
      });
      L.marker([radarLat, radarLng], { icon: userIcon, zIndexOffset: 2000 }).addTo(map);
      if (radarRadiusMeters > 0) {
        L.circle([radarLat, radarLng], {
          radius: radarRadiusMeters,
          color: '#673AB7',
          weight: 2,
          dashArray: '6, 6',
          fillColor: '#7C4DFF',
          fillOpacity: 0.14
        }).addTo(map).bindTooltip('🎯 GPS 반경 ' + Math.round(radarRadiusMeters) + 'm 탐색 구역');
      }

      var detailLayer = L.layerGroup().addTo(map);
      var overviewLayer = L.layerGroup().addTo(map);

      function updateZoomVisibility() {
        var z = map.getZoom();
        var hintBanner = document.getElementById('zoom-hint-banner');
        detailLayer.clearLayers();
        overviewLayer.clearLayers();

        if (z < DETAIL_MIN_ZOOM) {
          if (hintBanner) hintBanner.style.display = 'inline-flex';
          koreaRegionHubs.forEach(function (hub) {
            var hIcon = L.divIcon({
              className: 'region-hub-marker',
              html: '<div style="background:rgba(103,58,183,0.94);color:#FFF;padding:5px 10px;border-radius:18px;border:2px solid #FFF;font-size:11px;font-weight:800;white-space:nowrap;">📍 ' + hub.name + ' (터치해 확대)</div>',
              iconSize: [140, 30],
              iconAnchor: [70, 15]
            });
            var hm = L.marker([hub.lat, hub.lng], { icon: hIcon, zIndexOffset: 1800 });
            hm.on('click', function () { map.flyTo([hub.lat, hub.lng], 14, { duration: 0.6 }); });
            hm.addTo(overviewLayer);
          });
          return;
        }

        if (hintBanner) hintBanner.style.display = 'none';
        var bounds = map.getBounds().pad(0.8);

        lockersData.forEach(function (locker) {
          if (!bounds.contains([locker.lat, locker.lng])) return;
          var lIcon = L.divIcon({
            className: 'locker-pin-marker',
            html: buildLockerIconHtml(locker),
            iconSize: [40, 44],
            iconAnchor: [20, 42]
          });
          var lm = L.marker([locker.lat, locker.lng], { icon: lIcon, zIndexOffset: 1500 });
          lm.on('click', function () {
            map.flyTo([locker.lat, locker.lng], Math.max(map.getZoom(), 15), { duration: 0.4 });
            if (window.FindyApp) {
              window.FindyApp.postMessage(JSON.stringify({ type: 'lockerTap', id: locker.id }));
            }
          });
          lm.addTo(detailLayer);
        });

        markersData.forEach(function (item) {
          if (!bounds.contains([item.lat, item.lng])) return;
          var icon = L.divIcon({
            className: 'item-photo-marker',
            html: buildMarkerCardHtml(item),
            iconSize: [52, 58],
            iconAnchor: [26, 54]
          });
          var m = L.marker([item.lat, item.lng], { icon: icon, zIndexOffset: item.type === 'lost' ? 1200 : 1000 });
          m.on('click', function () {
            map.flyTo([item.lat, item.lng], Math.max(map.getZoom(), 15), { duration: 0.45 });
            if (window.FindyApp) {
              window.FindyApp.postMessage(JSON.stringify({ type: 'markerTap', id: item.id }));
            }
          });
          m.addTo(detailLayer);
        });
      }

      map.on('zoomend moveend', updateZoomVisibility);
      updateZoomVisibility();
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

  String _lockersSignature(List<StorageLockerEntity> list) {
    if (list.isEmpty) return '';
    return '${list.length}:${list.first.id}:${list.last.id}';
  }

  String _itemsSignature(List<LostFoundItemEntity> list) {
    if (list.isEmpty) return '';
    return '${list.length}:${list.take(40).map((e) => '${e.id}:${e.status.name}:${e.custodyLocation}').join('|')}';
  }

  String _computeMapSignature() {
    return '${widget.latitude.toStringAsFixed(4)},${widget.longitude.toStringAsFixed(4)},'
        '${widget.mapProvider},${widget.initialZoom},'
        '${widget.radarRadiusMeters ?? 0},${(widget.userLatitude ?? 0).toStringAsFixed(4)},${(widget.userLongitude ?? 0).toStringAsFixed(4)},'
        '${_itemsSignature(widget.items)},${_lockersSignature(widget.lockers)}';
  }

  @override
  void didUpdateWidget(covariant _KakaoMapMobileView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextSig = _computeMapSignature();
    if (nextSig != _lastMapSignature) {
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
