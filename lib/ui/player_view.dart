import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';

import '../state/player.dart';
import 'common.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final playback = context.watch<Playback>();
    final track = playback.track;
    if (track == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
      child: Material(
        color: raised,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (playback.buffering && playback.error == null)
              const LinearProgressIndicator(minHeight: 2),
            ListTile(
              dense: true,
              leading: CoverArt(uri: track.cover, size: 40, radius: 8),
              title: Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                playback.error ?? track.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => const PlayerView()),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _PlayButton(playback, size: 34),
                  IconButton(
                    onPressed: playback.hasNext ? playback.next : null,
                    icon: const Icon(Icons.skip_next_rounded),
                    tooltip: 'قطعهٔ بعد',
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

class PlayerView extends StatelessWidget {
  const PlayerView({super.key});

  @override
  Widget build(BuildContext context) {
    final playback = context.watch<Playback>();
    final track = playback.track;
    if (track == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('قطعه‌ای برای پخش انتخاب نشده است.')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('در حال پخش')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 525),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 22),
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: CoverArt(uri: track.cover, radius: 23),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            [
                              track.artist,
                              track.album,
                            ].where((value) => value.isNotEmpty).join(' · '),
                            style: const TextStyle(color: muted),
                          ),
                        ],
                      ),
                    ),
                    FavoriteButton(track),
                  ],
                ),
                const SizedBox(height: 12),
                _SeekBar(key: ValueKey(track.id), playback: playback),
                if (playback.error case final String error)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      error,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        iconSize: 35,
                        onPressed: playback.loading ? null : playback.previous,
                        icon: const Icon(Icons.skip_previous_rounded),
                        tooltip: 'قطعهٔ قبل',
                      ),
                      const SizedBox(width: 18),
                      _PlayButton(playback, size: 64),
                      const SizedBox(width: 18),
                      IconButton(
                        iconSize: 35,
                        onPressed: playback.hasNext ? playback.next : null,
                        icon: const Icon(Icons.skip_next_rounded),
                        tooltip: 'قطعهٔ بعد',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Card(
                  child: _Equalizer(
                    playback.equalizer,
                    enabled: !playback.loading,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton(this.playback, {required this.size});
  final Playback playback;
  final double size;

  @override
  Widget build(BuildContext context) {
    final failed = playback.error != null;
    return IconButton.filled(
      visualDensity: size < 40 ? VisualDensity.compact : VisualDensity.standard,
      constraints: BoxConstraints.tightFor(width: size, height: size),
      padding: EdgeInsets.zero,
      iconSize: size * .61,
      tooltip: failed
          ? 'تلاش مجدد پخش'
          : playback.playing
          ? 'مکث'
          : 'پخش',
      onPressed: playback.loading ? null : playback.toggle,
      icon: Icon(
        failed
            ? Icons.refresh
            : playback.playing
            ? Icons.pause_rounded
            : Icons.play_arrow_rounded,
      ),
    );
  }
}

class _SeekBar extends StatefulWidget {
  const _SeekBar({super.key, required this.playback});
  final Playback playback;

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  double? _dragPosition;

  @override
  Widget build(BuildContext context) {
    final playback = widget.playback;
    final max = playback.duration.inMilliseconds.toDouble();
    return Directionality(
      textDirection: TextDirection.ltr,
      child: StreamBuilder(
        stream: playback.positions,
        builder: (context, snapshot) {
          final position = playback.loading
              ? Duration.zero
              : snapshot.data ?? playback.position;
          final positionMs =
              (_dragPosition ?? position.inMilliseconds.toDouble())
                  .clamp(0.0, max)
                  .toDouble();
          return Column(
            children: [
              Slider(
                value: positionMs,
                max: max > 0 ? max : 1,
                onChanged: max > 0 && !playback.loading
                    ? (value) => setState(() => _dragPosition = value)
                    : null,
                onChangeEnd: (value) async {
                  await playback.seek(Duration(milliseconds: value.round()));
                  if (mounted) setState(() => _dragPosition = null);
                },
                semanticFormatterCallback: (value) =>
                    clockText(Duration(milliseconds: value.round())),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      clockText(Duration(milliseconds: positionMs.round())),
                      style: const TextStyle(color: muted),
                    ),
                    Text(
                      clockText(playback.duration),
                      style: const TextStyle(color: muted),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Equalizer extends StatefulWidget {
  const _Equalizer(this.equalizer, {required this.enabled});
  final AndroidEqualizer equalizer;
  final bool enabled;

  @override
  State<_Equalizer> createState() => _EqualizerState();
}

class _EqualizerState extends State<_Equalizer> {
  Future<AndroidEqualizerParameters>? _parameters;
  final Map<int, double> _values = {};

  void _toggle(bool enabled) {
    runWithMessage(context, () async {
      await widget.equalizer.setEnabled(enabled);
      if (mounted && enabled && _parameters == null) {
        setState(() => _parameters = widget.equalizer.parameters);
      }
    });
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.equalizer.enabledStream,
    initialData: widget.equalizer.enabled,
    builder: (context, snapshot) {
      final enabled = snapshot.data == true;
      if (enabled) _parameters ??= widget.equalizer.parameters;
      return Column(
        children: [
          SwitchListTile(
            value: enabled,
            onChanged: widget.enabled ? _toggle : null,
            secondary: const Icon(Icons.equalizer, color: mint),
            title: const Text('اکولایزر'),
          ),
          if (enabled)
            FutureBuilder(
              future: _parameters,
              builder: (context, snapshot) {
                final parameters = snapshot.data;
                if (parameters == null || parameters.bands.isEmpty) {
                  return FeedStatus(
                    loading:
                        snapshot.connectionState == ConnectionState.waiting,
                    error: snapshot.error != null
                        ? const _EffectUnavailable()
                        : null,
                    empty: true,
                    emptyText: 'اکولایزر روی این دستگاه در دسترس نیست.',
                    onRetry: () => setState(
                      () => _parameters = widget.equalizer.parameters,
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final (index, band) in parameters.bands.indexed)
                      ListTile(
                        dense: true,
                        title: Text(
                          '${band.centerFrequency.round()} Hz',
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.right,
                        ),
                        subtitle: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Slider(
                            value: (_values[index] ?? band.gain)
                                .clamp(
                                  parameters.minDecibels,
                                  parameters.maxDecibels,
                                )
                                .toDouble(),
                            min: parameters.minDecibels,
                            max: parameters.maxDecibels,
                            label:
                                '${(_values[index] ?? band.gain).toStringAsFixed(1)} dB',
                            onChanged: (value) =>
                                setState(() => _values[index] = value),
                            onChangeEnd: (value) => runWithMessage(
                              context,
                              () => band.setGain(value),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      );
    },
  );
}

class _EffectUnavailable implements Exception {
  const _EffectUnavailable();
}
