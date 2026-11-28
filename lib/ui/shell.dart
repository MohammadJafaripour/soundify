import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/backend.dart';
import '../data/models.dart';
import '../state/auth.dart';
import '../state/library.dart';
import '../state/player.dart';
import 'collection.dart';
import 'common.dart';
import 'player_view.dart';

class MusicShell extends StatefulWidget {
  const MusicShell({super.key});

  @override
  State<MusicShell> createState() => _MusicShellState();
}

class _MusicShellState extends State<MusicShell> {
  int _page = 0;

  @override
  void initState() {
    super.initState();
    final library = context.read<MusicLibrary>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(library.recent.load());
      unawaited(library.featured.load());
      unawaited(library.favorites.feed.load());
      unawaited(library.playlists.load());
    });
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['Soundify', 'جست‌وجو', 'کتابخانه', 'حساب کاربری'];
    return Scaffold(
      appBar: AppBar(
        title: _page == 0
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BrandMark(size: 35),
                  const SizedBox(width: 10),
                  Text(
                    titles[_page],
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              )
            : Text(titles[_page]),
      ),
      body: IndexedStack(
        index: _page,
        children: const [
          _HomeView(),
          _SearchView(),
          LibraryView(),
          _ProfileView(),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayer(),
          NavigationBar(
            selectedIndex: _page,
            onDestinationSelected: (page) => setState(() => _page = page),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'خانه',
              ),
              NavigationDestination(icon: Icon(Icons.search), label: 'جست‌وجو'),
              NavigationDestination(
                icon: Icon(Icons.library_music_outlined),
                selectedIcon: Icon(Icons.library_music),
                label: 'کتابخانه',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'حساب',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HomeView extends StatelessWidget {
  const _HomeView();

  @override
  Widget build(BuildContext context) {
    final library = context.read<MusicLibrary>();
    final playback = context.read<Playback>();
    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          library.featured.load(reset: true),
          library.recent.load(reset: true),
        ]);
      },
      child: ListView(
        key: const PageStorageKey('catalog'),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SectionHeading(
            title: 'منتخب‌ها',
            trailing: ListenableBuilder(
              listenable: library.featured,
              builder: (context, _) => library.featured.hasNext
                  ? TextButton(
                      onPressed: library.featured.loading
                          ? null
                          : library.featured.load,
                      child: const Text('قطعه‌های بیشتر'),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
          ListenableBuilder(
            listenable: library.featured,
            builder: (context, _) {
              final feed = library.featured;
              if (feed.items.isEmpty) {
                return FeedStatus(
                  loading: feed.loading,
                  error: feed.error,
                  empty: feed.loaded,
                  onRetry: feed.retry,
                  emptyText: 'هنوز قطعه‌ای در منتخب‌ها نیست.',
                );
              }
              return Column(
                children: [
                  SizedBox(
                    height: 215 + MediaQuery.textScalerOf(context).scale(44),
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: feed.items.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final track = feed.items[index];
                        return _FeaturedCard(
                          track: track,
                          onPlay: () => playback.select(track, feed.items),
                        );
                      },
                    ),
                  ),
                  FeedStatus(
                    loading: feed.loading,
                    error: feed.error,
                    empty: false,
                    onRetry: feed.retry,
                  ),
                ],
              );
            },
          ),
          const SectionHeading(title: 'بر اساس خواننده'),
          ListenableBuilder(
            listenable: library.recent,
            builder: (context, _) {
              final artists = library.recent.items
                  .map((track) => track.artist)
                  .where((artist) => artist.isNotEmpty)
                  .toSet();
              if (artists.isEmpty) {
                return FeedStatus(
                  loading: library.recent.loading,
                  error: library.recent.error,
                  empty: library.recent.loaded,
                  onRetry: library.recent.retry,
                  emptyText: 'خواننده‌ای پیدا نشد.',
                );
              }
              return SizedBox(
                height: 48,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: artists.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final artist = artists.elementAt(index);
                    return ActionChip(
                      label: Text(artist),
                      avatar: const Icon(Icons.person_outline, size: 17),
                      onPressed: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(builder: (_) => _ArtistView(artist)),
                      ),
                    );
                  },
                ),
              );
            },
          ),
          const SectionHeading(title: 'تازه‌ها'),
          TrackResults(library.recent, emptyText: 'کاتالوگ هنوز خالی است.'),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({required this.track, required this.onPlay});

  final Track track;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 156,
    child: Material(
      color: panel,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPlay,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              alignment: AlignmentDirectional.bottomEnd,
              children: [
                CoverArt(uri: track.cover, size: 156, radius: 0),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      color: mint,
                      shape: BoxShape.circle,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(7),
                      child: Icon(
                        Icons.play_arrow_rounded,
                        size: 22,
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 7, 9, 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    [
                      track.artist,
                      track.album,
                    ].where((value) => value.isNotEmpty).join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: muted),
                  ),
                  Row(
                    children: [
                      Text(
                        clockText(track.duration),
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(color: muted, fontSize: 11),
                      ),
                      const Spacer(),
                      SizedBox(height: 42, child: FavoriteButton(track)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ArtistView extends StatefulWidget {
  const _ArtistView(this.artist);
  final String artist;

  @override
  State<_ArtistView> createState() => _ArtistViewState();
}

class _ArtistViewState extends State<_ArtistView> {
  late final Feed<Track> _feed;

  @override
  void initState() {
    super.initState();
    final backend = context.read<Backend>();
    _feed = Feed((page) => backend.tracks(page, artist: widget.artist))..load();
  }

  @override
  void dispose() {
    _feed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.artist)),
    body: RefreshIndicator(
      onRefresh: () => _feed.load(reset: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [TrackResults(_feed)],
      ),
    ),
    bottomNavigationBar: const SafeArea(top: false, child: MiniPlayer()),
  );
}

class _SearchView extends StatelessWidget {
  const _SearchView();

  @override
  Widget build(BuildContext context) {
    final search = context.read<MusicLibrary>().search;
    return ListView(
      key: const PageStorageKey('search'),
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            onChanged: search.change,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              labelText: 'نام قطعه یا خواننده',
            ),
          ),
        ),
        ListenableBuilder(
          listenable: search,
          builder: (context, _) {
            if (search.query.isEmpty) {
              return const MessagePanel(
                icon: Icons.manage_search,
                title: 'برای شروع، نام قطعه یا خواننده را وارد کنید.',
              );
            }
            if (search.waiting) {
              return const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            return TrackResults(
              search.feed,
              emptyText: 'قطعه‌ای برای این جست‌وجو پیدا نشد.',
            );
          },
        ),
      ],
    );
  }
}

class _ProfileView extends StatefulWidget {
  const _ProfileView();

  @override
  State<_ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<_ProfileView> {
  late Future<Profile> _profile;
  late Future<DeviceStatus> _device;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _profile = context.read<Backend>().profile();
    _device = DeviceStatus.read();
  }

  Future<void> _setBiometrics(bool enabled) async {
    setState(() => _busy = true);
    final auth = context.read<AuthState>();
    await runWithMessage(context, () => auth.enableBiometric(enabled));
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    return ListView(
      key: const PageStorageKey('profile'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 25),
      children: [
        Card(
          child: FutureBuilder(
            future: _profile,
            builder: (context, snapshot) {
              final profile = snapshot.data;
              if (profile == null) {
                return FeedStatus(
                  loading: snapshot.connectionState == ConnectionState.waiting,
                  error: snapshot.error,
                  empty: !snapshot.hasError,
                  onRetry: () => setState(
                    () => _profile = context.read<Backend>().profile(),
                  ),
                );
              }
              final name = profile.displayName?.trim();
              return ListTile(
                contentPadding: const EdgeInsets.all(15),
                leading: profile.avatar == null
                    ? const CircleAvatar(
                        backgroundColor: raised,
                        child: Icon(Icons.person_outline, color: mint),
                      )
                    : CoverArt(uri: profile.avatar, size: 50),
                title: Text(
                  name == null || name.isEmpty ? profile.username : name,
                ),
                subtitle: Text(
                  profile.email,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.right,
                ),
              );
            },
          ),
        ),
        const SectionHeading(title: 'تنظیمات امنیتی'),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.fingerprint),
                title: const Text('ورود بیومتریک'),
                subtitle: const Text('باز کردن نشست با اثر انگشت یا چهره'),
                value: auth.biometricEnabled,
                onChanged: _busy ? null : _setBiometrics,
              ),
              const Divider(height: 1, indent: 18, endIndent: 18),
              FutureBuilder(
                future: _device,
                builder: (context, snapshot) {
                  final status = snapshot.data;
                  if (status == null) {
                    return FeedStatus(
                      loading:
                          snapshot.connectionState == ConnectionState.waiting,
                      error: snapshot.error,
                      empty: false,
                      onRetry: () =>
                          setState(() => _device = DeviceStatus.read()),
                    );
                  }
                  return Column(
                    children: [
                      ListTile(
                        leading: Icon(
                          status.emulator
                              ? Icons.computer
                              : Icons.phone_android,
                        ),
                        title: const Text('نوع دستگاه'),
                        subtitle: Text(
                          status.emulator
                              ? 'شبیه‌ساز اندروید'
                              : 'گوشی اندرویدی',
                        ),
                      ),
                      ListTile(
                        leading: Icon(
                          status.rootSignals
                              ? Icons.warning_amber
                              : Icons.shield_outlined,
                        ),
                        title: const Text('بررسی Root'),
                        subtitle: Text(
                          status.rootSignals
                              ? 'نشانه‌هایی از Root پیدا شد.'
                              : 'نشانه‌ای از Root پیدا نشد.',
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => runWithMessage(context, auth.signOut),
          icon: const Icon(Icons.logout),
          label: const Text('خروج از حساب'),
        ),
      ],
    );
  }
}
