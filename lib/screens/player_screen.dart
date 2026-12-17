import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

/// Pemutar HLS yang bisa ditanam di layar mana pun (dipakai PlayerScreen dan layar Show).
class HlsView extends StatefulWidget {
  final String url;
  final Map<String, String>? headers;
  final String? fallbackUrl;

  /// true = siaran langsung (tanpa bar geser).
  final bool live;
  const HlsView({super.key, required this.url, this.headers, this.fallbackUrl, this.live = false});
  @override
  State<HlsView> createState() => _HlsViewState();
}

class _HlsViewState extends State<HlsView> {
  VideoPlayerController? _c;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start({bool retry = false}) async {
    final old = _c;
    old?.removeListener(_tick);
    _c = null;
    old?.dispose();
    if (retry) setState(() => _error = null);
    final c = VideoPlayerController.networkUrl(
      Uri.parse(widget.url),
      formatHint: VideoFormat.hls,
      httpHeaders: widget.headers ?? const {},
    );
    _c = c;
    c.addListener(_tick);
    try {
      await c.initialize();
      if (!mounted || _c != c) return;
      setState(() {});
      await c.play();
    } catch (_) {
      if (mounted && _c == c) {
        setState(() => _error = 'Stream tidak bisa diputar. Mungkin sudah berakhir atau link kedaluwarsa.');
      }
    }
  }

  void _tick() {
    if (!mounted) return;
    final c = _c;
    // Error yang muncul SETELAH berhasil initialize (jaringan putus, segmen rusak).
    if (c != null && c.value.hasError && _error == null) {
      setState(() => _error = 'Pemutaran terhenti. Coba lagi.');
      return;
    }
    setState(() {});
  }

  @override
  void dispose() {
    _c?.removeListener(_tick);
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [
            FilledButton.icon(
              onPressed: () => _start(retry: true),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Coba lagi'),
            ),
            if (widget.fallbackUrl != null)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () => launchUrl(Uri.parse(widget.fallbackUrl!), mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Buka di YouTube'),
              ),
          ]),
        ]),
      );
    }
    if (c == null || !c.value.isInitialized) {
      return const Padding(
        padding: EdgeInsets.all(48),
        child: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }
    final ratio = c.value.aspectRatio > 0 ? c.value.aspectRatio : 16 / 9;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      AspectRatio(aspectRatio: ratio, child: VideoPlayer(c)),
      if (!widget.live) VideoProgressIndicator(c, allowScrubbing: true),
      IconButton(
        iconSize: 36,
        color: Colors.white,
        icon: Icon(c.value.isPlaying ? Icons.pause : Icons.play_arrow),
        onPressed: () => c.value.isPlaying ? c.pause() : c.play(),
      ),
    ]);
  }
}

class PlayerScreen extends StatelessWidget {
  final String url;
  final String title;
  final String? fallbackUrl;
  final Map<String, String>? headers;
  const PlayerScreen({super.key, required this.url, required this.title, this.fallbackUrl, this.headers});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Center(child: HlsView(url: url, headers: headers, fallbackUrl: fallbackUrl)),
    );
  }
}
