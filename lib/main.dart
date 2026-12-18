import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'notify.dart';
import 'oshi.dart';
import 'repository.dart';
import 'screens/home_screen.dart';
import 'screens/live_screen.dart';
import 'screens/member_screens.dart';
import 'screens/onboarding_screen.dart';
import 'screens/schedule_screen.dart';
import 'screens/show/show_screen.dart';
import 'screens/stream_screen.dart';
import 'screens/music_screen.dart';
import 'theme.dart';
import 'update.dart';

// Jalankan dengan:
// flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
// Nilai dari --dart-define dipakai kalau ada; kalau kosong, pakai project OSHI48HUB.
// (URL dan anon key Supabase memang publik; keamanan data dijaga RLS.)
const _urlEnv = String.fromEnvironment('SUPABASE_URL');
const _anonKeyEnv = String.fromEnvironment('SUPABASE_ANON_KEY');
final String _url = _urlEnv.isNotEmpty ? _urlEnv : 'https://mjabzkpjrcekdgbzcxpc.supabase.co';
final String _anonKey = _anonKeyEnv.isNotEmpty ? _anonKeyEnv : 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im1qYWJ6a3BqcmNla2RnYnpjeHBjIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYzODQ1NDEsImV4cCI6MjExMTk2MDU0MX0.VEcwXoV2Sa2UxxEdQac36gb64cztFSY55WQdyoSp68g';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_url.isEmpty || _anonKey.isEmpty) {
    // Tanpa ini Supabase.initialize crash dengan layar putih.
    runApp(const MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Konfigurasi belum lengkap.\nJalankan dengan --dart-define=SUPABASE_URL=... '
              '--dart-define=SUPABASE_ANON_KEY=...',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    ));
    return;
  }
  await initializeDateFormatting('id');
  await Supabase.initialize(url: _url, anonKey: _anonKey);
  final auth = Supabase.instance.client.auth;
  if (auth.currentSession == null) {
    try {
      await auth.signInAnonymously(); // tamu = id perangkat
    } catch (_) {/* offline atau belum diaktifkan: tetap bisa pakai cache */}
  }
  await OshiStore.load();
  try {
    await LiveNotifier.initMain();
  } catch (_) {}
  runApp(const Oshi48HubApp());
}

class Oshi48HubApp extends StatelessWidget {
  const Oshi48HubApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OSHI48HUB',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      darkTheme: buildTheme(),
      themeMode: ThemeMode.light,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.white,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: child!,
      ),
      home: const Gate(),
    );
  }
}

class RootShell extends StatefulWidget {
  const RootShell({super.key});
  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _i = 0;
  final repo = Repository();

  void _onTabRequest() {
    final v = openTabRequest.value;
    if (v != null && mounted) {
      setState(() => _i = v);
      openTabRequest.value = null;
    }
  }

  @override
  void initState() {
    super.initState();
    openTabRequest.addListener(_onTabRequest);
    OshiStore.syncFromCloud(repo);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _onTabRequest();
      Updater.checkAndPrompt(context);
    });
  }

  @override
  void dispose() {
    openTabRequest.removeListener(_onTabRequest);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(repo: repo, onTab: (i) => setState(() => _i = i)),
      const StreamScreen(),
      const ShowScreen(),
      ScheduleScreen(repo: repo),
      const RecentScreen(),
      MemberListScreen(repo: repo),
      const MusicScreen(),
    ];
    return Scaffold(
      backgroundColor: C.bg,
      body: AppBackground(
        child: Stack(children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 92),
              child: SafeArea(
                bottom: false,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0, 0.02), end: Offset.zero).animate(anim),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(key: ValueKey(_i), child: pages[_i]),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(top: false, child: _GlassNav(index: _i, onTap: (v) => setState(() => _i = v))),
          ),
        ]),
      ),
    );
  }
}

class _GlassNav extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  const _GlassNav({required this.index, required this.onTap});

  static const _items = [
    (Icons.home_rounded, 'Beranda'),
    (Icons.podcasts_rounded, 'Stream'),
    (Icons.theater_comedy_rounded, 'Show'),
    (Icons.calendar_month_rounded, 'Jadwal'),
    (Icons.history_rounded, 'Recent'),
    (Icons.groups_rounded, 'Member'),
    (Icons.music_note_rounded, 'Musik'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        boxShadow: [BoxShadow(color: C.red.withAlpha(48), blurRadius: 28, offset: const Offset(0, 10))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(225),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: glassBorder()),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (var i = 0; i < _items.length; i++)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      padding: EdgeInsets.symmetric(horizontal: i == index ? 16 : 12, vertical: 12),
                      decoration: BoxDecoration(
                        color: i == index ? C.pinkSoft : Colors.transparent,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: i == index ? C.red.withAlpha(50) : Colors.transparent),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(_items[i].$1, size: 24, color: i == index ? C.red : C.muted),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          child: i == index
                              ? Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: Text(_items[i].$2,
                                      style: const TextStyle(color: C.red, fontWeight: FontWeight.w700, fontSize: 13)),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ]),
                    ),
                  ),
              ],
            ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOut,
            builder: (_, v, child) => Opacity(opacity: v, child: Transform.scale(scale: 0.9 + 0.1 * v, child: child)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              GlassCard(
                blur: 12,
                radius: 36,
                padding: const EdgeInsets.all(22),
                child: const Icon(Icons.favorite_rounded, size: 44, color: C.red),
              ),
              const SizedBox(height: 16),
              const Text('OSHI48HUB', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('Info JKT48 dalam genggaman', style: TextStyle(color: C.text2)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Tampilkan onboarding sekali saja, setelah itu langsung ke aplikasi.
class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  final _repo = Repository();
  bool? _onboarded;

  @override
  void initState() {
    super.initState();
    Future.wait([
      SharedPreferences.getInstance(),
      Future.delayed(const Duration(milliseconds: 900)),
    ]).then((r) {
      final p = r[0] as SharedPreferences;
      if (mounted) setState(() => _onboarded = p.getBool(kOnboardedKey) ?? false);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_onboarded == null) return const _Splash();
    if (_onboarded!) return const RootShell();
    return OnboardingScreen(repo: _repo, onDone: () => setState(() => _onboarded = true));
  }
}
