import 'package:supabase_flutter/supabase_flutter.dart';

import 'jkc.dart';
import 'screens/live_screen.dart' show liveImage, liveWhen;
import 'screens/stream_screen.dart' show loadGold, goldSlug;

enum ShowState { live, upcoming, ended }

class ShowSettings {
  final String access; // 'free' | 'token'
  final int cost;
  const ShowSettings(this.access, this.cost);
}

class ShowItem {
  final String slug, title, access;
  final String? poster;
  final DateTime? start;
  final ShowState state;
  final int cost;
  final bool replayEnabled, chatEnabled, hidden, inCatalog;

  /// Respons mentah dari API (bisa null untuk show yang hanya ada di katalog).
  final Map<String, dynamic>? api;

  /// Baris katalog mentah (null bila admin belum mengatur show ini).
  final Map<String, dynamic>? catalog;

  const ShowItem({
    required this.slug,
    required this.title,
    required this.access,
    required this.cost,
    required this.state,
    required this.replayEnabled,
    required this.chatEnabled,
    required this.hidden,
    required this.inCatalog,
    this.poster,
    this.start,
    this.api,
    this.catalog,
  });

  bool get isFree => access == 'free' || cost <= 0;
}

class ShowBundle {
  final List<ShowItem> items;
  final ShowSettings settings;
  final Set<String> unlocked;
  final int balance;
  final bool apiFailed;
  const ShowBundle(this.items, this.settings, this.unlocked, this.balance, this.apiFailed);
}

/// Hasil rpc unlock_show / redeem_token.
class RpcResult {
  final bool ok;
  final String? error, slug;
  final int balance, cost, tokens;
  final bool already;
  const RpcResult({
    required this.ok,
    this.error,
    this.slug,
    this.balance = 0,
    this.cost = 0,
    this.tokens = 0,
    this.already = false,
  });

  factory RpcResult.from(dynamic r) {
    final m = r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{};
    int n(dynamic v) => v is num ? v.toInt() : 0;
    return RpcResult(
      ok: m['ok'] == true,
      error: m['error'] as String?,
      slug: m['slug'] as String?,
      balance: n(m['balance']),
      cost: n(m['cost']),
      tokens: n(m['tokens']),
      already: m['already'] == true,
    );
  }

  String get message {
    switch (error) {
      case 'LOGIN_REQUIRED':
        return 'Login dulu untuk melanjutkan.';
      case 'INVALID_CODE':
        return 'Kode tidak valid, kedaluwarsa, atau sudah habis dipakai.';
      case 'ALREADY_USED':
        return 'Kamu sudah memakai kode ini.';
      case 'TOO_MANY_ATTEMPTS':
        return 'Terlalu banyak percobaan salah. Coba lagi 10 menit lagi.';
      case 'INSUFFICIENT_TOKENS':
        return 'Token tidak cukup (saldo $balance, butuh $cost).';
      case 'INVALID_SHOW':
        return 'Show tidak valid.';
      case 'USER_NOT_FOUND':
        return 'Username tidak ditemukan.';
      default:
        return 'Gagal. Coba lagi.';
    }
  }
}

class ChatMsg {
  final int id;
  final String userId, username, message, slug;
  final DateTime createdAt;
  ChatMsg(this.id, this.userId, this.username, this.message, this.slug, this.createdAt);

  factory ChatMsg.fromJson(Map<String, dynamic> j) => ChatMsg(
        (j['id'] as num).toInt(),
        '${j['user_id']}',
        '${j['username'] ?? 'user'}',
        '${j['message'] ?? ''}',
        '${j['slug'] ?? ''}',
        DateTime.tryParse('${j['created_at']}')?.toLocal() ?? DateTime.now(),
      );
}

/// Status show. Skema API IDN Live Plus tidak pasti, jadi dibaca defensif;
/// admin selalu bisa menimpa lewat kolom `status` di katalog.
ShowState detectShowState(Map<String, dynamic>? api, String? forced, DateTime? start) {
  switch (forced) {
    case 'live':
      return ShowState.live;
    case 'upcoming':
      return ShowState.upcoming;
    case 'ended':
      return ShowState.ended;
  }
  if (api == null) return ShowState.ended; // hanya ada di katalog = replay
  if (api['is_live'] == true || api['live'] == true) return ShowState.live;
  final s = '${pick(api, ['status', 'state', 'live_status']) ?? ''}'.toLowerCase();
  if (RegExp(r'upcoming|schedul|soon|coming|wait').hasMatch(s)) return ShowState.upcoming;
  if (RegExp(r'end|finish|done|replay|vod|offline|past|not.?live').hasMatch(s)) return ShowState.ended;
  if (RegExp(r'live|onair|on_air|ongoing|streaming').hasMatch(s)) return ShowState.live;
  if (bestStream(api) != null) return ShowState.live;
  if (start != null) {
    final diff = DateTime.now().difference(start);
    if (diff.isNegative) return ShowState.upcoming;
    return diff.inHours < 6 ? ShowState.live : ShowState.ended;
  }
  return ShowState.upcoming;
}

/// URL + header untuk memutar sebuah show (live maupun replay).
(String, Map<String, String>?) showStream(ShowItem s) {
  final direct = s.api == null ? null : bestStream(s.api!);
  final url = direct ?? goldSlugMaster(s.slug);
  final headers = url.contains('jkt48connect.com') ? goldHeaders() : null;
  return (url, headers);
}

class ShowRepository {
  final _db = Supabase.instance.client;

  String? get uid => _db.auth.currentUser?.id;
  bool get loggedIn {
    final u = _db.auth.currentUser;
    return u != null && !u.isAnonymous;
  }

  // ---------- Daftar show ----------
  Future<ShowBundle> load({bool includeHidden = false}) async {
    var api = <Map<String, dynamic>>[];
    var apiFailed = false;
    try {
      api = await loadGold();
    } catch (_) {
      apiFailed = true;
    }

    final catRows = await _db.from('show_catalog').select();
    final cat = <String, Map<String, dynamic>>{
      for (final r in catRows) '${r['slug']}': Map<String, dynamic>.from(r),
    };
    final st = await _db.from('show_settings').select().eq('id', 1).maybeSingle();
    final settings = st == null
        ? const ShowSettings('token', 1)
        : ShowSettings('${st['default_access']}', (st['default_cost'] as num?)?.toInt() ?? 1);

    var unlocked = <String>{};
    var balance = 0;
    if (loggedIn) {
      final u = await _db.from('show_unlocks').select('slug');
      unlocked = {for (final r in u) '${r['slug']}'};
      balance = await this.balance();
    }

    final items = <ShowItem>[];
    final seen = <String>{};
    for (final a in api) {
      final slug = goldSlug(a);
      if (slug == null || !seen.add(slug)) continue;
      items.add(_build(slug, a, cat[slug], settings));
    }
    for (final e in cat.entries) {
      if (seen.contains(e.key)) continue;
      items.add(_build(e.key, null, e.value, settings));
    }
    final visible = includeHidden ? items : items.where((i) => !i.hidden).toList();
    return ShowBundle(visible, settings, unlocked, balance, apiFailed);
  }

  ShowItem _build(String slug, Map<String, dynamic>? a, Map<String, dynamic>? c, ShowSettings s) {
    final catTitle = (c?['title'] as String?)?.trim();
    final apiTitle = a == null ? null : pick(a, ['title', 'name', 'show_title', 'setlist'])?.toString();
    final title = (catTitle != null && catTitle.isNotEmpty) ? catTitle : (apiTitle ?? 'Show');

    DateTime? start;
    final cs = c?['starts_at'];
    if (cs != null) start = DateTime.tryParse('$cs')?.toLocal();
    if (start == null && a != null) {
      start = parseDate(pick(a, ['start_date', 'start_time', 'scheduled_at', 'schedule_time', 'showtime'])) ??
          liveWhen(a);
    }

    String? poster = c?['poster_url'] as String?;
    if (poster == null || poster.isEmpty) {
      poster = a == null
          ? null
          : liveImage(a) ?? urlOf(pick(a, ['banner', 'poster', 'show_image_url', 'image', 'img', 'thumbnail']));
    }

    return ShowItem(
      slug: slug,
      title: title,
      poster: poster,
      start: start,
      state: detectShowState(a, c?['status'] as String?, start),
      access: (c?['access'] as String?) ?? s.access,
      cost: (c?['token_cost'] as num?)?.toInt() ?? s.cost,
      replayEnabled: c?['replay_enabled'] != false,
      chatEnabled: c?['chat_enabled'] != false,
      hidden: c?['hidden'] == true,
      inCatalog: c != null,
      api: a,
      catalog: c,
    );
  }

  // ---------- Token & unlock ----------
  Future<int> balance() async {
    final id = uid;
    if (id == null) return 0;
    final r = await _db.from('token_wallets').select('balance').eq('user_id', id).maybeSingle();
    return (r?['balance'] as num?)?.toInt() ?? 0;
  }

  Future<bool> isUnlocked(String slug) async {
    final id = uid;
    if (id == null || !loggedIn) return false;
    final r = await _db.from('show_unlocks').select('slug').eq('user_id', id).eq('slug', slug).maybeSingle();
    return r != null;
  }

  Future<RpcResult> unlock(String slug) async =>
      RpcResult.from(await _db.rpc('oshi_unlock_show', params: {'p_slug': slug}));

  Future<RpcResult> redeem(String code) async =>
      RpcResult.from(await _db.rpc('oshi_redeem_token', params: {'p_code': code}));

  Future<List<Map<String, dynamic>>> myTransactions() async {
    final id = uid;
    if (id == null) return [];
    final r = await _db
        .from('token_transactions')
        .select()
        .eq('user_id', id)
        .order('id', ascending: false)
        .limit(50);
    return [for (final x in r) Map<String, dynamic>.from(x)];
  }

  // ---------- Chat ----------
  Future<List<ChatMsg>> chatHistory(String slug, {int limit = 100}) async {
    final r = await _db
        .from('show_chat')
        .select()
        .eq('slug', slug)
        .order('id', ascending: false)
        .limit(limit);
    return [for (final x in r.reversed) ChatMsg.fromJson(Map<String, dynamic>.from(x))];
  }

  Future<ChatMsg> sendChat(String slug, String text) async {
    final r = await _db.from('show_chat').insert({'slug': slug, 'message': text}).select().single();
    return ChatMsg.fromJson(Map<String, dynamic>.from(r));
  }

  RealtimeChannel subscribeChat(
    String slug, {
    required void Function(ChatMsg) onInsert,
    required void Function(int) onDelete,
  }) {
    final ch = _db.channel('show-chat-$slug');
    ch
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'show_chat',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'slug', value: slug),
          callback: (p) => onInsert(ChatMsg.fromJson(Map<String, dynamic>.from(p.newRecord))),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'show_chat',
          callback: (p) {
            final id = p.oldRecord['id'];
            if (id is num) onDelete(id.toInt());
          },
        )
        .subscribe();
    return ch;
  }

  Future<void> closeChannel(RealtimeChannel ch) => _db.removeChannel(ch);

  // ---------- Admin ----------
  bool? _isAdmin;
  Future<bool> isAdmin() async {
    if (!loggedIn) return false;
    if (_isAdmin != null) return _isAdmin!;
    try {
      _isAdmin = (await _db.rpc('oshi_is_admin')) == true;
    } catch (_) {
      _isAdmin = false;
    }
    return _isAdmin!;
  }

  Future<void> adminSaveSettings(String access, int cost) =>
      _db.from('show_settings').update({'default_access': access, 'default_cost': cost}).eq('id', 1);

  Future<void> adminSaveShow(Map<String, dynamic> row) async {
    await _db.from('show_catalog').upsert({...row, 'updated_at': DateTime.now().toUtc().toIso8601String()});
  }

  Future<void> adminDeleteShow(String slug) => _db.from('show_catalog').delete().eq('slug', slug);

  Future<String> adminCreateCode({
    required int tokens,
    required int maxUses,
    required int days,
    String? slug,
    String? note,
  }) async {
    final r = await _db.rpc('admin_create_code', params: {
      'p_tokens': tokens,
      'p_max_uses': maxUses,
      'p_days': days,
      'p_slug': slug,
      'p_note': note,
    });
    return '$r';
  }

  Future<List<Map<String, dynamic>>> adminCodes() async {
    final r = await _db.from('token_codes').select().order('created_at', ascending: false).limit(100);
    return [for (final x in r) Map<String, dynamic>.from(x)];
  }

  Future<void> adminSetCodeActive(String code, bool active) =>
      _db.from('token_codes').update({'active': active}).eq('code', code);

  Future<void> adminDeleteCode(String code) => _db.from('token_codes').delete().eq('code', code);

  Future<RpcResult> adminGrant(String username, int amount, String? note) async => RpcResult.from(
      await _db.rpc('admin_grant_tokens', params: {'p_username': username, 'p_amount': amount, 'p_note': note}));

  Future<List<Map<String, dynamic>>> adminTransactions({int limit = 100}) async {
    final r = await _db.rpc('admin_transactions', params: {'p_limit': limit});
    return [for (final x in (r as List)) Map<String, dynamic>.from(x as Map)];
  }

  Future<List<ChatMsg>> adminRecentChat({int limit = 100}) async {
    final r = await _db.from('show_chat').select().order('id', ascending: false).limit(limit);
    return [for (final x in r) ChatMsg.fromJson(Map<String, dynamic>.from(x))];
  }

  Future<void> adminDeleteChat(int id) => _db.from('show_chat').delete().eq('id', id);

  Future<void> adminMute(String userId, int minutes) =>
      _db.rpc('admin_mute', params: {'p_user': userId, 'p_minutes': minutes});
}
