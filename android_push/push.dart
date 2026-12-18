// Yalnız Android build-ində lib/push.dart-ın yerinə qoyulur (build.yml).
// Bot yeni elan tapanda FCM "elanlar" mövzusuna bildiriş göndərir;
// bildirişə basanda elan tətbiqdə açılır.
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import 'deep_link.dart';

const pushTopic = 'elanlar';

Future<void> initPush() async {
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('push: Firebase işə düşmədi: $e');
    return;
  }
  final fm = FirebaseMessaging.instance;
  try {
    await fm.requestPermission();
  } catch (e) {
    debugPrint('push: icazə xətası: $e');
  }
  FirebaseMessaging.onMessageOpenedApp.listen(_open);
  FirebaseMessaging.onMessage.listen(_foreground);
  try {
    final first = await fm.getInitialMessage();
    if (first != null) _open(first);
  } catch (_) {}
  // İnternet olmaya bilər: bir neçə dəfə yoxla.
  for (var i = 0; i < 5; i++) {
    try {
      await fm.subscribeToTopic(pushTopic);
      return;
    } catch (e) {
      debugPrint('push: mövzuya yazılmaq alınmadı: $e');
      await Future<void>.delayed(Duration(seconds: 10 * (i + 1)));
    }
  }
}

void _open(RemoteMessage m) {
  final link = m.data['link'];
  if (link is String && link.isNotEmpty) DeepLinks.open(Uri.parse(link));
}

/// Tətbiq açıq olanda Android bildirişi göstərmir — aşağıda zolaq çıxarırıq.
void _foreground(RemoteMessage m) {
  final ctx = appNavigatorKey.currentContext;
  if (ctx == null) return;
  final n = m.notification;
  final text = [n?.title, n?.body].whereType<String>().where((s) => s.isNotEmpty).join('\n');
  if (text.isEmpty) return;
  final link = m.data['link'];
  ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(SnackBar(
    content: Text(text, maxLines: 4, overflow: TextOverflow.ellipsis),
    duration: const Duration(seconds: 8),
    action: (link is String && link.isNotEmpty)
        ? SnackBarAction(label: 'Aç', onPressed: () => _open(m))
        : null,
  ));
}
