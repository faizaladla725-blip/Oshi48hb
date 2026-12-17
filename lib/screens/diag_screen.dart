import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../jkc.dart';

/// Layar diagnostik: tampilkan respons mentah tiap endpoint (untuk dicek/di-screenshot).
class DiagScreen extends StatefulWidget {
  const DiagScreen({super.key});
  @override
  State<DiagScreen> createState() => _DiagScreenState();
}

class _DiagScreenState extends State<DiagScreen> {
  static const _paths = {
    'Member': ['/api/member', null],
    'Theater': ['/api/theater', null],
    'Berita': ['/api/news', 'perpage=3'],
    'Live sekarang': ['/api/now_live', 'group=jkt48'],
    'Live IDN': ['/api/idn_lives', null],
    'Recent': ['/api/recent', 'perpage=2'],
    'X': ['/api/x/tweets', 'limit=2'],
    'Instagram': ['/api/instagram/posts', 'limit=2'],
    'TikTok': ['/api/tiktok/posts', 'limit=2'],
  };
  String _out = 'Pilih endpoint di atas.';
  bool _busy = false;

  Future<void> _run(String name, String path, String? q) async {
    setState(() {
      _busy = true;
      _out = 'Memuat $name ...';
    });
    String res;
    try {
      final params = <String, String>{};
      if (q != null) {
        final kv = q.split('=');
        params[kv[0]] = kv[1];
      }
      final d = await Jkc.get(path, params);
      final s = d.toString();
      res = '$name OK (${s.length} karakter)\n\n${s.length > 1800 ? s.substring(0, 1800) : s}';
    } on FunctionException catch (e) {
      res = '$name GAGAL\nstatus: ${e.status}\n${e.details}';
    } catch (e) {
      res = '$name GAGAL\n$e';
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _out = res;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Diagnostik API')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Wrap(spacing: 6, children: [
            for (final e in _paths.entries)
              ActionChip(
                label: Text(e.key),
                onPressed: _busy ? null : () => _run(e.key, e.value[0]!, e.value[1]),
              ),
          ]),
        ),
        const Divider(height: 1),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: SelectableText(_out, style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
          ),
        ),
      ]),
    );
  }
}
