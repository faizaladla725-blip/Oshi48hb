import 'package:flutter/material.dart';

import '../download.dart';

class PhotoViewerScreen extends StatefulWidget {
  final List<String> urls;
  final int initial;
  const PhotoViewerScreen({super.key, required this.urls, this.initial = 0});
  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  late final PageController _pc = PageController(initialPage: widget.initial);
  late int _i = widget.initial;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.urls.length > 1 ? '${_i + 1} / ${widget.urls.length}' : 'Foto'),
        actions: [
          IconButton(
            tooltip: 'Unduh foto ini',
            icon: const Icon(Icons.download_rounded),
            onPressed: () => downloadImages(context, [widget.urls[_i]]),
          ),
          if (widget.urls.length > 1)
            IconButton(
              tooltip: 'Unduh semua',
              icon: const Icon(Icons.download_for_offline_rounded),
              onPressed: () => downloadImages(context, widget.urls),
            ),
        ],
      ),
      body: PageView.builder(
        controller: _pc,
        itemCount: widget.urls.length,
        onPageChanged: (v) => setState(() => _i = v),
        itemBuilder: (_, i) => InteractiveViewer(
          minScale: 1,
          maxScale: 5,
          child: Center(
            child: Image.network(
              widget.urls[i],
              fit: BoxFit.contain,
              loadingBuilder: (c, child, p) =>
                  p == null ? child : const Center(child: CircularProgressIndicator()),
              errorBuilder: (_, __, ___) =>
                  const Center(child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48)),
            ),
          ),
        ),
      ),
    );
  }
}
