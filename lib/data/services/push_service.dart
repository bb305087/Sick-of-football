// shortcut: backend przechowuje token FCM (device_tokens.fcm_token), więc używamy getToken/onTokenRefresh,
// a nie nowego register()/onRegistered (FID, direct-send). Do zmiany razem z wysyłką po stronie backendu.
// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../datasources/api_client.dart';
import '../repositories/dashboard_repository.dart';

/// Powiadomienia push (FCM): zgoda, rejestracja tokenu w backendzie, wyrejestrowanie przy wylogowaniu.
/// Konfiguracja przez --dart-define (FIREBASE_API_KEY, FIREBASE_APP_ID,
/// FIREBASE_SENDER_ID, FIREBASE_PROJECT_ID); bez niej push jest wyłączony.
class PushService {
  PushService._();
  static final instance = PushService._();

  static const _options = FirebaseOptions(
    apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
    appId: String.fromEnvironment('FIREBASE_APP_ID'),
    messagingSenderId: String.fromEnvironment('FIREBASE_SENDER_ID'),
    projectId: String.fromEnvironment('FIREBASE_PROJECT_ID'),
  );

  final _subscriptions = <StreamSubscription<dynamic>>[];
  String? _token;

  String? get _platform => kIsWeb
      ? null
      : switch (defaultTargetPlatform) {
          TargetPlatform.android => 'android',
          TargetPlatform.iOS => 'ios',
          _ => null,
        };

  bool get _configured =>
      _platform != null &&
      _options.apiKey.isNotEmpty &&
      _options.appId.isNotEmpty &&
      _options.messagingSenderId.isNotEmpty &&
      _options.projectId.isNotEmpty;

  /// Wywoływane po zalogowaniu. Błędy nie blokują aplikacji: push jest dodatkiem.
  Future<void> register(
    DashboardRepository repository, {
    required void Function(String text) onForegroundMessage,
  }) async {
    final platform = _platform;
    if (!_configured || platform == null) return;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: _options);
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await messaging.getToken();
      if (token == null) return;
      await repository.registerDevice(token, platform);
      _token = token;
      _cancelSubscriptions();
      _subscriptions
        ..add(
          messaging.onTokenRefresh.listen((fresh) {
            _token = fresh;
            repository.registerDevice(fresh, platform).ignore();
          }),
        )
        // Android nie pokazuje powiadomień, gdy aplikacja jest na pierwszym planie.
        ..add(
          FirebaseMessaging.onMessage.listen((message) {
            final n = message.notification;
            final text = [n?.title, n?.body].whereType<String>().join(': ');
            if (text.isNotEmpty) onForegroundMessage(text);
          }),
        );
    } catch (error) {
      debugPrint('Push notifications disabled: $error');
    }
  }

  /// Wywoływane przed wylogowaniem (potrzebny jeszcze access token),
  /// żeby kolejny użytkownik urządzenia nie dostawał powiadomień poprzedniego.
  Future<void> unregister(DashboardRepository repository) async {
    _cancelSubscriptions();
    final token = _token;
    _token = null;
    if (token == null) return;
    try {
      await repository.unregisterDevice(token);
    } on ApiException catch (error) {
      debugPrint('Device unregister failed: ${error.message}');
    }
    try {
      await FirebaseMessaging.instance.deleteToken();
    } catch (error) {
      debugPrint('FCM token delete failed: $error');
    }
  }

  void _cancelSubscriptions() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
  }
}
