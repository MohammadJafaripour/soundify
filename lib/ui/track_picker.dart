import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/backend.dart';
import '../data/models.dart';
import '../state/library.dart';
import 'common.dart';

Future<Track?> pickTrack(BuildContext context) {
  final backend = context.read<Backend>();
  return showModalBottomSheet<Track>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _TrackPicker(backend),
  );
}

class _TrackPicker extends StatefulWidget {
  const _TrackPicker(this.backend);
  final Backend backend;

  @override
  State<_TrackPicker> createState() => _TrackPickerState();
}

class _TrackPickerState extends State<_TrackPicker> {
  late final TrackSearch _search;

  @override
  void initState() {
    super.initState();
    _search = TrackSearch(
      (query, page) => widget.backend.tracks(page, query: query),
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: FractionallySizedBox(
      heightFactor: .9,
      child: Column(
        children: [
          const SectionHeading(title: 'افزودن قطعه'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              autofocus: true,
              onChanged: _search.change,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'نام قطعه یا خواننده',
              ),
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: Listenable.merge([_search, _search.feed]),
              builder: (context, _) {
                final feed = _search.feed;
                return ListView.builder(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: feed.items.length + 1,
                  itemBuilder: (context, index) {
                    if (index < feed.items.length) {
                      final track = feed.items[index];
                      return ListTile(
                        leading: CoverArt(uri: track.cover, size: 42),
                        title: Text(track.title),
                        subtitle: Text(track.artist),
                        trailing: const Icon(Icons.add),
                        onTap: () => Navigator.pop(context, track),
                      );
                    }
                    if (_search.query.isEmpty) {
                      return const MessagePanel(
                        icon: Icons.manage_search,
                        title: 'نام قطعه یا خواننده را وارد کنید.',
                      );
                    }
                    if (_search.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(22),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    return FeedTail(
                      feed,
                      empty: feed.items.isEmpty,
                      emptyText: 'قطعه‌ای برای این جست‌وجو پیدا نشد.',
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
