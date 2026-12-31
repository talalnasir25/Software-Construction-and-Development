import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What a tap on a notification opens: one ride, or the list of requests.
class PushTap {
  const PushTap({this.rideId});

  factory PushTap.of(RemoteMessage message) => PushTap(rideId: int.tryParse('${message.data['ride']}'));

  final int? rideId;
}

/// Notifications through Firebase, also while the app is closed. Android shows
/// those by itself. While the app is open, it gets them here.
///
/// The Firebase settings come from the backend and are saved on the phone, so
/// they are never built into the APK. Without them, notifications are off.
class Push {
  static const _key = 'carp.firebase';

  /// This phone's address for notifications. The backend needs it.
  String? id;
  bool _isRunning = false;

  late void Function() onId;
  late void Function(PushTap tap) onTap;
  late void Function(String title, PushTap tap) onMessage;

  /// Starts with the settings from last time, so a tap works even before the PC answers.
  Future<void> resume() async {
    final saved = (await SharedPreferences.getInstance()).getString(_key);
    if (saved != null) await _start(jsonDecode(saved) as Map<String, dynamic>);
  }

  /// The newest settings from the backend, or null if notifications are off there.
  /// If they changed while the app is running, they count from the next start on.
  Future<void> update(Map<String, dynamic>? settings) async {
    final prefs = await SharedPreferences.getInstance();
    if (settings == null) {
      await prefs.remove(_key);
      return;
    }
    await prefs.setString(_key, jsonEncode(settings));
    await _start(settings);
  }

  Future<void> _start(Map<String, dynamic> settings) async {
    if (_isRunning) return;
    _isRunning = true;
    try {
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: settings['apiKey'] as String,
          appId: settings['appId'] as String,
          projectId: settings['projectId'] as String,
          messagingSenderId: settings['messagingSenderId'] as String,
        ),
      );
      final messaging = FirebaseMessaging.instance;
      messaging.onRegistered.listen((newId) {
        id = newId;
        onId();
      });
      FirebaseMessaging.onMessage.listen((message) => onMessage(message.notification?.title ?? 'News about your ride', PushTap.of(message)));
      FirebaseMessaging.onMessageOpenedApp.listen((message) => onTap(PushTap.of(message)));
      final opened = await messaging.getInitialMessage(); // the app was closed and a tap opened it
      if (opened != null) onTap(PushTap.of(opened));
      unawaited(messaging.register().catchError(_report));
    } catch (error) {
      _isRunning = false; // for example a phone without Google's services
      _report(error);
    }
  }

  /// Android 13 and newer ask the user first.
  Future<void> askPermission() async {
    if (!_isRunning) return;
    try {
      await FirebaseMessaging.instance.requestPermission();
    } catch (error) {
      _report(error);
    }
  }

  static void _report(Object error) => debugPrint('Notifications are not available: $error');
}
