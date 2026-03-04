import 'package:flutter/material.dart';

typedef MapTapCallback = void Function(TapDownDetails details, Size mapSize);
typedef MapPinDragCallback = void Function(DragUpdateDetails details, Size mapSize);

class MapSurfaceRequest {
  const MapSurfaceRequest({
    required this.useClusters,
    required this.pinOffset,
    required this.onMapSized,
    required this.onMapTapDown,
    required this.onPinDragUpdate,
    required this.onRetryLoad,
  });

  final bool useClusters;
  final Offset? pinOffset;
  final ValueChanged<Size> onMapSized;
  final MapTapCallback onMapTapDown;
  final MapPinDragCallback onPinDragUpdate;
  final VoidCallback onRetryLoad;
}

abstract class MapService {
  String get providerName;
  String get providerPackage;

  Widget buildSurface(
    BuildContext context,
    MapSurfaceRequest request,
  );
}
