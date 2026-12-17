import 'package:flutter/material.dart';

import '../../show.dart';
import '../../theme.dart';
import '../admin/admin_screen.dart';
import '../auth/auth_nav.dart';
import '../widgets.dart';
import 'redeem_screen.dart';
import 'show_watch_screen.dart';

void _snack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));
}

/// Alur membuka show: wajib login -> (gratis: otomatis | berbayar: konfirmasi & potong token
/// atau redeem kode) -> nonton. Mengembalikan true bila saldo/unlock berubah.
Future<bool> openShow(BuildContext context, ShowRepository repo, ShowItem s) async {
  if (s.state == ShowState.ended && !s.replayEnabled) {
    _snack(context, 'Replay show ini belum tersedia.');
    return false;
  }
  if (!await requireLogin(context,
      reason: 'Login diperlukan untuk membuka show. Akses dan transaksi token kamu disimpan di akun.')) {
    return false;
  }
  if (!context.mounted) return false;

  var changed = false;
  try {
    var unlocked = await repo.isUnlocked(s.slug);
    var bal = await repo.balance();

    if (!unlocked && s.isFree) {
      final r = await repo.unlock(s.slug); // otomatis
      if (!r.ok) {
        if (context.mounted) _snack(context, r.message);
        return changed;
      }
      unlocked = true;
      changed = true;
    } else if (!unlocked) {
      if (bal < s.cost) {
        final go = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Token tidak cukup'),
            content: Text('Show ini butuh ${s.cost} token, saldo kamu $bal. Tukar kode redeem untuk menambah token.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Redeem token')),
            ],
          ),
        );
        if (go != true || !context.mounted) return changed;
        await Navigator.push(context, MaterialPageRoute(builder: (_) => RedeemScreen(repo: repo)));
        changed = true; // saldo mungkin berubah
        if (!context.mounted) return changed;
        unlocked = await repo.isUnlocked(s.slug); // kode khusus show bisa langsung membuka
        bal = await repo.balance();
        if (!unlocked && bal < s.cost) return changed;
      }
      if (!unlocked) {
        if (!context.mounted) return changed;
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Buka show?'),
            content: Text('${s.title}\n\nBiaya ${s.cost} token. Saldo ${bal} → ${bal - s.cost}.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Buka')),
            ],
          ),
        );
        if (ok != true || !context.mounted) return changed;
        final r = await repo.unlock(s.slug);
        if (!r.ok) {
          if (context.mounted) _snack(context, r.message);
          return changed;
        }
        unlocked = true;
        changed = true;
      }
    }

    if (!context.mounted) return changed;
    if (s.state == ShowState.upcoming) {
      _snack(context, s.start != null ? 'Show terbuka. Mulai ${wibLengkap(s.start!)}.' : 'Show terbuka. Belum dimulai.');
      return changed;
    }
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ShowWatchScreen(repo: repo, item: s)));
  } catch (_) {
    if (context.mounted) _snack(context, 'Terjadi masalah. Cek koneksi lalu coba lagi.');
  }
  return changed;
}

/// Tab Show: live show, jadwal, replay. Terpisah dari tab Stream (live member).
class ShowScreen extends StatefulWidget {
  const ShowScreen({super.key});
  @override
  State<ShowScreen> createState() => _ShowScreenState();
}

class _ShowScreenState extends State<ShowScreen> {
  final _repo = ShowRepository();
  late Future<ShowBundle> _f = _repo.load();
  int _seg = 0; // 0 live & jadwal, 1 replay
  bool _admin = false;

  @override
  void initState() {
    super.initState();
    _repo.isAdmin().then((v) {
      if (mounted) setState(() => _admin = v);
    });
  }

  Future<void> _reload() async {
    setState(() => _f = _repo.load());
    try {
      await _f;
    } catch (_) {}
  }

  Future<void> _open(ShowItem s) async {
    await openShow(context, _repo, s);
    if (!mounted) return;
    _reload(); // saldo / status unlock / login bisa berubah
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return FutureBuilder<ShowBundle>(
      future: _f,
      builder: (context, snap) {
        final b = snap.data;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 4),
            child: Row(children: [
              Expanded(child: Text('SHOW', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.5))),
              if (_admin)
                IconButton(
                  tooltip: 'Admin',
                  icon: const Icon(Icons.admin_panel_settings_rounded, color: C.accent),
                  onPressed: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => AdminScreen(repo: _repo)));
                    if (mounted) _reload();
                  },
                ),
              _tokenChip(b),
            ]),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              children: [
                for (final e in const ['Live & Jadwal', 'Replay'].indexed)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(e.$2),
                      selected: _seg == e.$1,
                      onSelected: (_) => setState(() => _seg = e.$1),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(child: _body(snap)),
        ]);
      },
    );
  }

  Widget _tokenChip(ShowBundle? b) {
    if (!_repo.loggedIn) {
      return TextButton.icon(
        onPressed: () async {
          await requireLogin(context);
          if (mounted) _reload();
        },
        icon: const Icon(Icons.login_rounded, size: 18),
        label: const Text('Masuk'),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: ActionChip(
        avatar: const Icon(Icons.toll_rounded, size: 18, color: C.red),
        label: Text('${b?.balance ?? 0}', style: const TextStyle(fontWeight: FontWeight.w800)),
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => RedeemScreen(repo: _repo)));
          if (mounted) _reload();
        },
      ),
    );
  }

  Widget _body(AsyncSnapshot<ShowBundle> snap) {
    if (snap.connectionState != ConnectionState.done) return const SkeletonList();
    if (snap.hasError) {
      return ErrorState(
        onRetry: _reload,
        text: 'Tidak bisa memuat show.\nPastikan koneksi aktif dan skema database Show sudah dipasang.',
      );
    }
    final b = snap.data!;
    final live = b.items.where((i) => i.state != ShowState.ended).toList()
      ..sort((a, c) {
        if (a.state != c.state) return a.state == ShowState.live ? -1 : 1;
        return (a.start ?? DateTime(2100)).compareTo(c.start ?? DateTime(2100));
      });
    final replay = b.items.where((i) => i.state == ShowState.ended && i.replayEnabled).toList()
      ..sort((a, c) => (c.start ?? DateTime(1970)).compareTo(a.start ?? DateTime(1970)));
    final items = _seg == 0 ? live : replay;

    // Semua sumber API gagal dan katalog kosong: jangan bilang "tidak ada show".
    if (b.apiFailed && b.items.isEmpty) {
      return ErrorState(onRetry: _reload, text: 'Tidak bisa memuat daftar show.\nCek koneksi atau kuota API key.');
    }
    if (items.isEmpty) {
      return RefreshIndicator(
        color: C.red,
        onRefresh: _reload,
        child: ListView(children: [
          SizedBox(
            height: 320,
            child: EmptyState(
              text: _seg == 0 ? 'Belum ada show live atau jadwal saat ini.' : 'Belum ada replay show.',
              icon: _seg == 0 ? Icons.theater_comedy_rounded : Icons.history_rounded,
            ),
          ),
        ]),
      );
    }
    return RefreshIndicator(
      color: C.red,
      onRefresh: _reload,
      child: ListView.builder(
        itemCount: items.length + (b.apiFailed ? 1 : 0),
        itemBuilder: (_, i) {
          if (b.apiFailed && i == 0) {
            return const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('Sebagian daftar show gagal dimuat. Tarik ke bawah untuk coba lagi.',
                  style: TextStyle(color: C.text2, fontSize: 12)),
            );
          }
          final s = items[i - (b.apiFailed ? 1 : 0)];
          return Entrance(index: i, child: _card(s, b.unlocked.contains(s.slug)));
        },
      ),
    );
  }

  Widget _card(ShowItem s, bool unlocked) {
    final String stateLabel;
    switch (s.state) {
      case ShowState.live:
        stateLabel = 'LIVE';
      case ShowState.upcoming:
        stateLabel = s.start != null ? 'Mulai ${wibLengkap(s.start!)}' : 'Segera';
      case ShowState.ended:
        stateLabel = 'REPLAY${s.start != null ? ' · ${timeAgo(s.start!)}' : ''}';
    }
    final access = unlocked
        ? ('Terbuka', Icons.check_circle_rounded, Colors.green.shade700)
        : s.isFree
            ? ('Gratis · login', Icons.lock_open_rounded, C.accent)
            : ('${s.cost} token', Icons.lock_rounded, C.accent);
    return GlassCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.all(12),
      radius: 20,
      onTap: () => _open(s),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            width: 72,
            height: 72,
            child: s.poster != null
                ? Image.network(s.poster!, fit: BoxFit.cover, cacheWidth: 220, errorBuilder: (_, __, ___) => _ph(s.title))
                : _ph(s.title),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (s.state == ShowState.live) ...[
                Container(width: 8, height: 8, decoration: const BoxDecoration(color: C.red, shape: BoxShape.circle)),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(stateLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: s.state == ShowState.live ? C.red : C.text2,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5)),
              ),
            ]),
            Text(s.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 2),
            Row(children: [
              Icon(access.$2, size: 14, color: access.$3),
              const SizedBox(width: 4),
              Text(access.$1, style: TextStyle(color: access.$3, fontSize: 12, fontWeight: FontWeight.w700)),
            ]),
          ]),
        ),
        Icon(
          s.state == ShowState.upcoming ? Icons.event_available_rounded : Icons.play_circle_fill_rounded,
          color: C.red,
          size: 30,
        ),
      ]),
    );
  }

  Widget _ph(String name) => Container(
        color: C.pinkSoft,
        alignment: Alignment.center,
        child: Text(name.isEmpty ? '?' : name[0],
            style: const TextStyle(color: C.accent, fontSize: 26, fontWeight: FontWeight.w800)),
      );
}
