import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'app_settings.dart';

/// Вход через Google и хранение данных пользователя в Firestore.
///
/// Структура базы:
///   users/{uid}                                   — имя, почта, health info
///   users/{uid}/chats/{persona}/messages/{id}     — история чатов
///
/// Правила доступа — в firestore.rules: каждый видит только свои данные.

/// true, если Firebase запустился (см. _initFirebase в main.dart).
bool firebaseReady = false;

User? get currentUser =>
    firebaseReady ? FirebaseAuth.instance.currentUser : null;

DocumentReference<Map<String, dynamic>>? get _userDoc {
  final u = currentUser;
  if (u == null) return null;
  return FirebaseFirestore.instance.collection('users').doc(u.uid);
}

/// Вход через Google. Возвращает текст ошибки или null при успехе.
Future<String?> signInWithGoogle() async {
  if (!firebaseReady) return 'Firebase is not available';
  try {
    final provider = GoogleAuthProvider()..addScope('email');
    if (kIsWeb) {
      await FirebaseAuth.instance.signInWithPopup(provider);
    } else {
      await FirebaseAuth.instance.signInWithProvider(provider);
    }
    await onSignedIn();
    return null;
  } on FirebaseAuthException catch (e) {
    debugPrint('Google sign-in failed: ${e.code} ${e.message}');
    return switch (e.code) {
      'popup-closed-by-user' ||
      'cancelled-popup-request' => 'Sign-in cancelled',
      'unauthorized-domain' => 'This site is not allowed for sign-in yet',
      'popup-blocked' => 'Allow pop-ups for this site and try again',
      _ => 'Sign-in failed: ${e.code}',
    };
  } catch (e) {
    debugPrint('Google sign-in failed: $e');
    return 'Sign-in failed';
  }
}

bool _syncing = false;

/// После входа: создаём/обновляем профиль и подтягиваем сохранённые данные.
Future<void> onSignedIn() async {
  final doc = _userDoc;
  final u = currentUser;
  if (doc == null || u == null) return;
  try {
    final snap = await doc.get();
    final data = snap.data() ?? {};
    // имя и health info из облака важнее локальных
    final name = (data['name'] as String?) ?? u.displayName;
    if (name != null && name.isNotEmpty) settingsUserName.value = name;
    final health = data['healthInfo'];
    if (health is Map) {
      healthInfo.value = {
        for (final e in health.entries) '${e.key}': '${e.value}',
      };
    }
    await doc.set({
      'name': settingsUserName.value,
      'email': u.email,
      'photoUrl': u.photoURL,
      'healthInfo': healthInfo.value,
      'lastSeenAt': FieldValue.serverTimestamp(),
      if (!snap.exists) 'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  } catch (e) {
    debugPrint('Profile sync failed: $e');
  }
  if (!_syncing) {
    _syncing = true;
    settingsUserName.addListener(_pushProfile);
    healthInfo.addListener(_pushProfile);
  }
}

void _pushProfile() {
  final doc = _userDoc;
  if (doc == null) return;
  unawaited(
    doc
        .set({
          'name': settingsUserName.value,
          'healthInfo': healthInfo.value,
        }, SetOptions(merge: true))
        .catchError((Object e) => debugPrint('Profile save failed: $e')),
  );
}

Future<void> signOut() async {
  if (!firebaseReady) return;
  try {
    await FirebaseAuth.instance.signOut();
  } catch (e) {
    debugPrint('Sign-out failed: $e');
  }
}

CollectionReference<Map<String, dynamic>>? _messages(String persona) =>
    _userDoc?.collection('chats').doc(persona).collection('messages');

/// Сохраняет сообщение чата. Без входа ничего не делает.
void saveChatMessage(String persona, String text, {required bool fromUser}) {
  final col = _messages(persona);
  if (col == null) return;
  unawaited(
    col
        .add({
          'text': text,
          'fromUser': fromUser,
          'createdAt': FieldValue.serverTimestamp(),
        })
        .catchError((Object e) {
          debugPrint('Chat save failed: $e');
          return col.doc();
        }),
  );
}

/// Последние сообщения чата по порядку. Пустой список без входа или при ошибке.
Future<List<({String text, bool fromUser})>> loadChat(
  String persona, {
  int limit = 50,
}) async {
  final col = _messages(persona);
  if (col == null) return const [];
  try {
    final q = await col
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();
    return [
      for (final d in q.docs.reversed)
        (
          text: (d.data()['text'] as String?) ?? '',
          fromUser: d.data()['fromUser'] == true,
        ),
    ];
  } catch (e) {
    debugPrint('Chat load failed: $e');
    return const [];
  }
}
