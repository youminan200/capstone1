import 'dart:convert';
import 'package:flutter/material.dart';
import 'dart:js_interop' as js_interop;
import 'dart:js_interop_unsafe' as js_interop_unsafe;
import 'dart:ui_web' as ui_web;
import 'package:web/web.dart' as web;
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
  return _KakaoMapWebWidget(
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

class _KakaoMapWebWidget extends StatefulWidget {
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

  const _KakaoMapWebWidget({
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
  State<_KakaoMapWebWidget> createState() => _KakaoMapWebWidgetState();
}

class _KakaoMapWebWidgetState extends State<_KakaoMapWebWidget> {
  late final String _viewId;
  late final web.HTMLIFrameElement _iframe;
  web.EventListener? _messageListener;
  DateTime? _lastTapTime;
  DateTime? _lastLockerTapTime;
  String _lastMapSignature = '';

  @override
  void initState() {
    super.initState();
    _lastMapSignature = _computeMapSignature();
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

  void _handleLockerTap(String id) {
    if (!widget.interactive) return;
    final now = DateTime.now();
    if (_lastLockerTapTime != null && now.difference(_lastLockerTapTime!) < const Duration(milliseconds: 350)) {
      return;
    }
    _lastLockerTapTime = now;
    widget.onLockerTap?.call(id);
  }

  void _setupMarkerClickListener() {
    try {
      final window = js_interop.globalContext;
      final callback = ((js_interop.JSString id) {
        _handleMarkerTap(id.toDart);
      }).toJS;
      final lockerCallback = ((js_interop.JSString id) {
        _handleLockerTap(id.toDart);
      }).toJS;
      window.setProperty('onGoogleMarkerClick'.toJS, callback);
      window.setProperty('onKakaoMarkerClick'.toJS, callback);
      window.setProperty('onFindyLockerClick'.toJS, lockerCallback);

      _messageListener = ((web.Event event) {
        try {
          final msgEvent = event as web.MessageEvent;
          final dataStr = msgEvent.data?.toString() ?? '';
          if (dataStr.contains('markerTap')) {
            final decoded = jsonDecode(dataStr);
            if (decoded is Map && decoded['type'] == 'markerTap') {
              _handleMarkerTap(decoded['id'].toString());
            }
          } else if (dataStr.contains('lockerTap')) {
            final decoded = jsonDecode(dataStr);
            if (decoded is Map && decoded['type'] == 'lockerTap') {
              _handleLockerTap(decoded['id'].toString());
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
    final compactList = widget.items.take(100).map((item) {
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

    final lockersList = widget.lockers.map((locker) => {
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
        }).toList();

    final markersJson = jsonEncode(compactList).replaceAll('</', '<\\/');
    final lockersJson = jsonEncode(lockersList).replaceAll('</', '<\\/');
    final initialProvider = widget.mapProvider == 'google' ? 'google' : 'kakao';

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
    .photo-pin-card, .locker-pin-card, .region-hub-pill {
      transition: transform 0.18s ease;
    }
    .photo-pin-card:hover, .locker-pin-card:hover, .region-hub-pill:hover {
      transform: scale(1.07) translateY(-2px);
    }
    .kakao-tile-mode .leaflet-tile-pane {
      filter: saturate(1.15) contrast(1.03) hue-rotate(-6deg);
    }
    #map-provider-switcher {
      position: absolute;
      top: 10px;
      right: 10px;
      z-index: 2500;
      display: inline-flex;
      gap: 4px;
      background: rgba(255, 255, 255, 0.96);
      padding: 4px;
      border-radius: 12px;
      box-shadow: 0 3px 10px rgba(0,0,0,0.18);
      border: 1px solid rgba(0,0,0,0.08);
    }
    .prov-btn {
      border: none;
      border-radius: 8px;
      padding: 5px 9px;
      font-size: 11px;
      font-weight: 800;
      cursor: pointer;
      font-family: inherit;
    }
    #zoom-hint-banner {
      position: absolute;
      top: 56px;
      left: 50%;
      transform: translateX(-50%);
      z-index: 2500;
      display: none;
      align-items: center;
      gap: 10px;
      background: rgba(15, 23, 42, 0.93);
      color: #FFFFFF;
      padding: 9px 14px;
      border-radius: 22px;
      box-shadow: 0 6px 20px rgba(0,0,0,0.28);
      border: 1.5px solid #38BDF8;
      max-width: 92%;
      white-space: nowrap;
      font-size: 12px;
      font-weight: 700;
    }
    #zoom-in-cta {
      border: none;
      background: #38BDF8;
      color: #0F172A;
      font-weight: 900;
      font-size: 11px;
      padding: 5px 10px;
      border-radius: 14px;
      cursor: pointer;
      flex-shrink: 0;
    }
  </style>
</head>
<body>
  <div id="map"></div>
  <div id="map-provider-switcher">
    <button id="btn-kakao" class="prov-btn" onclick="switchProvider('kakao')">🗺️ 카카오맵</button>
    <button id="btn-google" class="prov-btn" onclick="switchProvider('google')">🌐 구글맵</button>
  </div>
  <div id="zoom-hint-banner">
    <span id="zoom-hint-text">🔍 지도를 확대(Zoom 13+)하면 분실물 사진 위치와 주변 보관함 아이콘이 표시됩니다</span>
    <button id="zoom-in-cta" onclick="zoomToCurrentDetail()">➕ 현재 구역 확대해서 찾기</button>
  </div>
  <script>
    var lat = ${widget.latitude};
    var lng = ${widget.longitude};
    var radarLat = ${widget.userLatitude ?? widget.latitude};
    var radarLng = ${widget.userLongitude ?? widget.longitude};
    var radarRadiusMeters = ${widget.radarRadiusMeters ?? 0};
    var initialZoom = ${widget.initialZoom};
    var markers = $markersJson;
    var lockers = $lockersJson;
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

    function applyProviderUI() {
      var mapEl = document.getElementById('map');
      var btnK = document.getElementById('btn-kakao');
      var btnG = document.getElementById('btn-google');
      if (!mapEl || !btnK || !btnG) return;
      if (currentProvider === 'kakao') {
        mapEl.classList.add('kakao-tile-mode');
        btnK.style.background = '#FEE500';
        btnK.style.color = '#3C1E1E';
        btnG.style.background = '#F3F4F6';
        btnG.style.color = '#4B5563';
      } else {
        mapEl.classList.remove('kakao-tile-mode');
        btnG.style.background = '#15803D';
        btnG.style.color = '#FFFFFF';
        btnK.style.background = '#F3F4F6';
        btnK.style.color = '#4B5563';
      }
    }

    function switchProvider(p) {
      currentProvider = p;
      applyProviderUI();
    }

    function buildMarkerCardHtml(item) {
      var isLost = item.type === 'lost';
      var bgColor = isLost ? '#E53935' : '#15803D';
      var shortBadge = isLost ? '분실' : '습득';
      var imgHtml = item.img
        ? '<img src="' + item.img + '" style="width:46px;height:46px;border-radius:50%;object-fit:cover;display:block;background:#f3f4f6;" onerror="this.style.display=\\'none\\';if(this.nextElementSibling)this.nextElementSibling.style.display=\\'flex\\';" />' +
          '<div style="width:46px;height:46px;border-radius:50%;background:#f3f4f6;display:none;align-items:center;justify-content:center;font-size:20px;">📦</div>'
        : '<div style="width:46px;height:46px;border-radius:50%;background:#f3f4f6;display:flex;align-items:center;justify-content:center;font-size:20px;">📦</div>';

      return '<div class="photo-pin-card" title="' + (item.title || '') + '" style="position:relative;width:50px;height:54px;display:flex;flex-direction:column;align-items:center;cursor:pointer;">' +
        '<div style="width:50px;height:50px;border-radius:50%;padding:2px;background:#FFFFFF;border:3px solid ' + bgColor + ';box-shadow:0 4px 12px rgba(0,0,0,0.32);box-sizing:border-box;overflow:hidden;display:flex;align-items:center;justify-content:center;">' +
          imgHtml +
        '</div>' +
        '<span style="position:absolute;bottom:0;left:50%;transform:translateX(-50%);background:' + bgColor + ';color:#FFFFFF;border:1.5px solid #FFFFFF;padding:1px 6px;border-radius:999px;font-size:9.5px;font-weight:900;line-height:1.1;white-space:nowrap;box-shadow:0 2px 6px rgba(0,0,0,0.28);">' +
          shortBadge +
        '</span>' +
      '</div>';
    }

    function buildLockerIconHtml(locker) {
      var color = locker.color || '#0284C7';
      var emoji = locker.emoji || '🔐';
      return '<div class="locker-pin-card" title="' + (locker.name || '보관함') + '" style="display:inline-flex;flex-direction:column;align-items:center;cursor:pointer;">' +
        '<div style="width:38px;height:38px;border-radius:50%;background:' + color + ';border:2.5px solid #FFFFFF;box-shadow:0 4px 10px rgba(0,0,0,0.32);display:flex;align-items:center;justify-content:center;font-size:18px;">' +
          emoji +
        '</div>' +
      '</div>';
    }

    function buildRegionHubHtml(hub, itemCnt, lockerCnt) {
      return '<div class="region-hub-pill" style="background:rgba(103,58,183,0.94);color:#FFF;padding:6px 12px;border-radius:20px;border:2px solid #FFF;box-shadow:0 4px 12px rgba(0,0,0,0.28);display:inline-flex;align-items:center;gap:6px;white-space:nowrap;cursor:pointer;">' +
        '<span style="font-size:12px;font-weight:900;">📍 ' + hub.name + '</span>' +
        '<span style="background:rgba(255,255,255,0.22);padding:1.5px 6px;border-radius:10px;font-size:10px;font-weight:800;">물품 ' + itemCnt + ' · 보관함 ' + lockerCnt + '</span>' +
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

    function notifyLockerTap(id) {
      try {
        if (window.parent && window.parent.onFindyLockerClick) {
          window.parent.onFindyLockerClick(id);
        } else if (window.parent && window.parent.postMessage) {
          window.parent.postMessage(JSON.stringify({ type: 'lockerTap', id: id }), '*');
        }
      } catch (e) {}
    }

    var mapRef = null;
    function zoomToCurrentDetail() {
      if (mapRef) {
        mapRef.setZoom(14);
      }
    }

    var mapInitialized = false;
    function initMap() {
      if (mapInitialized) return;
      if (!window.L) {
        setTimeout(initMap, 80);
        return;
      }
      mapInitialized = true;
      applyProviderUI();

      var map = L.map('map', {
        center: [lat, lng],
        zoom: initialZoom,
        zoomControl: false
      });
      mapRef = map;

      var googleKrLayer = L.tileLayer('https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}&hl=ko&gl=KR', {
        maxZoom: 20,
        attribution: 'Findy Map'
      }).addTo(map);

      var osmFallbackAdded = false;
      googleKrLayer.on('tileerror', function () {
        if (osmFallbackAdded) return;
        osmFallbackAdded = true;
        L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
          maxZoom: 19
        }).addTo(map);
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
            var r = hub.r || 0.42;
            var itemCnt = markers.filter(function (m) {
              return Math.abs(m.lat - hub.lat) < r && Math.abs(m.lng - hub.lng) < r;
            }).length;
            var lockerCnt = lockers.filter(function (l) {
              return Math.abs(l.lat - hub.lat) < r && Math.abs(l.lng - hub.lng) < r;
            }).length;
            if (lockerCnt === 0) lockerCnt = 2;
            var hIcon = L.divIcon({
              className: 'region-hub-marker',
              html: buildRegionHubHtml(hub, itemCnt, lockerCnt),
              iconSize: [165, 34],
              iconAnchor: [82, 17]
            });
            var hm = L.marker([hub.lat, hub.lng], { icon: hIcon, zIndexOffset: 1800 });
            hm.on('click', function () {
              map.flyTo([hub.lat, hub.lng], 14, { duration: 0.6 });
            });
            hm.addTo(overviewLayer);
          });
          return;
        }

        if (hintBanner) hintBanner.style.display = 'none';
        var bounds = map.getBounds().pad(0.8);

        lockers.forEach(function (locker) {
          if (!bounds.contains([locker.lat, locker.lng])) return;
          var lIcon = L.divIcon({
            className: 'locker-pin-marker',
            html: buildLockerIconHtml(locker),
            iconSize: [40, 44],
            iconAnchor: [20, 42]
          });
          var lm = L.marker([locker.lat, locker.lng], {
            icon: lIcon,
            zIndexOffset: 1500
          });
          lm.on('click', function () {
            map.flyTo([locker.lat, locker.lng], Math.max(map.getZoom(), 15), { duration: 0.4 });
            notifyLockerTap(locker.id);
          });
          lm.addTo(detailLayer);
        });

        markers.forEach(function (item) {
          if (!bounds.contains([item.lat, item.lng])) return;
          var icon = L.divIcon({
            className: 'item-photo-marker',
            html: buildMarkerCardHtml(item),
            iconSize: [52, 58],
            iconAnchor: [26, 54]
          });
          var m = L.marker([item.lat, item.lng], {
            icon: icon,
            zIndexOffset: item.type === 'lost' ? 1200 : 1000
          });
          m.on('click', function () {
            map.flyTo([item.lat, item.lng], Math.max(map.getZoom(), 15), { duration: 0.45 });
            notifyTap(item.id);
          });
          m.addTo(detailLayer);
        });
      }

      map.on('zoomend moveend', updateZoomVisibility);
      updateZoomVisibility();

      setTimeout(function () {
        map.invalidateSize();
      }, 150);

      window.addEventListener('resize', function () {
        if (map) {
          map.invalidateSize();
        }
      });
      if (typeof ResizeObserver !== 'undefined') {
        var mapEl = document.getElementById('map');
        if (mapEl) {
          new ResizeObserver(function () {
            if (map) {
              map.invalidateSize();
            }
          }).observe(mapEl);
        }
      }
    }

    window.addEventListener('load', initMap);
    setTimeout(initMap, 50);
  </script>
</body>
</html>
''';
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
  void didUpdateWidget(covariant _KakaoMapWebWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.interactive != widget.interactive) {
      _iframe.style.pointerEvents = widget.interactive ? 'auto' : 'none';
    }

    final nextSig = _computeMapSignature();
    if (nextSig != _lastMapSignature) {
      _lastMapSignature = nextSig;
      _iframe.srcdoc = _buildMapHtml().toJS;
    }
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewId);
  }
}
