import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

class FavoritesLocalStore {
  FavoritesLocalStore._();

  static final FavoritesLocalStore instance = FavoritesLocalStore._();

  final ValueNotifier<Set<String>> favoriteSpotIds =
      ValueNotifier<Set<String>>(<String>{});

  bool _hasLoaded = false;
  bool _isLoading = false;

  File get _favoritesFile {
    return File('${Directory.systemTemp.path}/mspot_favorites.json');
  }

  Future<void> load() async {
    if (_hasLoaded || _isLoading) {
      return;
    }

    _isLoading = true;
    try {
      final File file = _favoritesFile;
      if (!file.existsSync()) {
        _hasLoaded = true;
        return;
      }

      final String raw = await file.readAsString();
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) {
        _hasLoaded = true;
        return;
      }

      final Set<String> ids = decoded
          .whereType<String>()
          .map((String id) => id.trim())
          .where((String id) => id.isNotEmpty)
          .toSet();
      favoriteSpotIds.value = ids;
      _hasLoaded = true;
    } on Exception {
      _hasLoaded = true;
    } finally {
      _isLoading = false;
    }
  }

  bool contains(String spotId) {
    return favoriteSpotIds.value.contains(spotId);
  }

  Future<void> toggle(String spotId) async {
    await load();
    final Set<String> next = Set<String>.from(favoriteSpotIds.value);
    if (next.contains(spotId)) {
      next.remove(spotId);
    } else {
      next.add(spotId);
    }

    favoriteSpotIds.value = next;
    await _persist();
  }

  Future<void> remove(String spotId) async {
    await load();
    if (!favoriteSpotIds.value.contains(spotId)) {
      return;
    }

    final Set<String> next = Set<String>.from(favoriteSpotIds.value)
      ..remove(spotId);
    favoriteSpotIds.value = next;
    await _persist();
  }

  Future<void> _persist() async {
    final List<String> sortedIds = favoriteSpotIds.value.toList()..sort();
    await _favoritesFile.writeAsString(jsonEncode(sortedIds));
  }
}
