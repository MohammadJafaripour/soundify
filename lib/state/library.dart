import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/backend.dart';
import '../data/models.dart';

typedef PageLoader<T> = Future<Page<T>> Function(int page);

class Feed<T> extends ChangeNotifier {
  Feed(this._loader);

  PageLoader<T> _loader;
  List<T> items = const [];
  bool loading = false;
  bool loaded = false;
  bool hasNext = false;
  Object? error;
  int _next = 1;
  int _generation = 0;
  bool _disposed = false;
  bool _failedReset = false;

  void prepare(PageLoader<T> loader) {
    if (_disposed) return;
    _generation++;
    _loader = loader;
    _next = 1;
    items = const [];
    loaded = false;
    hasNext = false;
    loading = false;
    error = null;
    notifyListeners();
  }

  Future<void> retry() => load(reset: _failedReset);

  Future<void> load({bool reset = false}) async {
    if (_disposed) return;
    if (!reset && (loading || (loaded && !hasNext))) return;

    final generation = ++_generation;
    final page = reset ? 1 : _next;
    loading = true;
    error = null;
    notifyListeners();

    try {
      final result = await _loader(page);
      if (generation != _generation) return;
      items = [if (!reset) ...items, ...result.items];
      hasNext = result.hasNext;
      _next = page + 1;
      loaded = true;
    } catch (failure) {
      if (generation != _generation) return;
      error = failure;
      _failedReset = reset;
    } finally {
      if (generation == _generation) {
        loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}

class TrackSearch extends ChangeNotifier {
  TrackSearch(this._search)
    : feed = Feed((_) async => const Page([], hasNext: false));

  final Future<Page<Track>> Function(String query, int page) _search;
  final Feed<Track> feed;
  Timer? _debounce;
  String query = '';
  bool waiting = false;

  void change(String text) {
    final next = text.trim();
    if (next == query) return;
    query = next;
    _debounce?.cancel();
    waiting = next.isNotEmpty;
    feed.prepare((page) => _search(next, page));
    notifyListeners();
    if (!waiting) return;
    _debounce = Timer(const Duration(milliseconds: 350), () {
      waiting = false;
      unawaited(feed.load());
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    feed.dispose();
    super.dispose();
  }
}

class Favorites extends ChangeNotifier {
  Favorites(this._save, PageLoader<Track> loader) : feed = Feed(loader) {
    feed.addListener(notifyListeners);
  }

  final Future<void> Function(String id, bool favorite) _save;
  final Feed<Track> feed;
  final Map<String, bool> _changes = {};
  final Map<String, Track> _newTracks = {};
  final Set<String> _pending = {};
  bool _disposed = false;

  bool contains(Track track) =>
      _changes[track.id] ??
      (feed.items.any((item) => item.id == track.id) ||
          track.isFavorite == true);

  bool pending(Track track) => _pending.contains(track.id);

  List<Track> get items {
    final tracks = {
      for (final track in [..._newTracks.values, ...feed.items])
        track.id: track,
    };
    return tracks.values
        .where((track) => _changes[track.id] != false)
        .toList(growable: false);
  }

  Future<void> sync({bool reset = false}) async {
    if (_disposed) return;
    await feed.load(reset: reset);
    while (!_disposed && feed.hasNext && !feed.loading && feed.error == null) {
      await feed.load();
    }
  }

  Future<void> toggle(Track track) async {
    final id = track.id;
    if (!_pending.add(id)) return;

    final favorite = !contains(track);
    final oldChange = _changes[id];
    final oldTrack = _newTracks[id];
    _changes[id] = favorite;
    if (favorite) _newTracks[id] = track;
    notifyListeners();

    try {
      await _save(id, favorite);
      if (!favorite) _newTracks.remove(id);
    } catch (_) {
      if (oldChange == null) {
        _changes.remove(id);
      } else {
        _changes[id] = oldChange;
      }
      if (oldTrack == null) {
        _newTracks.remove(id);
      } else {
        _newTracks[id] = oldTrack;
      }
      rethrow;
    } finally {
      _pending.remove(id);
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    feed.dispose();
    super.dispose();
  }
}

class MusicLibrary {
  MusicLibrary(Backend backend)
    : recent = Feed(backend.tracks),
      featured = Feed((page) => backend.tracks(page, featured: true)),
      playlists = Feed(backend.playlists),
      favorites = Favorites(backend.setFavorite, backend.favorites),
      search = TrackSearch((query, page) => backend.tracks(page, query: query));

  final Feed<Track> recent;
  final Feed<Track> featured;
  final Feed<Playlist> playlists;
  final Favorites favorites;
  final TrackSearch search;

  void dispose() {
    recent.dispose();
    featured.dispose();
    playlists.dispose();
    favorites.dispose();
    search.dispose();
  }
}
