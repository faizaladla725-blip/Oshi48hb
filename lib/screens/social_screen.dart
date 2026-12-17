import 'package:flutter/material.dart';
import '../oshi.dart';
import '../theme.dart';
import 'package:url_launcher/url_launcher.dart';

import '../download.dart';
import '../jkc.dart';
import 'photo_viewer.dart';
import 'widgets.dart';

class SocialScreen extends StatelessWidget {
  const SocialScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Column(children: [
        const TabBar(tabs: [
          Tab(text: 'X'),
          Tab(text: 'Instagram'),
          Tab(text: 'TikTok'),
        ]),
        const Expanded(
          child: TabBarView(children: [
            _Feed(path: '/api/x/tweets', keys: ['tweets'], canDownload: true),
            _Feed(path: '/api/instagram/posts', keys: ['posts'], canDownload: true),
            _Feed(path: '/api/tiktok/posts', keys: ['posts'], canDownload: false),
          ]),
        ),
      ]),
    );
  }
}

class _Feed extends StatefulWidget {
  final String path;
  final List<String> keys;
  final bool canDownload;
  const _Feed({required this.path, required this.keys, required this.canDownload});
  @override
  State<_Feed> createState() => _FeedState();
}

class _FeedState extends State<_Feed> with AutomaticKeepAliveClientMixin {
  late Future<List<Map<String, dynamic>>> _f = _load();
  @override
  bool get wantKeepAlive => true;

  Future<List<Map<String, dynamic>>> _load() async =>
      asList(await Jkc.get(widget.path, {'limit': '20'}), widget.keys);

  Future<void> _refresh() async {
    setState(() => _f = _load());
    try {
      await _f;
    } catch (_) {}
  }

  /// Semua URL foto di sebuah posting (cover, galeri, item carousel).
  List<String> _images(Map<String, dynamic> p) {
    final out = <String>[];
    void add(String? u) {
      if (u != null && !out.contains(u)) out.add(u);
    }

    void addItem(dynamic it) {
      if (it is Map) {
        final type = '${it['type'] ?? ''}'.toLowerCase();
        if (type.contains('video') || type.contains('animated')) {
          add(urlOf(it['thumbnail']) ?? urlOf(it['preview_image_url']));
        } else {
          add(urlOf(it['image']) ?? urlOf(it['photo']) ?? urlOf(it['url']) ?? urlOf(it['thumbnail']));
        }
      } else {
        add(urlOf(it));
      }
    }

    final m = p['media'];
    if (m is Map) {
      final imgs = m['images'];
      if (imgs is List) imgs.forEach(addItem);
      final items = m['items'];
      if (items is List) items.forEach(addItem);
      if (out.isEmpty) add(urlOf(m['thumbnail']));
    } else if (m is List) {
      m.forEach(addItem);
    }
    if (out.isEmpty) add(urlOf(p['image']) ?? urlOf(p['thumbnail']));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _f,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SkeletonList();
        }
        if (snap.hasError) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Tidak bisa memuat. Cek kuota API atau koneksi.'),
              const SizedBox(height: 8),
              FilledButton.tonal(onPressed: _refresh, child: const Text('Coba lagi')),
            ]),
          );
        }
        final posts = oshiFirst(snap.data!, (p) => '${p['member'] is Map ? (p['member']['name'] ?? '') : (p['member'] ?? '')}');
        if (posts.isEmpty) return const Center(child: Text('Belum ada posting.'));
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView.builder(
            padding: const EdgeInsets.only(top: 6, bottom: 8),
            itemCount: posts.length,
            itemBuilder: (_, i) => Entrance(index: i, child: Builder(builder: (_) {
              final p = posts[i];
              final member = p['member'] is Map ? (p['member']['name'] ?? '') : (p['member'] ?? '');
              final imgs = _images(p);
              final url = urlOf(p['url']);
              final date = parseDate(p['created_at']);
              return Card(
                elevation: 0,
                color: cs.surfaceContainerLow,
                margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                clipBehavior: Clip.antiAlias,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (imgs.isNotEmpty)
                    GestureDetector(
                      onTap: () => Navigator.push(
                          context, MaterialPageRoute(builder: (_) => PhotoViewerScreen(urls: imgs))),
                      child: Stack(children: [
                        Image.network(imgs.first,
                            height: 260,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const SizedBox(height: 60)),
                        if (imgs.length > 1)
                          Positioned(
                            right: 10,
                            top: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                  color: Colors.black54, borderRadius: BorderRadius.circular(12)),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                const Icon(Icons.collections_rounded, size: 14, color: Colors.white),
                                const SizedBox(width: 4),
                                Text('${imgs.length}',
                                    style: const TextStyle(color: Colors.white, fontSize: 12)),
                              ]),
                            ),
                          ),
                      ]),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('$member', style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      if (date != null) Text(wibLengkap(date), style: t.labelSmall),
                      const SizedBox(height: 6),
                      Text('${p['text'] ?? ''}', maxLines: 5, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                    child: Row(children: [
                      if (widget.canDownload && imgs.isNotEmpty)
                        TextButton.icon(
                          onPressed: () => downloadImages(context, imgs),
                          icon: const Icon(Icons.download_rounded, size: 20),
                          label: Text(imgs.length > 1 ? 'Unduh ${imgs.length} foto' : 'Unduh foto'),
                        ),
                      const Spacer(),
                      if (url != null)
                        TextButton.icon(
                          onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                          icon: const Icon(Icons.open_in_new_rounded, size: 18),
                          label: const Text('Buka'),
                        ),
                    ]),
                  ),
                ]),
              );
            })),
          ),
        );
      },
    );
  }
}
