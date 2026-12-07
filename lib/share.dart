/// Elanı paylaşmaq: WhatsApp, Telegram, kopyala.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'ui.dart';

Future<void> showShareSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String text,
  required String url,
}) {
  void go(BuildContext sheet, String link) {
    Navigator.pop(sheet);
    launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
  }

  Widget tile(IconData icon, Color c, String label, VoidCallback onTap) => ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: fade(c, .18), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: c),
        ),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        onTap: onTap,
      );

  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.bg2,
    builder: (sheet) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
          child: Text(title, maxLines: 2, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(subtitle, style: const TextStyle(color: AppColors.muted)),
        ),
        tile(Icons.chat_rounded, const Color(0xFF25D366), 'WhatsApp',
            () => go(sheet, 'https://wa.me/?text=${Uri.encodeComponent(text)}')),
        tile(
          Icons.send_rounded,
          const Color(0xFF2AABEE),
          'Telegram',
          () => go(sheet, 'https://t.me/share/url?url=${Uri.encodeComponent(url)}&text=${Uri.encodeComponent(title)}'),
        ),
        tile(Icons.copy_rounded, AppColors.cyan, 'Kopyala', () {
          Clipboard.setData(ClipboardData(text: text));
          HapticFeedback.lightImpact();
          Navigator.pop(sheet);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kopyalandı')));
        }),
        const SizedBox(height: 8),
      ]),
    ),
  );
}
