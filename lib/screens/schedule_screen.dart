import 'package:flutter/material.dart';

import '../models.dart';
import '../oshi.dart';
import '../repository.dart';
import '../theme.dart';
import 'schedule_detail_screen.dart';
import 'widgets.dart';

class ScheduleScreen extends StatefulWidget {
  final Repository repo;
  const ScheduleScreen({super.key, required this.repo});
  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  late Future<Loaded<List<Schedule>>> _f = widget.repo.schedules();
  Set<String> _favs = {};
  String _jenis = 'semua';

  @override
  void initState() {
    super.initState();
    widget.repo.favoriteIds('schedule').then((v) {
      if (mounted) setState(() => _favs = v);
    }).catchError((_) {});
  }

  Future<void> _refresh() async {
    setState(() => _f = widget.repo.schedules());
    try {
      await _f;
    } catch (_) {}
  }

  Future<void> _openDetail(Schedule s) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ScheduleDetailScreen(repo: widget.repo, item: s)));
    try {
      final v = await widget.repo.favoriteIds('schedule');
      if (mounted) setState(() => _favs = v);
    } catch (_) {}
  }

  Future<void> _toggle(Schedule s) async {
    final on = !_favs.contains(s.id);
    setState(() => on ? _favs.add(s.id) : _favs.remove(s.id));
    try {
      await widget.repo.toggleFavorite('schedule', s.id, on);
    } catch (_) {
      if (mounted) setState(() => on ? _favs.remove(s.id) : _favs.add(s.id));
    }
  }

  bool _isOshi(Schedule s) => OshiStore.matches('${s.judul} ${s.anggota ?? ''} ${s.deskripsi ?? ''}');

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Oshi?>(
      valueListenable: OshiStore.current,
      builder: (context, oshi, _) {
        final chips = ['semua', 'theater', 'event', 'live', if (oshi != null) 'oshi'];
        if (!chips.contains(_jenis)) _jenis = 'semua';
        return Column(children: [
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              children: [
                for (final j in chips)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: j == 'oshi' ? const Icon(Icons.favorite_rounded, size: 16, color: C.accent) : null,
                      label: Text(j == 'oshi' ? 'Oshi saya' : j[0].toUpperCase() + j.substring(1)),
                      selected: _jenis == j,
                      onSelected: (_) => setState(() => _jenis = j),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: LoadedView<Schedule>(
              future: _f,
              onRetry: _refresh,
              emptyText: 'Belum ada jadwal.',
              builder: (c, l) {
                final items = l.data.where((s) {
                  if (_jenis == 'semua') return true;
                  if (_jenis == 'oshi') return _isOshi(s);
                  return s.jenis == _jenis;
                }).toList();
                return Column(children: [
                  FreshnessBar(fromCache: l.fromCache, updatedAt: l.updatedAt),
                  Expanded(
                    child: items.isEmpty
                        ? const EmptyState(text: 'Tidak ada jadwal untuk filter ini.', icon: Icons.event_busy_rounded)
                        : RefreshIndicator(
                            color: C.red,
                            onRefresh: _refresh,
                            child: ListView.builder(
                              itemCount: items.length,
                              itemBuilder: (_, i) {
                                final s = items[i];
                                final fav = _favs.contains(s.id);
                                final mine = _isOshi(s);
                                return Entrance(
                                  index: i,
                                  child: GlassCard(
                                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                                    padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                                    radius: 20,
                                    onTap: () => _openDetail(s),
                                    child: Row(children: [
                                      Container(
                                        width: 62,
                                        padding: const EdgeInsets.symmetric(vertical: 8),
                                        decoration: BoxDecoration(
                                          color: C.red.withAlpha(60),
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                        child: Column(children: [
                                          Text(wibTgl(s.mulai).split(',').first,
                                              style: const TextStyle(color: C.accent, fontSize: 11)),
                                          Text(fmtJam.format(wib(s.mulai)),
                                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                                        ]),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                          Row(children: [
                                            if (mine)
                                              const Padding(
                                                padding: EdgeInsets.only(right: 6),
                                                child: Icon(Icons.favorite_rounded, size: 14, color: C.accent),
                                              ),
                                            Expanded(
                                              child: Text(s.judul,
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(fontWeight: FontWeight.w700)),
                                            ),
                                          ]),
                                          Text(
                                            [wibTgl(s.mulai), s.lokasi, s.status].whereType<String>().where((e) => e.isNotEmpty).join(' · '),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(color: C.text2, fontSize: 12),
                                          ),
                                        ]),
                                      ),
                                      IconButton(
                                        tooltip: fav ? 'Hapus pengingat' : 'Ingatkan saya',
                                        icon: Icon(
                                          fav ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
                                          color: fav ? C.accent : C.muted,
                                        ),
                                        onPressed: () => _toggle(s),
                                      ),
                                    ]),
                                  ),
                                );
                              },
                            ),
                          ),
                  ),
                ]);
              },
            ),
          ),
        ]);
      },
    );
  }
}
