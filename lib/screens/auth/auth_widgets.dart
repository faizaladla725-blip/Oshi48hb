import 'package:flutter/material.dart';

import '../../theme.dart';

InputDecoration authDeco(String label, IconData icon, {Widget? suffix}) {
  OutlineInputBorder b(Color c) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c));
  return InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(color: C.text2),
    prefixIcon: Icon(icon, size: 20, color: C.text2),
    suffixIcon: suffix,
    filled: true,
    fillColor: C.bg2,
    border: b(Colors.transparent),
    enabledBorder: b(C.red.withAlpha(40)),
    focusedBorder: b(C.red),
    errorBorder: b(C.red),
    focusedErrorBorder: b(C.red),
  );
}

/// Kerangka halaman autentikasi: latar gelap + kartu kaca.
class AuthScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;
  const AuthScaffold({super.key, required this.title, required this.subtitle, required this.children});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(leading: const BackButton()),
      extendBodyBehindAppBar: true,
      body: AppBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              child: Column(children: [
                GlassCard(
                  blur: 12,
                  radius: 30,
                  padding: const EdgeInsets.all(18),
                  child: const Icon(Icons.favorite_rounded, color: C.red, size: 34),
                ),
                const SizedBox(height: 16),
                Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: C.text2)),
                const SizedBox(height: 20),
                GlassCard(
                  blur: 14,
                  radius: 28,
                  padding: const EdgeInsets.all(20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class AuthMessage extends StatelessWidget {
  final String text;
  final bool error;
  const AuthMessage(this.text, {super.key, this.error = true});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: (error ? C.red : Colors.green).withAlpha(45),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(error ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
              size: 18, color: error ? C.accent : Colors.greenAccent),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ]),
      );
}

class BusyButton extends StatelessWidget {
  final String label;
  final bool busy;
  final VoidCallback? onPressed;
  const BusyButton({super.key, required this.label, required this.busy, required this.onPressed});
  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: busy ? null : onPressed,
        child: busy
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      );
}
