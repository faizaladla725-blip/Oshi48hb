import 'package:flutter/material.dart';

import 'package:package_info_plus/package_info_plus.dart';

import '../notify.dart';
import '../repository.dart';
import '../update.dart';
import 'diag_screen.dart';
import 'auth/auth_nav.dart';

class SettingsScreen extends StatelessWidget {
  final Repository repo;
  const SettingsScreen({super.key, required this.repo});

  @override
  Widget build(BuildContext context) {
    return ListView(children: [
      const ListTile(title: Text('Pengaturan')),
      ListTile(
        leading: const Icon(Icons.account_circle_outlined),
        title: const Text('Akun'),
        subtitle: const Text('Masuk atau daftar (opsional)'),
        onTap: () => openAccount(context),
      ),
      const _LiveNotifTile(),
      FutureBuilder<PackageInfo>(
        future: PackageInfo.fromPlatform(),
        builder: (c, snap) => ListTile(
          leading: const Icon(Icons.system_update_alt_rounded),
          title: const Text('Periksa pembaruan'),
          subtitle: Text(snap.hasData ? 'Versi ${snap.data!.version} (build ${snap.data!.buildNumber})' : 'Memuat...'),
          onTap: () => Updater.checkAndPrompt(context, manual: true),
        ),
      ),
      ListTile(
        leading: const Icon(Icons.bug_report_outlined),
        title: const Text('Diagnostik API'),
        subtitle: const Text('Cek koneksi ke sumber data'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DiagScreen())),
      ),
      ListTile(
        leading: const Icon(Icons.info_outline),
        title: const Text('Disclaimer'),
        subtitle: const Text('OSHI48HUB tidak berafiliasi resmi dengan JKT48.'),
        onTap: () => showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Disclaimer'),
            content: const Text(
                'OSHI48HUB adalah aplikasi informasi penggemar dan tidak berafiliasi resmi dengan JKT48. '
                'Data bersumber dari penyedia yang tercantum pada tiap konten.'),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Tutup'))],
          ),
        ),
      ),
      const ListTile(
        leading: Icon(Icons.privacy_tip_outlined),
        title: Text('Kebijakan privasi'),
        subtitle: Text('Data minimal: id perangkat anonim, oshi, dan favorit.'),
      ),
    ]);
  }
}

class _LiveNotifTile extends StatefulWidget {
  const _LiveNotifTile();
  @override
  State<_LiveNotifTile> createState() => _LiveNotifTileState();
}

class _LiveNotifTileState extends State<_LiveNotifTile> {
  bool _on = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    LiveNotifier.isEnabled().then((v) {
      if (mounted) setState(() => _on = v);
    });
  }

  Future<void> _toggle(bool v) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (v) {
        final granted = await LiveNotifier.enable();
        if (!granted) {
          messenger.showSnackBar(const SnackBar(
              content: Text('Izin notifikasi ditolak. Aktifkan lewat pengaturan Android.')));
        }
      } else {
        await LiveNotifier.disable();
      }
      if (mounted) setState(() => _on = v);
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Gagal mengubah pengaturan notifikasi.')));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SwitchListTile(
        secondary: const Icon(Icons.notifications_active_outlined),
        title: const Text('Notifikasi live member'),
        subtitle: const Text('Diberi tahu (dengan foto) saat member mulai live'),
        value: _on,
        onChanged: _busy ? null : _toggle,
      ),
      if (_on)
        ListTile(
          leading: const Icon(Icons.send_outlined),
          title: const Text('Kirim notifikasi uji'),
          onTap: () => LiveNotifier.show({'name': 'Member Uji'}),
        ),
    ]);
  }
}
