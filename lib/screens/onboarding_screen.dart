import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import '../notify.dart';
import '../oshi.dart';
import '../repository.dart';
import 'widgets.dart';

const kOnboardedKey = 'onboarded';
const kNotifOptInKey = 'notif_opt_in';

class OnboardingScreen extends StatefulWidget {
  final Repository repo;
  final VoidCallback onDone;
  const OnboardingScreen({super.key, required this.repo, required this.onDone});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _page = PageController();
  int _step = 0;
  String? _oshiId;
  bool _notif = true;
  bool _saving = false;

  void _go(int i) {
    setState(() => _step = i);
    _page.animateToPage(i,
        duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    final prefs = await SharedPreferences.getInstance();
    if (_oshiId == null) await OshiStore.set(null, null);
    await prefs.setBool(kNotifOptInKey, _notif);
    if (_notif) {
      try {
        await LiveNotifier.enable();
      } catch (_) {}
    }
    // Simpan oshi ke Supabase; kalau offline, tetap lanjut (bisa dipilih lagi nanti).
    try {
      if (_oshiId != null) await widget.repo.setOshi(_oshiId);
    } catch (_) {}
    await prefs.setBool(kOnboardedKey, true);
    if (mounted) widget.onDone();
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: PageView(
              controller: _page,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _Welcome(onNext: () => _go(1)),
                _PickOshi(
                  repo: widget.repo,
                  selectedId: _oshiId,
                  onSelect: (id) => setState(() => _oshiId = id),
                ),
                _NotifStep(
                  value: _notif,
                  onChanged: (v) => setState(() => _notif = v),
                ),
              ],
            ),
          ),
          _Footer(
            step: _step,
            saving: _saving,
            canSkip: _step == 1,
            onBack: _step == 0 ? null : () => _go(_step - 1),
            onSkip: () {
              setState(() => _oshiId = null);
              _go(2);
            },
            onNext: _step == 0
                ? () => _go(1)
                : _step == 1
                    ? () => _go(2)
                    : _finish,
            nextLabel: _step == 0
                ? 'Mulai'
                : _step == 1
                    ? (_oshiId == null ? 'Lanjut' : 'Pilih dia')
                    : 'Selesai',
          ),
        ]),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  final int step;
  final bool saving, canSkip;
  final VoidCallback? onBack, onSkip;
  final VoidCallback onNext;
  final String nextLabel;
  const _Footer({
    required this.step,
    required this.saving,
    required this.canSkip,
    required this.onBack,
    required this.onSkip,
    required this.onNext,
    required this.nextLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < 3; i++)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == step ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: i == step
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          if (onBack != null)
            TextButton(onPressed: onBack, child: const Text('Kembali')),
          if (canSkip)
            TextButton(onPressed: onSkip, child: const Text('Lewati')),
          const Spacer(),
          FilledButton(
            onPressed: saving ? null : onNext,
            child: saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Text(nextLabel),
          ),
        ]),
      ]),
    );
  }
}

class _Welcome extends StatelessWidget {
  final VoidCallback onNext;
  const _Welcome({required this.onNext});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.favorite, size: 48, color: cs.primary),
          const SizedBox(height: 16),
          Text('OSHI48HUB', style: t.headlineMedium),
          const SizedBox(height: 8),
          Text('Info JKT48 dalam genggaman', style: t.titleMedium),
          const SizedBox(height: 24),
          const _Point(Icons.calendar_month_outlined, 'Jadwal theater dan event terbaru'),
          const _Point(Icons.groups_outlined, 'Profil member dan pilihan oshi'),
          const _Point(Icons.notifications_none, 'Pengingat jadwal untuk oshi kamu'),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'OSHI48HUB tidak berafiliasi resmi dengan JKT48. '
              'Data bersumber dari penyedia yang dicantumkan pada tiap konten.',
              style: t.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _Point extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Point(this.icon, this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Icon(icon, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ]),
      );
}

class _PickOshi extends StatefulWidget {
  final Repository repo;
  final String? selectedId;
  final ValueChanged<String?> onSelect;
  const _PickOshi({required this.repo, required this.selectedId, required this.onSelect});
  @override
  State<_PickOshi> createState() => _PickOshiState();
}

class _PickOshiState extends State<_PickOshi> {
  late Future<Loaded<List<Member>>> _f = widget.repo.members();
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Siapa oshi kamu?', style: t.headlineSmall),
            const SizedBox(height: 4),
            Text('Konten dan pengingat akan menyesuaikan. Bisa diganti kapan saja.',
                style: t.bodySmall),
          ]),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: SearchBar(
          hintText: 'Cari member',
          leading: const Icon(Icons.search),
          onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
        ),
      ),
      Expanded(
        child: LoadedView<Member>(
          future: _f,
          onRetry: () => setState(() => _f = widget.repo.members()),
          emptyText: 'Data member belum tersedia. Kamu bisa lewati langkah ini.',
          builder: (c, l) {
            final items =
                l.data.where((m) => m.nama.toLowerCase().contains(_q)).toList();
            return ListView.builder(
              itemCount: items.length,
              itemBuilder: (_, i) {
                final m = items[i];
                final sel = widget.selectedId == m.id;
                return ListTile(
                  leading: CircleAvatar(
                    backgroundImage:
                        m.fotoUrl == null ? null : NetworkImage(m.fotoUrl!),
                    child: m.fotoUrl == null ? Text(initialOf(m.nama)) : null,
                  ),
                  title: Text(m.nama),
                  subtitle: Text([m.generasi, m.tim].whereType<String>().join(' · ')),
                  trailing: sel
                      ? Icon(Icons.check_circle,
                          color: Theme.of(context).colorScheme.primary)
                      : const Icon(Icons.circle_outlined),
                  selected: sel,
                  onTap: () {
                    OshiStore.set(sel ? null : m.id, sel ? null : m.nama);
                    widget.onSelect(sel ? null : m.id);
                  },
                );
              },
            );
          },
        ),
      ),
    ]);
  }
}

class _NotifStep extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  const _NotifStep({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.notifications_active_outlined,
              size: 48, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 16),
          Text('Pengingat jadwal', style: t.headlineSmall),
          const SizedBox(height: 8),
          const Text(
              'Dapatkan notifikasi untuk jadwal dan berita terkait oshi kamu. '
              'Ini opsional dan bisa diubah di Pengaturan.'),
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Aktifkan notifikasi'),
            value: value,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
