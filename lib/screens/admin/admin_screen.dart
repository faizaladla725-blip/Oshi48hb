import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../show.dart';
import '../../theme.dart';
import '../show/show_chat.dart';
import '../widgets.dart';

void _snack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));
}

/// Menu admin: atur show (gratis/token), kode token, transaksi, moderasi chat.
/// Keamanan sebenarnya ada di RLS/fungsi database; layar ini hanya UI.
class AdminScreen extends StatelessWidget {
  final ShowRepository repo;
  const AdminScreen({super.key, required this.repo});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: repo.isAdmin(),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator(color: C.red)));
        }
        if (snap.data != true) {
          return Scaffold(
            appBar: AppBar(title: const Text('Admin')),
            body: const EmptyState(text: 'Akses ditolak. Akun ini bukan admin.', icon: Icons.block_rounded),
          );
        }
        return DefaultTabController(
          length: 4,
          child: Scaffold(
            backgroundColor: C.bg,
            appBar: AppBar(
              title: const Text('Admin'),
              bottom: const TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
                Tab(text: 'Show'),
                Tab(text: 'Token'),
                Tab(text: 'Transaksi'),
                Tab(text: 'Chat'),
              ]),
            ),
            body: AppBackground(
              child: TabBarView(children: [
                _ShowsTab(repo: repo),
                _CodesTab(repo: repo),
                _TxTab(repo: repo),
                _ChatTab(repo: repo),
              ]),
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------- Show
class _ShowsTab extends StatefulWidget {
  final ShowRepository repo;
  const _ShowsTab({required this.repo});
  @override
  State<_ShowsTab> createState() => _ShowsTabState();
}

class _ShowsTabState extends State<_ShowsTab> with AutomaticKeepAliveClientMixin {
  late Future<ShowBundle> _f = widget.repo.load(includeHidden: true);
  final _cost = TextEditingController();
  String _access = 'token';
  bool _init = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _cost.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() => _f = widget.repo.load(includeHidden: true));
    try {
      await _f;
    } catch (_) {}
  }

  Future<void> _saveSettings() async {
    final c = int.tryParse(_cost.text.trim());
    if (c == null || c < 0) {
      _snack(context, 'Biaya harus angka 0 atau lebih.');
      return;
    }
    try {
      await widget.repo.adminSaveSettings(_access, c);
      if (mounted) _snack(context, 'Pengaturan default disimpan.');
    } catch (_) {
      if (mounted) _snack(context, 'Gagal menyimpan.');
    }
  }

  Future<void> _edit({ShowItem? item}) async {
    final slug = TextEditingController(text: item?.slug ?? '');
    final title = TextEditingController(text: item?.catalog?['title'] as String? ?? '');
    final cost = TextEditingController(text: '${item?.catalog?['token_cost'] ?? ''}');
    String? access = item?.catalog?['access'] as String?;
    String? status = item?.catalog?['status'] as String?;
    var replay = item?.replayEnabled ?? true;
    var chat = item?.chatEnabled ?? true;
    var hidden = item?.hidden ?? false;
    final cur = item;
    final isNew = cur == null;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(isNew ? 'Tambah show' : 'Atur show'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: slug,
                enabled: isNew,
                decoration: const InputDecoration(labelText: 'Slug / ID show'),
              ),
              TextField(controller: title, decoration: const InputDecoration(labelText: 'Judul (kosong = dari API)')),
              DropdownButtonFormField<String?>(
                value: access,
                decoration: const InputDecoration(labelText: 'Akses'),
                items: const [
                  DropdownMenuItem(value: null, child: Text('Ikut default')),
                  DropdownMenuItem(value: 'free', child: Text('Gratis (otomatis setelah login)')),
                  DropdownMenuItem(value: 'token', child: Text('Token')),
                ],
                onChanged: (v) => setD(() => access = v),
              ),
              TextField(
                controller: cost,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Biaya token (kosong = default)'),
              ),
              DropdownButtonFormField<String?>(
                value: status,
                decoration: const InputDecoration(labelText: 'Status'),
                items: const [
                  DropdownMenuItem(value: null, child: Text('Otomatis dari API')),
                  DropdownMenuItem(value: 'upcoming', child: Text('Jadwal')),
                  DropdownMenuItem(value: 'live', child: Text('Live')),
                  DropdownMenuItem(value: 'ended', child: Text('Selesai (replay)')),
                ],
                onChanged: (v) => setD(() => status = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Replay aktif'),
                value: replay,
                onChanged: (v) => setD(() => replay = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Chat aktif'),
                value: chat,
                onChanged: (v) => setD(() => chat = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Sembunyikan dari pengguna'),
                value: hidden,
                onChanged: (v) => setD(() => hidden = v),
              ),
            ]),
          ),
          actions: [
            if (cur != null && cur.inCatalog)
              TextButton(
                onPressed: () async {
                  try {
                    await widget.repo.adminDeleteShow(cur.slug);
                    if (ctx.mounted) Navigator.pop(ctx, true);
                  } catch (_) {
                    if (ctx.mounted) _snack(ctx, 'Gagal menghapus.');
                  }
                },
                child: const Text('Reset', style: TextStyle(color: C.red)),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(
              onPressed: () async {
                final s = slug.text.trim();
                final c = cost.text.trim();
                if (s.isEmpty) {
                  _snack(ctx, 'Slug wajib diisi.');
                  return;
                }
                if (c.isNotEmpty && (int.tryParse(c) == null || int.parse(c) < 0)) {
                  _snack(ctx, 'Biaya harus angka 0 atau lebih.');
                  return;
                }
                try {
                  await widget.repo.adminSaveShow({
                    'slug': s,
                    'title': title.text.trim().isEmpty ? null : title.text.trim(),
                    'access': access,
                    'token_cost': c.isEmpty ? null : int.parse(c),
                    'status': status,
                    'replay_enabled': replay,
                    'chat_enabled': chat,
                    'hidden': hidden,
                  });
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (_) {
                  if (ctx.mounted) _snack(ctx, 'Gagal menyimpan.');
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    slug.dispose();
    title.dispose();
    cost.dispose();
    if (saved == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FutureBuilder<ShowBundle>(
      future: _f,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const SkeletonList();
        if (snap.hasError) return ErrorState(onRetry: _reload);
        final b = snap.data!;
        if (!_init) {
          _init = true;
          _access = b.settings.access;
          _cost.text = '${b.settings.cost}';
        }
        return RefreshIndicator(
          color: C.red,
          onRefresh: _reload,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            GlassCard(
              radius: 20,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Default semua show', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text('Dipakai bila show tidak diatur per-show di bawah.',
                    style: TextStyle(color: C.text2, fontSize: 12)),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'free', label: Text('Gratis (otomatis)')),
                    ButtonSegment(value: 'token', label: Text('Token')),
                  ],
                  selected: {_access},
                  onSelectionChanged: (v) => setState(() => _access = v.first),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _cost,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Biaya default (token)'),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(onPressed: _saveSettings, child: const Text('Simpan')),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            Row(children: [
              const Expanded(child: Text('Daftar show', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
              TextButton.icon(
                onPressed: () => _edit(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Tambah'),
              ),
            ]),
            if (b.apiFailed)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('Daftar dari API gagal dimuat; hanya show di katalog yang tampil.',
                    style: TextStyle(color: C.text2, fontSize: 12)),
              ),
            if (b.items.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Belum ada show.')),
            for (final s in b.items)
              GlassCard(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                radius: 16,
                onTap: () => _edit(item: s),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                        [
                          s.slug,
                          s.isFree ? 'gratis' : '${s.cost} token',
                          switch (s.state) {
                            ShowState.live => 'live',
                            ShowState.upcoming => 'jadwal',
                            ShowState.ended => 'replay',
                          },
                          if (s.hidden) 'tersembunyi',
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: C.text2, fontSize: 12),
                      ),
                    ]),
                  ),
                  Icon(s.inCatalog ? Icons.tune_rounded : Icons.edit_outlined, color: C.accent, size: 20),
                ]),
              ),
          ]),
        );
      },
    );
  }
}

// ---------------------------------------------------------------- Token
class _CodesTab extends StatefulWidget {
  final ShowRepository repo;
  const _CodesTab({required this.repo});
  @override
  State<_CodesTab> createState() => _CodesTabState();
}

class _CodesTabState extends State<_CodesTab> with AutomaticKeepAliveClientMixin {
  late Future<List<Map<String, dynamic>>> _f = widget.repo.adminCodes();

  @override
  bool get wantKeepAlive => true;

  Future<void> _reload() async {
    setState(() => _f = widget.repo.adminCodes());
    try {
      await _f;
    } catch (_) {}
  }

  Future<void> _copy(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (mounted) _snack(context, 'Kode disalin.');
  }

  Future<void> _create() async {
    final tokens = TextEditingController(text: '5');
    final uses = TextEditingController(text: '1');
    final days = TextEditingController(text: '0');
    final slug = TextEditingController();
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buat kode token'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: tokens, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Jumlah token')),
            TextField(controller: uses, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Maks. pemakaian (orang)')),
            TextField(controller: days, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Kedaluwarsa (hari, 0 = tidak)')),
            TextField(controller: slug, decoration: const InputDecoration(labelText: 'Slug show (opsional: langsung buka show)')),
            TextField(controller: note, decoration: const InputDecoration(labelText: 'Catatan (opsional)')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Buat')),
        ],
      ),
    );
    final t = int.tryParse(tokens.text.trim()) ?? 0;
    final u = int.tryParse(uses.text.trim()) ?? 0;
    final d = int.tryParse(days.text.trim()) ?? 0;
    final s = slug.text.trim();
    final n = note.text.trim();
    for (final c in [tokens, uses, days, slug, note]) {
      c.dispose();
    }
    if (ok != true || !mounted) return;
    try {
      final code = await widget.repo.adminCreateCode(
        tokens: t,
        maxUses: u,
        days: d,
        slug: s.isEmpty ? null : s,
        note: n.isEmpty ? null : n,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Kode dibuat'),
          content: SelectableText(code, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: 2)),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: code));
                Navigator.pop(ctx);
              },
              child: const Text('Salin'),
            ),
            FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup')),
          ],
        ),
      );
      if (mounted) _reload();
    } catch (_) {
      if (mounted) _snack(context, 'Gagal. Periksa isian (token/pemakaian harus valid).');
    }
  }

  Future<void> _grant() async {
    final user = TextEditingController();
    final amount = TextEditingController(text: '5');
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Beri token ke user'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: user, decoration: const InputDecoration(labelText: 'Username')),
          TextField(
            controller: amount,
            keyboardType: const TextInputType.numberWithOptions(signed: true),
            decoration: const InputDecoration(labelText: 'Jumlah (negatif = kurangi)'),
          ),
          TextField(controller: note, decoration: const InputDecoration(labelText: 'Catatan (opsional)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Kirim')),
        ],
      ),
    );
    final u = user.text.trim();
    final a = int.tryParse(amount.text.trim()) ?? 0;
    final n = note.text.trim();
    user.dispose();
    amount.dispose();
    note.dispose();
    if (ok != true || !mounted) return;
    try {
      final r = await widget.repo.adminGrant(u, a, n.isEmpty ? null : n);
      if (mounted) _snack(context, r.ok ? 'Berhasil. Saldo user: ${r.balance}' : r.message);
    } catch (_) {
      if (mounted) _snack(context, 'Gagal. Pastikan kamu admin.');
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Row(children: [
          Expanded(child: FilledButton.icon(onPressed: _create, icon: const Icon(Icons.add_rounded), label: const Text('Buat kode'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(onPressed: _grant, icon: const Icon(Icons.card_giftcard_rounded), label: const Text('Beri token'))),
        ]),
      ),
      Expanded(
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _f,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const SkeletonList();
            if (snap.hasError) return ErrorState(onRetry: _reload);
            final l = snap.data!;
            if (l.isEmpty) return const EmptyState(text: 'Belum ada kode.', icon: Icons.confirmation_number_outlined);
            return RefreshIndicator(
              color: C.red,
              onRefresh: _reload,
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: l.length,
                itemBuilder: (_, i) {
                  final c = l[i];
                  final code = '${c['code']}';
                  final slug = c['slug'] as String?;
                  final active = c['active'] == true;
                  final exp = DateTime.tryParse('${c['expires_at']}')?.toLocal();
                  return GlassCard(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                    radius: 16,
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          InkWell(
                            onTap: () => _copy(code),
                            child: Text(code, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.5)),
                          ),
                          Text(
                            [
                              slug != null ? 'buka $slug' : '${c['tokens']} token',
                              '${c['used_count']}/${c['max_uses']} dipakai',
                              if (exp != null) 'exp ${wibTgl(exp)}',
                              if (c['note'] != null) '${c['note']}',
                            ].join(' · '),
                            style: const TextStyle(color: C.text2, fontSize: 12),
                          ),
                        ]),
                      ),
                      Switch(
                        value: active,
                        onChanged: (v) async {
                          try {
                            await widget.repo.adminSetCodeActive(code, v);
                            if (mounted) _reload();
                          } catch (_) {
                            if (mounted) _snack(context, 'Gagal mengubah.');
                          }
                        },
                      ),
                      IconButton(
                        tooltip: 'Hapus',
                        icon: const Icon(Icons.delete_outline_rounded, color: C.red),
                        onPressed: () async {
                          try {
                            await widget.repo.adminDeleteCode(code);
                            if (mounted) _reload();
                          } catch (_) {
                            if (mounted) _snack(context, 'Gagal menghapus.');
                          }
                        },
                      ),
                    ]),
                  );
                },
              ),
            );
          },
        ),
      ),
    ]);
  }
}

// ---------------------------------------------------------------- Transaksi
class _TxTab extends StatefulWidget {
  final ShowRepository repo;
  const _TxTab({required this.repo});
  @override
  State<_TxTab> createState() => _TxTabState();
}

class _TxTabState extends State<_TxTab> with AutomaticKeepAliveClientMixin {
  late Future<List<Map<String, dynamic>>> _f = widget.repo.adminTransactions();

  @override
  bool get wantKeepAlive => true;

  Future<void> _reload() async {
    setState(() => _f = widget.repo.adminTransactions());
    try {
      await _f;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _f,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const SkeletonList();
        if (snap.hasError) return ErrorState(onRetry: _reload);
        final l = snap.data!;
        if (l.isEmpty) return const EmptyState(text: 'Belum ada transaksi.', icon: Icons.receipt_long_rounded);
        return RefreshIndicator(
          color: C.red,
          onRefresh: _reload,
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: l.length,
            itemBuilder: (_, i) {
              final t = l[i];
              final amount = (t['amount'] as num?)?.toInt() ?? 0;
              final at = DateTime.tryParse('${t['created_at']}')?.toLocal();
              return GlassCard(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                radius: 16,
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${t['username']} · ${t['kind']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                        [if (t['ref'] != null) '${t['ref']}', if (at != null) wibLengkap(at)].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: C.text2, fontSize: 12),
                      ),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(amount > 0 ? '+$amount' : '$amount',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: amount > 0 ? Colors.green.shade700 : (amount < 0 ? C.red : C.text2))),
                    Text('saldo ${t['balance_after']}', style: const TextStyle(color: C.text2, fontSize: 11)),
                  ]),
                ]),
              );
            },
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------- Chat
class _ChatTab extends StatefulWidget {
  final ShowRepository repo;
  const _ChatTab({required this.repo});
  @override
  State<_ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<_ChatTab> with AutomaticKeepAliveClientMixin {
  late Future<List<ChatMsg>> _f = widget.repo.adminRecentChat();

  @override
  bool get wantKeepAlive => true;

  Future<void> _reload() async {
    setState(() => _f = widget.repo.adminRecentChat());
    try {
      await _f;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FutureBuilder<List<ChatMsg>>(
      future: _f,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const SkeletonList();
        if (snap.hasError) return ErrorState(onRetry: _reload);
        final l = snap.data!;
        if (l.isEmpty) return const EmptyState(text: 'Belum ada chat.', icon: Icons.chat_bubble_outline_rounded);
        return RefreshIndicator(
          color: C.red,
          onRefresh: _reload,
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: l.length,
            itemBuilder: (_, i) {
              final m = l[i];
              return GlassCard(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
                radius: 16,
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${m.username} · ${m.slug}',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text2, fontSize: 11)),
                      Text(m.message),
                    ]),
                  ),
                  IconButton(
                    tooltip: 'Moderasi',
                    icon: const Icon(Icons.shield_outlined, color: C.accent),
                    onPressed: () => showChatModeration(context, widget.repo, m, onDeleted: _reload),
                  ),
                ]),
              );
            },
          ),
        );
      },
    );
  }
}
