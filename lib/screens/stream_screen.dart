import 'package:flutter/material.dart';

import '../jkc.dart';
import '../oshi.dart';
import '../theme.dart';
import 'live_screen.dart';
import 'player_screen.dart';
import 'widgets.dart';

/// Siaran IDN Live (endpoint terpisah dari now_live JKT48).
Future<List<Map<String, dynamic>>> loadIdnLives() async =>
    asList(await Jkc.get('/api/idn_lives'), ['lives', 'idn_lives']);

/// IDN Live Plus (show GOLD): jadwal + live. Dipakai tab SHOW, bukan tab Stream member.
Future<List<Map<String, dynamic>>> loadGold() async =>
    asList(await Jkc.get('/api/idnplus', {'n': '20'}), ['idnplus', 'shows', 'lives']);

/// Slug/ID sesi IDN Live Plus, dipakai untuk meminta detail (stream_url).
String? goldSlug(Map it) {
  final s = pick(it, ['slug', 'show_slug', 'showId', 'show_id', 'gs_id', 'id']);
  final v = s?.toString().trim();
  return (v == null || v.isEmpty) ? null : v;
}

/// URL stream sebuah siaran member. Hanya memakai URL yang diberikan API
/// (sebelumnya jatuh ke playlist GOLD memakai 'id' sembarang, sehingga item
/// JKT48/IDN tanpa stream mencoba memutar URL yang salah).
Future<String?> resolveStream(Map<String, dynamic> it) async => bestStream(it);

/// Siaran live MEMBER: JKT48 + IDN Live. Show (IDN Live Plus/GOLD) ada di tab Show.
/// `failed` = jumlah sumber yang gagal dimuat (untuk membedakan "kosong" vs "error").
Future<(List<Map<String, dynamic>>, int)> loadStreamsDetailed() async {
  final r = await Future.wait([
    loadLives().then<Object>((v) => v).catchError((_) => const _Failed()),
    loadIdnLives().then<Object>((v) => v).catchError((_) => const _Failed()),
  ]);
  const platforms = ['JKT48', 'IDN'];
  final all = <Map<String, dynamic>>[];
  var failed = 0;
  for (var i = 0; i < r.length; i++) {
    final v = r[i];
    if (v is _Failed) {
      failed++;
      continue;
    }
    for (final e in (v as List)) {
      all.add({...Map<String, dynamic>.from(e as Map), '_platform': platforms[i]});
    }
  }
  // Oshi tampil paling atas, sisanya tetap.
  return (oshiFirst(all, (it) => liveName(it)), failed);
}

Future<List<Map<String, dynamic>>> loadStreams() async => (await loadStreamsDetailed()).$1;

class _Failed {
  const _Failed();
}

/// Tab Stream: siaran live member (JKT48 + IDN Live), siap diputar di aplikasi.
class StreamScreen extends StatefulWidget {
  const StreamScreen({super.key});
  @override
  State<StreamScreen> createState() => _StreamScreenState();
}

class _StreamScreenState extends State<StreamScreen> {
  late Future<(List<Map<String, dynamic>>, int)> _f = loadStreamsDetailed();
  String _filter = 'semua';

  static const _filters = [
    ('semua', 'Semua'),
    ('JKT48', 'JKT48'),
    ('IDN', 'IDN Live'),
  ];

  String get _filterLabel =>
      _filters.firstWhere((f) => f.$1 == _filter, orElse: () => ('semua', 'Semua')).$2;

  Future<void> _refresh() async {
    setState(() => _f = loadStreamsDetailed());
    try {
      await _f;
    } catch (_) {}
  }

  /// Buka pemutar untuk siaran member.
  Future<void> _open(Map<String, dynamic> it, String name) async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    String? url;
    try {
      url = await resolveStream(it);
    } catch (_) {}
    if (!mounted) return;
    if (url != null) {
      final target = url;
      nav.push(MaterialPageRoute(builder: (_) => PlayerScreen(url: target, title: name)));
      return;
    }
    if (urlOf(pick(it, ['url', 'link', 'youtube_url', 'watch_url'])) != null) {
      openStream(context, it, name);
      return;
    }
    messenger.showSnackBar(const SnackBar(content: Text('Stream belum tersedia untuk sesi ini.')));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
        child: Text('STREAM MEMBER',
            style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.5)),
      ),
      SizedBox(
        height: 48,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          children: [
            for (final f in _filters)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(f.$2),
                  selected: _filter == f.$1,
                  onSelected: (_) => setState(() => _filter = f.$1),
                ),
              ),
          ],
        ),
      ),
      Expanded(
        child: FutureBuilder<(List<Map<String, dynamic>>, int)>(
          future: _f,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const SkeletonList();
            if (snap.hasError) {
              return ErrorState(
                  onRetry: _refresh, text: 'Tidak bisa memuat siaran. Cek kuota API atau koneksi.');
            }
            final (all, failed) = snap.data!;
            var items = all;
            if (_filter != 'semua') {
              items = all.where((it) => it['_platform'] == _filter).toList();
            }
            // Semua sumber gagal: jangan bilang "tidak ada siaran", itu menyesatkan.
            if (failed == 2 && all.isEmpty) {
              return ErrorState(
                  onRetry: _refresh,
                  text: 'Tidak bisa memuat siaran.\nCek koneksi atau kuota API key.');
            }
            if (items.isEmpty) {
              return EmptyState(
                text: _filter == 'semua'
                    ? 'Belum ada member yang sedang live.\nKamu akan dapat notifikasi begitu ada yang mulai.'
                    : 'Tidak ada siaran $_filterLabel saat ini.',
                icon: Icons.podcasts_rounded,
              );
            }
            return RefreshIndicator(
              color: C.red,
              onRefresh: _refresh,
              child: ListView.builder(
                itemCount: items.length,
                itemBuilder: (_, i) => Entrance(index: i, child: _card(context, items[i])),
              ),
            );
          },
        ),
      ),
    ]);
  }

  Widget _card(BuildContext context, Map<String, dynamic> it) {
    final name = liveName(it);
    final img = liveImage(it);
    final when = liveWhen(it);
    final platform = '${it['_platform'] ?? ''}';
    final title = '${it['title'] ?? ''}';
    final viewers = pick(it, ['viewer_count', 'viewers']);
    final sub = [
      if (title.isNotEmpty && title != name) title,
      if (viewers != null) '$viewers penonton',
      if (when != null) timeAgo(when),
    ].join(' · ');
    final playable = bestStream(it) != null;
    return GlassCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.all(12),
      radius: 20,
      onTap: () => _open(it, name),
      child: Row(children: [
        Stack(children: [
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
          Positioned(
            left: 4,
            top: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: C.red.withAlpha(230), borderRadius: BorderRadius.circular(8)),
              child: Text(platform,
                  style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
            ),
          ),
        ]),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 8, height: 8, decoration: const BoxDecoration(color: C.red, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              const Text('LIVE',
                  style: TextStyle(color: C.red, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1)),
            ]),
            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            if (sub.isNotEmpty)
              Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: C.text2, fontSize: 12)),
          ]),
        ),
        Icon(playable ? Icons.play_circle_fill_rounded : Icons.open_in_new_rounded, color: C.red, size: 30),
      ]),
    );
  }

  Widget _ph(String name) => Container(
        color: C.pinkSoft,
        alignment: Alignment.center,
        child: Text(name.isEmpty ? '?' : name[0],
            style: const TextStyle(color: C.accent, fontSize: 26, fontWeight: FontWeight.w800)),
      );
}
