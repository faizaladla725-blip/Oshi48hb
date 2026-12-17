import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Pesan error autentikasi yang jelas dan mudah dipahami.
String authMessage(Object e) {
  if (e is AuthException) {
    final m = e.message.toLowerCase();
    final c = (e.code ?? '').toLowerCase();
    if (c == 'invalid_credentials' || m.contains('invalid login')) {
      return 'Email atau kata sandi salah.';
    }
    if (c == 'email_not_confirmed' || m.contains('not confirmed')) {
      return 'Email belum diverifikasi. Cek kotak masuk (dan folder spam) kamu.';
    }
    if (c == 'user_not_found') return 'Email tidak ditemukan.';
    if (c == 'user_already_exists' || m.contains('already registered') || m.contains('already been registered')) {
      return 'Email sudah terdaftar. Silakan masuk.';
    }
    if (c == 'over_email_send_rate_limit' || c == 'over_request_rate_limit' || m.contains('rate limit') || e.statusCode == '429') {
      return 'Terlalu banyak percobaan. Tunggu beberapa menit lalu coba lagi.';
    }
    if (c == 'weak_password') return 'Kata sandi terlalu lemah. Gunakan minimal 8 karakter dengan huruf dan angka.';
    if (c == 'same_password') return 'Kata sandi baru harus berbeda dari yang lama.';
    if (c == 'otp_expired' || m.contains('expired') && m.contains('token')) {
      return 'Kode kedaluwarsa atau salah. Minta kode baru.';
    }
    if (c == 'session_expired' || c == 'session_not_found' || m.contains('jwt expired')) {
      return 'Sesi login berakhir. Silakan masuk lagi.';
    }
    if (c == 'signup_disabled') return 'Pendaftaran sedang dinonaktifkan.';
    return 'Autentikasi gagal. Coba lagi sebentar lagi.';
  }
  if (e is SocketException || e is TimeoutException) {
    return 'Tidak ada koneksi internet. Periksa jaringan kamu.';
  }
  return 'Terjadi kesalahan. Coba lagi.';
}

String? validatePassword(String? v) {
  if (v == null || v.length < 8) return 'Minimal 8 karakter';
  if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) {
    return 'Harus mengandung huruf dan angka';
  }
  return null;
}

String? validateEmail(String? v) {
  final s = (v ?? '').trim();
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) return 'Email tidak valid';
  return null;
}

String? validateUsername(String? v) {
  if (v == null || !RegExp(r'^[A-Za-z0-9_]{3,20}$').hasMatch(v.trim())) {
    return '3-20 karakter: huruf, angka, atau _';
  }
  return null;
}
