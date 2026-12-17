import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../theme.dart';
import 'auth_errors.dart';
import 'auth_widgets.dart';
import 'forgot_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _show = false;
  bool _busy = false;
  String? _error;
  int _fails = 0;
  DateTime? _lockedUntil;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    final now = DateTime.now();
    if (_lockedUntil != null && now.isBefore(_lockedUntil!)) {
      final s = _lockedUntil!.difference(now).inSeconds + 1;
      setState(() => _error = 'Akun dikunci sementara. Coba lagi dalam $s detik.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.auth.signInWithPassword(email: _email.text.trim(), password: _pass.text);
      if (mounted) Navigator.pop(context, true);
      return;
    } catch (e) {
      _fails++;
      if (_fails >= 5) {
        _lockedUntil = DateTime.now().add(const Duration(seconds: 30));
        _fails = 0;
      }
      if (mounted) setState(() => _error = authMessage(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Welcome Back',
      subtitle: 'Masuk untuk menyimpan oshi, favorit, token, dan akses show kamu.',
      children: [
        Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_error != null) AuthMessage(_error!),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: authDeco('Email', Icons.mail_outline_rounded),
              validator: validateEmail,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _pass,
              obscureText: !_show,
              autofillHints: const [AutofillHints.password],
              decoration: authDeco(
                'Kata sandi',
                Icons.lock_outline_rounded,
                suffix: IconButton(
                  icon: Icon(_show ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 20),
                  onPressed: () => setState(() => _show = !_show),
                ),
              ),
              validator: (v) => (v == null || v.isEmpty) ? 'Isi kata sandi' : null,
              onFieldSubmitted: (_) => _login(),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ForgotScreen())),
                child: const Text('Lupa kata sandi?', style: TextStyle(color: C.accent)),
              ),
            ),
            BusyButton(label: 'Masuk', busy: _busy, onPressed: _login),
          ]),
        ),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text('Belum punya akun?', style: TextStyle(color: C.text2)),
          TextButton(
            onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const RegisterScreen())),
            child: const Text('Daftar', style: TextStyle(color: C.accent, fontWeight: FontWeight.w700)),
          ),
        ]),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Lanjut sebagai tamu', style: TextStyle(color: C.text2)),
        ),
      ],
    );
  }
}
