import 'google_maps_service.dart';
import 'map_service.dart';
import 'mapbox_stub_service.dart';

class MapServiceRegistry {
  MapServiceRegistry._();

  static const String _mapProvider = String.fromEnvironment(
    'MAP_PROVIDER',
    defaultValue: 'google_maps_flutter',
  );

  static MapService resolve() {
    if (_mapProvider == 'mapbox_stub') {
      return MapboxStubService();
    }

    return GoogleMapsService();
  }
}
