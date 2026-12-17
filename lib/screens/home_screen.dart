import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../jkc.dart';
import '../models.dart';
import '../oshi.dart';
import '../repository.dart';
import '../tabs.dart';
import '../theme.dart';
import 'auth/auth_nav.dart';
import 'birthday_screen.dart';
import 'live_screen.dart';
import 'news_screens.dart';
import 'schedule_detail_screen.dart';
import 'settings_screen.dart';
import 'social_screen.dart';
import 'video_screens.dart';
import 'widgets.dart';

class HomeScreen extends StatefulWidget {
  final Repository repo;
  final void Function(int)? onTab; // lihat Tabs
  const HomeScreen({super.key, required this.repo, this.onTab});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<Map<String, dynamic>>> _live = loadLives();
  late Future<Loaded<List<Schedule>>> _sch = widget.repo.schedules();
  late Future<Loaded<List<NewsItem>>> _news = widget.repo.news();
  late Future<List<Map<String, dynamic>>> _vid = loadVideos();
  late Future<List<Map<String, dynamic>>> _rec = loadRecents();

  Future<void> _refresh() async {
    setState(() {
      _live = loadLives();
      _sch = widget.repo.schedules();
      _news = widget.repo.news();
      _vid = loadVideos();
      _rec = loadRecents();
    });
    try {
      await Future.wait([_live, _sch, _news, _vid, _rec]);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: C.red,
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 8),
        children: [
          Entrance(child: _hero(context)),
          Entrance(index: 1, child: _quickActions(context)),
          _sectionTitle(context, 'YOUTUBE JKT48 · JKT48 TV', 'VIDEO TERBARU', () => _push(const VideoListScreen())),
          Entrance(index: 2, child: SizedBox(height: 290, child: _videoRow())),
          _sectionTitle(context, 'REPLAY LIVE', 'RECENT', () => widget.onTab?.call(Tabs.recent)),
          Entrance(index: 3, child: SizedBox(height: 210, child: _recentRow())),
          _sectionTitle(context, 'THEATER & ACARA', 'JADWAL TERDEKAT', () => widget.onTab?.call(Tabs.schedule)),
          SizedBox(height: 168, child: _scheduleRow(context)),
          _sectionTitle(context, 'PENGUMUMAN', 'BERITA TERBARU', () => _push(NewsListScreen(repo: widget.repo))),
          _newsList(context),
        ],
      ),
    );
  }

  void _push(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

  // ---------- Kartu utama ----------
  String _greeting() {
    final h = wib(DateTime.now()).hour;
    if (h < 11) return 'SELAMAT PAGI';
    if (h < 15) return 'SELAMAT SIANG';
    if (h < 18) return 'SELAMAT SORE';
    return 'SELAMAT MALAM';
  }

  Widget _hero(BuildContext context) {
    final date = DateFormat('EEE, d MMM', 'id').format(wib(DateTime.now())).toUpperCase();
    const white = TextStyle(color: Colors.white);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFFF4D63), Color(0xFFC81E3C)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [BoxShadow(color: C.red.withAlpha(70), blurRadius: 26, offset: const Offset(0, 12))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: Stack(children: [
          Positioned(
            right: -30,
            top: -20,
            child: Transform.rotate(
              angle: 0.5,
              child: Container(width: 150, height: 150, decoration: BoxDecoration(color: Colors.white.withAlpha(22), borderRadius: BorderRadius.circular(34))),
            ),
          ),
          Positioned(
            right: 40,
            top: 70,
            child: Transform.rotate(
              angle: 0.5,
              child: Container(width: 70, height: 70, decoration: BoxDecoration(color: Colors.white.withAlpha(18), borderRadius: BorderRadius.circular(20))),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 10, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.favorite_rounded, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('${_greeting()} · $date',
                      style: white.copyWith(fontSize: 12, letterSpacing: 1.6, fontWeight: FontWeight.w600)),
                ),
                IconButton(
                  tooltip: 'Akun',
                  icon: const Icon(Icons.account_circle_rounded, color: Colors.white),
                  onPressed: () => openAccount(context),
                ),
                IconButton(
                  tooltip: 'Pengaturan',
                  icon: const Icon(Icons.settings_rounded, color: Colors.white),
                  onPressed: () => _push(Scaffold(
                    appBar: AppBar(title: const Text('Pengaturan')),
                    body: AppBackground(child: SettingsScreen(repo: widget.repo)),
                  )),
                ),
              ]),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _live,
                  builder: (c, snap) {
                    final lives = snap.data ?? const <Map<String, dynamic>>[];
                    final loading = snap.connectionState != ConnectionState.done;
                    final any = lives.isNotEmpty;
                    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (loading)
                        Shimmer(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
                          SkeletonBox(width: 230, height: 34, radius: 10),
                          SizedBox(height: 10),
                          SkeletonBox(width: 180, height: 34, radius: 10),
                        ]))
                      else ...[
                        Text(any ? '${lives.length} MEMBER' : 'BELUM ADA',
                            style: white.copyWith(fontSize: 38, fontWeight: FontWeight.w800, height: 1.02)),
                        Text(any ? 'SEDANG LIVE' : 'YANG LIVE',
                            style: white.copyWith(fontSize: 38, fontWeight: FontWeight.w300, height: 1.02)),
                        const SizedBox(height: 12),
                        if (any)
                          GestureDetector(
                            onTap: () => widget.onTab?.call(Tabs.stream),
                            child: Row(children: [
                              for (final it in oshiFirst(lives, (x) => liveName(x)).take(3))
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: Chip(
                                    backgroundColor: Colors.white.withAlpha(40),
                                    side: BorderSide.none,
                                    avatar: const Icon(Icons.circle, size: 10, color: Colors.white),
                                    label: Text(liveName(it), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                                  ),
                                ),
                            ]),
                          )
                        else
                          Text('Kamu dapat notifikasi begitu ada member yang mulai live.',
                              style: white.copyWith(fontSize: 15, fontWeight: FontWeight.w600, height: 1.35)),
                      ],
                    ]);
                  },
                ),
              ),
              const SizedBox(height: 14),
              Container(height: 1, color: Colors.white.withAlpha(60), margin: const EdgeInsets.only(right: 12)),
              const SizedBox(height: 12),
              Padding(padding: const EdgeInsets.only(right: 12), child: _nextShow()),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _nextShow() {
    const white = TextStyle(color: Colors.white);
    return FutureBuilder<Loaded<List<Schedule>>>(
      future: _sch,
      builder: (c, snap) {
        final list = snap.data?.data ?? const <Schedule>[];
        final label = Text('SHOW BERIKUTNYA', style: white.copyWith(fontSize: 11, letterSpacing: 2, color: Colors.white70));
        if (snap.connectionState != ConnectionState.done) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            label,
            const SizedBox(height: 6),
            const Shimmer(child: SkeletonBox(width: 200, height: 18, radius: 8)),
          ]);
        }
        if (list.isEmpty) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            label,
            const SizedBox(height: 4),
            Text('Belum ada jadwal', style: white.copyWith(fontSize: 17, fontWeight: FontWeight.w700)),
          ]);
        }
        final s = list.first;
        final diff = s.mulai.difference(DateTime.now());
        String status;
        IconData icon = Icons.timer_outlined;
        if (diff.isNegative) {
          status = 'Sedang berlangsung';
        } else if (diff.inDays >= 1) {
          status = '${diff.inDays} hari lagi';
          icon = Icons.schedule_rounded;
        } else if (diff.inHours >= 1) {
          status = '${diff.inHours} jam lagi';
          icon = Icons.schedule_rounded;
        } else {
          status = '${diff.inMinutes.clamp(1, 59)} menit lagi';
          icon = Icons.schedule_rounded;
        }
        return GestureDetector(
          onTap: () => _push(ScheduleDetailScreen(repo: widget.repo, item: s)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                label,
                const SizedBox(height: 4),
                Text(s.judul.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: white.copyWith(fontSize: 19, fontWeight: FontWeight.w800)),
                Text('${wibTgl(s.mulai)} · ${fmtJam.format(wib(s.mulai))}', style: white.copyWith(color: Colors.white70, fontSize: 13)),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: Colors.black.withAlpha(60), borderRadius: BorderRadius.circular(18)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 16, color: Colors.white),
                const SizedBox(width: 6),
                Text(status, style: white.copyWith(fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
            ),
          ]),
        );
      },
    );
  }

  Widget _quickActions(BuildContext context) {
    Widget item(IconData icon, String label, VoidCallback onTap) => Expanded(
          child: PressScale(
            onTap: onTap,
            child: GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 16),
              radius: 26,
              child: Column(children: [
                Icon(icon, color: C.red, size: 28),
                const SizedBox(height: 6),
                Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Row(children: [
        item(Icons.play_circle_fill_rounded, 'Video', () => _push(const VideoListScreen())),
        const SizedBox(width: 10),
        item(Icons.forum_rounded, 'Sosmed', () => _push(Scaffold(
              backgroundColor: C.bg,
              appBar: AppBar(title: const Text('Sosmed')),
              body: AppBackground(child: SafeArea(child: const SocialScreen())),
            ))),
        const SizedBox(width: 10),
        item(Icons.cake_rounded, 'Ultah', () => _push(const BirthdayScreen())),
        const SizedBox(width: 10),
        item(Icons.newspaper_rounded, 'Berita', () => _push(NewsListScreen(repo: widget.repo))),
      ]),
    );
  }

  Widget _sectionTitle(BuildContext context, String caption, String title, VoidCallback onAll) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(caption, style: const TextStyle(color: C.text2, fontSize: 11, letterSpacing: 2, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          ]),
        ),
        PressScale(
          onTap: onAll,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(color: C.pinkSoft, borderRadius: BorderRadius.circular(20)),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Text('Semua', style: TextStyle(color: C.red, fontWeight: FontWeight.w700)),
              Icon(Icons.chevron_right_rounded, color: C.red, size: 18),
            ]),
          ),
        ),
      ]),
    );
  }

  // ---------- Baris-baris ----------
  Widget _videoRow() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _vid,
      builder: (c, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Shimmer(
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: const [
                Padding(padding: EdgeInsets.only(right: 12), child: SkeletonBox(width: 260, height: 270, radius: 24)),
                Padding(padding: EdgeInsets.only(right: 12), child: SkeletonBox(width: 260, height: 270, radius: 24)),
              ],
            ),
          );
        }
        if (snap.hasError) return ErrorState(onRetry: _refresh);
        final l = snap.data!;
        if (l.isEmpty) return const EmptyState(text: 'Belum ada video.', icon: Icons.ondemand_video_rounded);
        return ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [for (final v in l.take(8)) VideoCard(video: v)],
        );
      },
    );
  }

  Widget _recentRow() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _rec,
      builder: (c, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Shimmer(
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: const [
                Padding(padding: EdgeInsets.only(right: 12), child: SkeletonBox(width: 200, height: 196, radius: 24)),
                Padding(padding: EdgeInsets.only(right: 12), child: SkeletonBox(width: 200, height: 196, radius: 24)),
              ],
            ),
          );
        }
        if (snap.hasError) return ErrorState(onRetry: _refresh);
        final l = snap.data!;
        if (l.isEmpty) return const EmptyState(text: 'Belum ada replay.', icon: Icons.history_rounded);
        return ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            for (final it in l.take(8))
              Builder(builder: (context) {
                final name = liveName(it);
                final img = liveImage(it);
                final when = liveWhen(it);
                final viewers = pick(it, ['viewer_count', 'viewers']);
                return GlassCard(
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.all(10),
                  radius: 24,
                  onTap: () => openStream(context, it, name),
                  child: SizedBox(
                    width: 180,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: SizedBox(
                          height: 110,
                          width: double.infinity,
                          child: img != null
                              ? Image.network(img, fit: BoxFit.cover, cacheWidth: 500, errorBuilder: (_, __, ___) => _recPh(name))
                              : _recPh(name),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                        [if (when != null) timeAgo(when), if (viewers != null) '$viewers penonton'].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: C.text2, fontSize: 12),
                      ),
                    ]),
                  ),
                );
              }),
          ],
        );
      },
    );
  }

  Widget _recPh(String name) => Container(
        color: C.pinkSoft,
        alignment: Alignment.center,
        child: Text(name.isEmpty ? '?' : name[0], style: const TextStyle(color: C.accent, fontSize: 36, fontWeight: FontWeight.w800)),
      );

  Widget _scheduleRow(BuildContext context) {
    return FutureBuilder<Loaded<List<Schedule>>>(
      future: _sch,
      builder: (c, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Shimmer(
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: const [
                Padding(padding: EdgeInsets.only(right: 12), child: SkeletonBox(width: 230, height: 156, radius: 22)),
                Padding(padding: EdgeInsets.only(right: 12), child: SkeletonBox(width: 230, height: 156, radius: 22)),
              ],
            ),
          );
        }
        if (snap.hasError) return ErrorState(onRetry: _refresh);
        final l = oshiFirst(snap.data!.data, (s) => '${s.judul} ${s.anggota ?? ''} ${s.deskripsi ?? ''}');
        if (l.isEmpty) return const EmptyState(text: 'Belum ada jadwal.', icon: Icons.event_busy_rounded);
        return ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [for (final e in l.take(8).indexed) Entrance(index: e.$1, child: _scheduleCard(context, e.$2))],
        );
      },
    );
  }

  Widget _scheduleCard(BuildContext context, Schedule s) {
    final t = Theme.of(context).textTheme;
    return GlassCard(
      margin: const EdgeInsets.only(right: 12),
      onTap: () => _push(ScheduleDetailScreen(repo: widget.repo, item: s)),
      child: SizedBox(
        width: 206,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: C.pinkSoft, borderRadius: BorderRadius.circular(12)),
              child: Text(wibTgl(s.mulai), style: t.labelMedium?.copyWith(color: C.accent, fontWeight: FontWeight.w700)),
            ),
            const Spacer(),
            if (s.status != null && s.status!.isNotEmpty)
              Flexible(child: Text(s.status!, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.labelSmall?.copyWith(color: C.text2))),
          ]),
          const SizedBox(height: 8),
          Text(wibJam(s.mulai), style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const Spacer(),
          Text(s.judul, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.titleSmall),
          if (s.lokasi != null) Text(s.lokasi!, style: t.bodySmall?.copyWith(color: C.text2), maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
      ),
    );
  }

  Widget _newsList(BuildContext context) {
    return FutureBuilder<Loaded<List<NewsItem>>>(
      future: _news,
      builder: (c, snap) {
        if (snap.connectionState != ConnectionState.done) return const SkeletonList(count: 3);
        if (snap.hasError) return Padding(padding: const EdgeInsets.all(16), child: ErrorState(onRetry: _refresh));
        final l = snap.data!;
        if (l.data.isEmpty) {
          return const Padding(padding: EdgeInsets.all(16), child: EmptyState(text: 'Belum ada berita.', icon: Icons.newspaper_rounded));
        }
        return Column(children: [
          if (l.fromCache) FreshnessBar(fromCache: l.fromCache, updatedAt: l.updatedAt),
          for (final e in l.data.take(5).indexed) NewsCard(index: e.$1, item: e.$2, onTap: () => openNews(context, e.$2)),
        ]);
      },
    );
  }
}
