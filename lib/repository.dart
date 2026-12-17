import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'jkc.dart';
import 'models.dart';

/// Hasil + info apakah data berasal dari cache (offline / gagal).
class Loaded<T> {
  final T data;
  final bool fromCache;
  final DateTime updatedAt;
  Loaded(this.data, this.fromCache, this.updatedAt);
}

class Repository {
  final _db = Supabase.instance.client;

  Future<Loaded<List<Map<String, dynamic>>>> _fetch(
      String key, Future<List<Map<String, dynamic>>> Function() query) async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final rows = await query().timeout(const Duration(seconds: 15));
      final now = DateTime.now();
      await prefs.setString(
          key, jsonEncode({'t': now.toIso8601String(), 'rows': rows}));
      return Loaded(rows, false, now);
    } catch (_) {
      final raw = prefs.getString(key);
      if (raw == null) rethrow;
      final m = jsonDecode(raw);
      return Loaded(List<Map<String, dynamic>>.from(m['rows']), true,
          DateTime.parse(m['t']));
    }
  }

  // ---------- Pemetaan respons JKT48Connect ke model aplikasi ----------
  Map<String, dynamic> _mapMember(Map<String, dynamic> m) {
    final bd = parseDate(pick(m, ['birthdate', 'birthday', 'ulang_tahun', 'dob']));
    final team = pick(m, ['team', 'tim'])?.toString();
    final graduated = (team ?? '').toLowerCase().contains('graduat') || m['graduated'] == true;
    final gen = pick(m, ['generation', 'generasi', 'gen']);
    return {
      'id': '${pick(m, ['key', 'id', 'member_id', 'slug', 'name', 'nama'])}',
      'nama': cleanName('${pick(m, ['name', 'nama', 'nickname', 'full_name']) ?? '-'}'),
      'generasi': gen == null ? null : (gen is num ? 'Gen $gen' : '$gen'),
      'tim': graduated ? null : team,
      'status': graduated ? 'lulus' : 'aktif',
      'foto_url': urlOf(pick(m, ['image_url', 'img', 'image', 'photo', 'img_alt', 'avatar'])),
      'ulang_tahun': bd?.toIso8601String().substring(0, 10),
      'bio': null,
      'sosmed': <String, dynamic>{},
    };
  }

  List<Map<String, dynamic>> _mapSchedules(dynamic data) {
    final out = <Map<String, dynamic>>[];
    for (final it in asList(data, ['events', 'theater', 'shows'])) {
      final items = (it['shows'] is List) ? asList(it['shows']) : [it];
      for (final s in items) {
        // start_date berisi tanggal + jam; 'date' hanya tanggal (jam 00:00), jadi dipakai paling akhir.
        final d = parseDate(pick(s, ['start_date', 'start', 'start_time', 'datetime', 'showtime', 'date', 'tanggal', 'time']));
        if (d == null) continue;
        final team = pick(s, ['team'])?.toString();
        final group = '${pick(s, ['group', 'type', 'jenis']) ?? 'theater'}'.toLowerCase();
        out.add({
          'id': '${pick(s, ['id', 'event_key', 'show_id', 'slug', 'title', 'name']) ?? d.millisecondsSinceEpoch}',
          'judul': '${pick(s, ['title', 'name', 'judul', 'setlist']) ?? 'Show theater'}',
          'jenis': group.contains('theater') ? 'theater' : (group.contains('live') ? 'live' : 'event'),
          'tanggal_mulai': d.toUtc().toIso8601String(),
          'lokasi': pick(s, ['venue', 'location', 'lokasi'])?.toString() ?? 'JKT48 Theater',
          'status': team != null && team.isNotEmpty ? 'Tim $team' : pick(s, ['status'])?.toString(),
          'gambar_url': urlOf(pick(s, ['banner', 'poster', 'show_image_url', 'image', 'img', 'thumbnail', 'photo'])),
          'deskripsi': pick(s, ['description', 'deskripsi', 'setlist', 'note', 'notes', 'detail'])?.toString(),
          'anggota': namesOf(pick(s, ['members', 'member', 'lineup', 'cast', 'anggota'])),
        });
      }
    }
    return out;
  }

  Map<String, dynamic> _mapNews(Map<String, dynamic> n) {
    final d = parseDate(pick(n, ['date', 'created_at', 'published_at', 'time', 'tanggal']));
    final cat = pick(n, ['category', 'kategori'])?.toString();
    return {
      'id': '${pick(n, ['id', 'news_id', 'slug', 'title', 'judul'])}',
      'slug': pick(n, ['slug'])?.toString(),
      'judul': '${pick(n, ['title', 'judul']) ?? '-'}',
      'konten': pick(n, ['content', 'body'])?.toString(),
      'sumber': cat == null || cat.isEmpty ? 'JKT48' : 'JKT48 · $cat',
      'sumber_url': urlOf(pick(n, ['url', 'link'])),
      'gambar_url': urlOf(pick(n, ['image_url', 'image', 'img', 'thumbnail', 'cover', 'photo'])),
      'tanggal': (d ?? DateTime.now()).toUtc().toIso8601String(),
    };
  }

  // ---------- Data ----------
  Future<Loaded<List<Member>>> members() async {
    final r = await _fetch('c2_members', () async {
      final l = asList(await Jkc.get('/api/member'), ['members', 'member']).map(_mapMember).toList();
      l.sort((a, b) => (a['nama'] as String).compareTo(b['nama'] as String));
      return l;
    });
    return Loaded(r.data.map(Member.fromJson).toList(), r.fromCache, r.updatedAt);
  }

  Future<Loaded<List<Schedule>>> schedules() async {
    final r = await _fetch('c2_schedules', () async => _mapSchedules(await Jkc.get('/api/theater')));
    final from = DateTime.now().subtract(const Duration(hours: 3));
    final list = r.data.map(Schedule.fromJson).where((s) => s.mulai.isAfter(from)).toList()
      ..sort((a, b) => a.mulai.compareTo(b.mulai));
    return Loaded(list, r.fromCache, r.updatedAt);
  }

  Future<Loaded<List<NewsItem>>> news() async {
    final r = await _fetch('c2_news', () async =>
        asList(await Jkc.get('/api/news', {'page': '1', 'perpage': '20'}), ['news']).map(_mapNews).toList());
    final list = r.data.map(NewsItem.fromJson).toList()..sort((a, b) => b.tanggal.compareTo(a.tanggal));
    return Loaded(list, r.fromCache, r.updatedAt);
  }

  // ---- Oshi & favorit (per akun/perangkat, dilindungi RLS) ----
  String? get _uid => _db.auth.currentUser?.id;

  Future<void> setOshi(String? memberId) async {
    if (_uid == null) return;
    await _db.from('devices').upsert({'id': _uid, 'oshi_member_id': memberId});
  }

  Future<String?> getOshiId() async {
    if (_uid == null) return null;
    final r = await _db.from('devices').select('oshi_member_id').eq('id', _uid!).maybeSingle();
    return r?['oshi_member_id'] as String?;
  }

  Future<Set<String>> favoriteIds(String tipe) async {
    if (_uid == null) return {};
    final r = await _db.from('favorites').select('ref_id').eq('tipe', tipe);
    return {for (final x in r) x['ref_id'] as String};
  }

  Future<void> toggleFavorite(String tipe, String refId, bool on) async {
    if (_uid == null) return;
    await _db.from('devices').upsert({'id': _uid});
    if (on) {
      await _db.from('favorites').upsert(
          {'device_id': _uid, 'tipe': tipe, 'ref_id': refId},
          onConflict: 'device_id,tipe,ref_id');
    } else {
      await _db.from('favorites').delete().eq('tipe', tipe).eq('ref_id', refId);
    }
  }
}
