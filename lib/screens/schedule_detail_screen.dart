import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models.dart';
import '../repository.dart';
import '../theme.dart';
import 'widgets.dart';

class ScheduleDetailScreen extends StatefulWidget {
  final Repository repo;
  final Schedule item;
  const ScheduleDetailScreen({super.key, required this.repo, required this.item});
  @override
  State<ScheduleDetailScreen> createState() => _ScheduleDetailScreenState();
}

class _ScheduleDetailScreenState extends State<ScheduleDetailScreen> {
  bool _fav = false;
  bool _busy = false;
  static final _fmtLengkap = DateFormat('EEEE, d MMMM yyyy', 'id');

  @override
  void initState() {
    super.initState();
    widget.repo.favoriteIds('schedule').then((v) {
      if (mounted) setState(() => _fav = v.contains(widget.item.id));
    }).catchError((_) {});
  }

  Future<void> _toggle() async {
    final next = !_fav;
    setState(() {
      _fav = next;
      _busy = true;
    });
    try {
      await widget.repo.toggleFavorite('schedule', widget.item.id, next);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(next ? 'Pengingat disimpan.' : 'Pengingat dihapus.'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _fav = !next);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Gagal menyimpan. Coba masuk atau periksa koneksi.'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _row(IconData icon, String label, String value, {VoidCallback? onTap}) {
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      radius: 18,
      onTap: onTap,
      child: Row(children: [
        Icon(icon, color: C.accent),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: C.text2, fontSize: 12)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ),
        if (onTap != null) const Icon(Icons.chevron_right_rounded, color: C.muted),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.item;
    final t = Theme.of(context).textTheme;
    final tgl = _fmtLengkap.format(wib(s.mulai));
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(title: const Text('Detail jadwal')),
      body: AppBackground(
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            if (s.gambarUrl != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Image.network(s.gambarUrl!,
                      width: double.infinity,
                      height: 200,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                ),
              ),
            Text(s.judul, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800, height: 1.25)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _chip(s.jenis.isEmpty ? 'Acara' : s.jenis[0].toUpperCase() + s.jenis.substring(1), C.red.withAlpha(70), C.accent),
              if (s.status != null && s.status!.isNotEmpty) _chip(s.status!, glassFill(26), C.text2),
            ]),
            const SizedBox(height: 18),
            _row(Icons.calendar_today_rounded, 'Tanggal', tgl),
            _row(Icons.schedule_rounded, 'Waktu', wibJam(s.mulai)),
            if (s.lokasi != null && s.lokasi!.isNotEmpty)
              _row(Icons.place_rounded, 'Lokasi', s.lokasi!, onTap: () {
                launchUrl(
                  Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(s.lokasi!)}'),
                  mode: LaunchMode.externalApplication,
                );
              }),
            if (s.anggota != null) _row(Icons.groups_rounded, 'Member', s.anggota!),
            if (s.deskripsi != null && s.deskripsi!.isNotEmpty)
              GlassCard(
                margin: const EdgeInsets.only(bottom: 10),
                radius: 18,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Keterangan', style: TextStyle(color: C.text2, fontSize: 12)),
                  const SizedBox(height: 6),
                  Text(s.deskripsi!, style: const TextStyle(height: 1.5)),
                ]),
              ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _busy ? null : _toggle,
              icon: Icon(_fav ? Icons.notifications_active_rounded : Icons.notifications_none_rounded),
              label: Text(_fav ? 'Pengingat aktif' : 'Ingatkan saya'),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _chip(String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: Text(text, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}
