import 'package:flutter/material.dart';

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
  final String? notes;
  final String? photoUrl;
}

class StudySpotRepository {
  const StudySpotRepository();

  Future<List<StudySpot>> fetchApprovedSpots() async {
    return _seedSpots
        .where((StudySpot spot) => spot.status == SpotStatus.approved)
        .toList(growable: false);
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
  bool _isPinMode = false;
  Offset? _pinOffset;
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _tagsController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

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

  void _enterPinMode() {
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
    if (_pinOffset == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Place a pin before continuing.')),
      );
      return;
    }

    _titleController.clear();
    _tagsController.clear();
    _notesController.clear();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) {
        final GlobalKey<FormState> formKey = GlobalKey<FormState>();
        String? selectedVibe;
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  16 + MediaQuery.of(context).viewInsets.bottom,
                ),
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        'Add Spot Details',
                        style: Theme.of(context).textTheme.titleLarge,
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
                          hintText: 'Any context about noise, outlets, or seating',
                        ),
                        validator: (String? value) {
                          final String trimmed = value?.trim() ?? '';
                          if (trimmed.length > 240) {
                            return 'Notes must be 240 characters or fewer.';
                          }

                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () {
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

                          Navigator.of(context).pop();
                        },
                        child: const Text('Save details'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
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

  @override
  Widget build(BuildContext context) {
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
            const SizedBox(height: 12),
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
                      future: widget.repository.fetchApprovedSpots(),
                      builder: (
                        BuildContext context,
                        AsyncSnapshot<List<StudySpot>> snapshot,
                      ) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const Center(child: CircularProgressIndicator());
                        }

                        if (snapshot.hasError) {
                          return const Center(
                            child: Padding(
                              padding: EdgeInsets.all(16),
                              child: Text(
                                'Unable to load approved spots right now.',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          );
                        }

                        final List<StudySpot> approvedSpots =
                            snapshot.data ?? <StudySpot>[];
                        if (approvedSpots.isEmpty) {
                          return const Center(
                            child: Text('No approved study spots yet.'),
                          );
                        }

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
                            LayoutBuilder(
                              builder: (BuildContext context, BoxConstraints constraints) {
                                final Size mapSize = Size(constraints.maxWidth, 220);
                                final Offset? pinOffset = _pinOffset;
                                return GestureDetector(
                                  onTapDown: (TapDownDetails details) {
                                    _placePin(details: details, mapSize: mapSize);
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
                                          left: 12,
                                          bottom: 10,
                                          child: Text('Pin Mode only', style: TextStyle(fontSize: 12)),
                                        ),
                                        if (pinOffset != null)
                                          Positioned(
                                            left: pinOffset.dx - 18,
                                            top: pinOffset.dy - 36,
                                            child: GestureDetector(
                                              onPanUpdate: (DragUpdateDetails details) {
                                                _dragPin(details: details, mapSize: mapSize);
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
                            ),
                            if (_isPinMode)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text('Selected pin: ${_pinCoordinates()}'),
                              ),
                            const SizedBox(height: 12),
                            Text('Approved spots: ${approvedSpots.length}'),
                            const SizedBox(height: 8),
                            for (final StudySpot spot in approvedSpots)
                              Card(
                                child: ListTile(
                                  title: Text(spot.title),
                                  subtitle: Text(
                                    '${spot.area.toUpperCase()} • ${spot.latitude.toStringAsFixed(4)}, ${spot.longitude.toStringAsFixed(4)}',
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () {
                                    showModalBottomSheet<void>(
                                      context: context,
                                      isScrollControlled: true,
                                      builder: (BuildContext context) {
                                        return SpotDetailSheet(spot: spot);
                                      },
                                    );
                                  },
                                ),
                              ),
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
                        _isPinMode ? Icons.arrow_forward_rounded : Icons.add_location_alt_outlined,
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

class SpotDetailSheet extends StatelessWidget {
  const SpotDetailSheet({
    required this.spot,
    super.key,
  });

  final StudySpot spot;

  @override
  Widget build(BuildContext context) {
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
            Chip(label: Text(spot.area.toUpperCase())),
            const SizedBox(height: 16),
            Text('Tags: ${spot.tags.join(', ')}'),
            const SizedBox(height: 8),
            Text('Vibe: ${spot.vibe}'),
            if (spot.notes != null) ...<Widget>[
              const SizedBox(height: 8),
              Text('Notes: ${spot.notes}'),
            ],
            if (spot.photoUrl != null) ...<Widget>[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  spot.photoUrl!,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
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
            ],
          ],
        ),
      ),
    );
  }
}
