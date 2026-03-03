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
    required this.latitude,
    required this.longitude,
    required this.status,
  });

  final String id;
  final String title;
  final String area;
  final double latitude;
  final double longitude;
  final SpotStatus status;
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
    latitude: 42.2769,
    longitude: -83.7382,
    status: SpotStatus.approved,
  ),
  StudySpot(
    id: 'spot-2',
    title: 'Duderstadt Atrium',
    area: 'north',
    latitude: 42.2928,
    longitude: -83.7165,
    status: SpotStatus.approved,
  ),
  StudySpot(
    id: 'spot-3',
    title: 'Diag Pop-up Table',
    area: 'central',
    latitude: 42.2762,
    longitude: -83.7401,
    status: SpotStatus.pending,
  ),
];

class MapTab extends StatelessWidget {
  const MapTab({
    super.key,
    this.repository = const StudySpotRepository(),
  });

  final StudySpotRepository repository;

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
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[Color(0xFFDBEAFE), Color(0xFFF8FAFC)],
                  ),
                ),
                child: FutureBuilder<List<StudySpot>>(
                  future: repository.fetchApprovedSpots(),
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
                      padding: const EdgeInsets.all(16),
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
                        const SizedBox(height: 16),
                        Text('Approved spots: ${approvedSpots.length}'),
                        const SizedBox(height: 8),
                        for (final StudySpot spot in approvedSpots)
                          Card(
                            child: ListTile(
                              title: Text(spot.title),
                              subtitle: Text(
                                '${spot.area.toUpperCase()} • ${spot.latitude.toStringAsFixed(4)}, ${spot.longitude.toStringAsFixed(4)}',
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
