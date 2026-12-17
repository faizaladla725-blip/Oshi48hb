import 'package:flutter/material.dart';

import '../jkc.dart';
import '../theme.dart';
import 'widgets.dart';

class BirthdayScreen extends StatefulWidget {
  const BirthdayScreen({super.key});
  @override
  State<BirthdayScreen> createState() => _BirthdayScreenState();
}

class _BirthdayScreenState extends State<BirthdayScreen> {
  late Future<List<Map<String, dynamic>>> _f = _load();

  Future<List<Map<String, dynamic>>> _load() async =>
      asList(await Jkc.get('/api/birthday'), ['birthdays', 'members', 'birthday']);

  Future<void> _refresh() async {
    setState(() => _f = _load());
    try {
      await _f;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(title: const Text('Ulang tahun member')),
      body: AppBackground(
        child: SafeArea(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _f,
            builder: (c, snap) {
              if (snap.connectionState != ConnectionState.done) return const SkeletonList();
              if (snap.hasError) return ErrorState(onRetry: _refresh);
              final l = snap.data!;
              if (l.isEmpty) return const EmptyState(text: 'Belum ada data ulang tahun.', icon: Icons.cake_outlined);
              return RefreshIndicator(
                color: C.red,
                onRefresh: _refresh,
                child: ListView.builder(
                  padding: const EdgeInsets.only(top: 8, bottom: 16),
                  itemCount: l.length,
                  itemBuilder: (_, i) {
                    final it = l[i];
                    final name = cleanName('${pick(it, ['name', 'nama', 'member_name', 'nickname']) ?? '-'}');
                    final img = urlOf(pick(it, ['img', 'image_url', 'image', 'img_alt', 'photo']));
                    final d = parseDate(pick(it, ['birthdate', 'birthday', 'date', 'dob', 'tanggal_lahir']));
                    final label = pick(it, ['birthday_label', 'label', 'date_label', 'birthdate'])?.toString();
                    final sub = d != null ? '${d.day}/${d.month}' : (label ?? '');
                    return Entrance(
                      index: i,
                      child: GlassCard(
                        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        padding: const EdgeInsets.all(12),
                        radius: 20,
                        child: Row(children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: C.pinkSoft,
                            backgroundImage: img == null ? null : NetworkImage(img),
                            child: img == null ? Text(name.isEmpty ? '?' : name[0]) : null,
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w700))),
                          const Icon(Icons.cake_rounded, color: C.accent, size: 18),
                          const SizedBox(width: 6),
                          Text(sub, style: const TextStyle(color: C.accent, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
