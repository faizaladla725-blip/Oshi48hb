import 'package:flutter/material.dart';

import '../../show.dart';
import '../../theme.dart';
import '../player_screen.dart';
import 'show_chat.dart';

/// Nonton show: live (video + chat realtime) atau replay (video + riwayat chat).
/// Hanya dibuka setelah show di-unlock (dicek di openShow dan juga oleh RLS chat).
class ShowWatchScreen extends StatelessWidget {
  final ShowRepository repo;
  final ShowItem item;
  const ShowWatchScreen({super.key, required this.repo, required this.item});

  @override
  Widget build(BuildContext context) {
    final live = item.state == ShowState.live;
    final (url, headers) = showStream(item);
    // Saat keyboard terbuka, sembunyikan video (tetap berjalan) agar kolom chat tidak overflow.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                  color: live ? C.red : C.pinkSoft, borderRadius: BorderRadius.circular(10)),
              child: Text(live ? 'LIVE' : 'REPLAY',
                  style: TextStyle(
                      color: live ? Colors.white : C.accent, fontSize: 11, fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
      body: Column(children: [
        Offstage(
          offstage: keyboard,
          child: Container(
            width: double.infinity,
            color: Colors.black,
            child: Center(child: HlsView(url: url, headers: headers, live: live)),
          ),
        ),
        Expanded(
          child: item.chatEnabled
              ? ShowChat(repo: repo, slug: item.slug, readOnly: !live)
              : const EmptyState(text: 'Chat dinonaktifkan untuk show ini.', icon: Icons.speaker_notes_off_rounded),
        ),
      ]),
    );
  }
}
