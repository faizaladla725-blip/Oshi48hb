import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'login_screen.dart';
import 'profile_screen.dart';

bool isLoggedIn() {
  final u = Supabase.instance.client.auth.currentUser;
  return u != null && !u.isAnonymous;
}

/// Buka profil bila sudah login, atau halaman masuk bila masih tamu.
Future<void> openAccount(BuildContext context) async {
  await Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => isLoggedIn() ? const ProfileScreen() : const LoginScreen()),
  );
}

/// Wajib login untuk fitur yang menyimpan data transaksi (token, unlock show, chat).
/// Mengembalikan true bila pengguna sudah/berhasil login.
Future<bool> requireLogin(BuildContext context, {String? reason}) async {
  if (isLoggedIn()) return true;
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Login diperlukan'),
      content: Text(reason ?? 'Masuk dulu supaya transaksi dan akses show kamu tersimpan.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Masuk')),
      ],
    ),
  );
  if (go != true || !context.mounted) return false;
  await Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
  return isLoggedIn();
}
