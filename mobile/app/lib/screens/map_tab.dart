import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../map/map_service.dart';
import '../map/map_service_registry.dart';
import '../services/analytics_service.dart';
import '../services/favorites_local_store.dart';

class MapViewport {
  const MapViewport({
    required this.latitude,
    required this.longitude,
    required this.zoom,
  });

  final double latitude;
  final double longitude;
  final double zoom;
}

const MapViewport kUmichDefaultViewport = MapViewport(
  latitude: 42.2780,
  longitude: -83.7382,
  zoom: 14.0,
);

const String kSamplePhotoBase64 =
    '/9j/4AAQSkZJRgABAQAAAQABAAD/2wCEAAoHBwgHBgoICAkLCgoLDhgQDg0NDh0VFhEYIB0aGh0d'
    'HysjHx0oHR0aJDUkKC0vMzMzGiI4PzgyPSwyMzABCgsLEA4QHhISHjIpJCs0MjIyMjIyMjIyMjIy'
    'MjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMv/AABEIAAEAAQMBIgACEQEDEQH/'
    'xAAbAAEAAgMBAQAAAAAAAAAAAAAABQYBBAcDAv/EADwQAAEDAwIDBQUEBwAAAAAAAAECAwQABRES'
    'ITEGEyJBUWEUMnGBkQcjQlKxwdHh8AcVI0OS/8QAGQEAAwEBAQAAAAAAAAAAAAAAAAECAwQF/8QAJ'
    'hEAAQQBAAICAQUAAAAAAAAAAQACAxESITFBBBMUIlFhcdH/2gAMAwEAAhEDEQA/AM6Qj0YqS9Qq1Z'
    'iUe4qY8lA4x9L2Ryy8q9Bdy1iOab6u7Q8mGkW4yV3T8lQnM2Pq2iR6lqD8zZt1G9h8QfQ7x2vH8Q9X'
    'w6l9Q6q1h7mV8Ywz3uK2xC3V3N/9k=';

enum SpotStatus { pending, approved, rejected, removed }

class StudySpot {
  const StudySpot({
    required this.id,
    required this.title,
    required this.area,
    required this.tags,
    required this.vibe,
    required this.latitude,
    required this.longitude,
    required this.status,
    required this.reportCount,
    this.notes,
    this.photoUrl,
  });

  final String id;
  final String title;
  final String area;
  final List<String> tags;
  final String vibe;
  final double latitude;
  final double longitude;
  final SpotStatus status;
  final int reportCount;
  final String? notes;
  final String? photoUrl;
}

class SpotCluster {
  const SpotCluster({
    required this.area,
    required this.count,
  });

  final String area;
  final int count;
}

class SpotCoordinates {
  const SpotCoordinates({
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;
}

class PendingStudySpotSubmission {
  const PendingStudySpotSubmission({
    required this.title,
    required this.lat,
    required this.lng,
    required this.area,
    required this.tags,
    required this.vibe,
    this.notes,
    this.photoUrl,
    this.photoBase64,
    this.idempotencyKey,
  });

  final String title;
  final double lat;
  final double lng;
  final String area;
  final List<String> tags;
  final String vibe;
  final String? notes;
  final String? photoUrl;
  final String? photoBase64;
  final String? idempotencyKey;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'title': title,
      'lat': lat,
      'lng': lng,
      'area': area,
      'tags': tags,
      'vibe': vibe,
      if (notes != null) 'notes': notes,
      if (photoUrl != null) 'photoUrl': photoUrl,
      if (photoBase64 != null) 'photoBase64': photoBase64,
      if (idempotencyKey != null) 'idempotencyKey': idempotencyKey,
    };
  }
}

class ReportSpotSubmission {
  const ReportSpotSubmission({
    required this.spotId,
    required this.reason,
    this.details,
    this.idempotencyKey,
  });

  final String spotId;
  final String reason;
  final String? details;
  final String? idempotencyKey;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'spotId': spotId,
      'reason': reason,
      if (details != null) 'details': details,
      if (idempotencyKey != null) 'idempotencyKey': idempotencyKey,
    };
  }
}

class SubmitSpotException implements Exception {
  const SubmitSpotException(this.message);

  final String message;

  @override
  String toString() {
    return message;
  }
}

class SpotRepositoryException implements Exception {
  const SpotRepositoryException(this.message);

  final String message;

  @override
  String toString() {
    return message;
  }
}

class StudySpotRepository {
  const StudySpotRepository();

  static const String _firebaseProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: 'mspot-dev',
  );
  static const bool _useFirebaseEmulators = bool.fromEnvironment(
    'USE_FIREBASE_EMULATORS',
    defaultValue: true,
  );
  static const String _firebaseAppCheckToken = String.fromEnvironment(
    'FIREBASE_APP_CHECK_TOKEN',
    defaultValue: '',
  );
  static const Duration _requestOpenTimeout = Duration(seconds: 8);
  static const Duration _requestResponseTimeout = Duration(seconds: 12);

  String _functionsBaseUrl() {
    if (_useFirebaseEmulators) {
      final String emulatorHost =
          Platform.isAndroid ? '10.0.2.2' : '127.0.0.1';
      return 'http://$emulatorHost:5001/$_firebaseProjectId/us-central1';
    }

    return 'https://us-central1-$_firebaseProjectId.cloudfunctions.net';
  }

  Future<Map<String, dynamic>> _requestJson({
    required Uri endpoint,
    required String method,
    Map<String, dynamic>? payload,
    Set<int> acceptedStatusCodes = const <int>{HttpStatus.ok},
  }) async {
    final HttpClient client = HttpClient();
    client.connectionTimeout = _requestOpenTimeout;

    try {
      final HttpClientRequest request =
          (method == 'GET' ? await client.getUrl(endpoint) : await client.postUrl(endpoint))
              .timeout(_requestOpenTimeout);
      request.headers.contentType = ContentType.json;
      if (_firebaseAppCheckToken.isNotEmpty) {
        request.headers.add('X-Firebase-AppCheck', _firebaseAppCheckToken);
      }
      if (payload != null) {
        request.write(jsonEncode(payload));
      }

      final HttpClientResponse response =
          await request.close().timeout(_requestResponseTimeout);
      final String body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(_requestResponseTimeout);

      if (!acceptedStatusCodes.contains(response.statusCode)) {
        throw SpotRepositoryException('Request failed with status ${response.statusCode}.');
      }

      final Object? decoded = jsonDecode(body);
      if (decoded is! Map) {
        throw const SpotRepositoryException('Invalid response format.');
      }

      return decoded.map(
        (Object? key, Object? value) => MapEntry(key.toString(), value),
      );
    } on TimeoutException {
      throw const SpotRepositoryException('Function timeout. Please retry.');
    } on SocketException {
      throw const SpotRepositoryException(
        'Intermittent connection drop detected. Check network and retry.',
      );
    } on FormatException {
      throw const SpotRepositoryException('Unable to parse server response.');
    } finally {
      client.close(force: true);
    }
  }

  SpotStatus _statusFromString(String status) {
    switch (status) {
      case 'approved':
        return SpotStatus.approved;
      case 'rejected':
        return SpotStatus.rejected;
      case 'removed':
        return SpotStatus.removed;
      case 'pending':
      default:
        return SpotStatus.pending;
    }
  }

  StudySpot? _spotFromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }

    final Map<String, dynamic> json = raw.map(
      (Object? key, Object? value) => MapEntry(key.toString(), value),
    );
    final List<String> tags = (json['tags'] as List<dynamic>? ?? <dynamic>[])
        .whereType<String>()
        .toList(growable: false);

    final num? latitudeRaw = json['lat'] as num?;
    final num? longitudeRaw = json['lng'] as num?;
    if (latitudeRaw == null || longitudeRaw == null) {
      return null;
    }

    return StudySpot(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Untitled spot',
      area: (json['area'] as String?) ?? 'central',
      tags: tags,
      vibe: (json['vibe'] as String?) ?? 'moderate',
      latitude: latitudeRaw.toDouble(),
      longitude: longitudeRaw.toDouble(),
      status: _statusFromString((json['status'] as String?) ?? 'pending'),
      reportCount: (json['reportCount'] as num?)?.toInt() ?? 0,
      notes: json['notes'] as String?,
      photoUrl: json['photoUrl'] as String?,
    );
  }

  Future<List<StudySpot>> fetchApprovedSpots({String area = 'all'}) async {
    try {
      final Uri endpoint = Uri.parse(
        '${_functionsBaseUrl()}/approvedSpots?area=${Uri.encodeQueryComponent(area)}',
      );
      final Map<String, dynamic> response = await _requestJson(
        endpoint: endpoint,
        method: 'GET',
      );

      final List<dynamic> rawSpots = response['spots'] as List<dynamic>? ?? <dynamic>[];
      final List<StudySpot> spots = rawSpots
          .map(_spotFromJson)
          .whereType<StudySpot>()
          .where((StudySpot spot) => spot.status == SpotStatus.approved)
          .toList(growable: false);
      if (spots.isNotEmpty) {
        return spots;
      }
    } on SpotRepositoryException {
      rethrow;
    } on Exception {
      // Fallback handled below.
    }

    return _seedSpots
        .where(
          (StudySpot spot) =>
              spot.status == SpotStatus.approved &&
              (area == 'all' || spot.area == area),
        )
        .toList(growable: false);
  }

  Future<List<StudySpot>> fetchSpotsByIds(List<String> ids) async {
    if (ids.isEmpty) {
      return const <StudySpot>[];
    }

    try {
      final Uri endpoint = Uri.parse('${_functionsBaseUrl()}/lookupSpots');
      final Map<String, dynamic> response = await _requestJson(
        endpoint: endpoint,
        method: 'POST',
        payload: <String, dynamic>{'ids': ids},
      );

      final List<dynamic> rawSpots = response['spots'] as List<dynamic>? ?? <dynamic>[];
      final List<StudySpot> spots = rawSpots
          .map(_spotFromJson)
          .whereType<StudySpot>()
          .toList(growable: false);
      if (spots.isNotEmpty) {
        return spots;
      }
    } on SpotRepositoryException {
      rethrow;
    } on Exception {
      // Fallback handled below.
    }

    return _seedSpots
        .where((StudySpot spot) => ids.contains(spot.id))
        .toList(growable: false);
  }

  Future<String> submitPendingSpot(PendingStudySpotSubmission submission) async {
    final Uri endpoint = Uri.parse('${_functionsBaseUrl()}/submitSpot');

    Map<String, dynamic> response;
    try {
      response = await _requestJson(
        endpoint: endpoint,
        method: 'POST',
        payload: submission.toJson(),
        acceptedStatusCodes: const <int>{HttpStatus.created, HttpStatus.ok},
      );
    } on SpotRepositoryException catch (error) {
      if (error.message.contains('Function timeout') &&
          submission.photoBase64 != null) {
        throw const SpotRepositoryException('Upload timeout. Please retry.');
      }

      rethrow;
    }

    final String? spotId = response['spotId'] as String?;
    if (spotId == null || spotId.isEmpty) {
      throw const SubmitSpotException('Backend did not return a spot id.');
    }

    return spotId;
  }

  Future<void> reportSpot(ReportSpotSubmission submission) async {
    final Uri endpoint = Uri.parse('${_functionsBaseUrl()}/reportSpot');
    await _requestJson(
      endpoint: endpoint,
      method: 'POST',
      payload: submission.toJson(),
      acceptedStatusCodes: const <int>{HttpStatus.created, HttpStatus.ok},
    );
  }
}

const List<StudySpot> _seedSpots = <StudySpot>[
  StudySpot(
    id: 'spot-1',
    title: 'Shapiro Reading Nook',
    area: 'central',
    tags: <String>['quiet', 'outlets'],
    vibe: 'low_key',
    latitude: 42.2769,
    longitude: -83.7382,
    status: SpotStatus.approved,
    reportCount: 0,
    notes: 'Best before noon. Plenty of desk lamps near the stacks.',
  ),
  StudySpot(
    id: 'spot-2',
    title: 'Duderstadt Atrium',
    area: 'north',
    tags: <String>['group', 'late_night'],
    vibe: 'moderate',
    latitude: 42.2928,
    longitude: -83.7165,
    status: SpotStatus.approved,
    reportCount: 1,
    photoUrl: 'https://example.com/spot-2.jpg',
  ),
  StudySpot(
    id: 'spot-3',
    title: 'Diag Pop-up Table',
    area: 'central',
    tags: <String>['outdoor'],
    vibe: 'crowded',
    latitude: 42.2762,
    longitude: -83.7401,
    status: SpotStatus.pending,
    reportCount: 0,
  ),
  StudySpot(
    id: 'spot-4',
    title: 'Old Spot Placeholder',
    area: 'downtown',
    tags: <String>[],
    vibe: 'moderate',
    latitude: 42.2810,
    longitude: -83.7489,
    status: SpotStatus.removed,
    reportCount: 3,
  ),
];

class MapTab extends StatefulWidget {
  const MapTab({
    super.key,
    this.repository = const StudySpotRepository(),
  });

  final StudySpotRepository repository;

  @override
  State<MapTab> createState() => _MapTabState();
}

class _MapTabState extends State<MapTab> {
  static const bool _simulateLocationPermissionDenied = bool.fromEnvironment(
    'SIMULATE_LOCATION_PERMISSION_DENIED',
    defaultValue: false,
  );

  bool _isPinMode = false;
  Offset? _pinOffset;
  Size _latestMapSize = const Size(320, 220);
  double _zoomLevel = kUmichDefaultViewport.zoom;
  String _selectedAreaFilter = 'all';
  bool _locationPermissionDenied = _simulateLocationPermissionDenied;
  Future<List<StudySpot>>? _approvedSpotsFuture;
  final MapService _mapService = MapServiceRegistry.resolve();
  final FavoritesLocalStore _favoritesStore = FavoritesLocalStore.instance;
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _tagsController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _approvedSpotsFuture = widget.repository.fetchApprovedSpots(area: 'all');
    unawaited(_favoritesStore.load());
    AnalyticsService.instance.logEvent(
      'map_opened',
      payload: <String, Object?>{
        'areaFilter': _selectedAreaFilter,
        'locationPermissionDenied': _locationPermissionDenied,
        'mapProvider': _mapService.providerPackage,
      },
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _tagsController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  List<String> _parseTagsInput(String rawInput) {
    return rawInput
        .split(',')
        .map((String tag) => tag.trim())
        .where((String tag) => tag.isNotEmpty)
        .toList(growable: false);
  }

  void _refreshApprovedSpots() {
    setState(() {
      _approvedSpotsFuture = widget.repository.fetchApprovedSpots(area: 'all');
    });
  }

  void _retryMapLoad() {
    setState(() {});
  }

  void _setAreaFilter(String area) {
    setState(() {
      _selectedAreaFilter = area;
    });
  }

  List<StudySpot> _applyAreaFilter(List<StudySpot> spots) {
    if (_selectedAreaFilter == 'all') {
      return spots;
    }

    return spots
        .where((StudySpot spot) => spot.area == _selectedAreaFilter)
        .toList(growable: false);
  }

  List<SpotCluster> _clusterSpotsForZoom(List<StudySpot> spots) {
    final Map<String, int> clusters = <String, int>{};
    for (final StudySpot spot in spots) {
      clusters[spot.area] = (clusters[spot.area] ?? 0) + 1;
    }

    return clusters.entries
        .map(
          (MapEntry<String, int> entry) => SpotCluster(
            area: entry.key,
            count: entry.value,
          ),
        )
        .toList(growable: false);
  }

  void _recenterMap() {
    setState(() {
      _zoomLevel = kUmichDefaultViewport.zoom;
      _pinOffset = const Offset(140, 120);
    });
  }

  void _handleRecenterTap() {
    if (_locationPermissionDenied) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Location permission denied. Enable location services to recenter.'),
        ),
      );
      return;
    }

    _recenterMap();
  }

  void _enterPinMode() {
    AnalyticsService.instance.logEvent('add_spot_started');

    setState(() {
      _isPinMode = true;
      _pinOffset ??= const Offset(140, 120);
    });
  }

  void _exitPinMode() {
    setState(() {
      _isPinMode = false;
    });
  }

  void _openAddSpotFormSheet() {
    final Offset? selectedPinOffset = _pinOffset;
    if (selectedPinOffset == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Place a pin before continuing.')),
      );
      return;
    }

    final SpotCoordinates pinCoordinates = _pinOffsetToCoordinates(
      selectedPinOffset,
    );
    final String selectedArea = _deriveAreaFromCoordinates(pinCoordinates);

    _titleController.clear();
    _tagsController.clear();
    _notesController.clear();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) {
        final GlobalKey<FormState> formKey = GlobalKey<FormState>();
        String? selectedVibe;
        bool attachSamplePhoto = false;
        bool isSubmitting = false;
        String? submissionErrorText;

        return StatefulBuilder(
          builder: (BuildContext modalContext, StateSetter setModalState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  16 + MediaQuery.of(modalContext).viewInsets.bottom,
                ),
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          'Add Spot Details',
                          style: Theme.of(modalContext).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _titleController,
                          textInputAction: TextInputAction.done,
                          decoration: const InputDecoration(
                            labelText: 'Title',
                            hintText: 'e.g. Hatcher North Carrels',
                          ),
                          validator: (String? value) {
                            final String trimmed = value?.trim() ?? '';
                            if (trimmed.isEmpty) {
                              return 'Title is required.';
                            }

                            if (trimmed.length < 2 || trimmed.length > 60) {
                              return 'Title must be 2-60 characters.';
                            }

                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          value: selectedVibe,
                          decoration: const InputDecoration(
                            labelText: 'Vibe',
                            hintText: 'Select vibe',
                          ),
                          items: const <DropdownMenuItem<String>>[
                            DropdownMenuItem<String>(
                              value: 'low_key',
                              child: Text('Low-key'),
                            ),
                            DropdownMenuItem<String>(
                              value: 'moderate',
                              child: Text('Moderate'),
                            ),
                            DropdownMenuItem<String>(
                              value: 'crowded',
                              child: Text('Crowded'),
                            ),
                          ],
                          onChanged: (String? value) {
                            setModalState(() {
                              selectedVibe = value;
                            });
                          },
                          validator: (String? value) {
                            if (value == null || value.isEmpty) {
                              return 'Vibe is required.';
                            }

                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _tagsController,
                          textInputAction: TextInputAction.done,
                          decoration: const InputDecoration(
                            labelText: 'Tags (optional)',
                            hintText: 'quiet, outlets, late_night',
                          ),
                          validator: (String? value) {
                            final List<String> parsedTags = _parseTagsInput(
                              value?.trim() ?? '',
                            );
                            if (parsedTags.length > 8) {
                              return 'You can add up to 8 tags.';
                            }

                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _notesController,
                          textInputAction: TextInputAction.done,
                          maxLength: 240,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            labelText: 'Notes (optional)',
                            hintText:
                                'Any context about noise, outlets, or seating',
                          ),
                          validator: (String? value) {
                            final String trimmed = value?.trim() ?? '';
                            if (trimmed.length > 240) {
                              return 'Notes must be 240 characters or fewer.';
                            }

                            return null;
                          },
                        ),
                        const SizedBox(height: 4),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: attachSamplePhoto,
                          onChanged: (bool? nextValue) {
                            setModalState(() {
                              attachSamplePhoto = nextValue ?? false;
                            });
                          },
                          title: const Text('Upload sample photo (optional)'),
                          subtitle: const Text('Maximum 1 image upload per spot.'),
                        ),
                        const SizedBox(height: 12),
                        if (submissionErrorText != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              submissionErrorText!,
                              style: TextStyle(
                                color: Theme.of(modalContext).colorScheme.error,
                              ),
                            ),
                          ),
                        FilledButton(
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  if (!formKey.currentState!.validate()) {
                                    return;
                                  }

                                  final List<String> parsedTags = _parseTagsInput(
                                    _tagsController.text,
                                  );
                                  if (parsedTags.length > 8) {
                                    return;
                                  }

                                  final String notes = _notesController.text.trim();
                                  if (notes.length > 240) {
                                    return;
                                  }

                                  final String title = _titleController.text.trim();
                                  final String vibe = selectedVibe ?? '';
                                  if (title.isEmpty || vibe.isEmpty) {
                                    return;
                                  }

                                  final PendingStudySpotSubmission submission =
                                      PendingStudySpotSubmission(
                                    title: title,
                                    lat: pinCoordinates.latitude,
                                    lng: pinCoordinates.longitude,
                                    area: selectedArea,
                                    tags: parsedTags,
                                    vibe: vibe,
                                    notes: notes.isEmpty ? null : notes,
                                    photoBase64:
                                        attachSamplePhoto ? kSamplePhotoBase64 : null,
                                    idempotencyKey:
                                        'submit-${DateTime.now().millisecondsSinceEpoch}-${title.hashCode.abs()}',
                                  );

                                  setModalState(() {
                                    isSubmitting = true;
                                    submissionErrorText = null;
                                  });

                                  try {
                                    await widget.repository.submitPendingSpot(submission);
                                  } on SubmitSpotException catch (error) {
                                    AnalyticsService.instance.logEvent(
                                      'submit_failed',
                                      payload: <String, Object?>{'reason': error.message},
                                    );
                                    if (!mounted) {
                                      return;
                                    }

                                    setModalState(() {
                                      isSubmitting = false;
                                      submissionErrorText = error.message;
                                    });
                                    return;
                                  } on SpotRepositoryException catch (error) {
                                    AnalyticsService.instance.logEvent(
                                      'submit_failed',
                                      payload: <String, Object?>{'reason': error.message},
                                    );
                                    if (!mounted) {
                                      return;
                                    }

                                    setModalState(() {
                                      isSubmitting = false;
                                      submissionErrorText = error.message;
                                    });
                                    return;
                                  } catch (_) {
                                    AnalyticsService.instance.logEvent(
                                      'submit_failed',
                                      payload: const <String, Object?>{'reason': 'unknown'},
                                    );
                                    if (!mounted) {
                                      return;
                                    }

                                    setModalState(() {
                                      isSubmitting = false;
                                      submissionErrorText =
                                          'Unable to submit this spot right now.';
                                    });
                                    return;
                                  }

                                  if (!mounted) {
                                    return;
                                  }

                                  Navigator.of(sheetContext).pop();
                                  setState(() {
                                    _isPinMode = false;
                                    _pinOffset = null;
                                  });
                                  AnalyticsService.instance.logEvent(
                                    'submit_success',
                                    payload: <String, Object?>{
                                      'area': selectedArea,
                                    },
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Submitted for review.'),
                                    ),
                                  );
                                },
                          child: Text(
                            isSubmitting ? 'Submitting...' : 'Save details',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  SpotCoordinates _pinOffsetToCoordinates(Offset pinOffset) {
    final double normalizedX = (pinOffset.dx / _latestMapSize.width)
        .clamp(0.0, 1.0)
        .toDouble();
    final double normalizedY = (pinOffset.dy / _latestMapSize.height)
        .clamp(0.0, 1.0)
        .toDouble();

    const double latitudeSpan = 0.03;
    const double longitudeSpan = 0.04;

    final double latitude =
        kUmichDefaultViewport.latitude + (0.5 - normalizedY) * latitudeSpan;
    final double longitude =
        kUmichDefaultViewport.longitude + (normalizedX - 0.5) * longitudeSpan;

    return SpotCoordinates(latitude: latitude, longitude: longitude);
  }

  String _deriveAreaFromCoordinates(SpotCoordinates coordinates) {
    if (coordinates.latitude >= 42.2870) {
      return 'north';
    }

    if (coordinates.longitude <= -83.7445) {
      return 'downtown';
    }

    return 'central';
  }

  Offset _clampOffset({
    required Offset offset,
    required Size mapSize,
  }) {
    final double clampedX = offset.dx.clamp(0.0, mapSize.width).toDouble();
    final double clampedY = offset.dy.clamp(0.0, mapSize.height).toDouble();
    return Offset(clampedX, clampedY);
  }

  void _placePin({
    required TapDownDetails details,
    required Size mapSize,
  }) {
    if (!_isPinMode) {
      return;
    }

    setState(() {
      _pinOffset = _clampOffset(offset: details.localPosition, mapSize: mapSize);
    });

    final SpotCoordinates coordinates = _pinOffsetToCoordinates(
      _pinOffset ?? details.localPosition,
    );
    AnalyticsService.instance.logEvent(
      'pin_placed',
      payload: <String, Object?>{
        'lat': coordinates.latitude,
        'lng': coordinates.longitude,
      },
    );
  }

  void _dragPin({
    required DragUpdateDetails details,
    required Size mapSize,
  }) {
    final Offset? currentPin = _pinOffset;
    if (!_isPinMode || currentPin == null) {
      return;
    }

    setState(() {
      _pinOffset = _clampOffset(
        offset: currentPin + details.delta,
        mapSize: mapSize,
      );
    });
  }

  String _pinCoordinates() {
    final Offset? pin = _pinOffset;
    if (pin == null) {
      return '--';
    }

    return '${pin.dx.toStringAsFixed(0)} x ${pin.dy.toStringAsFixed(0)}';
  }

  void _openSpotDetail(StudySpot spot) {
    AnalyticsService.instance.logEvent(
      'marker_tapped',
      payload: <String, Object?>{'spotId': spot.id},
    );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return SpotDetailSheet(
          spot: spot,
          repository: widget.repository,
        );
      },
    );
  }

  Widget _buildAreaFilters() {
    const List<MapEntry<String, String>> options = <MapEntry<String, String>>[
      MapEntry<String, String>('all', 'All'),
      MapEntry<String, String>('central', 'Central'),
      MapEntry<String, String>('north', 'North'),
      MapEntry<String, String>('downtown', 'Downtown'),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((MapEntry<String, String> option) {
        return ChoiceChip(
          label: Text(option.value),
          selected: _selectedAreaFilter == option.key,
          onSelected: (_) => _setAreaFilter(option.key),
        );
      }).toList(growable: false),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Future<List<StudySpot>> spotsFuture =
        _approvedSpotsFuture ?? widget.repository.fetchApprovedSpots(area: 'all');

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Map',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            _buildAreaFilters(),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Zoom: ${_zoomLevel.toStringAsFixed(1)}'),
                      Slider(
                        value: _zoomLevel,
                        min: 11,
                        max: 17,
                        divisions: 24,
                        onChanged: (double value) {
                          setState(() {
                            _zoomLevel = value;
                          });
                        },
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Recenter',
                  onPressed: _handleRecenterTap,
                  icon: const Icon(Icons.my_location),
                ),
              ],
            ),
            if (_locationPermissionDenied)
              const Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Location permission denied. Recenter is unavailable.',
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Expanded(
              child: Stack(
                children: <Widget>[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: <Color>[Color(0xFFDBEAFE), Color(0xFFF8FAFC)],
                      ),
                    ),
                    child: FutureBuilder<List<StudySpot>>(
                      future: spotsFuture,
                      builder: (
                        BuildContext context,
                        AsyncSnapshot<List<StudySpot>> snapshot,
                      ) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const Center(child: CircularProgressIndicator());
                        }

                        if (snapshot.hasError) {
                          final Object? rawError = snapshot.error;
                          final bool offlineError =
                              rawError is SpotRepositoryException &&
                              rawError.message.contains('Network error');
                          final String errorMessage = offlineError
                              ? 'Offline or poor network detected. Retry when connection improves.'
                              : 'Unable to load approved spots right now.';

                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    errorMessage,
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 8),
                                  OutlinedButton(
                                    onPressed: _refreshApprovedSpots,
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        final List<StudySpot> approvedSpots =
                            snapshot.data ?? <StudySpot>[];
                        final List<StudySpot> filteredSpots =
                            _applyAreaFilter(approvedSpots);

                        if (filteredSpots.isEmpty) {
                          return const Center(
                            child: Text('No approved study spots for this filter yet.'),
                          );
                        }

                        final bool useClusters = _zoomLevel <= 13.0;
                        final List<SpotCluster> clusters =
                            _clusterSpotsForZoom(filteredSpots);

                        return ListView(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                          children: <Widget>[
                            const Text(
                              'UMich default viewport ready',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Lat: 42.2780, Lng: -83.7382 | Zoom: 14.0',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            _mapService.buildSurface(
                              context,
                              MapSurfaceRequest(
                                useClusters: useClusters,
                                pinOffset: _pinOffset,
                                onMapSized: (Size mapSize) {
                                  _latestMapSize = mapSize;
                                },
                                onMapTapDown: (
                                  TapDownDetails details,
                                  Size mapSize,
                                ) {
                                  _placePin(details: details, mapSize: mapSize);
                                },
                                onPinDragUpdate: (
                                  DragUpdateDetails details,
                                  Size mapSize,
                                ) {
                                  _dragPin(details: details, mapSize: mapSize);
                                },
                                onRetryLoad: _retryMapLoad,
                              ),
                            ),
                            if (_isPinMode)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text('Selected pin: ${_pinCoordinates()}'),
                              ),
                            const SizedBox(height: 12),
                            Text('Approved spots: ${filteredSpots.length}'),
                            const SizedBox(height: 8),
                            if (useClusters && clusters.length > 1)
                              ...clusters.map((SpotCluster cluster) {
                                return Card(
                                  child: ListTile(
                                    leading: const Icon(Icons.bubble_chart_outlined),
                                    title: Text(
                                      '${cluster.area.toUpperCase()} cluster',
                                    ),
                                    subtitle: Text('${cluster.count} spots in view'),
                                  ),
                                );
                              }),
                            if (!useClusters || clusters.length <= 1)
                              ...filteredSpots.map((StudySpot spot) {
                                return ValueListenableBuilder<Set<String>>(
                                  valueListenable: _favoritesStore.favoriteSpotIds,
                                  builder: (
                                    BuildContext context,
                                    Set<String> favoriteIds,
                                    Widget? child,
                                  ) {
                                    final bool isFavorite =
                                        favoriteIds.contains(spot.id);
                                    return Card(
                                      child: ListTile(
                                        title: Text(spot.title),
                                        subtitle: Text(
                                          '${spot.area.toUpperCase()} • ${spot.latitude.toStringAsFixed(4)}, ${spot.longitude.toStringAsFixed(4)}',
                                        ),
                                        trailing: Icon(
                                          isFavorite
                                              ? Icons.bookmark
                                              : Icons.chevron_right,
                                        ),
                                        onTap: () => _openSpotDetail(spot),
                                      ),
                                    );
                                  },
                                );
                              }),
                          ],
                        );
                      },
                    ),
                  ),
                  if (_isPinMode)
                    Positioned(
                      top: 12,
                      left: 12,
                      right: 12,
                      child: Card(
                        color: Theme.of(context).colorScheme.surface,
                        child: ListTile(
                          leading: const Icon(Icons.place_outlined),
                          title: const Text('Pin Mode active'),
                          subtitle: const Text(
                            'Tap to place your pin, then drag to adjust.',
                          ),
                          trailing: IconButton(
                            onPressed: _exitPinMode,
                            icon: const Icon(Icons.close),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    right: 16,
                    bottom: 16,
                    child: FloatingActionButton.extended(
                      heroTag: 'map-add-spot-fab',
                      onPressed: _isPinMode ? _openAddSpotFormSheet : _enterPinMode,
                      icon: Icon(
                        _isPinMode
                            ? Icons.arrow_forward_rounded
                            : Icons.add_location_alt_outlined,
                      ),
                      label: Text(_isPinMode ? 'Next' : 'Add Spot'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SpotDetailSheet extends StatefulWidget {
  const SpotDetailSheet({
    required this.spot,
    required this.repository,
    super.key,
  });

  final StudySpot spot;
  final StudySpotRepository repository;

  @override
  State<SpotDetailSheet> createState() => _SpotDetailSheetState();
}

class _SpotDetailSheetState extends State<SpotDetailSheet> {
  final FavoritesLocalStore _favoritesStore = FavoritesLocalStore.instance;

  @override
  void initState() {
    super.initState();
    unawaited(_favoritesStore.load());
  }

  Future<void> _toggleFavorite() async {
    await _favoritesStore.toggle(widget.spot.id);
    if (!mounted) {
      return;
    }

    final bool nowFavorite = _favoritesStore.contains(widget.spot.id);
    AnalyticsService.instance.logEvent(
      'favorite_toggled',
      payload: <String, Object?>{
        'spotId': widget.spot.id,
        'isFavorite': nowFavorite,
      },
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          nowFavorite ? 'Saved to favorites.' : 'Removed from favorites.',
        ),
      ),
    );
  }

  void _openReportSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) {
        String? selectedReason;
        bool isSubmitting = false;
        String? errorText;
        final TextEditingController detailsController = TextEditingController();

        return StatefulBuilder(
          builder: (BuildContext modalContext, StateSetter setModalState) {
            Future<void> submitReport() async {
              if (selectedReason == null || selectedReason!.isEmpty) {
                setModalState(() {
                  errorText = 'Please select a reason.';
                });
                return;
              }

              if (isSubmitting) {
                return;
              }

              setModalState(() {
                isSubmitting = true;
                errorText = null;
              });

              try {
                await widget.repository.reportSpot(
                  ReportSpotSubmission(
                    spotId: widget.spot.id,
                    reason: selectedReason!,
                    details: detailsController.text.trim().isEmpty
                        ? null
                        : detailsController.text.trim(),
                    idempotencyKey:
                        'report-${widget.spot.id}-${DateTime.now().millisecondsSinceEpoch}',
                  ),
                );
              } on SpotRepositoryException catch (error) {
                setModalState(() {
                  isSubmitting = false;
                  errorText = error.message;
                });
                return;
              } catch (_) {
                setModalState(() {
                  isSubmitting = false;
                  errorText = 'Unable to submit report right now.';
                });
                return;
              }

              if (!mounted) {
                return;
              }

              Navigator.of(sheetContext).pop();
              AnalyticsService.instance.logEvent(
                'report_submitted',
                payload: <String, Object?>{
                  'spotId': widget.spot.id,
                  'reason': selectedReason,
                },
              );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Report submitted.')),
              );
            }

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  16 + MediaQuery.of(modalContext).viewInsets.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'Report spot',
                      style: Theme.of(modalContext).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: selectedReason,
                      decoration: const InputDecoration(labelText: 'Reason'),
                      items: const <DropdownMenuItem<String>>[
                        DropdownMenuItem<String>(
                          value: 'spam',
                          child: Text('Spam'),
                        ),
                        DropdownMenuItem<String>(
                          value: 'duplicate',
                          child: Text('Duplicate'),
                        ),
                        DropdownMenuItem<String>(
                          value: 'inappropriate',
                          child: Text('Inappropriate'),
                        ),
                        DropdownMenuItem<String>(
                          value: 'wrong_location',
                          child: Text('Wrong location'),
                        ),
                        DropdownMenuItem<String>(
                          value: 'other',
                          child: Text('Other'),
                        ),
                      ],
                      onChanged: (String? value) {
                        setModalState(() {
                          selectedReason = value;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: detailsController,
                      maxLines: 3,
                      maxLength: 320,
                      decoration: const InputDecoration(
                        labelText: 'Details (optional)',
                      ),
                    ),
                    if (errorText != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          errorText!,
                          style: TextStyle(
                            color: Theme.of(modalContext).colorScheme.error,
                          ),
                        ),
                      ),
                    FilledButton(
                      onPressed: isSubmitting ? null : submitReport,
                      child: Text(isSubmitting ? 'Submitting...' : 'Submit report'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final StudySpot spot = widget.spot;
    final String tagsText =
        spot.tags.isEmpty ? 'No tags yet.' : spot.tags.join(', ');
    final String notesText =
        spot.notes == null || spot.notes!.isEmpty ? 'No notes added for this spot.' : spot.notes!;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(spot.title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                Chip(label: Text(spot.area.toUpperCase())),
                Chip(label: Text('Reports: ${spot.reportCount}')),
              ],
            ),
            const SizedBox(height: 12),
            Text('Tags: $tagsText'),
            const SizedBox(height: 8),
            Text('Vibe: ${spot.vibe}'),
            const SizedBox(height: 8),
            Text('Notes: $notesText'),
            const SizedBox(height: 12),
            if (spot.photoUrl != null) ...<Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  spot.photoUrl!,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  loadingBuilder: (
                    BuildContext context,
                    Widget child,
                    ImageChunkEvent? loadingProgress,
                  ) {
                    if (loadingProgress == null) {
                      return child;
                    }

                    return Container(
                      height: 180,
                      color: Colors.black12,
                      alignment: Alignment.center,
                      child: const CircularProgressIndicator(),
                    );
                  },
                  errorBuilder: (
                    BuildContext context,
                    Object error,
                    StackTrace? stackTrace,
                  ) {
                    return Container(
                      height: 180,
                      color: Colors.black12,
                      alignment: Alignment.center,
                      child: const Text('Photo unavailable'),
                    );
                  },
                ),
              ),
            ] else ...<Widget>[
              Container(
                height: 120,
                width: double.infinity,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: Colors.black12,
                ),
                child: const Text('No photo attached.'),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: ValueListenableBuilder<Set<String>>(
                    valueListenable: _favoritesStore.favoriteSpotIds,
                    builder: (
                      BuildContext context,
                      Set<String> favoriteIds,
                      Widget? child,
                    ) {
                      final bool isFavorite = favoriteIds.contains(spot.id);
                      return FilledButton.icon(
                        onPressed: _toggleFavorite,
                        icon: Icon(
                          isFavorite ? Icons.bookmark : Icons.bookmark_border,
                        ),
                        label: Text(isFavorite ? 'Unfavorite' : 'Favorite'),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _openReportSheet,
                    icon: const Icon(Icons.flag_outlined),
                    label: const Text('Report'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
