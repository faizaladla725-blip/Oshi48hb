import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../jkc.dart';
import '../oshi.dart';
import '../theme.dart';
import 'player_screen.dart';
import 'widgets.dart';

Future<List<Map<String, dynamic>>> loadLives() async =>
    asList(await Jkc.get('/api/now_live', {'group': 'jkt48'}), ['lives']);

Future<List<Map<String, dynamic>>> loadRecents() async =>
    asList(await Jkc.get('/api/recent', {'page': '1', 'perpage': '20'}), ['recents']);

String liveName(Map it) {
  final m = it['member'];
  final raw = pick(it, ['creator_name', 'name', 'member_name', 'nama']) ??
      (m is Map ? pick(m, ['name', 'nickname']) : null) ??
      pick(it, ['title', 'username']) ??
      'Live';
  return cleanName('$raw');
}

String? liveImage(Map it) {
  final m = it['member'];
  return urlOf(pick(it, ['thumbnail_url', 'img', 'image_url', 'image', 'img_alt', 'photo', 'thumbnail'])) ??
      (m is Map ? urlOf(pick(m, ['img', 'image_url', 'image', 'img_alt', 'photo'])) : null);
}

DateTime? liveWhen(Map it) {
  final d = pick(it, ['started_at', 'created_at', 'date']);
  if (d != null) return parseDate(d);
  final info = it['live_info'];
  if (info is Map) {
    final dd = info['date'];
    if (dd is Map) return parseDate(pick(dd, ['start', 'from', 'begin', 'started_at']));
    return parseDate(dd);
  }
  return null;
}

void openStream(BuildContext context, Map<String, dynamic> it, String title) {
  final stream = bestStream(it);
  if (stream != null) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerScreen(url: stream, title: title)));
    return;
  }
  final web = urlOf(pick(it, ['url', 'link', 'youtube_url', 'watch_url']));
  if (web != null) {
    launchUrl(Uri.parse(web), mode: LaunchMode.externalApplication);
    return;
  }
  ScaffoldMessenger.of(context)
      .showSnackBar(const SnackBar(content: Text('Stream belum tersedia untuk sesi ini.')));
}

class LiveScreen extends StatelessWidget {
  const LiveScreen({super.key});
  @override
  Widget build(BuildContext context) => const LiveList(
        title: 'Live',
        loader: loadLives,
        empty: 'Belum ada member yang sedang live.\nKamu akan dapat notifikasi begitu ada yang mulai.',
        oshiSort: true,
      );
}

class RecentScreen extends StatelessWidget {
  const RecentScreen({super.key});
  @override
  Widget build(BuildContext context) =>
      const LiveList(title: 'Recent', loader: loadRecents, empty: 'Belum ada replay.', recent: true);
}

class LiveList extends StatefulWidget {
  final String title;
  final Future<List<Map<String, dynamic>>> Function() loader;
  final String empty;
  final bool recent;
  final bool oshiSort;
  const LiveList({
    super.key,
    required this.title,
    required this.loader,
    required this.empty,
    this.recent = false,
    this.oshiSort = false,
  });
  @override
  State<LiveList> createState() => _LiveListState();
}

class _LiveListState extends State<LiveList> {
  late Future<List<Map<String, dynamic>>> _f = widget.loader();

  Future<void> _refresh() async {
    setState(() => _f = widget.loader());
    try {
      await _f;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
        child: Text(widget.title.toUpperCase(),
            style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.5)),
      ),
      Expanded(
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _f,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const SkeletonList();
            if (snap.hasError) return ErrorState(onRetry: _refresh, text: 'Tidak bisa memuat. Cek kuota API atau koneksi.');
            var items = snap.data!;
            if (widget.oshiSort) items = oshiFirst(items, (it) => liveName(it));
            if (items.isEmpty) return EmptyState(text: widget.empty, icon: Icons.live_tv_rounded);
            return RefreshIndicator(
              color: C.red,
              onRefresh: _refresh,
              child: ListView.builder(
                itemCount: items.length,
                itemBuilder: (_, i) => Entrance(
                  index: i,
                  child: Builder(builder: (_) {
                    final it = items[i];
                    final name = liveName(it);
                    final img = liveImage(it);
                    final type = '${pick(it, ['type', 'source', 'platform']) ?? ''}'.toUpperCase();
                    final when = liveWhen(it);
                    final title = '${it['title'] ?? ''}';
                    final viewers = pick(it, ['viewer_count', 'viewers']);
                    final sub = [
                      if (type.isNotEmpty) type,
                      if (title.isNotEmpty && title != name) title,
                      if (viewers != null) '$viewers penonton',
                      if (widget.recent && when != null) timeAgo(when),
                    ].join(' · ');
                    final playable = bestStream(it) != null;
                    return GlassCard(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      padding: const EdgeInsets.all(12),
                      radius: 20,
                      onTap: () => openStream(context, it, name),
                      child: Row(children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: SizedBox(
                            width: 72,
                            height: 72,
                            child: img != null
                                ? Image.network(img, fit: BoxFit.cover, cacheWidth: 220,
                                    errorBuilder: (_, __, ___) => _ph(name))
                                : _ph(name),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            if (!widget.recent)
                              Row(children: [
                                Container(width: 8, height: 8, decoration: const BoxDecoration(color: C.red, shape: BoxShape.circle)),
                                const SizedBox(width: 6),
                                const Text('LIVE', style: TextStyle(color: C.red, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1)),
                              ]),
                            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                            Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text2, fontSize: 12)),
                          ]),
                        ),
                        Icon(playable ? Icons.play_circle_fill_rounded : Icons.open_in_new_rounded, color: C.red, size: 30),
                      ]),
                    );
                  }),
                ),
              ),
            );
          },
        ),
      ),
    ]);
  }

  Widget _ph(String name) => Container(
        color: C.pinkSoft,
        alignment: Alignment.center,
        child: Text(name.isEmpty ? '?' : name[0], style: const TextStyle(color: C.accent, fontSize: 26, fontWeight: FontWeight.w800)),
      );
}
