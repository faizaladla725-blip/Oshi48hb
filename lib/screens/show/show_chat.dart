import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../show.dart';
import '../../theme.dart';

void _snack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));
}

/// Menu moderasi admin untuk satu pesan chat (hapus / bisukan pengirim).
Future<void> showChatModeration(
  BuildContext context,
  ShowRepository repo,
  ChatMsg m, {
  required VoidCallback onDeleted,
}) async {
  final act = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          title: Text(m.username, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(m.message, maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
        const Divider(height: 1),
        ListTile(
          leading: const Icon(Icons.delete_outline_rounded, color: C.red),
          title: const Text('Hapus pesan'),
          onTap: () => Navigator.pop(ctx, 'del'),
        ),
        ListTile(
          leading: const Icon(Icons.volume_off_rounded),
          title: const Text('Bisukan 15 menit'),
          onTap: () => Navigator.pop(ctx, 'm15'),
        ),
        ListTile(
          leading: const Icon(Icons.volume_off_rounded),
          title: const Text('Bisukan 1 jam'),
          onTap: () => Navigator.pop(ctx, 'm60'),
        ),
        ListTile(
          leading: const Icon(Icons.volume_off_rounded),
          title: const Text('Bisukan 24 jam'),
          onTap: () => Navigator.pop(ctx, 'm1440'),
        ),
      ]),
    ),
  );
  if (act == null) return;
  try {
    if (act == 'del') {
      await repo.adminDeleteChat(m.id);
      onDeleted();
    } else {
      await repo.adminMute(m.userId, int.parse(act.substring(1)));
      if (context.mounted) _snack(context, '${m.username} dibisukan.');
    }
  } catch (_) {
    if (context.mounted) _snack(context, 'Gagal. Pastikan kamu admin dan koneksi aktif.');
  }
}

/// Chat show: live (kirim + realtime) atau replay (hanya baca riwayat).
class ShowChat extends StatefulWidget {
  final ShowRepository repo;
  final String slug;
  final bool readOnly;
  const ShowChat({super.key, required this.repo, required this.slug, this.readOnly = false});
  @override
  State<ShowChat> createState() => _ShowChatState();
}

class _ShowChatState extends State<ShowChat> {
  final _msgs = <ChatMsg>[]; // lama -> baru
  final _input = TextEditingController();
  RealtimeChannel? _ch;
  bool _loading = true, _sending = false, _admin = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    widget.repo.isAdmin().then((v) {
      if (mounted) setState(() => _admin = v);
    });
    if (!widget.readOnly) {
      _ch = widget.repo.subscribeChat(
        widget.slug,
        onInsert: (m) {
          if (!mounted || _msgs.any((x) => x.id == m.id)) return;
          setState(() {
            _msgs.add(m);
            if (_msgs.length > 300) _msgs.removeAt(0);
          });
        },
        onDelete: (id) {
          if (mounted) setState(() => _msgs.removeWhere((x) => x.id == id));
        },
      );
    }
  }

  Future<void> _load({bool retry = false}) async {
    if (retry) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final h = await widget.repo.chatHistory(widget.slug);
      if (!mounted) return;
      setState(() {
        // Pesan realtime yang datang selama memuat tetap dipertahankan.
        final ids = h.map((e) => e.id).toSet();
        final extra = _msgs.where((e) => !ids.contains(e.id)).toList();
        _msgs
          ..clear()
          ..addAll(h)
          ..addAll(extra);
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Chat tidak bisa dimuat.');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final m = await widget.repo.sendChat(widget.slug, text);
      _input.clear();
      if (mounted && !_msgs.any((x) => x.id == m.id)) setState(() => _msgs.add(m));
    } on PostgrestException catch (e) {
      if (mounted) {
        _snack(
            context,
            e.message.contains('RATE_LIMIT')
                ? 'Pelan-pelan, kirim lagi sebentar.'
                : 'Pesan tidak terkirim. Kamu mungkin dibisukan atau chat dinonaktifkan.');
      }
    } catch (_) {
      if (mounted) _snack(context, 'Tidak ada koneksi.');
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  void dispose() {
    final ch = _ch;
    if (ch != null) widget.repo.closeChannel(ch);
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.repo.uid;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        child: Row(children: [
          const Icon(Icons.forum_rounded, size: 18, color: C.accent),
          const SizedBox(width: 8),
          Text(widget.readOnly ? 'Chat saat show' : 'Chat live',
              style: const TextStyle(fontWeight: FontWeight.w800)),
          const Spacer(),
          Text('${_msgs.length} pesan', style: const TextStyle(color: C.text2, fontSize: 12)),
        ]),
      ),
      const Divider(height: 1),
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: C.red))
            : _error != null
                ? ErrorState(onRetry: () => _load(retry: true), text: _error!)
                : _msgs.isEmpty
                    ? EmptyState(
                        text: widget.readOnly ? 'Belum ada chat.' : 'Belum ada chat. Jadi yang pertama menyapa!',
                        icon: Icons.chat_bubble_outline_rounded)
                    : ListView.builder(
                        reverse: true, // pesan terbaru di bawah dan otomatis terlihat
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        itemCount: _msgs.length,
                        itemBuilder: (_, i) {
                          final m = _msgs[_msgs.length - 1 - i];
                          final mine = m.userId == me;
                          return InkWell(
                            onLongPress: _admin
                                ? () => showChatModeration(context, widget.repo, m,
                                    onDeleted: () => setState(() => _msgs.removeWhere((x) => x.id == m.id)))
                                : null,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Text.rich(TextSpan(children: [
                                TextSpan(
                                  text: '${m.username}  ',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800, color: mine ? C.red : C.accent, fontSize: 13),
                                ),
                                TextSpan(text: m.message, style: const TextStyle(fontSize: 14)),
                              ])),
                            ),
                          );
                        },
                      ),
      ),
      if (!widget.readOnly)
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  maxLength: 300,
                  maxLines: 1,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    hintText: 'Tulis pesan...',
                    counterText: '',
                    filled: true,
                    fillColor: C.bg2,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: C.red, foregroundColor: Colors.white),
                onPressed: _sending ? null : _send,
                icon: _sending
                    ? const SizedBox(
                        width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send_rounded),
              ),
            ]),
          ),
        ),
    ]);
  }
}
