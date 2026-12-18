import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workmanager/workmanager.dart';

import 'tabs.dart';

// Nilai dari --dart-define dipakai kalau ada; kalau kosong, pakai project OSHI48HUB.
// (URL dan anon key Supabase memang publik; keamanan data dijaga RLS.)
const _urlEnv = String.fromEnvironment('SUPABASE_URL');
const _anonEnv = String.fromEnvironment('SUPABASE_ANON_KEY');
final String _url = _urlEnv.isNotEmpty ? _urlEnv : 'https://mjabzkpjrcekdgbzcxpc.supabase.co';
final String _anon = _anonEnv.isNotEmpty ? _anonEnv : 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im1qYWJ6a3BqcmNla2RnYnpjeHBjIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYzODQ1NDEsImV4cCI6MjExMTk2MDU0MX0.VEcwXoV2Sa2UxxEdQac36gb64cztFSY55WQdyoSp68g';
const kNotifOptIn = 'notif_opt_in';
const _kLastId = 'last_live_event_id';
const _kTask = 'oshi48_live_check';

/// Diisi saat notifikasi diketuk: nomor tab yang harus dibuka (lihat Tabs).
final ValueNotifier<int?> openTabRequest = ValueNotifier(null);

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    try {
      await LiveNotifier.init();
      await LiveNotifier.checkAndNotify();
    } catch (_) {}
    return true;
  });
}

/// Notifikasi member live (dengan foto member).
/// Server (Edge Function live-watch) mencatat live baru ke tabel live_events;
/// aplikasi membacanya lewat pengecekan berkala dan Realtime saat dibuka.
class LiveNotifier {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _inited = false;
  static RealtimeChannel? _ch;

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  static Future<void> init() async {
    if (_inited) return;
    _inited = true;
    await _plugin.initialize(
      const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
      onDidReceiveNotificationResponse: (_) => openTabRequest.value = Tabs.stream,
    );
    await _android?.createNotificationChannel(const AndroidNotificationChannel(
      'live_channel',
      'Live member',
      description: 'Pemberitahuan saat member mulai live',
      importance: Importance.high,
    ));
  }

  /// Dipanggil sekali saat aplikasi dibuka.
  static Future<void> initMain() async {
    await init();
    await Workmanager().initialize(callbackDispatcher);
    final d = await _plugin.getNotificationAppLaunchDetails();
    if (d?.didNotificationLaunchApp ?? false) openTabRequest.value = Tabs.stream;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(kNotifOptIn) == true) startForeground();
  }

  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(kNotifOptIn) == true;
  }

  /// Aktifkan: minta izin, jadwalkan pengecekan tiap 15 menit, dan dengarkan Realtime.
  static Future<bool> enable() async {
    await init();
    final granted = await _android?.requestNotificationsPermission() ?? true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kNotifOptIn, true);
    await Workmanager().registerPeriodicTask(
      _kTask,
      _kTask,
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
    );
    startForeground();
    return granted;
  }

  static Future<void> disable() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kNotifOptIn, false);
    await Workmanager().cancelByUniqueName(_kTask);
    final ch = _ch;
    _ch = null;
    if (ch != null) await Supabase.instance.client.removeChannel(ch);
  }

  static void startForeground() {
    if (_ch != null) return;
    _ch = Supabase.instance.client
        .channel('live-events')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'live_events',
          callback: (payload) async {
            final r = payload.newRecord;
            final id = r['id'];
            if (id is! int) return;
            final prefs = await SharedPreferences.getInstance();
            await prefs.reload();
            if (id <= (prefs.getInt(_kLastId) ?? 0)) return;
            await prefs.setInt(_kLastId, id);
            await show(r);
          },
        )
        .subscribe();
  }

  /// Ambil live baru dari tabel live_events (tidak memakai kuota API JKT48Connect).
  static Future<int> checkAndNotify() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    if (prefs.getBool(kNotifOptIn) != true) return 0;
    final last = prefs.getInt(_kLastId);
    final client = HttpClient();
    try {
      final q = last == null
          ? 'select=id&order=id.desc&limit=1'
          : 'select=id,name,image_url,stream_url,platform&order=id.asc&limit=10&id=gt.$last';
      final req = await client.getUrl(Uri.parse('$_url/rest/v1/live_events?$q'));
      req.headers
        ..set('apikey', _anon)
        ..set('Authorization', 'Bearer $_anon');
      final res = await req.close().timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return 0;
      final rows = jsonDecode(await res.transform(utf8.decoder).join()) as List;
      if (last == null) {
        // Pengecekan pertama: tandai posisi terakhir tanpa membanjiri notifikasi lama.
        await prefs.setInt(_kLastId, rows.isEmpty ? 0 : (rows.first['id'] as int));
        return 0;
      }
      var n = 0;
      for (final r in rows) {
        await show(Map<String, dynamic>.from(r as Map));
        await prefs.setInt(_kLastId, r['id'] as int);
        n++;
      }
      return n;
    } finally {
      client.close();
    }
  }

  static Future<String?> _download(String url) async {
    final c = HttpClient();
    try {
      final req = await c.getUrl(Uri.parse(url));
      req.headers.set('User-Agent', 'Mozilla/5.0 OSHI48HUB');
      final res = await req.close().timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return null;
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/live_${url.hashCode}.jpg');
      await res.pipe(f.openWrite());
      return f.path;
    } catch (_) {
      return null;
    } finally {
      c.close();
    }
  }

  static Future<void> show(Map<String, dynamic> r) async {
    await init();
    final name = '${r['name'] ?? 'Member'}';
    final img = r['image_url'];
    final path = img is String && img.isNotEmpty ? await _download(img) : null;
    final bitmap = path != null ? FilePathAndroidBitmap(path) : null;
    final details = AndroidNotificationDetails(
      'live_channel',
      'Live member',
      channelDescription: 'Pemberitahuan saat member mulai live',
      importance: Importance.high,
      priority: Priority.high,
      largeIcon: bitmap,
      styleInformation: bitmap == null
          ? null
          : BigPictureStyleInformation(
              bitmap,
              largeIcon: bitmap,
              contentTitle: '$name sedang live!',
              summaryText: 'Ketuk untuk menonton di OSHI48HUB',
              hideExpandedLargeIcon: true,
            ),
    );
    final id = (r['id'] is int) ? (r['id'] as int) % (1 << 30) : DateTime.now().millisecondsSinceEpoch % (1 << 30);
    await _plugin.show(id, '$name sedang live!', 'Ketuk untuk menonton di OSHI48HUB',
        NotificationDetails(android: details),
        payload: 'live');
  }
}
