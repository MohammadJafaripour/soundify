import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/backend.dart';
import '../data/models.dart';
import '../data/network.dart';
import '../state/library.dart';
import '../state/player.dart';
import 'common.dart';
import 'player_view.dart';
import 'track_picker.dart';

class TrackResults extends StatelessWidget {
  const TrackResults(
    this.feed, {
    super.key,
    this.emptyText = 'قطعه‌ای پیدا نشد.',
  });
  final Feed<Track> feed;
  final String emptyText;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: feed,
    builder: (context, _) => Column(
      children: [
        TracksList(feed.items),
        FeedTail<Track>(feed, empty: feed.items.isEmpty, emptyText: emptyText),
      ],
    ),
  );
}

class TracksList extends StatelessWidget {
  const TracksList(this.tracks, {super.key, this.remove});
  final List<Track> tracks;
  final ValueChanged<Track>? remove;

  @override
  Widget build(BuildContext context) {
    final playback = context.read<Playback>();
    return Column(
      children: [
        for (final track in tracks)
          TrackTile(
            key: ValueKey(track.id),
            track: track,
            onTap: () => runWithMessage(context, () async {
              if (track.stream == null) {
                throw const ApiFailure('آدرس پخش این قطعه در دسترس نیست.');
              }
              await playback.select(track, tracks);
            }),
            onAdd: () => pickPlaylist(context, track),
            onRemove: remove == null ? null : () => remove!(track),
          ),
      ],
    );
  }
}

class LibraryView extends StatelessWidget {
  const LibraryView({super.key});

  @override
  Widget build(BuildContext context) => const DefaultTabController(
    length: 2,
    child: Column(
      children: [
        TabBar(
          tabs: [
            Tab(text: 'پلی‌لیست‌ها', icon: Icon(Icons.queue_music)),
            Tab(text: 'علاقه‌مندی‌ها', icon: Icon(Icons.favorite_border)),
          ],
        ),
        Expanded(
          child: TabBarView(children: [_PlaylistsTab(), _FavoritesTab()]),
        ),
      ],
    ),
  );
}

class _PlaylistsTab extends StatelessWidget {
  const _PlaylistsTab();

  @override
  Widget build(BuildContext context) {
    final feed = context.read<MusicLibrary>().playlists;
    final backend = context.read<Backend>();
    return RefreshIndicator(
      onRefresh: () => feed.load(reset: true),
      child: ListView(
        key: const PageStorageKey('playlists'),
        padding: const EdgeInsets.only(bottom: 12),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.tonalIcon(
                icon: const Icon(Icons.add),
                label: const Text('پلی‌لیست جدید'),
                onPressed: () async {
                  if (await _editPlaylist(context, backend) != null) {
                    await feed.load(reset: true);
                  }
                },
              ),
            ),
          ),
          ListenableBuilder(
            listenable: feed,
            builder: (context, _) => Column(
              children: [
                for (final playlist in feed.items)
                  _PlaylistTile(
                    playlist: playlist,
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => _PlaylistView(playlist.id),
                      ),
                    ),
                  ),
                FeedTail(
                  feed,
                  empty: feed.items.isEmpty,
                  emptyText: 'هنوز پلی‌لیستی نساخته‌اید.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FavoritesTab extends StatelessWidget {
  const _FavoritesTab();

  @override
  Widget build(BuildContext context) {
    final favorites = context.read<MusicLibrary>().favorites;
    return RefreshIndicator(
      onRefresh: () => favorites.feed.load(reset: true),
      child: ListView(
        key: const PageStorageKey('favorites'),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          ListenableBuilder(
            listenable: favorites,
            builder: (context, _) {
              final items = favorites.items;
              return Column(
                children: [
                  TracksList(items),
                  FeedTail(
                    favorites.feed,
                    empty: items.isEmpty,
                    emptyText: 'آهنگ‌های لایک‌شده اینجا نمایش داده می‌شوند.',
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PlaylistTile extends StatelessWidget {
  const _PlaylistTile({required this.playlist, required this.onTap});
  final Playlist playlist;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: raised,
        borderRadius: BorderRadius.circular(11),
      ),
      child: const Icon(Icons.queue_music, color: mint),
    ),
    title: Text(playlist.name, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text(
      [
        if (playlist.description.isNotEmpty) playlist.description,
        '${playlist.count} قطعه',
      ].join(' · '),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    trailing: const Icon(Icons.chevron_right, textDirection: TextDirection.rtl),
    onTap: onTap,
  );
}

class _PlaylistView extends StatefulWidget {
  const _PlaylistView(this.id);
  final int id;

  @override
  State<_PlaylistView> createState() => _PlaylistViewState();
}

class _PlaylistViewState extends State<_PlaylistView> {
  late Backend _backend;
  late Feed<Playlist> _libraryFeed;
  late Future<Playlist> _detail;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _backend = context.read<Backend>();
    _libraryFeed = context.read<MusicLibrary>().playlists;
    _detail = _backend.playlist(widget.id);
  }

  Future<void> _refresh() async {
    final detail = _backend.playlist(widget.id);
    setState(() => _detail = detail);
    try {
      await detail;
    } catch (_) {
      // FutureBuilder shows the failure and retry action.
    }
  }

  Future<void> _edit(Playlist playlist) async {
    if (await _editPlaylist(context, _backend, playlist) == null || !mounted) {
      return;
    }
    unawaited(_libraryFeed.load(reset: true));
    await _refresh();
  }

  Future<void> _delete(Playlist playlist) async {
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (context) => AlertDialog(
        title: const Text('حذف پلی‌لیست'),
        content: Text('پلی‌لیست «${playlist.name}» حذف شود؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _change(() async {
      await _backend.deletePlaylist(widget.id);
      if (!mounted) return;
      unawaited(_libraryFeed.load(reset: true));
      Navigator.of(context).pop();
    });
  }

  Future<void> _add() async {
    final track = await pickTrack(context);
    if (!mounted || track == null) return;
    await _change(() async {
      await _backend.addTrack(widget.id, track.id);
      if (!mounted) return;
      unawaited(_libraryFeed.load(reset: true));
      await _refresh();
    });
  }

  Future<void> _remove(Track track) async {
    await _change(() async {
      await _backend.removeTrack(widget.id, track.id);
      if (!mounted) return;
      unawaited(_libraryFeed.load(reset: true));
      await _refresh();
    });
  }

  Future<void> _change(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    await runWithMessage(context, action);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _detail,
    builder: (context, snapshot) {
      final playlist = snapshot.data;
      return Scaffold(
        appBar: AppBar(
          title: Text(playlist?.name ?? 'پلی‌لیست'),
          actions: [
            if (playlist != null)
              PopupMenuButton<String>(
                tooltip: 'مدیریت پلی‌لیست',
                enabled: !_busy,
                onSelected: (action) =>
                    action == 'edit' ? _edit(playlist) : _delete(playlist),
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'edit',
                    child: Text('ویرایش نام و توضیحات'),
                  ),
                  PopupMenuItem(value: 'delete', child: Text('حذف پلی‌لیست')),
                ],
              ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              if (snapshot.connectionState == ConnectionState.waiting ||
                  snapshot.hasError ||
                  playlist == null)
                FeedStatus(
                  loading: snapshot.connectionState == ConnectionState.waiting,
                  error: snapshot.error,
                  empty: playlist == null,
                  onRetry: _refresh,
                )
              else ...[
                if (playlist.description.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: Text(
                      playlist.description,
                      style: const TextStyle(color: muted),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton.tonalIcon(
                      onPressed: _busy ? null : _add,
                      icon: const Icon(Icons.add),
                      label: const Text('افزودن قطعه'),
                    ),
                  ),
                ),
                if (_busy) const LinearProgressIndicator(),
                TracksList(playlist.tracks, remove: _remove),
                if (playlist.tracks.isEmpty)
                  const MessagePanel(
                    icon: Icons.queue_music,
                    title: 'این پلی‌لیست هنوز قطعه‌ای ندارد.',
                  ),
              ],
            ],
          ),
        ),
        bottomNavigationBar: const SafeArea(top: false, child: MiniPlayer()),
      );
    },
  );
}

Future<Playlist?> _editPlaylist(
  BuildContext context,
  Backend backend, [
  Playlist? playlist,
]) => showDialog<Playlist>(
  context: context,
  useRootNavigator: false,
  builder: (_) => _PlaylistEditor(backend, playlist),
);

class _PlaylistEditor extends StatefulWidget {
  const _PlaylistEditor(this.backend, this.playlist);
  final Backend backend;
  final Playlist? playlist;

  @override
  State<_PlaylistEditor> createState() => _PlaylistEditorState();
}

class _PlaylistEditorState extends State<_PlaylistEditor> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  final _form = GlobalKey<FormState>();
  bool _saving = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.playlist?.name);
    _description = TextEditingController(text: widget.playlist?.description);
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final result = await widget.backend.savePlaylist(
        id: widget.playlist?.id,
        name: _name.text.trim(),
        description: _description.text.trim(),
      );
      if (mounted) Navigator.pop(context, result);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(
        widget.playlist == null ? 'پلی‌لیست جدید' : 'ویرایش پلی‌لیست',
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                enabled: !_saving,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'نام'),
                validator: (value) => (value?.trim().isEmpty ?? true)
                    ? 'نام را وارد کنید.'
                    : null,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _description,
                enabled: !_saving,
                decoration: const InputDecoration(labelText: 'توضیحات'),
                maxLines: 3,
              ),
              if (_error case final Object error)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    errorMessage(error),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('انصراف'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'در حال ذخیره…' : 'ذخیره'),
        ),
      ],
    ),
  );
}

Future<void> pickPlaylist(BuildContext context, Track track) async {
  final feed = context.read<MusicLibrary>().playlists;
  final backend = context.read<Backend>();
  final choice = await showModalBottomSheet<Playlist>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (sheetContext) => ListenableBuilder(
      listenable: feed,
      builder: (context, _) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          const SectionHeading(title: 'افزودن به پلی‌لیست'),
          ListTile(
            leading: const Icon(Icons.add),
            title: const Text('پلی‌لیست جدید'),
            onTap: () async {
              final playlist = await _editPlaylist(sheetContext, backend);
              if (!sheetContext.mounted || playlist == null) return;
              Navigator.pop(sheetContext, playlist);
            },
          ),
          for (final playlist in feed.items)
            _PlaylistTile(
              playlist: playlist,
              onTap: () => Navigator.pop(sheetContext, playlist),
            ),
          FeedTail(
            feed,
            empty: feed.items.isEmpty,
            emptyText: 'هنوز پلی‌لیستی نساخته‌اید.',
          ),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  await runWithMessage(context, () async {
    try {
      await backend.addTrack(choice.id, track.id);
      if (context.mounted) {
        showMessage(context, 'قطعه به «${choice.name}» اضافه شد.');
      }
    } finally {
      if (context.mounted) unawaited(feed.load(reset: true));
    }
  });
}
