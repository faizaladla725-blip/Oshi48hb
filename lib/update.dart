import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ReleaseInfo {
  final int code;
  final String name, apkUrl;
  final String? notes;
  final bool force;
  ReleaseInfo(this.code, this.name, this.apkUrl, this.notes, this.force);
}

/// Pembaruan dari dalam aplikasi: cek tabel app_release, unduh APK, lalu buka installer.
class Updater {
  static Future<ReleaseInfo?> latestIfNewer() async {
    final info = await PackageInfo.fromPlatform();
    final current = int.tryParse(info.buildNumber) ?? 0;
    final r = await Supabase.instance.client
        .from('app_release')
        .select()
        .order('version_code', ascending: false)
        .limit(1)
        .maybeSingle();
    if (r == null) return null;
    final code = r['version_code'] as int;
    if (code <= current) return null;
    return ReleaseInfo(code, '${r['version_name']}', '${r['apk_url']}',
        r['notes'] as String?, r['force_update'] == true);
  }

  static Future<void> checkAndPrompt(BuildContext context, {bool manual = false}) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final rel = await latestIfNewer();
      if (!context.mounted) return;
      if (rel == null) {
        if (manual) {
          messenger?.showSnackBar(const SnackBar(content: Text('Aplikasi sudah versi terbaru.')));
        }
        return;
      }
      await showDialog(
        context: context,
        barrierDismissible: !rel.force,
        builder: (_) => _UpdateDialog(rel: rel),
      );
    } catch (_) {
      if (manual) {
        messenger?.showSnackBar(const SnackBar(content: Text('Gagal memeriksa pembaruan.')));
      }
    }
  }
}

class _UpdateDialog extends StatefulWidget {
  final ReleaseInfo rel;
  const _UpdateDialog({required this.rel});
  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  bool _busy = false;
  double _progress = 0;
  String? _error;

  Future<void> _download() async {
    setState(() {
      _busy = true;
      _error = null;
      _progress = 0;
    });
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/oshi48-${widget.rel.code}.apk');
      final client = HttpClient();
      try {
        final req = await client.getUrl(Uri.parse(widget.rel.apkUrl));
        final res = await req.close();
        if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
        final total = res.contentLength;
        var got = 0;
        final sink = file.openWrite();
        try {
          await for (final chunk in res) {
            sink.add(chunk);
            got += chunk.length;
            if (total > 0 && mounted) setState(() => _progress = got / total);
          }
        } finally {
          await sink.close();
        }
      } finally {
        client.close();
      }
      final r = await OpenFilex.open(file.path, type: 'application/vnd.android.package-archive');
      if (r.type != ResultType.done && mounted) {
        setState(() => _error = 'Izinkan OSHI48HUB memasang aplikasi di pengaturan, lalu coba lagi.');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Gagal mengunduh. Periksa koneksi lalu coba lagi.');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final rel = widget.rel;
    return PopScope(
      canPop: !rel.force && !_busy,
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        icon: Icon(Icons.system_update_alt_rounded, color: Theme.of(context).colorScheme.primary, size: 36),
        title: const Text('Pembaruan tersedia'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Versi ${rel.name}', style: Theme.of(context).textTheme.titleSmall),
          if (rel.notes != null && rel.notes!.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(rel.notes!)),
          if (_busy) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(value: _progress == 0 ? null : _progress),
            const SizedBox(height: 4),
            Text(_progress == 0 ? 'Mengunduh...' : '${(_progress * 100).toStringAsFixed(0)}%'),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
        ]),
        actions: [
          if (!rel.force && !_busy)
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Nanti')),
          FilledButton(onPressed: _busy ? null : _download, child: const Text('Perbarui')),
        ],
      ),
    );
  }
}
