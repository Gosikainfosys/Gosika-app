import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:go_router/go_router.dart';

import '../core/api_client.dart';
import '../core/push_notification_route.dart';
import '../firebase_options.dart';

const _notificationChannel = AndroidNotificationChannel(
  'gosika_notifications',
  'GOSIKA notifications',
  description: 'Order updates, account notifications, and chat messages.',
  importance: Importance.high,
);

Future<void> _initializeLocalNotifications(
  FlutterLocalNotificationsPlugin notifications, {
  DidReceiveNotificationResponseCallback? onNotificationResponse,
}) async {
  await notifications.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ),
    onDidReceiveNotificationResponse: onNotificationResponse,
  );

  final androidNotifications = notifications
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  await androidNotifications?.createNotificationChannel(_notificationChannel);
}

Future<void> _showLocalNotification(
  FlutterLocalNotificationsPlugin notifications,
  RemoteMessage message,
) async {
  final notification = message.notification;
  final title =
      notification?.title ?? message.data['title']?.toString() ?? 'GOSIKA';
  final body =
      notification?.body ??
      message.data['body']?.toString() ??
      'You have a new notification.';
  final id =
      (message.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch) &
      0x7fffffff;

  await notifications.show(
    id,
    title,
    body,
    const NotificationDetails(
      android: AndroidNotificationDetails(
        'gosika_notifications',
        'GOSIKA notifications',
        channelDescription:
            'Order updates, account notifications, and chat messages.',
        importance: Importance.max,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    ),
    payload: jsonEncode(message.data),
  );
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    if (defaultTargetPlatform == TargetPlatform.android) {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.android);
    } else {
      await Firebase.initializeApp();
    }
  }

  if (message.notification == null) {
    final notifications = FlutterLocalNotificationsPlugin();
    await _initializeLocalNotifications(notifications);
    await _showLocalNotification(notifications, message);
  }
}

class PushNotificationService {
  final ApiClient _apiClient;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  FirebaseMessaging? _messaging;
  GoRouter? _router;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  StreamSubscription<String>? _tokenRefreshSubscription;
  String? _registeredToken;
  Map<String, dynamic>? _pendingTapData;
  bool _initialized = false;
  bool _authenticated = false;

  PushNotificationService(this._apiClient);

  bool get _supportsFirebase {
    return !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS) &&
        Firebase.apps.isNotEmpty;
  }

  Future<void> initialize(GoRouter router) async {
    _router = router;
    if (_initialized || !_supportsFirebase) {
      return;
    }

    final messaging = FirebaseMessaging.instance;
    _messaging = messaging;
    await _initializeLocalNotifications(
      _localNotifications,
      onNotificationResponse: _onLocalNotificationResponse,
    );
    await messaging.setForegroundNotificationPresentationOptions(
      alert: false,
      badge: false,
      sound: false,
    );

    _foregroundSubscription = FirebaseMessaging.onMessage.listen(
      (message) => unawaited(_displayForegroundMessage(message)),
    );
    _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
      _handleRemoteTap,
    );
    _tokenRefreshSubscription = messaging.onTokenRefresh.listen(
      (token) => unawaited(_registerRefreshedToken(token)),
      onError: (Object error, StackTrace stackTrace) {
        developer.log(
          'FCM token refresh stream failed.',
          name: 'gosika.push',
          error: error.runtimeType,
          stackTrace: stackTrace,
        );
      },
    );
    _initialized = true;

    final localLaunch = await _localNotifications
        .getNotificationAppLaunchDetails();
    if (localLaunch?.didNotificationLaunchApp ?? false) {
      _handleLocalNotificationResponse(
        localLaunch?.notificationResponse?.payload,
      );
    }

    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      _handleRemoteTap(initialMessage);
    }

    try {
      await messaging.requestPermission(alert: true, badge: true, sound: true);
    } on FirebaseException catch (error, stackTrace) {
      developer.log(
        'Notification permission request failed.',
        name: 'gosika.push',
        error: error.code,
        stackTrace: stackTrace,
      );
    } on PlatformException catch (error, stackTrace) {
      developer.log(
        'Notification permission request failed.',
        name: 'gosika.push',
        error: error.code,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> registerDeviceToken() async {
    final messaging = _messaging;
    if (!_initialized || messaging == null) {
      return;
    }

    _authenticated = true;
    _dispatchPendingTap();
    final token = await messaging.getToken();
    if (token != null && token.isNotEmpty) {
      await _registerToken(token);
    }
  }

  Future<void> unregisterDeviceToken() async {
    final messaging = _messaging;
    _authenticated = false;
    _pendingTapData = null;
    if (!_initialized || messaging == null) {
      return;
    }

    final token = _registeredToken ?? await messaging.getToken();
    try {
      if (token != null && token.isNotEmpty) {
        await _apiClient.dio.delete(
          '/devices/unregister',
          data: {'token': token},
        );
      }
    } finally {
      _registeredToken = null;
      await messaging.deleteToken();
    }
  }

  Future<void> dispose() async {
    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();
    await _tokenRefreshSubscription?.cancel();
  }

  Future<void> _registerToken(String token) async {
    if (!_authenticated) {
      return;
    }

    await _apiClient.dio.post(
      '/devices/register',
      data: {
        'token': token,
        'platform': defaultTargetPlatform == TargetPlatform.iOS
            ? 'ios'
            : 'android',
      },
    );
    _registeredToken = token;
  }

  Future<void> _registerRefreshedToken(String token) async {
    if (!_authenticated) {
      return;
    }

    try {
      await _registerToken(token);
    } on DioException catch (error, stackTrace) {
      developer.log(
        'Refreshed FCM token registration failed.',
        name: 'gosika.push',
        error: error.response?.statusCode ?? error.type.name,
        stackTrace: stackTrace,
      );
    } on FirebaseException catch (error, stackTrace) {
      developer.log(
        'Refreshed FCM token registration failed.',
        name: 'gosika.push',
        error: error.code,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> _displayForegroundMessage(RemoteMessage message) async {
    try {
      await _showLocalNotification(_localNotifications, message);
    } on PlatformException catch (error, stackTrace) {
      developer.log(
        'Foreground notification display failed.',
        name: 'gosika.push',
        error: error.code,
        stackTrace: stackTrace,
      );
    }
  }

  void _handleRemoteTap(RemoteMessage message) {
    _pendingTapData = Map<String, dynamic>.from(message.data);
    _dispatchPendingTap();
  }

  void _onLocalNotificationResponse(NotificationResponse response) {
    _handleLocalNotificationResponse(response.payload);
  }

  void _handleLocalNotificationResponse(String? payload) {
    if (payload == null || payload.isEmpty) {
      _pendingTapData = const {};
      _dispatchPendingTap();
      return;
    }

    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map) {
        _pendingTapData = {
          for (final entry in decoded.entries)
            if (entry.key is String) entry.key as String: entry.value,
        };
        _dispatchPendingTap();
      }
    } on FormatException catch (error, stackTrace) {
      developer.log(
        'Local notification payload was invalid.',
        name: 'gosika.push',
        error: error.message,
        stackTrace: stackTrace,
      );
    }
  }

  void _dispatchPendingTap() {
    final router = _router;
    final data = _pendingTapData;
    if (!_authenticated || router == null || data == null) {
      return;
    }

    _pendingTapData = null;
    router.go(pushNotificationRoute(data));
  }
}
