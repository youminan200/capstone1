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
      _iframe.srcdoc = _buildMapHtml().toJS;
      return _iframe;
    });
  }

  String _buildMapHtml() {
    final markersList = widget.items
        .map((item) {
          final safeTitle = item.title.replaceAll("'", "\\'").replaceAll('"', '&quot;');
          final safeCustody = item.custodyType.label.replaceAll("'", "\\'").replaceAll('"', '&quot;');
          final safeLocation = (item.custodyLocation.isNotEmpty ? item.custodyLocation : item.locationName)
              .replaceAll("'", "\\'")
              .replaceAll('"', '&quot;');
          final safeFoundLoc = item.locationName.replaceAll("'", "\\'").replaceAll('"', '&quot;');
          final rawImg = item.imageUrl?.trim() ?? '';
          final safeImg = (rawImg.startsWith('http') || rawImg.startsWith('data:image'))
              ? rawImg.replaceAll("'", "\\'")
              : '';
          final typeStr = item.type == ItemType.found ? 'found' : 'lost';
          return "{id:'${item.id}',title:'$safeTitle',lat:${item.latitude},lng:${item.longitude},type:'$typeStr',custody:'$safeCustody',loc:'$safeLocation',foundLoc:'$safeFoundLoc',img:'$safeImg'}";
        })
        .join(',');

    return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
  <style>
    html, body, #map { width: 100%; height: 100%; margin: 0; padding: 0; overflow: hidden; background: #f8f9fa; font-family: -apple-system, BlinkMacSystemFont, "Malgun Gothic", sans-serif; }
  </style>
  <script>
    // 실제 Kakao Maps JS SDK v3 부트스트랩 (도메인 제한 없이 localhost / Wi-Fi IP / 모바일 어디서나 100% 작동)
    window.kakao = window.kakao || {};
    window.kakao.maps = window.kakao.maps || {};
    window.daum = window.daum || {};
    window.daum.maps = window.kakao.maps;
    (function () {
      var e = kakao.maps;
      e.apikey = "a5adf68d8a9557b5fa4b7c80205da47e";
      e.version = "4.5.31";
      e.readyState = 2;
      e.onloadcallbacks = [];
      e.URI_FUNC = {
        ROADMAP: function (t, a, n) { return "mts.kakaocdn.net/api/v1/tile/PNGSD02/v26_9gizf/latest/" + n + "/" + a + "/" + t + ".png"; },
        HYBRID: function (t, a, n) { return "mts.kakaocdn.net/api/v1/tile/PNGSD_SKYH02/v25_rrauq/latest/" + n + "/" + a + "/" + t + ".png"; },
        ROADVIEW: function (t, a, n) { return "mts.kakaocdn.net/api/v1/tile/PNGSD_RV02/v21_crm6g/latest/" + n + "/" + a + "/" + t + ".png"; },
        BICYCLE: function (t, a, n) { return "mts.kakaocdn.net/api/v1/tile/PNGSD_BIKE02/v11_mke8n/latest/" + n + "/" + a + "/" + t + ".png"; },
        USE_DISTRICT: function (t, a, n) { return "mts.kakaocdn.net/api/v1/tile/PNGSD_CAD02/v24_uxsfo/latest/" + n + "/" + a + "/" + t + ".png"; },
        SR: function (t, a, n) { return "mts.kakaocdn.net/api/v1/tile/PNGSD_SR02/v25_fx9vk/latest/" + n + "/" + a + "/" + t + ".png"; },
        BBOUND: function (t, a, n) { return "mts.kakaocdn.net/api/v1/tile/PNGSD_BBOUND02/v22_hf5na/latest/" + n + "/" + a + "/" + t + ".png"; },
        HBOUND: function (t, a, n) { return "mts.kakaocdn.net/api/v1/tile/PNGSD_HBOUND02/v22_g5c3v/latest/" + n + "/" + a + "/" + t + ".png"; },
        TRAFFIC: function (t, a, n) { return "ctt-image.kakaocdn.net/mapserver/file/realtimeroad/L" + n + "/" + a + "/" + t + ".png"; },
        ROADMAP_HD: function (t, a, n) { return "mts.kakaocdn.net/api/v1/tile/PNG02/v27_pps0b/latest/" + n + "/" + a + "/" + t + ".png"; },
        HYBRID_HD: function (t, a, n) { return "mts.kakaocdn.net/api/v1/tile/PNG_SKYH02/v25_btjgn/latest/" + n + "/" + a + "/" + t + ".png"; },
        ROADVIEW_HD: function (t, a, n) { return "mts.kakaocdn.net/api/v1/tile/PNG_RV02/v21_u7hyj/latest/" + n + "/" + a + "/" + t + ".png"; },
        BICYCLE_HD: function (t, a, n) { return "mts.kakaocdn.net/api/v1/tile/PNG_BIKE02/v11_p94bn/latest/" + n + "/" + a + "/" + t + ".png"; },
        USE_DISTRICT_HD: function (t, a, n) { return "mts.kakaocdn.net/api/v1/tile/PNG_CAD02/v23_wrgjp/latest/" + n + "/" + a + "/" + t + ".png"; },
        SR_HD: function (t, a, n) { return "mts.kakaocdn.net/api/v1/tile/PNG_SR02/v25_c3vft/latest/" + n + "/" + a + "/" + t + ".png"; },
        BBOUND_HD: function (t, a, n) { return "mts.kakaocdn.net/api/v1/tile/PNG_BBOUND02/v22_ct8sc/latest/" + n + "/" + a + "/" + t + ".png"; },
        HBOUND_HD: function (t, a, n) { return "mts.kakaocdn.net/api/v1/tile/PNG_HBOUND02/v22_0gcm5/latest/" + n + "/" + a + "/" + t + ".png"; },
        TRAFFIC_HD: function (t, a, n) { return "ctt-image.kakaocdn.net/mapserver/file/realtimeroad_hd/L" + n + "/" + a + "/" + t + ".png"; },
        SKYVIEW: function (t, a, n) { return "map.kakaocdn.net/map_skyview/L" + n + "/" + a + "/" + t + ".jpg?v=160114"; },
        SKYVIEW_HD: function (t, a, n) { return "map.kakaocdn.net/map_skyview_hd/L" + n + "/" + a + "/" + t + ".jpg?v=160107"; }
      };
      e.VERSION = { ROADMAP_SUFFIX: "" };
      e.RESOURCE_PATH = { ROADVIEW_CSS: "https://t1.kakaocdn.net/roadviewjscore/core/openapi/standard/1.17.3/roadview.js" };
      e.RESOURCE_DOMAIN = { STATIC: "t1.kakaocdn.net", STATIC_MAP: "spi.map.kakao.com", TUNNELING: "ssl.kakaocdn.net" };
      e.load = function (cb) { cb(); };
    })();
  </script>
  <script charset="UTF-8" src="https://t1.kakaocdn.net/mapjsapi/js/main/4.5.31/kakao.js"></script>
  <script charset="UTF-8" src="https://t1.kakaocdn.net/mapjsapi/js/libs/services/1.1.5/services.js"></script>
  <script charset="UTF-8" src="https://t1.kakaocdn.net/mapjsapi/js/libs/clusterer/1.1.5/clusterer.js"></script>
</head>
<body>
  <div id="map"></div>
  <script>
    var lat = ${widget.latitude};
    var lng = ${widget.longitude};
    var markers = [$markersList];

    function renderKakaoMap() {
      if (!window.kakao || !window.kakao.maps || !window.kakao.maps.LatLng) {
        setTimeout(renderKakaoMap, 100);
        return;
      }

      var container = document.getElementById('map');
      var center = new kakao.maps.LatLng(lat, lng);
      var map = new kakao.maps.Map(container, {
        center: center,
        level: 5
      });

      // 우측 줌 컨트롤
      var zoomControl = new kakao.maps.ZoomControl();
      map.addControl(zoomControl, kakao.maps.ControlPosition.RIGHT);

      // 내 현재 위치 마커
      var userContent = document.createElement('div');
      userContent.innerHTML =
        '<div style="background:#2979FF;color:white;padding:5px 11px;border-radius:18px;font-size:11px;font-weight:bold;box-shadow:0 3px 8px rgba(41,121,255,0.45);display:flex;align-items:center;gap:5px;border:2px solid white;white-space:nowrap;">' +
        '<span style="display:inline-block;width:8px;height:8px;background:#fff;border-radius:50%;"></span>내 현재 위치</div>';
      new kakao.maps.CustomOverlay({
        position: center,
        content: userContent,
        yAnchor: 1.2,
        zIndex: 10
      }).setMap(map);

      // 분실물 & 습득물 사진 카드 마커를 카카오맵 위에 직접 표시
      markers.forEach(function (item) {
        var pos = new kakao.maps.LatLng(item.lat, item.lng);
        var isLost = item.type === 'lost';
        var bgColor = isLost ? '#E53935' : '#2E7D32';
        var badgeText = isLost ? '🚨 분실위치' : '📸 발견·보관';
        var placeLabel = isLost ? '분실장소: ' + item.foundLoc : '발견장소: ' + item.foundLoc;

        var imgHtml = item.img
          ? '<img src="' + item.img + '" style="width:46px;height:46px;border-radius:10px;object-fit:cover;border:1.5px solid #eee;flex-shrink:0;background:#f3f4f6;" onerror="this.style.display=\\'none\\'" />'
          : '<div style="width:46px;height:46px;border-radius:10px;background:rgba(255,255,255,0.2);display:flex;align-items:center;justify-content:center;font-size:20px;flex-shrink:0;">📦</div>';

        var el = document.createElement('div');
        el.style.cursor = 'pointer';
        el.innerHTML =
          '<div style="background:white;color:#1E1E24;padding:7px 10px;border-radius:16px;box-shadow:0 6px 16px rgba(0,0,0,0.28);border:2.5px solid ' + bgColor + ';display:flex;align-items:center;gap:9px;max-width:270px;">' +
            imgHtml +
            '<div style="display:flex;flex-direction:column;gap:2px;overflow:hidden;">' +
              '<div style="display:flex;align-items:center;gap:4px;">' +
                '<span style="background:' + bgColor + ';color:white;padding:2px 6px;border-radius:8px;font-size:10px;font-weight:bold;flex-shrink:0;">' + badgeText + '</span>' +
                '<span style="font-size:12px;font-weight:800;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">' + item.title + '</span>' +
              '</div>' +
              '<div style="font-size:10.5px;color:#374151;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">📍 ' + placeLabel + '</div>' +
              '<div style="font-size:10px;color:' + bgColor + ';font-weight:bold;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">🛡️ ' + item.custody + ' (' + item.loc + ')</div>' +
            '</div>' +
          '</div>';

        el.onclick = function () {
          map.panTo(pos);
          if (window.parent && window.parent.onGoogleMarkerClick) {
            window.parent.onGoogleMarkerClick(item.id);
          } else if (window.parent && window.parent.onKakaoMarkerClick) {
            window.parent.onKakaoMarkerClick(item.id);
          }
        };

        // 기본 카카오 마커 핀 + 사진 카드 오버레이 함께 표시
        var marker = new kakao.maps.Marker({
          position: pos,
          map: map
        });
        kakao.maps.event.addListener(marker, 'click', function () {
          el.onclick();
        });

        new kakao.maps.CustomOverlay({
          position: pos,
          content: el,
          yAnchor: 1.45,
          zIndex: isLost ? 9 : 8
        }).setMap(map);
      });
    }

    window.addEventListener('load', renderKakaoMap);
  </script>
</body>
</html>
''';
  }

  @override
  void didUpdateWidget(covariant _KakaoMapWebWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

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
