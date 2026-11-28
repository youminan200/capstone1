import 'package:flutter/material.dart';
import 'package:findy_app/features/shared/domain/entities.dart';

import 'kakao_map_view_stub.dart'
    if (dart.library.js_interop) 'kakao_map_view_web.dart' as platform_map;

class KakaoMapView extends StatelessWidget {
  final double latitude;
  final double longitude;
  final List<LostFoundItemEntity> items;
  final Function(String itemId)? onMarkerTap;
  final bool interactive;

  const KakaoMapView({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.items,
    this.onMarkerTap,
    this.interactive = true,
  });

  @override
  Widget build(BuildContext context) {
    return platform_map.buildKakaoMapView(
      latitude: latitude,
      longitude: longitude,
      items: items,
      onMarkerTap: onMarkerTap,
      interactive: interactive,
    );
  }
}
