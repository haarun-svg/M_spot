import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'map_service.dart';

class GoogleMapsService implements MapService {
  static const bool _simulateMapLoadFailure = bool.fromEnvironment(
    'SIMULATE_MAP_LOAD_FAILURE',
    defaultValue: false,
  );

  @override
  String get providerName => 'Google Maps';

  @override
  String get providerPackage => 'google_maps_flutter';

  @override
  Widget buildSurface(
    BuildContext context,
    MapSurfaceRequest request,
  ) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size mapSize = Size(constraints.maxWidth, 220);
        request.onMapSized(mapSize);

        if (_simulateMapLoadFailure) {
          debugPrint(
            '[map] google_maps_flutter failed to render map tiles for provider $providerPackage',
          );
          return _MapLoadFailureCard(onRetry: request.onRetryLoad);
        }

        return GestureDetector(
          onTapDown: (TapDownDetails details) {
            request.onMapTapDown(details, mapSize);
          },
          child: Container(
            height: mapSize.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: const Color(0xFFF1F5F9),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Stack(
              children: <Widget>[
                const Positioned(
                  left: 12,
                  top: 10,
                  child: Text('Tap to place pin, drag to adjust'),
                ),
                const Positioned(
                  right: 12,
                  top: 10,
                  child: Text('Provider: google_maps_flutter'),
                ),
                Positioned(
                  left: 12,
                  bottom: 10,
                  child: Text(
                    request.useClusters
                        ? 'Clustered markers active'
                        : 'Individual markers active',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                if (request.pinOffset != null)
                  Positioned(
                    left: request.pinOffset!.dx - 18,
                    top: request.pinOffset!.dy - 36,
                    child: GestureDetector(
                      onPanUpdate: (DragUpdateDetails details) {
                        request.onPinDragUpdate(details, mapSize);
                      },
                      child: const Icon(
                        Icons.location_pin,
                        size: 36,
                        color: Color(0xFFDC2626),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MapLoadFailureCard extends StatelessWidget {
  const _MapLoadFailureCard({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 220,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: const Color(0xFFF1F5F9),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                'Map load failed. Retry.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: onRetry,
                child: const Text('Retry map load'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
