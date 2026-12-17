import 'package:flutter/material.dart';

import '../../show.dart';
import '../../theme.dart';
import '../auth/auth_nav.dart';
import '../auth/auth_widgets.dart';
import '../widgets.dart';

/// Token: saldo, tukar kode redeem, dan riwayat transaksi (tersimpan di akun login).
class RedeemScreen extends StatefulWidget {
  final ShowRepository repo;
  const RedeemScreen({super.key, required this.repo});
  @override
  State<RedeemScreen> createState() => _RedeemScreenState();
}

class _RedeemScreenState extends State<RedeemScreen> {
  final _code = TextEditingController();
  int _balance = 0;
  List<Map<String, dynamic>> _tx = [];
  bool _loading = true, _busy = false;
  String? _msg;
  bool _msgOk = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!widget.repo.loggedIn) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final r = await Future.wait([widget.repo.balance(), widget.repo.myTransactions()]);
      _balance = r[0] as int;
      _tx = r[1] as List<Map<String, dynamic>>;
    } catch (_) {
      _msg = 'Tidak bisa memuat saldo. Cek koneksi.';
      _msgOk = false;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _login() async {
    if (await requireLogin(context, reason: 'Masuk untuk memakai dan menyimpan token kamu.')) {
      setState(() => _loading = true);
      await _load();
    }
  }

  Future<void> _redeem() async {
    final code = _code.text.trim();
    if (code.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _msg = null;
    });
    try {
      final r = await widget.repo.redeem(code);
      if (r.ok) {
        _code.clear();
        _msgOk = true;
        _msg = r.slug != null ? 'Berhasil! Show terbuka untuk kamu.' : 'Berhasil! +${r.tokens} token.';
        await _load();
      } else {
        _msgOk = false;
        _msg = r.message;
      }
    } catch (_) {
      _msgOk = false;
      _msg = 'Gagal menukar kode. Cek koneksi lalu coba lagi.';
    }
    if (mounted) setState(() => _busy = false);
  }

  String _title(Map<String, dynamic> t) {
    switch (t['kind']) {
      case 'redeem':
        return 'Redeem ${t['ref'] ?? ''}';
      case 'unlock':
        return 'Buka show ${t['ref'] ?? ''}';
      default:
        return 'Bonus${t['note'] != null ? ' · ${t['note']}' : ''}';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(title: const Text('Token')),
      body: AppBackground(
        child: SafeArea(
          child: _loading
              ? const Padding(padding: EdgeInsets.only(top: 24), child: SkeletonList(count: 3))
              : !widget.repo.loggedIn
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.lock_outline_rounded, size: 44, color: C.muted),
                          const SizedBox(height: 8),
                          const Text('Login diperlukan untuk memakai token.',
                              textAlign: TextAlign.center, style: TextStyle(color: C.text2)),
                          const SizedBox(height: 12),
                          FilledButton(onPressed: _login, child: const Text('Masuk')),
                        ]),
                      ),
                    )
                  : RefreshIndicator(
                      color: C.red,
                      onRefresh: _load,
                      child: ListView(padding: const EdgeInsets.all(16), children: [
                        GlassCard(
                          radius: 24,
                          child: Row(children: [
                            const Icon(Icons.toll_rounded, color: C.red, size: 36),
                            const SizedBox(width: 14),
                            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              const Text('Saldo token', style: TextStyle(color: C.text2, fontSize: 12)),
                              Text('$_balance', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
                            ]),
                          ]),
                        ),
                        const SizedBox(height: 16),
                        if (_msg != null) AuthMessage(_msg!, error: !_msgOk),
                        TextField(
                          controller: _code,
                          textCapitalization: TextCapitalization.characters,
                          autocorrect: false,
                          onSubmitted: (_) => _redeem(),
                          decoration: authDeco('Kode redeem', Icons.confirmation_number_outlined),
                        ),
                        const SizedBox(height: 12),
                        BusyButton(label: 'Tukar kode', busy: _busy, onPressed: _redeem),
                        const SizedBox(height: 24),
                        const Text('Riwayat transaksi', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        const SizedBox(height: 8),
                        if (_tx.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('Belum ada transaksi.', style: TextStyle(color: C.text2)),
                          ),
                        for (final t in _tx)
                          Builder(builder: (_) {
                            final amount = (t['amount'] as num?)?.toInt() ?? 0;
                            final at = DateTime.tryParse('${t['created_at']}')?.toLocal();
                            return GlassCard(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              radius: 16,
                              child: Row(children: [
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(_title(t),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontWeight: FontWeight.w700)),
                                    if (at != null)
                                      Text(wibLengkap(at), style: const TextStyle(color: C.text2, fontSize: 12)),
                                  ]),
                                ),
                                Text(amount > 0 ? '+$amount' : '$amount',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: amount > 0 ? Colors.green.shade700 : (amount < 0 ? C.red : C.text2))),
                              ]),
                            );
                          }),
                      ]),
                    ),
        ),
      ),
    );
  }
}
