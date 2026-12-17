import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../jkc.dart';
import '../models.dart';
import '../repository.dart';
import '../theme.dart';
import 'widgets.dart';

/// Kartu berita (dipakai di Home dan daftar berita).
class NewsCard extends StatelessWidget {
  final NewsItem item;
  final VoidCallback onTap;
  final int index;
  const NewsCard({super.key, required this.item, required this.onTap, this.index = 0});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Entrance(
      index: index,
      child: GlassCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.all(12),
      radius: 20,
      onTap: onTap,
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 72,
            height: 72,
            child: item.gambarUrl != null
                ? Image.network(item.gambarUrl!,
                    fit: BoxFit.cover, cacheWidth: 220, errorBuilder: (_, __, ___) => _fallback())
                : _fallback(),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.judul, maxLines: 3, overflow: TextOverflow.ellipsis, style: t.titleSmall),
            const SizedBox(height: 4),
            Text('${item.sumber} · ${wibTgl(item.tanggal)}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall?.copyWith(color: C.text2)),
          ]),
        ),
      ]),
    ));
  }

  Widget _fallback() => Container(
        color: C.red.withAlpha(50),
        child: const Icon(Icons.newspaper_rounded, color: C.accent),
      );
}

void openNews(BuildContext context, NewsItem n) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => NewsDetailScreen(item: n)));
}

class NewsListScreen extends StatefulWidget {
  final Repository repo;
  const NewsListScreen({super.key, required this.repo});
  @override
  State<NewsListScreen> createState() => _NewsListScreenState();
}

class _NewsListScreenState extends State<NewsListScreen> {
  late Future<Loaded<List<NewsItem>>> _f = widget.repo.news();

  Future<void> _refresh() async {
    setState(() => _f = widget.repo.news());
    try {
      await _f;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(title: const Text('Berita')),
      body: AppBackground(
        child: SafeArea(
          child: LoadedView<NewsItem>(
            future: _f,
            onRetry: _refresh,
            emptyText: 'Belum ada berita.',
            builder: (c, l) => RefreshIndicator(
              color: C.red,
              onRefresh: _refresh,
              child: ListView(padding: const EdgeInsets.only(top: 8, bottom: 16), children: [
                FreshnessBar(fromCache: l.fromCache, updatedAt: l.updatedAt),
                for (final e in l.data.indexed) NewsCard(index: e.$1, item: e.$2, onTap: () => openNews(context, e.$2)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class NewsDetailScreen extends StatefulWidget {
  final NewsItem item;
  const NewsDetailScreen({super.key, required this.item});
  @override
  State<NewsDetailScreen> createState() => _NewsDetailScreenState();
}

class _NewsDetailScreenState extends State<NewsDetailScreen> {
  String? _content;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _content = widget.item.konten == null ? null : htmlToText(widget.item.konten!);
    _load();
  }

  Future<void> _load() async {
    try {
      final key = widget.item.slug ?? widget.item.id;
      final d = await Jkc.get('/api/news/${Uri.encodeComponent(key)}');
      Map? m = d is Map ? d : null;
      for (final k in ['news', 'data', 'result', 'article']) {
        if (m != null && m[k] is Map) {
          m = m[k] as Map;
          break;
        }
      }
      final c = m == null ? null : pick(m, ['content', 'body', 'isi', 'text', 'description', 'html']);
      if (c != null) {
        final text = htmlToText('$c');
        if (text.isNotEmpty && mounted) setState(() => _content = text);
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.item;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(title: const Text('Detail berita')),
      body: AppBackground(
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            if (n.gambarUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: Image.network(n.gambarUrl!,
                    width: double.infinity,
                    height: 220,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
            const SizedBox(height: 16),
            Text(n.judul, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800, height: 1.3)),
            const SizedBox(height: 8),
            Row(children: [
              const Icon(Icons.public_rounded, size: 16, color: C.accent),
              const SizedBox(width: 6),
              Flexible(child: Text(n.sumber, style: t.labelMedium?.copyWith(color: C.accent))),
              const SizedBox(width: 12),
              const Icon(Icons.schedule_rounded, size: 16, color: C.text2),
              const SizedBox(width: 6),
              Flexible(child: Text(wibTgl(n.tanggal), style: t.labelMedium?.copyWith(color: C.text2))),
            ]),
            const SizedBox(height: 16),
            if (_loading && _content == null)
              const Shimmer(
                child: Column(children: [
                  SkeletonBox(height: 14),
                  SizedBox(height: 10),
                  SkeletonBox(height: 14),
                  SizedBox(height: 10),
                  SkeletonBox(height: 14, width: 220),
                ]),
              )
            else if (_content != null && _content!.isNotEmpty)
              SelectableText(_content!, style: t.bodyLarge?.copyWith(height: 1.6))
            else
              const EmptyState(text: 'Isi lengkap belum tersedia. Buka sumber untuk membaca selengkapnya.', icon: Icons.article_outlined),
            const SizedBox(height: 20),
            if (n.sumberUrl != null)
              FilledButton.icon(
                onPressed: () => launchUrl(Uri.parse(n.sumberUrl!), mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Buka sumber'),
              ),
          ]),
        ),
      ),
    );
  }
}
