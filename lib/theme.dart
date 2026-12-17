import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palet OSHI48HUB: merah muda + putih (terinspirasi website JKT48).
class C {
  static const bg = Color(0xFFFFFFFF);
  static const bg2 = Color(0xFFFFF4F6); // permukaan merah muda sangat muda
  static const red = Color(0xFFE52D32);
  static const rose = Color(0xFFFF6B7F); // merah muda terang (gradasi)
  static const accent = Color(0xFFD7263D); // teks/ikon aksen
  static const ink = Color(0xFF2B1D20); // teks utama
  static const text2 = Color(0xFF7A6A6E); // teks sekunder
  static const muted = Color(0xFFA89BA0);
  static const pinkSoft = Color(0xFFFFE3E8); // isi chip/pill
}

/// Isi tipis bernuansa merah muda (pengganti "kaca" pada latar putih).
Color glassFill([int alpha = 26]) => C.red.withAlpha((alpha * 0.45).round());
Color glassBorder() => C.red.withAlpha(34);

ThemeData buildTheme() {
  final base = ThemeData(brightness: Brightness.light, useMaterial3: true);
  final scheme = ColorScheme.fromSeed(seedColor: C.red, brightness: Brightness.light).copyWith(
    primary: C.red,
    onPrimary: Colors.white,
    secondary: C.rose,
    onSecondary: Colors.white,
    primaryContainer: C.pinkSoft,
    onPrimaryContainer: C.accent,
    surface: C.bg,
    onSurface: C.ink,
    onSurfaceVariant: C.text2,
    surfaceContainerLow: C.bg2,
    surfaceContainerHigh: const Color(0xFFFFEBEF),
    surfaceContainerHighest: C.pinkSoft,
    outlineVariant: const Color(0x33E52D32),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: scheme,
    scaffoldBackgroundColor: C.bg,
    textTheme: GoogleFonts.plusJakartaSansTextTheme(base.textTheme).apply(bodyColor: C.ink, displayColor: C.ink),
    appBarTheme: const AppBarTheme(
      centerTitle: false,
      scrolledUnderElevation: 0,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: C.ink,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
    }),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: C.red,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: C.bg2,
      selectedColor: C.pinkSoft,
      side: BorderSide(color: C.red.withAlpha(40)),
      labelStyle: const TextStyle(color: C.ink, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      checkmarkColor: C.accent,
    ),
    tabBarTheme: const TabBarThemeData(
      indicatorColor: C.red,
      labelColor: C.red,
      unselectedLabelColor: C.muted,
      dividerColor: Colors.transparent,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: C.ink,
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : C.muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.red : C.pinkSoft),
    ),
  );
}

/// Latar putih dengan pendar merah muda halus.
class AppBackground extends StatelessWidget {
  final Widget child;
  const AppBackground({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      const Positioned.fill(child: ColoredBox(color: C.bg)),
      Positioned(
        top: -160,
        left: -100,
        right: -100,
        height: 440,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              colors: [C.rose.withAlpha(70), Colors.transparent],
              radius: 0.75,
            ),
          ),
        ),
      ),
      Positioned(
        bottom: -200,
        right: -120,
        width: 420,
        height: 420,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              colors: [C.rose.withAlpha(34), Colors.transparent],
              radius: 0.7,
            ),
          ),
        ),
      ),
      Positioned.fill(child: child),
    ]);
  }
}

/// Kartu putih lembut dengan tepi merah muda. blur = 0 untuk daftar panjang.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final double radius;
  final double blur;
  final VoidCallback? onTap;
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.radius = 22,
    this.blur = 0,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    Widget body = Container(
      decoration: BoxDecoration(
        borderRadius: r,
        border: Border.all(color: glassBorder()),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFFFF), Color(0xFFFFF4F6)],
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: r,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    if (blur > 0) {
      body = BackdropFilter(filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur), child: body);
    }
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: r,
          boxShadow: [BoxShadow(color: C.red.withAlpha(22), blurRadius: 16, offset: const Offset(0, 6))],
        ),
        child: ClipRRect(borderRadius: r, child: body),
      ),
    );
  }
}

/// Efek tekan: mengecil sedikit saat disentuh.
class PressScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const PressScale({super.key, required this.child, this.onTap});
  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.94 : 1,
        duration: const Duration(milliseconds: 110),
        child: widget.child,
      ),
    );
  }
}

/// Shimmer untuk skeleton loading.
class Shimmer extends StatefulWidget {
  final Widget child;
  const Shimmer({super.key, required this.child});
  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (r) => LinearGradient(
          begin: Alignment(-1.6 + 3.2 * _c.value, 0),
          end: Alignment(-0.6 + 3.2 * _c.value, 0),
          colors: [Colors.white.withAlpha(0), Colors.white.withAlpha(190), Colors.white.withAlpha(0)],
          stops: const [0, 0.5, 1],
        ).createShader(r),
        child: child,
      ),
    );
  }
}

class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  const SkeletonBox({super.key, this.width, this.height = 16, this.radius = 12});
  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(color: const Color(0xFFFFE3E8), borderRadius: BorderRadius.circular(radius)),
      );
}

/// Daftar skeleton generik untuk state memuat.
class SkeletonList extends StatelessWidget {
  final int count;
  const SkeletonList({super.key, this.count = 5});
  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: Column(children: [
        for (var i = 0; i < count; i++)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(children: [
              SkeletonBox(width: 56, height: 56, radius: 16),
              SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SkeletonBox(height: 14),
                  SizedBox(height: 8),
                  SkeletonBox(width: 140, height: 12),
                ]),
              ),
            ]),
          ),
      ]),
    );
  }
}

class EmptyState extends StatelessWidget {
  final String text;
  final IconData icon;
  const EmptyState({super.key, required this.text, this.icon = Icons.inbox_outlined});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 40, color: C.muted),
            const SizedBox(height: 8),
            Text(text, style: const TextStyle(color: C.text2), textAlign: TextAlign.center),
          ]),
        ),
      );
}

class ErrorState extends StatelessWidget {
  final String text;
  final VoidCallback onRetry;
  const ErrorState({super.key, required this.onRetry, this.text = 'Tidak bisa memuat data.'});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_rounded, size: 40, color: C.muted),
            const SizedBox(height: 8),
            Text(text, style: const TextStyle(color: C.text2), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.tonal(onPressed: onRetry, child: const Text('Coba lagi')),
          ]),
        ),
      );
}

/// Animasi masuk: muncul dengan fade + geser naik, berurutan menurut index.
/// Hanya 10 item pertama yang dianimasikan agar daftar panjang tetap ringan.
class Entrance extends StatefulWidget {
  final Widget child;
  final int index;
  const Entrance({super.key, required this.child, this.index = 0});
  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  late final Animation<double> _a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    if (widget.index >= 10) {
      _c.value = 1;
    } else {
      Future.delayed(Duration(milliseconds: 60 * widget.index), () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _a,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.08), end: Offset.zero).animate(_a),
        child: widget.child,
      ),
    );
  }
}
