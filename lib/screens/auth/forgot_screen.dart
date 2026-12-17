import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../theme.dart';
import 'auth_errors.dart';
import 'auth_widgets.dart';

/// Alur: email -> kode verifikasi dari email -> kata sandi baru.
class ForgotScreen extends StatefulWidget {
  const ForgotScreen({super.key});
  @override
  State<ForgotScreen> createState() => _ForgotScreenState();
}

class _ForgotScreenState extends State<ForgotScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  bool _sent = false;
  bool _busy = false;
  bool _done = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    for (final c in [_email, _code, _pass, _pass2]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _sendCode() async {
    final bad = validateEmail(_email.text);
    if (bad != null) {
      setState(() => _error = bad);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(_email.text.trim());
      _sent = true;
      _info = 'Jika email terdaftar, kami mengirim kode verifikasi ke ${_email.text.trim()}.';
    } catch (e) {
      _error = authMessage(e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _reset() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = Supabase.instance.client.auth;
    try {
      await auth.verifyOTP(email: _email.text.trim(), token: _code.text.trim(), type: OtpType.recovery);
      await auth.updateUser(UserAttributes(password: _pass.text));
      await auth.signOut();
      try {
        await auth.signInAnonymously();
      } catch (_) {}
      _done = true;
    } catch (e) {
      _error = authMessage(e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return AuthScaffold(
        title: 'Kata Sandi Diubah',
        subtitle: 'Kata sandi kamu berhasil diperbarui.',
        children: [
          const AuthMessage('Silakan masuk dengan kata sandi baru.', error: false),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Kembali ke Masuk')),
        ],
      );
    }
    return AuthScaffold(
      title: 'Lupa Kata Sandi',
      subtitle: _sent ? 'Masukkan kode dari email dan kata sandi baru.' : 'Masukkan email akun kamu.',
      children: [
        if (_error != null) AuthMessage(_error!),
        if (_info != null) AuthMessage(_info!, error: false),
        Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextFormField(
              controller: _email,
              enabled: !_sent,
              keyboardType: TextInputType.emailAddress,
              decoration: authDeco('Email', Icons.mail_outline_rounded),
            ),
            if (_sent) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _code,
                keyboardType: TextInputType.number,
                decoration: authDeco('Kode verifikasi', Icons.pin_outlined),
                validator: (v) => (v == null || v.trim().length < 6) ? 'Isi kode dari email' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _pass,
                obscureText: true,
                decoration: authDeco('Kata sandi baru', Icons.lock_outline_rounded),
                validator: validatePassword,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _pass2,
                obscureText: true,
                decoration: authDeco('Konfirmasi kata sandi', Icons.lock_reset_rounded),
                validator: (v) => v != _pass.text ? 'Kata sandi tidak sama' : null,
              ),
            ],
          ]),
        ),
        const SizedBox(height: 16),
        BusyButton(
          label: _sent ? 'Ubah Kata Sandi' : 'Kirim Kode',
          busy: _busy,
          onPressed: _sent ? _reset : _sendCode,
        ),
        if (_sent)
          TextButton(
            onPressed: _busy ? null : _sendCode,
            child: const Text('Kirim ulang kode', style: TextStyle(color: C.accent)),
          ),
      ],
    );
  }
}
