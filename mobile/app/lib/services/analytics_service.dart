import 'package:flutter/foundation.dart';

class AnalyticsService {
  AnalyticsService._();

  static final AnalyticsService instance = AnalyticsService._();

  final List<Map<String, Object?>> _events = <Map<String, Object?>>[];

  List<Map<String, Object?>> get events => List<Map<String, Object?>>.unmodifiable(_events);

  void logEvent(String eventName, {Map<String, Object?> payload = const <String, Object?>{}}) {
    final Map<String, Object?> event = <String, Object?>{
      'name': eventName,
      'payload': payload,
      'timestamp': DateTime.now().toIso8601String(),
    };
    _events.add(event);

    debugPrint('[analytics] $eventName $payload');
  }
}
