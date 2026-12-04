import 'package:flutter/material.dart';
import 'package:findy_app/core/utils/locker_locations.dart';
import 'package:findy_app/features/shared/domain/entities.dart';

import 'kakao_map_view_stub.dart'
    if (dart.library.js_interop) 'kakao_map_view_web.dart' as platform_map;

class KakaoMapView extends StatelessWidget {
  final double latitude;
  final double longitude;
  final List<LostFoundItemEntity> items;
  final List<StorageLockerEntity> lockers;
  final Function(String itemId)? onMarkerTap;
  final Function(String lockerId)? onLockerTap;
  final bool interactive;
  final String mapProvider; // 'kakao' | 'google'
  final int initialZoom;
  final double? radarRadiusMeters;
  final double? userLatitude;
  final double? userLongitude;

  const KakaoMapView({
    super.key,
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
  Widget build(BuildContext context) {
    return platform_map.buildKakaoMapView(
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
}
