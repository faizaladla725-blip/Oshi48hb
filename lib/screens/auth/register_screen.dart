import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../theme.dart';
import 'auth_errors.dart';
import 'auth_widgets.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  bool _show = false;
  bool _terms = false;
  bool _busy = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    for (final c in [_name, _email, _user, _pass, _pass2]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _register() async {
    if (!_form.currentState!.validate()) return;
    if (!_terms) {
      setState(() => _error = 'Setujui Syarat & Ketentuan terlebih dahulu.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    final auth = Supabase.instance.client.auth;
    try {
      final username = _user.text.trim();
      final ok = await Supabase.instance.client.rpc('oshi_username_available', params: {'u': username});
      if (ok != true) {
        setState(() {
          _error = 'Username sudah dipakai. Coba yang lain.';
          _busy = false;
        });
        return;
      }
      final meta = {'oshi_username': username, 'oshi_display_name': _name.text.trim()};
      final current = auth.currentUser;
      if (current != null && current.isAnonymous) {
        // Naikkan akun tamu jadi akun tetap: oshi dan favorit ikut tersimpan.
        await auth.updateUser(UserAttributes(email: _email.text.trim(), password: _pass.text, data: meta));
        await Supabase.instance.client.from('oshi_profiles').upsert({
          'id': current.id,
          'username': username,
          'display_name': _name.text.trim(),
        });
        _info = 'Akun dibuat. Kami mengirim tautan verifikasi ke ${_email.text.trim()}. Buka email lalu masuk.';
      } else {
        final r = await auth.signUp(email: _email.text.trim(), password: _pass.text, data: meta);
        _info = r.session == null
            ? 'Akun dibuat. Kami mengirim tautan verifikasi ke ${_email.text.trim()}. Buka email lalu masuk.'
            : 'Akun berhasil dibuat.';
      }
    } catch (e) {
      _error = authMessage(e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Buat Akun',
      subtitle: 'Gabung untuk menyimpan oshi, favorit, dan pengaturan kamu.',
      children: [
        Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_error != null) AuthMessage(_error!),
            if (_info != null) AuthMessage(_info!, error: false),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: authDeco('Nama', Icons.person_outline_rounded),
              validator: (v) => (v == null || v.trim().length < 2) ? 'Isi nama' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: authDeco('Email', Icons.mail_outline_rounded),
              validator: validateEmail,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _user,
              decoration: authDeco('Username', Icons.alternate_email_rounded),
              validator: validateUsername,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _pass,
              obscureText: !_show,
              decoration: authDeco(
                'Kata sandi',
                Icons.lock_outline_rounded,
                suffix: IconButton(
                  icon: Icon(_show ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 20),
                  onPressed: () => setState(() => _show = !_show),
                ),
              ),
              validator: validatePassword,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _pass2,
              obscureText: !_show,
              decoration: authDeco('Konfirmasi kata sandi', Icons.lock_reset_rounded),
              validator: (v) => v != _pass.text ? 'Kata sandi tidak sama' : null,
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: C.red,
              value: _terms,
              onChanged: (v) => setState(() => _terms = v ?? false),
              title: const Text('Saya setuju dengan Syarat & Ketentuan dan Kebijakan Privasi.',
                  style: TextStyle(fontSize: 12, color: C.text2)),
            ),
            BusyButton(label: 'Buat Akun', busy: _busy, onPressed: _register),
          ]),
        ),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text('Sudah punya akun?', style: TextStyle(color: C.text2)),
          TextButton(
            onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginScreen())),
            child: const Text('Masuk', style: TextStyle(color: C.accent, fontWeight: FontWeight.w700)),
          ),
        ]),
      ],
    );
  }
}
