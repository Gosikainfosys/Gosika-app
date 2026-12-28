import 'dart:async';
import 'dart:developer' as developer;

import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' as rp;
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart' as p;

import 'core/theme.dart';
import 'core/router.dart';
import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/platform_provider.dart';
import 'providers/cart_provider.dart';
import 'services/firebase_messaging_service.dart';
import 'shared/widgets/gosika_logo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (defaultTargetPlatform == TargetPlatform.android) {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.android);
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  } else if (defaultTargetPlatform == TargetPlatform.iOS) {
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    } on FirebaseException catch (error, stackTrace) {
      developer.log(
        'Firebase is not configured for iOS; push notifications are disabled.',
        name: 'gosika.push',
        error: error.code,
        stackTrace: stackTrace,
      );
    } on PlatformException catch (error, stackTrace) {
      developer.log(
        'Firebase is not configured for iOS; push notifications are disabled.',
        name: 'gosika.push',
        error: error.code,
        stackTrace: stackTrace,
      );
    }
  }

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(
    rp.ProviderScope(
      child: p.MultiProvider(
        providers: [p.ChangeNotifierProvider(create: (_) => CartProvider())],
        child: const GosikaApp(),
      ),
    ),
  );
}

class GosikaApp extends rp.ConsumerStatefulWidget {
  const GosikaApp({super.key});

  @override
  rp.ConsumerState<GosikaApp> createState() => _GosikaAppState();
}

class _GosikaAppState extends rp.ConsumerState<GosikaApp> {
  bool _pushInitializationStarted = false;

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final platformConfig = ref.watch(platformConfigProvider);

    if (platformConfig.hasValue && !_pushInitializationStarted) {
      _pushInitializationStarted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_initializePushNotifications(router));
        }
      });
    }

    return platformConfig.when(
      loading: () => const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: LogoLoadingScreen(),
      ),
      error: (err, stack) => MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: AppColors.white,
          body: Center(child: Text('Error loading platform config: $err')),
        ),
      ),
      data: (config) {
        return MaterialApp.router(
          title: config.name,
          theme: AppTheme.lightTheme,
          routerConfig: router,
          debugShowCheckedModeBanner: false,
        );
      },
    );
  }

  Future<void> _initializePushNotifications(GoRouter router) async {
    final pushService = ref.read(firebaseMessagingServiceProvider);
    try {
      await pushService.initialize(router);
    } on FirebaseException catch (error, stackTrace) {
      developer.log(
        'Firebase Messaging initialization failed.',
        name: 'gosika.push',
        error: error.code,
        stackTrace: stackTrace,
      );
    } on PlatformException catch (error, stackTrace) {
      developer.log(
        'Local notification initialization failed.',
        name: 'gosika.push',
        error: error.code,
        stackTrace: stackTrace,
      );
    }

    if (ref.read(authProvider).isAuthenticated) {
      await _registerPushToken(pushService);
    }
  }

  Future<void> _registerPushToken(PushNotificationService pushService) async {
    try {
      await pushService.registerDeviceToken();
    } on DioException catch (error, stackTrace) {
      developer.log(
        'FCM device registration failed.',
        name: 'gosika.push',
        error: error.response?.statusCode ?? error.type.name,
        stackTrace: stackTrace,
      );
    } on FirebaseException catch (error, stackTrace) {
      developer.log(
        'FCM token retrieval failed.',
        name: 'gosika.push',
        error: error.code,
        stackTrace: stackTrace,
      );
    } on PlatformException catch (error, stackTrace) {
      developer.log(
        'FCM token retrieval failed.',
        name: 'gosika.push',
        error: error.code,
        stackTrace: stackTrace,
      );
    }
  }
}

class LogoLoadingScreen extends StatelessWidget {
  const LogoLoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      body: SafeArea(
        child: Stack(
          children: [
            const Center(child: GosikaLogo(logoSize: 90, showTagline: true)),
            Positioned(
              bottom: 40,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: AppColors.primaryOrange.withValues(alpha: 0.4),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: AppColors.primaryOrange,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: AppColors.primaryOrange.withValues(alpha: 0.4),
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
