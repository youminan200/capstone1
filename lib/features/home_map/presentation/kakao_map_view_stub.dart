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
    final uri = Uri.parse(
      'https://findy-1-nine.vercel.app/kakao_map.html?lat=${widget.latitude}&lng=${widget.longitude}',
    );
    _controller.loadRequest(uri);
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
