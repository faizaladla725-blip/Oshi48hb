import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../repository.dart';
import '../theme.dart';

final fmtJam = DateFormat('HH:mm'); // 24 jam
final fmtTgl = DateFormat('EEE, d MMM', 'id');

/// Geser ke WIB (UTC+7), apa pun zona waktu perangkat.
DateTime wib(DateTime d) => d.toUtc().add(const Duration(hours: 7));
String wibJam(DateTime d) => '${fmtJam.format(wib(d))} WIB';
String wibTgl(DateTime d) => fmtTgl.format(wib(d));
String wibLengkap(DateTime d) => '${wibTgl(d)} · ${wibJam(d)}';

/// Huruf pertama aman untuk avatar (nama kosong tidak crash).
String initialOf(String s) => s.isEmpty ? '?' : s[0];

String timeAgo(DateTime d) {
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
  if (diff.inHours < 24) return '${diff.inHours} jam lalu';
  if (diff.inDays < 30) return '${diff.inDays} hari lalu';
  return wibTgl(d);
}

String compactCount(num n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)} jt';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(n >= 10000 ? 0 : 1)} rb';
  return '${n.toInt()}';
}

/// Banner "Data mungkin belum terbaru" + label terakhir diperbarui.
class FreshnessBar extends StatelessWidget {
  final bool fromCache;
  final DateTime updatedAt;
  const FreshnessBar({super.key, required this.fromCache, required this.updatedAt});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: fromCache ? C.red.withAlpha(50) : glassFill(18),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        fromCache
            ? 'Data mungkin belum terbaru · terakhir diperbarui ${wibJam(updatedAt)}'
            : 'Terakhir diperbarui: ${wibJam(updatedAt)}',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: C.text2),
      ),
    );
  }
}

/// FutureBuilder dengan skeleton, error + coba lagi, dan empty state.
class LoadedView<T> extends StatelessWidget {
  final Future<Loaded<List<T>>> future;
  final Widget Function(BuildContext, Loaded<List<T>>) builder;
  final String emptyText;
  final VoidCallback onRetry;
  const LoadedView({
    super.key,
    required this.future,
    required this.builder,
    required this.onRetry,
    this.emptyText = 'Belum ada data.',
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Loaded<List<T>>>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const SkeletonList();
        if (snap.hasError) return ErrorState(onRetry: onRetry);
        final l = snap.data!;
        if (l.data.isEmpty) return EmptyState(text: emptyText);
        return builder(context, l);
      },
    );
  }
}
