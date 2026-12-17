import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../repository.dart';
import '../../show.dart';
import '../../theme.dart';
import '../admin/admin_screen.dart';
import '../settings_screen.dart';
import '../show/redeem_screen.dart';
import 'auth_errors.dart';
import 'auth_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _db = Supabase.instance.client;
  final _shows = ShowRepository();
  bool _admin = false;
  Map<String, dynamic>? _p;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final uid = _db.auth.currentUser?.id;
      if (uid != null) {
        _p = await _db.from('oshi_profiles').select().eq('id', uid).maybeSingle();
        _admin = await _shows.isAdmin();
      }
    } catch (e) {
      _error = authMessage(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  void _toast(String s) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s), behavior: SnackBarBehavior.floating));
  }

  Future<void> _editProfile() async {
    final name = TextEditingController(text: _p?['display_name'] ?? '');
    final user = TextEditingController(text: _p?['username'] ?? '');
    final key = GlobalKey<FormState>();
    String? err;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Edit profil'),
          content: Form(
            key: key,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (err != null) AuthMessage(err!),
              TextFormField(
                controller: name,
                decoration: authDeco('Nama', Icons.person_outline_rounded),
                validator: (v) => (v == null || v.trim().length < 2) ? 'Isi nama' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: user,
                decoration: authDeco('Username', Icons.alternate_email_rounded),
                validator: validateUsername,
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(
              onPressed: () async {
                if (!key.currentState!.validate()) return;
                try {
                  final uname = user.text.trim();
                  if (uname.toLowerCase() != '${_p?['username'] ?? ''}'.toLowerCase()) {
                    final ok = await _db.rpc('oshi_username_available', params: {'u': uname});
                    if (ok != true) {
                      setD(() => err = 'Username sudah dipakai.');
                      return;
                    }
                  }
                  await _db.from('oshi_profiles').upsert({
                    'id': _db.auth.currentUser!.id,
                    'username': uname,
                    'display_name': name.text.trim(),
                    'updated_at': DateTime.now().toUtc().toIso8601String(),
                  });
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  setD(() => err = authMessage(e));
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      await _load();
      if (mounted) _toast('Profil diperbarui.');
    }
  }

  Future<void> _changePassword() async {
    final p1 = TextEditingController();
    final p2 = TextEditingController();
    final key = GlobalKey<FormState>();
    String? err;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Ubah kata sandi'),
          content: Form(
            key: key,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (err != null) AuthMessage(err!),
              TextFormField(
                controller: p1,
                obscureText: true,
                decoration: authDeco('Kata sandi baru', Icons.lock_outline_rounded),
                validator: validatePassword,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: p2,
                obscureText: true,
                decoration: authDeco('Konfirmasi', Icons.lock_reset_rounded),
                validator: (v) => v != p1.text ? 'Kata sandi tidak sama' : null,
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(
              onPressed: () async {
                if (!key.currentState!.validate()) return;
                try {
                  await _db.auth.updateUser(UserAttributes(password: p1.text));
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  setD(() => err = authMessage(e));
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) _toast('Kata sandi diubah.');
  }

  Future<void> _logout() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text('Kamu akan kembali sebagai tamu.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Keluar')),
        ],
      ),
    );
    if (yes != true) return;
    await _db.auth.signOut();
    try {
      await _db.auth.signInAnonymously();
    } catch (_) {}
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final user = _db.auth.currentUser;
    final name = (_p?['display_name'] as String?)?.trim();
    final uname = _p?['username'] as String?;
    final initial = ((name?.isNotEmpty == true ? name! : (user?.email ?? '?'))[0]).toUpperCase();
    Widget tile(IconData i, String t, VoidCallback onTap, {Color? color}) => GlassCard(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          radius: 18,
          onTap: onTap,
          child: Row(children: [
            Icon(i, color: color ?? C.accent),
            const SizedBox(width: 14),
            Expanded(child: Text(t, style: TextStyle(fontWeight: FontWeight.w600, color: color))),
            const Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        );
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(title: const Text('Profil')),
      body: AppBackground(
        child: SafeArea(
          child: _loading
              ? const Padding(padding: EdgeInsets.only(top: 24), child: SkeletonList(count: 3))
              : ListView(padding: const EdgeInsets.all(20), children: [
                  if (_error != null) AuthMessage(_error!),
                  Center(
                    child: Column(children: [
                      Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(colors: [C.red, C.rose]),
                          border: Border.all(color: glassBorder(), width: 2),
                        ),
                        alignment: Alignment.center,
                        child: Text(initial, style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w800)),
                      ),
                      const SizedBox(height: 12),
                      Text(name?.isNotEmpty == true ? name! : 'Pengguna OSHI48HUB',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      if (uname != null) Text('@$uname', style: const TextStyle(color: C.accent)),
                      Text(user?.email ?? '', style: const TextStyle(color: C.text2)),
                    ]),
                  ),
                  const SizedBox(height: 24),
                  tile(Icons.edit_rounded, 'Edit profil', _editProfile),
                  tile(Icons.toll_rounded, 'Token & riwayat transaksi', () {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => RedeemScreen(repo: _shows)));
                  }),
                  if (_admin)
                    tile(Icons.admin_panel_settings_rounded, 'Menu admin', () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => AdminScreen(repo: _shows)));
                    }),
                  tile(Icons.lock_reset_rounded, 'Ubah kata sandi', _changePassword),
                  tile(Icons.settings_rounded, 'Pengaturan akun', () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => Scaffold(
                          appBar: AppBar(title: const Text('Pengaturan')),
                          body: AppBackground(child: SettingsScreen(repo: Repository())),
                        ),
                      ),
                    );
                  }),
                  tile(Icons.logout_rounded, 'Keluar', _logout, color: C.red),
                ]),
        ),
      ),
    );
  }
}
