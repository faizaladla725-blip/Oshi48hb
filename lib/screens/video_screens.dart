import 'package:flutter/material.dart';

import '../jkc.dart';
import '../theme.dart';
import 'player_screen.dart';
import 'widgets.dart';

Future<List<Map<String, dynamic>>> loadVideos() async =>
    asList(await Jkc.get('/api/jkt48_youtube'), ['videos']);

String? videoThumb(Map v) {
  final id = v['id'];
  if (id is String && id.isNotEmpty) return 'https://i.ytimg.com/vi/$id/hqdefault.jpg';
  return findImage(v['thumbnails']);
}

String? findImage(dynamic v) {
  if (v is String) return v.startsWith('http') ? v : null;
  if (v is Map) {
    for (final k in ['high', 'medium', 'default', 'url']) {
      final r = findImage(v[k]);
      if (r != null) return r;
    }
    for (final x in v.values) {
      final r = findImage(x);
      if (r != null) return r;
    }
  }
  if (v is List) {
    for (final x in v) {
      final r = findImage(x);
      if (r != null) return r;
    }
  }
  return null;
}

String videoSubtitle(Map v) {
  final stats = v['statistics'];
  final views = stats is Map ? pick(stats, ['viewCount', 'views']) : pick(v, ['viewCount', 'views']);
  final n = views == null ? null : num.tryParse('$views');
  final d = parseDate(v['date']);
  return [
    '${v['channelTitle'] ?? 'JKT48'}',
    if (n != null) '${compactCount(n)}x ditonton',
    if (d != null) timeAgo(d),
  ].join(' · ');
}

void playVideo(BuildContext context, Map<String, dynamic> v) {
  final pb = v['playback'];
  final url = pb is Map ? urlOf(pb['url']) : null;
  final yt = urlOf(v['url']);
  if (url == null) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Video belum bisa diputar di aplikasi.')));
    return;
  }
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => PlayerScreen(url: url, title: '${v['title'] ?? 'Video'}', fallbackUrl: yt)),
  );
}

/// Kartu video untuk daftar horizontal di Home.
class VideoCard extends StatelessWidget {
  final Map<String, dynamic> video;
  final double width;
  const VideoCard({super.key, required this.video, this.width = 260});

  @override
  Widget build(BuildContext context) {
    final thumb = videoThumb(video);
    return GlassCard(
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(10),
      radius: 24,
      onTap: () => playVideo(context, video),
      child: SizedBox(
        width: width,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(fit: StackFit.expand, children: [
                thumb != null
                    ? Image.network(thumb, fit: BoxFit.cover, cacheWidth: 600, errorBuilder: (_, __, ___) => Container(color: C.pinkSoft))
                    : Container(color: C.pinkSoft),
                Center(
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(color: C.red.withAlpha(230), shape: BoxShape.circle),
                    child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 30),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          Text('${video['title'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.25)),
          const SizedBox(height: 2),
          Text(videoSubtitle(video), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text2, fontSize: 12)),
        ]),
      ),
    );
  }
}

class VideoListScreen extends StatefulWidget {
  const VideoListScreen({super.key});
  @override
  State<VideoListScreen> createState() => _VideoListScreenState();
}

class _VideoListScreenState extends State<VideoListScreen> {
  late Future<List<Map<String, dynamic>>> _f = loadVideos();

  Future<void> _refresh() async {
    setState(() => _f = loadVideos());
    try {
      await _f;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(title: const Text('Video JKT48')),
      body: AppBackground(
        child: SafeArea(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _f,
            builder: (c, snap) {
              if (snap.connectionState != ConnectionState.done) return const SkeletonList();
              if (snap.hasError) return ErrorState(onRetry: _refresh);
              final l = snap.data!;
              if (l.isEmpty) return const EmptyState(text: 'Belum ada video.', icon: Icons.ondemand_video_rounded);
              return RefreshIndicator(
                color: C.red,
                onRefresh: _refresh,
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 4, 16),
                  itemCount: l.length,
                  itemBuilder: (_, i) => Entrance(
                    index: i,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: LayoutBuilder(
                        builder: (context, box) => VideoCard(video: l[i], width: box.maxWidth - 36),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
