import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../data/models.dart';

class Playback extends ChangeNotifier {
  Playback() {
    _player = AudioPlayer(
      audioPipeline: AudioPipeline(androidAudioEffects: [equalizer]),
    );
    _subscriptions = [
      _player.playerStateStream.listen((_) => notifyListeners()),
      _player.currentIndexStream.listen((_) => notifyListeners()),
      _player.durationStream.listen((_) => notifyListeners()),
      _player.errorStream.listen((_) => _setError()),
    ];
  }

  final AndroidEqualizer equalizer = AndroidEqualizer();
  late final AudioPlayer _player;
  late final List<StreamSubscription<dynamic>> _subscriptions;
  List<Track> _queue = const [];
  Track? _selected;
  String? error;
  bool loading = false;
  int _operation = 0;
  bool _disposed = false;

  Track? get track {
    if (loading) return _selected;
    final index = _player.currentIndex;
    return index != null && index < _queue.length ? _queue[index] : _selected;
  }

  bool get playing =>
      _player.playing &&
      _player.processingState != ProcessingState.completed &&
      error == null;
  bool get buffering =>
      loading ||
      _player.processingState == ProcessingState.loading ||
      _player.processingState == ProcessingState.buffering;
  bool get hasNext => !loading && _player.hasNext;
  bool get hasPrevious => !loading && _player.hasPrevious;
  Duration get duration =>
      (loading ? _selected?.duration : _player.duration ?? track?.duration) ??
      Duration.zero;
  Duration get position => loading ? Duration.zero : _player.position;
  Stream<Duration> get positions => _player.positionStream;

  Future<void> select(
    Track selected,
    List<Track> context, {
    Duration at = Duration.zero,
  }) async {
    final uri = selected.stream;
    if (uri == null) {
      await _player.pause();
      _setError('آدرس پخش این قطعه در دسترس نیست.');
      return;
    }

    final operation = ++_operation;
    final unique = {
      for (final track in context)
        if (track.stream != null) track.id: track,
    };
    unique.putIfAbsent(selected.id, () => selected);
    _queue = unique.values.toList(growable: false);
    _selected = selected;
    loading = true;
    error = null;
    notifyListeners();

    try {
      await _player.pause();
      if (operation != _operation) return;
      await _player.setAudioSources(
        [
          for (final track in _queue)
            AudioSource.uri(
              track.stream!,
              tag: MediaItem(
                id: track.id,
                title: track.title,
                album: track.album,
                artist: track.artist,
                duration: track.duration,
                artUri: track.cover,
              ),
            ),
        ],
        initialIndex: _queue.indexWhere((track) => track.id == selected.id),
        initialPosition: at,
      );
      if (operation != _operation) return;
      _play(operation);
    } catch (_) {
      if (operation == _operation) _setError();
    } finally {
      if (operation == _operation) {
        loading = false;
        notifyListeners();
      }
    }
  }

  void _play(int operation) {
    unawaited(
      _player.play().catchError((Object _) {
        if (operation == _operation) _setError();
      }),
    );
  }

  Future<void> toggle() async {
    if (loading) return;
    if (error != null) {
      await retry();
      return;
    }
    try {
      if (playing) {
        await _player.pause();
      } else {
        if (_player.processingState == ProcessingState.completed) {
          await _player.seek(Duration.zero);
        }
        _play(_operation);
      }
    } catch (_) {
      _setError();
    }
  }

  Future<void> retry() async {
    final current = track;
    if (current != null) await select(current, _queue, at: position);
  }

  Future<void> next() async {
    if (!hasNext) return;
    await _command(_player.seekToNext);
  }

  Future<void> previous() async {
    if (hasPrevious) {
      await _command(_player.seekToPrevious);
    } else {
      await seek(Duration.zero);
    }
  }

  Future<void> seek(Duration position) async {
    if (track != null && !loading) await _command(() => _player.seek(position));
  }

  Future<void> _command(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      _setError();
    }
  }

  Future<void> stop() async {
    _operation++;
    _queue = const [];
    _selected = null;
    loading = false;
    error = null;
    await _player.stop();
    await _player.clearAudioSources();
    if (!_disposed) notifyListeners();
  }

  void _setError([String message = 'پخش متوقف شد. دوباره تلاش کنید.']) {
    if (_disposed) return;
    error = message;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _operation++;
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(_player.dispose());
    super.dispose();
  }
}
