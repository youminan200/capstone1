import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:findy_app/features/shared/domain/entities.dart';

Widget buildKakaoMapView({
  required double latitude,
  required double longitude,
  required List<LostFoundItemEntity> items,
  Function(String itemId)? onMarkerTap,
}) {
  return _KakaoMapMobileView(
    latitude: latitude,
    longitude: longitude,
    items: items,
    onMarkerTap: onMarkerTap,
  );
}

class _KakaoMapMobileView extends StatefulWidget {
  final double latitude;
  final double longitude;
  final List<LostFoundItemEntity> items;
  final Function(String itemId)? onMarkerTap;

  const _KakaoMapMobileView({
    required this.latitude,
    required this.longitude,
    required this.items,
    this.onMarkerTap,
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

    final htmlContent = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
  <style>
    html, body, #map { width: 100%; height: 100%; margin: 0; padding: 0; overflow: hidden; background: #f8f9fa; font-family: -apple-system, BlinkMacSystemFont, "Malgun Gothic", sans-serif; }
  </style>
  <script>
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
    var markersData = $markersJson;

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

      var zoomControl = new kakao.maps.ZoomControl();
      map.addControl(zoomControl, kakao.maps.ControlPosition.RIGHT);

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

      markersData.forEach(function (item) {
        var pos = new kakao.maps.LatLng(item.lat, item.lng);
        var isLost = item.type === 'lost';
        var bgColor = isLost ? '#E53935' : '#2E7D32';
        var badgeText = isLost ? '🚨 분실위치' : '📸 발견·보관';
        var placeLabel = isLost ? '분실장소: ' + item.foundLoc : '발견장소: ' + item.foundLoc;

        var imgHtml = item.img
          ? '<img src="' + item.img + '" style="width:52px;height:52px;border-radius:50%;object-fit:cover;border:3px solid ' + bgColor + ';box-shadow:0 4px 10px rgba(0,0,0,0.28);flex-shrink:0;background:#f3f4f6;" onerror="this.style.display=\\'none\\'" />'
          : '<div style="width:52px;height:52px;border-radius:50%;background:#f3f4f6;border:3px solid ' + bgColor + ';display:flex;align-items:center;justify-content:center;font-size:22px;flex-shrink:0;">📦</div>';

        var el = document.createElement('div');
        el.style.cursor = 'pointer';
        el.innerHTML =
          '<div style="display:inline-flex;flex-direction:column;align-items:center;">' +
            '<div style="background:white;color:#1E1E24;padding:6px 10px;border-radius:28px;box-shadow:0 6px 16px rgba(0,0,0,0.30);border:2.5px solid ' + bgColor + ';display:flex;align-items:center;gap:8px;max-width:255px;">' +
              imgHtml +
              '<div style="display:flex;flex-direction:column;gap:2px;overflow:hidden;">' +
                '<div style="display:flex;align-items:center;gap:4px;">' +
                  '<span style="background:' + bgColor + ';color:white;padding:1.5px 6px;border-radius:8px;font-size:9.5px;font-weight:bold;flex-shrink:0;">' + badgeText + '</span>' +
                  '<span style="font-size:11.5px;font-weight:800;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">' + item.title + '</span>' +
                '</div>' +
                '<div style="font-size:10px;color:#374151;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">📍 ' + placeLabel + '</div>' +
                '<div style="font-size:9.5px;color:#673AB7;font-weight:800;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">🤝 등록자(' + (item.user || '습득자') + ') 터치 시 즉시 매칭</div>' +
              '</div>' +
            '</div>' +
            '<div style="width:0;height:0;border-left:8px solid transparent;border-right:8px solid transparent;border-top:10px solid ' + bgColor + ';margin-top:-1px;"></div>' +
          '</div>';

        el.onclick = function () {
          map.panTo(pos);
          if (window.FindyApp) {
            window.FindyApp.postMessage(JSON.stringify({ type: 'markerTap', id: item.id }));
          }
        };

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
    _controller.loadHtmlString(htmlContent);
  }

  @override
  void didUpdateWidget(covariant _KakaoMapMobileView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.latitude != widget.latitude ||
        oldWidget.longitude != widget.longitude ||
        oldWidget.items != widget.items) {
      _loadMap();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        WebViewWidget(controller: _controller),
        if (_isLoading)
          const Center(
            child: CircularProgressIndicator(),
          ),
      ],
    );
  }
}
