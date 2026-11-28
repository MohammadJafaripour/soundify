import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/network.dart';
import '../state/library.dart';

const ink = Color(0xFF10161A);
const panel = Color(0xFF1A2429);
const raised = Color(0xFF253339);
const mint = Color(0xFF80F3CB);
const muted = Color(0xFFA4B9B9);

ThemeData soundifyTheme() {
  final colors =
      ColorScheme.fromSeed(
        seedColor: mint,
        brightness: Brightness.dark,
      ).copyWith(
        primary: mint,
        onPrimary: const Color(0xFF08362A),
        surface: ink,
        surfaceContainerLow: panel,
        surfaceContainerHighest: raised,
        onSurface: const Color(0xFFEAF3F1),
        onSurfaceVariant: muted,
        outline: const Color(0xFF718686),
        outlineVariant: const Color(0xFF33464B),
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    fontFamily: 'Vazirmatn',
    scaffoldBackgroundColor: ink,
    appBarTheme: const AppBarTheme(backgroundColor: ink, surfaceTintColor: ink),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: panel,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: panel,
      indicatorColor: raised,
      height: 66,
    ),
  );
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 52});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: const Color(0xFF123833),
      borderRadius: BorderRadius.circular(size * .31),
      border: Border.all(color: mint.withValues(alpha: .25)),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      textDirection: TextDirection.ltr,
      children: [
        for (final fraction in [.14, .3, .44, .22])
          Container(
            width: size * .06,
            height: size * fraction,
            margin: EdgeInsets.symmetric(horizontal: size * .033),
            decoration: BoxDecoration(
              color: mint,
              borderRadius: BorderRadius.circular(size * .05),
            ),
          ),
      ],
    ),
  );
}

class CoverArt extends StatelessWidget {
  const CoverArt({super.key, this.uri, this.size, this.radius = 12});

  final Uri? uri;
  final double? size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    const fallback = ColoredBox(
      color: raised,
      child: Center(child: Icon(Icons.music_note_rounded, color: mint)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox.square(
        dimension: size,
        child: uri == null
            ? fallback
            : Image.network(
                uri.toString(),
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => fallback,
                frameBuilder: (_, child, frame, _) =>
                    frame == null ? fallback : child,
              ),
      ),
    );
  }
}

class MessagePanel extends StatelessWidget {
  const MessagePanel({
    super.key,
    required this.icon,
    required this.title,
    this.action,
  });

  final IconData icon;
  final String title;
  final VoidCallback? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 32, color: muted),
        const SizedBox(height: 10),
        Text(title, textAlign: TextAlign.center),
        if (action != null)
          TextButton.icon(
            onPressed: action,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('تلاش مجدد'),
          ),
      ],
    ),
  );
}

class FeedStatus extends StatelessWidget {
  const FeedStatus({
    super.key,
    required this.loading,
    required this.error,
    required this.empty,
    required this.onRetry,
    this.emptyText = 'موردی برای نمایش نیست.',
  });

  final bool loading;
  final Object? error;
  final bool empty;
  final VoidCallback onRetry;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.all(28),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (error case final Object failure) {
      return Center(
        child: MessagePanel(
          icon: Icons.cloud_off_outlined,
          title: errorMessage(failure),
          action: onRetry,
        ),
      );
    }
    if (empty) {
      return Center(
        child: MessagePanel(icon: Icons.queue_music, title: emptyText),
      );
    }
    return const SizedBox.shrink();
  }
}

class FavoriteButton extends StatelessWidget {
  const FavoriteButton(this.track, {super.key});

  final Track track;

  @override
  Widget build(BuildContext context) {
    final favorites = context.read<MusicLibrary>().favorites;
    return ListenableBuilder(
      listenable: favorites,
      builder: (context, _) {
        final loved = favorites.contains(track);
        return IconButton(
          tooltip: loved ? 'حذف از علاقه‌مندی‌ها' : 'افزودن به علاقه‌مندی‌ها',
          icon: Icon(
            loved ? Icons.favorite_rounded : Icons.favorite_outline_rounded,
            color: loved ? mint : muted,
          ),
          onPressed: favorites.pending(track)
              ? null
              : () => runWithMessage(context, () => favorites.toggle(track)),
        );
      },
    );
  }
}

class TrackTile extends StatelessWidget {
  const TrackTile({
    super.key,
    required this.track,
    required this.onTap,
    this.onAdd,
    this.onRemove,
  });

  final Track track;
  final VoidCallback onTap;
  final VoidCallback? onAdd;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final metadata = [
      track.artist,
      track.album,
    ].where((part) => part.isNotEmpty);
    return ListTile(
      contentPadding: const EdgeInsetsDirectional.only(start: 14, end: 4),
      leading: CoverArt(uri: track.cover, size: 48),
      title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        metadata.join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      minLeadingWidth: 48,
      onTap: onTap,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            clockText(track.duration),
            textDirection: TextDirection.ltr,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: muted),
          ),
          FavoriteButton(track),
          PopupMenuButton<String>(
            tooltip: 'گزینه‌های قطعه',
            onSelected: (value) =>
                value == 'add' ? onAdd?.call() : onRemove?.call(),
            itemBuilder: (_) => [
              if (onAdd != null)
                const PopupMenuItem(
                  value: 'add',
                  child: Text('افزودن به پلی‌لیست'),
                ),
              if (onRemove != null)
                const PopupMenuItem(
                  value: 'remove',
                  child: Text('حذف از این پلی‌لیست'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

String clockText(Duration duration) {
  final total = duration.inSeconds.clamp(0, 24 * 60 * 60);
  final seconds = (total % 60).toString().padLeft(2, '0');
  return '${total ~/ 60}:$seconds';
}

void showMessage(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<void> runWithMessage(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (error) {
    if (context.mounted) showMessage(context, errorMessage(error));
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading({super.key, required this.title, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 9),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class FeedTail<T> extends StatelessWidget {
  const FeedTail(
    this.feed, {
    super.key,
    required this.empty,
    required this.emptyText,
  });
  final Feed<T> feed;
  final bool empty;
  final String emptyText;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      FeedStatus(
        loading: feed.loading,
        error: feed.error,
        empty: feed.loaded && empty && !feed.hasNext,
        emptyText: emptyText,
        onRetry: feed.retry,
      ),
      if (feed.hasNext && !feed.loading && feed.error == null)
        Center(
          child: TextButton(
            onPressed: feed.load,
            child: const Text('نمایش بیشتر'),
          ),
        ),
    ],
  );
}
