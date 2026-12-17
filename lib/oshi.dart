import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'repository.dart';

class Oshi {
  final String id, name;
  const Oshi(this.id, this.name);
}

/// Oshi pilihan pengguna, disimpan lokal supaya urutan konten bisa diatur otomatis.
class OshiStore {
  static final ValueNotifier<Oshi?> current = ValueNotifier(null);

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final id = p.getString('oshi_id');
    final name = p.getString('oshi_name');
    current.value = (id != null && name != null) ? Oshi(id, name) : null;
  }

  static Future<void> set(String? id, String? name) async {
    final p = await SharedPreferences.getInstance();
    if (id == null || name == null) {
      await p.remove('oshi_id');
      await p.remove('oshi_name');
      current.value = null;
    } else {
      await p.setString('oshi_id', id);
      await p.setString('oshi_name', name);
      current.value = Oshi(id, name);
    }
  }

  /// Bila oshi tersimpan di akun tapi belum ada di perangkat ini, ambil dari cloud.
  static Future<void> syncFromCloud(Repository repo) async {
    if (current.value != null) return;
    try {
      final id = await repo.getOshiId();
      if (id == null) return;
      final members = await repo.members();
      for (final m in members.data) {
        if (m.id == id) {
          await set(m.id, m.nama);
          return;
        }
      }
    } catch (_) {}
  }

  /// Apakah teks (nama member, judul, dll) menyebut oshi: nama lengkap atau nama depan.
  static bool matches(String? text) {
    final o = current.value;
    if (o == null || text == null || text.isEmpty) return false;
    final t = text.toLowerCase();
    final full = o.name.toLowerCase().trim();
    if (t.contains(full)) return true;
    final first = full.split(RegExp(r'\s+')).first;
    if (first.length < 3) return false;
    return RegExp('(^|[^a-z0-9])${RegExp.escape(first)}([^a-z0-9]|\$)').hasMatch(t);
  }
}

/// Oshi tampil duluan; urutan lainnya tetap.
List<T> oshiFirst<T>(Iterable<T> items, String Function(T) textOf) {
  if (OshiStore.current.value == null) return items.toList();
  final a = <T>[], b = <T>[];
  for (final x in items) {
    (OshiStore.matches(textOf(x)) ? a : b).add(x);
  }
  return [...a, ...b];
}
