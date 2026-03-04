import 'package:flutter/material.dart';

import 'map_service.dart';

class MapboxStubService implements MapService {
  @override
  String get providerName => 'Mapbox (stub)';

  @override
  String get providerPackage => 'mapbox_maps_flutter';

  @override
  Widget buildSurface(BuildContext context, MapSurfaceRequest request) {
    return Container(
      height: 220,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: const Color(0xFFF8FAFC),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: const Center(
        child: Text(
          'Mapbox adapter stub. Google Maps is locked for MVP.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
