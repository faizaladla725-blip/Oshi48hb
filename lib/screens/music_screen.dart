import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../jkc.dart';
import '../theme.dart';
import 'widgets.dart';

class MusicScreen extends StatefulWidget {
  const MusicScreen({super.key});
  @override
  State<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<MusicScreen> {
  final _q = TextEditingController();
  Future<List<Map<String, dynamic>>>? _f;
  static const _ideas = ['Heavy Rotation', 'River', 'Pajama Drive', 'Fortune Cookie', 'Aitakatta'];

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _search(String q) {
    final s = q.trim();
    if (s.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _f = _load(s));
  }

  Future<List<Map<String, dynamic>>> _load(String q) async =>
      asList(await Jkc.get('/api/music/search', {'q': q, 'mode': 'auto'}), ['tracks', 'results']);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
        child: Text('MUSIK', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.5)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: SearchBar(
          controller: _q,
          hintText: 'Cari judul lagu atau potongan lirik',
          leading: const Icon(Icons.search_rounded),
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: const WidgetStatePropertyAll(C.bg2),
          onSubmitted: _search,
          trailing: [IconButton(icon: const Icon(Icons.arrow_forward_rounded), onPressed: () => _search(_q.text))],
        ),
      ),
      Expanded(
        child: _f == null
            ? ListView(padding: const EdgeInsets.all(16), children: [
                const Text('Coba cari:', style: TextStyle(color: C.text2)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final i in _ideas)
                    ActionChip(
                      label: Text(i),
                      onPressed: () {
                        _q.text = i;
                        _search(i);
                      },
                    ),
                ]),
                const SizedBox(height: 24),
                const EmptyState(text: 'Putar lagu dengan lirik yang menyala sesuai irama.', icon: Icons.music_note_rounded),
              ])
            : FutureBuilder<List<Map<String, dynamic>>>(
                future: _f,
                builder: (c, snap) {
                  if (snap.connectionState != ConnectionState.done) return const SkeletonList();
                  if (snap.hasError) return ErrorState(onRetry: () => _search(_q.text), text: 'Pencarian gagal. Coba lagi.');
                  final l = snap.data!;
                  if (l.isEmpty) return const EmptyState(text: 'Lagu tidak ditemukan.', icon: Icons.search_off_rounded);
                  return ListView.builder(
                    itemCount: l.length,
                    itemBuilder: (_, i) {
                      final it = l[i];
                      final title = '${pick(it, ['title', 'name']) ?? '-'}';
                      final artist = namesOf(pick(it, ['artist', 'artists', 'artist_name', 'author'])) ?? '';
                      final img = urlOf(pick(it, ['image', 'cover', 'thumbnail', 'artwork', 'album_art', 'image_url']));
                      final id = '${pick(it, ['id', 'track_id', 'video_id']) ?? ''}';
                      return Entrance(
                        index: i,
                        child: GlassCard(
                          margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                          padding: const EdgeInsets.all(12),
                          radius: 20,
                          onTap: id.isEmpty
                              ? null
                              : () => Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => MusicPlayerScreen(id: id, title: title, artist: artist, cover: img)),
                                  ),
                          child: Row(children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: SizedBox(
                                width: 56,
                                height: 56,
                                child: img != null
                                    ? Image.network(img, fit: BoxFit.cover, cacheWidth: 200, errorBuilder: (_, __, ___) => _ph())
                                    : _ph(),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text(artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text2, fontSize: 12)),
                              ]),
                            ),
                            const Icon(Icons.play_circle_fill_rounded, color: C.red, size: 30),
                          ]),
                        ),
                      );
                    },
                  );
                },
              ),
      ),
    ]);
  }

  Widget _ph() => Container(color: C.pinkSoft, child: const Icon(Icons.music_note_rounded, color: C.accent));
}

class MusicPlayerScreen extends StatefulWidget {
  final String id, title, artist;
  final String? cover;
  const MusicPlayerScreen({super.key, required this.id, required this.title, required this.artist, this.cover});
  @override
  State<MusicPlayerScreen> createState() => _MusicPlayerScreenState();
}

class _Line {
  final double time;
  final String text;
  _Line(this.time, this.text);
}

class _MusicPlayerScreenState extends State<MusicPlayerScreen> {
  VideoPlayerController? _c;
  List<_Line> _lines = [];
  bool _loading = true;
  String? _error;
  bool _synced = false;
  int _cur = -1;
  final _scroll = ScrollController();
  static const _h = 52.0;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final d = await Jkc.get('/api/music/${widget.id}');
      Map? m = d is Map ? d : null;
      for (final k in ['track', 'data']) {
        if (m != null && m[k] is Map && m['audio'] == null) m = m[k] as Map;
      }
      final audio = m?['audio'];
      final url = audio is Map ? urlOf(audio['url']) : urlOf(audio);
      if (url == null) throw Exception('tanpa audio');
      // Lirik bersifat opsional.
      try {
        final ly = await Jkc.get('/api/music/${widget.id}/lyrics');
        final raw = asList(ly, ['lines']);
        _lines = [
          for (final l in raw)
            if (pick(l, ['text', 'line']) != null)
              _Line((num.tryParse('${pick(l, ['time', 'start', 'timestamp']) ?? ''}') ?? -1).toDouble(), '${pick(l, ['text', 'line'])}')
        ];
        _synced = _lines.isNotEmpty && _lines.every((l) => l.time >= 0);
      } catch (_) {}
      final c = VideoPlayerController.networkUrl(Uri.parse(url));
      _c = c;
      await c.initialize();
      if (!mounted) return; // layar sudah ditutup saat memuat
      c.addListener(_tick);
      await c.play();
    } catch (_) {
      _error = 'Lagu tidak bisa diputar. Coba lagu lain.';
    }
    if (mounted) setState(() => _loading = false);
  }

  void _tick() {
    final c = _c;
    if (c == null || !mounted) return;
    var idx = _cur;
    if (_synced) {
      final pos = c.value.position.inMilliseconds / 1000.0;
      idx = -1;
      for (var i = 0; i < _lines.length; i++) {
        if (_lines[i].time <= pos) {
          idx = i;
        } else {
          break;
        }
      }
      if (idx != _cur && _scroll.hasClients && idx >= 0) {
        final target = (idx * _h - 140).clamp(0.0, _scroll.position.maxScrollExtent);
        _scroll.animateTo(target, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
      }
    }
    setState(() => _cur = idx);
  }

  @override
  void dispose() {
    _c?.removeListener(_tick);
    _c?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _fmt(Duration d) =>
      '${d.inMinutes.remainder(60).toString().padLeft(2, '0')}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final ok = c != null && c.value.isInitialized;
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(title: const Text('Memutar')),
      body: AppBackground(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    width: 64,
                    height: 64,
                    child: widget.cover != null
                        ? Image.network(widget.cover!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: C.pinkSoft))
                        : Container(color: C.pinkSoft, child: const Icon(Icons.music_note_rounded, color: C.accent)),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(widget.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                    Text(widget.artist, style: const TextStyle(color: C.text2)),
                  ]),
                ),
              ]),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: C.red))
                  : _error != null
                      ? EmptyState(text: _error!, icon: Icons.error_outline_rounded)
                      : _lines.isEmpty
                          ? const EmptyState(text: 'Lirik belum tersedia untuk lagu ini.', icon: Icons.lyrics_outlined)
                          : ListView.builder(
                              controller: _scroll,
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                              itemCount: _lines.length,
                              itemExtent: _h,
                              itemBuilder: (_, i) {
                                final on = i == _cur;
                                return Align(
                                  alignment: Alignment.centerLeft,
                                  child: AnimatedDefaultTextStyle(
                                    duration: const Duration(milliseconds: 200),
                                    style: TextStyle(
                                      fontSize: on ? 20 : 16,
                                      fontWeight: on ? FontWeight.w800 : FontWeight.w500,
                                      color: on ? C.red : (_synced ? C.muted : C.ink),
                                    ),
                                    child: Text(_lines[i].text, maxLines: 2, overflow: TextOverflow.ellipsis),
                                  ),
                                );
                              },
                            ),
            ),
            if (ok)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Column(children: [
                  Slider(
                    activeColor: C.red,
                    value: c.value.position.inMilliseconds.clamp(0, c.value.duration.inMilliseconds).toDouble(),
                    max: c.value.duration.inMilliseconds.toDouble(),
                    onChanged: (v) => c.seekTo(Duration(milliseconds: v.toInt())),
                  ),
                  Row(children: [
                    Text(_fmt(c.value.position), style: const TextStyle(color: C.text2, fontSize: 12)),
                    const Spacer(),
                    IconButton.filled(
                      style: IconButton.styleFrom(backgroundColor: C.red, foregroundColor: Colors.white),
                      iconSize: 32,
                      icon: Icon(c.value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                      onPressed: () => c.value.isPlaying ? c.pause() : c.play(),
                    ),
                    const Spacer(),
                    Text(_fmt(c.value.duration), style: const TextStyle(color: C.text2, fontSize: 12)),
                  ]),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}
