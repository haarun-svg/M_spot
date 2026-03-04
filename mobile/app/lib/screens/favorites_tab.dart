import 'dart:async';

import 'package:flutter/material.dart';

import '../services/favorites_local_store.dart';
import 'map_tab.dart';

class FavoritesTab extends StatefulWidget {
  const FavoritesTab({
    super.key,
    this.repository = const StudySpotRepository(),
  });

  final StudySpotRepository repository;

  @override
  State<FavoritesTab> createState() => _FavoritesTabState();
}

class _FavoritesTabState extends State<FavoritesTab> {
  final FavoritesLocalStore _favoritesStore = FavoritesLocalStore.instance;
  Future<List<StudySpot>>? _favoriteSpotsFuture;

  @override
  void initState() {
    super.initState();
    _favoritesStore.favoriteSpotIds.addListener(_handleFavoriteChange);
    _favoriteSpotsFuture = _loadFavoriteSpots();
  }

  @override
  void dispose() {
    _favoritesStore.favoriteSpotIds.removeListener(_handleFavoriteChange);
    super.dispose();
  }

  void _handleFavoriteChange() {
    setState(() {
      _favoriteSpotsFuture = _loadFavoriteSpots();
    });
  }

  Future<List<StudySpot>> _loadFavoriteSpots() async {
    await _favoritesStore.load();
    final List<String> ids = _favoritesStore.favoriteSpotIds.value.toList();
    if (ids.isEmpty) {
      return const <StudySpot>[];
    }

    return widget.repository.fetchSpotsByIds(ids);
  }

  void _retryLoadFavorites() {
    setState(() {
      _favoriteSpotsFuture = _loadFavoriteSpots();
    });
  }

  Future<void> _unfavorite(String spotId) async {
    await _favoritesStore.remove(spotId);
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Removed from favorites.')),
    );
  }

  void _openSpotDetail(StudySpot spot) {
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

  @override
  Widget build(BuildContext context) {
    final Future<List<StudySpot>> future =
        _favoriteSpotsFuture ?? _loadFavoriteSpots();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Favorites',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ValueListenableBuilder<Set<String>>(
                valueListenable: _favoritesStore.favoriteSpotIds,
                builder: (
                  BuildContext context,
                  Set<String> favoriteIds,
                  Widget? child,
                ) {
                  if (favoriteIds.isEmpty) {
                    return const Center(
                      child: Text('No favorites yet. Save spots from the map tab.'),
                    );
                  }

                  return FutureBuilder<List<StudySpot>>(
                    future: future,
                    builder: (
                      BuildContext context,
                      AsyncSnapshot<List<StudySpot>> snapshot,
                    ) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      if (snapshot.hasError) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const Text(
                                'Unable to load favorites right now.',
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton(
                                onPressed: _retryLoadFavorites,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        );
                      }

                      final Map<String, StudySpot> spotsById =
                          <String, StudySpot>{
                        for (final StudySpot spot in snapshot.data ?? <StudySpot>[]) spot.id: spot,
                      };

                      return ListView(
                        children: favoriteIds.map((String favoriteId) {
                          final StudySpot? spot = spotsById[favoriteId];
                          final bool unavailable =
                              spot == null ||
                              spot.status == SpotStatus.removed ||
                              spot.status == SpotStatus.rejected;

                          if (unavailable) {
                            return Card(
                              child: ListTile(
                                leading: const Icon(Icons.warning_amber_outlined),
                                title: const Text('Unavailable'),
                                subtitle: Text(
                                  'Favorited spot $favoriteId is no longer available.',
                                ),
                                trailing: TextButton(
                                  onPressed: () => _unfavorite(favoriteId),
                                  child: const Text('Unfavorite'),
                                ),
                              ),
                            );
                          }

                          return Card(
                            child: ListTile(
                              title: Text(spot.title),
                              subtitle: Text(
                                '${spot.area.toUpperCase()} • ${spot.latitude.toStringAsFixed(4)}, ${spot.longitude.toStringAsFixed(4)}',
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => _openSpotDetail(spot),
                            ),
                          );
                        }).toList(growable: false),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
