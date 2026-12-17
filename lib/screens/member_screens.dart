import 'package:flutter/material.dart';

import '../models.dart';
import '../oshi.dart';
import '../repository.dart';
import '../theme.dart';
import 'widgets.dart';

class MemberListScreen extends StatefulWidget {
  final Repository repo;
  const MemberListScreen({super.key, required this.repo});
  @override
  State<MemberListScreen> createState() => _MemberListScreenState();
}

class _MemberListScreenState extends State<MemberListScreen> {
  late Future<Loaded<List<Member>>> _f = widget.repo.members();
  String _q = '';
  String? _gen;

  Future<void> _refresh() async {
    setState(() => _f = widget.repo.members());
    try {
      await _f;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: SearchBar(
          hintText: 'Cari member',
          leading: const Icon(Icons.search),
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStatePropertyAll(glassFill(22)),
          onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
        ),
      ),
      Expanded(
        child: LoadedView<Member>(
          future: _f,
          onRetry: _refresh,
          emptyText: 'Belum ada data member.',
          builder: (c, l) {
            final gens = {for (final m in l.data) if (m.generasi != null) m.generasi!}.toList()..sort();
            return ValueListenableBuilder<Oshi?>(
              valueListenable: OshiStore.current,
              builder: (context, oshi, _) {
                // Oshi selalu paling atas, sisanya urut nama.
                final filtered = l.data
                    .where((m) => m.status != 'lulus')
                    .where((m) => m.nama.toLowerCase().contains(_q))
                    .where((m) => _gen == null || m.generasi == _gen)
                    .toList()
                  ..sort((a, b) {
                    final ao = a.id == oshi?.id ? 0 : 1;
                    final bo = b.id == oshi?.id ? 0 : 1;
                    return ao != bo ? ao - bo : a.nama.compareTo(b.nama);
                  });
                return Column(children: [
                  if (gens.isNotEmpty)
                    SizedBox(
                      height: 44,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        children: [
                          for (final g in gens)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: FilterChip(
                                label: Text(g),
                                selected: _gen == g,
                                onSelected: (v) => setState(() => _gen = v ? g : null),
                              ),
                            ),
                        ],
                      ),
                    ),
                  FreshnessBar(fromCache: l.fromCache, updatedAt: l.updatedAt),
                  Expanded(
                    child: RefreshIndicator(
                      color: C.red,
                      onRefresh: _refresh,
                      child: ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final m = filtered[i];
                          final isOshi = m.id == oshi?.id;
                          return Entrance(
                            index: i,
                            child: GlassCard(
                              margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                              padding: const EdgeInsets.all(12),
                              radius: 20,
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => MemberProfileScreen(repo: widget.repo, member: m)),
                              ),
                              child: Row(children: [
                                CircleAvatar(
                                  radius: 26,
                                  backgroundColor: C.red.withAlpha(60),
                                  backgroundImage: m.fotoUrl == null ? null : NetworkImage(m.fotoUrl!),
                                  child: m.fotoUrl == null ? Text(initialOf(m.nama)) : null,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(m.nama, style: const TextStyle(fontWeight: FontWeight.w700)),
                                    Text([m.generasi, m.tim].whereType<String>().join(' · '),
                                        style: const TextStyle(color: C.text2, fontSize: 12)),
                                  ]),
                                ),
                                if (isOshi)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                        color: C.red.withAlpha(70), borderRadius: BorderRadius.circular(12)),
                                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                                      Icon(Icons.favorite_rounded, size: 14, color: C.accent),
                                      SizedBox(width: 4),
                                      Text('Oshi', style: TextStyle(color: C.accent, fontSize: 12, fontWeight: FontWeight.w700)),
                                    ]),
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
            );
          },
        ),
      ),
    ]);
  }
}

class MemberProfileScreen extends StatefulWidget {
  final Repository repo;
  final Member member;
  const MemberProfileScreen({super.key, required this.repo, required this.member});
  @override
  State<MemberProfileScreen> createState() => _MemberProfileScreenState();
}

class _MemberProfileScreenState extends State<MemberProfileScreen> {
  Future<void> _toggleOshi() async {
    final m = widget.member;
    final makeOshi = OshiStore.current.value?.id != m.id;
    await OshiStore.set(makeOshi ? m.id : null, makeOshi ? m.nama : null);
    try {
      await widget.repo.setOshi(makeOshi ? m.id : null);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.member;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(title: Text(m.nama)),
      body: AppBackground(
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Entrance(
              child: Center(
                child: CircleAvatar(
                  radius: 52,
                  backgroundColor: C.red.withAlpha(60),
                  backgroundImage: m.fotoUrl == null ? null : NetworkImage(m.fotoUrl!),
                  child: m.fotoUrl == null ? Text(initialOf(m.nama), style: t.headlineMedium) : null,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Entrance(
              index: 1,
              child: Column(children: [
                Text(m.nama, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                Text([m.generasi, m.tim, m.status].whereType<String>().join(' · '),
                    style: const TextStyle(color: C.text2)),
              ]),
            ),
            const SizedBox(height: 16),
            Entrance(
              index: 2,
              child: ValueListenableBuilder<Oshi?>(
                valueListenable: OshiStore.current,
                builder: (_, oshi, __) {
                  final isOshi = oshi?.id == m.id;
                  return FilledButton.icon(
                    onPressed: _toggleOshi,
                    icon: Icon(isOshi ? Icons.favorite_rounded : Icons.favorite_border_rounded),
                    label: Text(isOshi ? 'Oshi saya' : 'Jadikan oshi'),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            if (m.ulangTahun != null)
              Entrance(
                index: 3,
                child: GlassCard(
                  radius: 18,
                  child: Row(children: [
                    const Icon(Icons.cake_outlined, color: C.accent),
                    const SizedBox(width: 14),
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Ulang tahun', style: TextStyle(color: C.text2, fontSize: 12)),
                      Text('${m.ulangTahun!.day}/${m.ulangTahun!.month}',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ]),
                  ]),
                ),
              ),
            if (m.bio != null)
              Padding(padding: const EdgeInsets.only(top: 12), child: Text(m.bio!, style: const TextStyle(height: 1.5))),
          ]),
        ),
      ),
    );
  }
}
