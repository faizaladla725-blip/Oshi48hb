import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Klien ke proxy Edge Function (API key JKT48Connect ada di server, bukan di aplikasi).
class Jkc {
  static Future<dynamic> get(String path, [Map<String, String>? q]) async {
    final r = await Supabase.instance.client.functions
        .invoke(
          'jkc-proxy',
          method: HttpMethod.get,
          queryParameters: {'path': path, ...?q},
        )
        .timeout(const Duration(seconds: 20));
    final d = r.data;
    if (d is String) {
      try {
        return jsonDecode(d);
      } catch (_) {}
    }
    return d;
  }
}

/// Ambil daftar objek dari bentuk respons yang bisa berbeda-beda.
List<Map<String, dynamic>> asList(dynamic j, [List<String> keys = const []]) {
  if (j is String) {
    try {
      j = jsonDecode(j);
    } catch (_) {
      return [];
    }
  }
  if (j is List) {
    return j.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }
  if (j is Map) {
    for (final k in [...keys, 'data', 'results', 'items']) {
      final v = j[k];
      if (v is List) return asList(v);
    }
    for (final v in j.values) {
      if (v is List && v.isNotEmpty && v.first is Map) return asList(v);
    }
  }
  return [];
}

dynamic pick(Map m, List<String> keys) {
  for (final k in keys) {
    final v = m[k];
    if (v != null && v.toString().isNotEmpty) return v;
  }
  return null;
}

/// URL dari string http atau objek {url: ...}. Path relatif /api/... dilengkapi host.
String? urlOf(dynamic v) {
  String? fix(dynamic x) {
    if (x is! String) return null;
    if (x.startsWith('http')) return x;
    if (x.startsWith('/api/')) return 'https://everythingjkt48.my.id$x';
    return null;
  }

  if (v is Map) return fix(v['url']);
  return fix(v);
}

/// Cari URL HLS (.m3u8) di mana pun di dalam objek.
String? findM3u8(dynamic v) {
  if (v is String) {
    return (v.startsWith('http') && v.contains('.m3u8')) ? v : null;
  }
  if (v is Map) {
    for (final x in v.values) {
      final r = findM3u8(x);
      if (r != null) return r;
    }
  }
  if (v is List) {
    for (final x in v) {
      final r = findM3u8(x);
      if (r != null) return r;
    }
  }
  return null;
}

DateTime? parseDate(dynamic v) {
  if (v == null) return null;
  if (v is num) {
    final n = v.toInt();
    return DateTime.fromMillisecondsSinceEpoch(n > 20000000000 ? n : n * 1000, isUtc: true);
  }
  final str = v.toString().trim();
  final d = DateTime.tryParse(str);
  if (d == null) return null;
  final hasTime = str.contains('T') || str.contains(' ');
  final hasZone = RegExp(r'(Z|[+-]\d\d:?\d\d)$', caseSensitive: false).hasMatch(str);
  if (hasTime && !hasZone) {
    // Waktu tanpa zona dari sumber Indonesia dianggap WIB (UTC+7).
    return DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second).subtract(const Duration(hours: 7));
  }
  return d;
}

/// Gabungkan daftar nama (list string / list objek) jadi "A, B, C".
String? namesOf(dynamic v) {
  if (v is String) return v.isEmpty ? null : v;
  if (v is List) {
    final out = <String>[];
    for (final x in v) {
      if (x is String) {
        out.add(x);
      } else if (x is Map) {
        final n = pick(x, ['name', 'nama', 'nickname']);
        if (n != null) out.add('$n');
      }
    }
    return out.isEmpty ? null : out.join(', ');
  }
  return null;
}

/// HTML sederhana -> teks biasa dengan paragraf.
String htmlToText(String s) {
  var t = s
      .replaceAll(RegExp(r'<\s*br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</\s*(p|div|h[1-6]|li)\s*>', caseSensitive: false), '\n\n')
      .replaceAll(RegExp(r'<[^>]+>'), '');
  t = t
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>');
  return t.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

/// URL HLS terbaik dari objek live/recent.
String? bestStream(Map it) {
  for (final k in ['stream_url', 'proxy_url', 'worker_stream_url', 'original_stream_url']) {
    final v = it[k];
    if (v is String && v.startsWith('http')) return v;
  }
  final pb = it['playback'];
  if (pb is Map && pb['stream_url'] is String && '${pb['stream_url']}'.startsWith('http')) {
    return pb['stream_url'] as String;
  }
  final rs = it['recording_session'];
  if (rs is Map && rs['stream_url'] is String && '${rs['stream_url']}'.startsWith('http')) {
    return rs['stream_url'] as String;
  }
  return findM3u8(it);
}

/// Kunci hotlink untuk gateway playback GOLD/IDN Live Plus.
/// Hanya master playlist yang butuh; sub-playlist & segmen terbuka.
const goldReferer = 'https://xvistream.biz.id/';

/// URL master playlist siaran GOLD yang sedang live.
/// Endpoint butuh header Referer, jadi pemutar mengambilnya dengan header itu.
String goldLiveMaster() => 'https://st.jkt48connect.com/api/v2/stream/playback';

/// URL master playlist satu show GOLD berdasarkan slug.
String goldSlugMaster(String slug) =>
    'https://st.jkt48connect.com/api/v2/stream/${Uri.encodeComponent(slug)}';

/// Header untuk permintaan master playlist GOLD.
Map<String, String> goldHeaders() => {'Referer': goldReferer, 'Origin': goldReferer};

/// Hapus akhiran " JKT48" pada nama (mis. "Indah JKT48" -> "Indah").
String cleanName(String s) => s.replaceAll(RegExp(r'\s*JKT48\s*$', caseSensitive: false), '').trim();
