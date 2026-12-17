import 'dart:io';

import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';

void _snack(BuildContext context, String text) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    content: Text(text),
    behavior: SnackBarBehavior.floating,
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 110),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  ));
}

Future<void> _saveOne(String url, int n) async {
  final client = HttpClient();
  try {
    final req = await client.getUrl(Uri.parse(url));
    req.headers.set('User-Agent', 'Mozilla/5.0 OSHI48HUB');
    final res = await req.close();
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    final dir = await getTemporaryDirectory();
    final path = Uri.parse(url).path.toLowerCase();
    final ext = path.endsWith('.png') ? 'png' : (path.endsWith('.webp') ? 'webp' : 'jpg');
    final f = File('${dir.path}/oshi48_${DateTime.now().millisecondsSinceEpoch}_$n.$ext');
    await res.pipe(f.openWrite());
    await Gal.putImage(f.path, album: 'OSHI48HUB');
    try {
      await f.delete();
    } catch (_) {}
  } finally {
    client.close();
  }
}

/// Simpan satu atau beberapa foto ke galeri (album OSHI48HUB).
Future<void> downloadImages(BuildContext context, List<String> urls) async {
  if (urls.isEmpty) {
    _snack(context, 'Tidak ada foto di posting ini.');
    return;
  }
  _snack(context, 'Mengunduh ${urls.length} foto...');
  try {
    if (!await Gal.hasAccess(toAlbum: true)) {
      if (!await Gal.requestAccess(toAlbum: true)) throw Exception('izin ditolak');
    }
    for (var i = 0; i < urls.length; i++) {
      await _saveOne(urls[i], i);
    }
    if (context.mounted) _snack(context, '${urls.length} foto tersimpan di galeri (album OSHI48HUB).');
  } catch (_) {
    if (context.mounted) _snack(context, 'Gagal menyimpan. Periksa izin galeri dan koneksi.');
  }
}
