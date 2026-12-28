import 'dart:async';
import 'dart:developer' as developer;

import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:app_links/app_links.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_client.dart';
import '../models/user.dart';
import '../services/auth_service.dart';
import '../services/firebase_messaging_service.dart';

final apiClientProvider = Provider((ref) => ApiClient());

final firebaseMessagingServiceProvider = Provider<PushNotificationService>((
  ref,
) {
  final service = PushNotificationService(ref.watch(apiClientProvider));
  ref.onDispose(() => unawaited(service.dispose()));
  return service;
});

final authServiceProvider = Provider((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AuthService(apiClient);
});

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final authService = ref.watch(authServiceProvider);
  final messagingService = ref.watch(firebaseMessagingServiceProvider);
  return AuthNotifier(authService, messagingService);
});

class AuthState {
  final User? user;
  final bool isLoading;
  final bool isGoogleLoading;
  final String? error;

  AuthState({
    this.user,
    this.isLoading = false,
    this.isGoogleLoading = false,
    this.error,
  });

  AuthState copyWith({
    User? user,
    bool? isLoading,
    bool? isGoogleLoading,
    String? error,
    bool clearError = false,
  }) {
    return AuthState(
      user: user ?? this.user,
      isLoading: isLoading ?? this.isLoading,
      isGoogleLoading: isGoogleLoading ?? this.isGoogleLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }

  bool get isAuthenticated => user != null;
}

class AuthNotifier extends StateNotifier<AuthState>
    with WidgetsBindingObserver {
  final AuthService _authService;
  final PushNotificationService _messagingService;
  final AppLinks _appLinks = AppLinks();
  bool _isExchangingCode = false;

  AuthNotifier(this._authService, this._messagingService)
    : super(AuthState(isLoading: true)) {
    WidgetsBinding.instance.addObserver(this);
    checkAuth();
    _initDeepLinks();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _cancelGoogleOAuth({String? reason}) {
    state = state.copyWith(isGoogleLoading: false, error: reason);
  }

  void _initDeepLinks() {
    _appLinks.uriLinkStream.listen((uri) async {
      await _handleIncomingUri(uri);
    });

    _appLinks.getInitialLink().then((uri) async {
      if (uri != null) {
        await _handleIncomingUri(uri);
      }
    });
  }

  Future<void> _handleIncomingUri(Uri uri) async {
    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase();

    final isMobileAuth =
        host == 'mobile-auth' ||
        path.startsWith('/mobile-auth') ||
        path.contains('mobile-auth');
    final isSocialAuth =
        host == 'social-auth' ||
        path.startsWith('/social-auth') ||
        path.contains('social-auth');
    final isVendorOrWeb =
        path.startsWith('/vendor') || path.startsWith('/admin');

    if (isMobileAuth || isSocialAuth || isVendorOrWeb) {
      final code = uri.queryParameters['code'];
      final token = uri.queryParameters['token'];
      final error =
          uri.queryParameters['error'] ?? uri.queryParameters['message'];

      if (error != null && error.isNotEmpty) {
        final friendlyError = error == 'access_denied'
            ? 'Google Sign-In was cancelled or denied.'
            : 'Google Sign-In failed: $error';
        _cancelGoogleOAuth(reason: friendlyError);
        return;
      }

      if (code != null && code.isNotEmpty) {
        await exchangeSocialCode(code);
      } else if (token != null && token.isNotEmpty) {
        await handleSocialToken(token);
      } else if (isVendorOrWeb) {
        _cancelGoogleOAuth(
          reason: 'This account belongs to the Vendor/Admin dashboard. Please sign in with a customer account.',
        );
      }
    }
  }

  Future<bool> exchangeSocialCode(String code) async {
    if (_isExchangingCode) return false;
    _isExchangingCode = true;
    state = state.copyWith(isGoogleLoading: true, clearError: true);

    try {
      final result = await _authService.exchangeSocialCode(code);
      _setStateAndSyncPush(
        AuthState(user: result.user, isLoading: false, isGoogleLoading: false),
      );
      return true;
    } catch (e) {
      _cancelGoogleOAuth(reason: e.toString());
      return false;
    } finally {
      _isExchangingCode = false;
    }
  }

  Future<void> handleSocialToken(String token) async {
    state = state.copyWith(isGoogleLoading: true, clearError: true);
    try {
      await _authService.handleSocialToken(token);
      final user = await _authService.getMe();
      _setStateAndSyncPush(
        AuthState(user: user, isLoading: false, isGoogleLoading: false),
      );
    } catch (e) {
      _cancelGoogleOAuth(reason: e.toString());
    }
  }

  Future<void> checkAuth() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final user = await _authService.getMe();
    _setStateAndSyncPush(
      AuthState(user: user, isLoading: false, isGoogleLoading: false),
    );
  }

  void setUser(User? user) {
    _setStateAndSyncPush(
      AuthState(user: user, isLoading: false, isGoogleLoading: false),
    );
  }

  Future<void> login(String identifier, String password) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final result = await _authService.login(
        identifier: identifier,
        password: password,
      );
      _setStateAndSyncPush(
        AuthState(user: result.user, isLoading: false, isGoogleLoading: false),
      );
    } catch (e) {
      state = AuthState(
        user: null,
        isLoading: false,
        isGoogleLoading: false,
        error: e.toString(),
      );
    }
  }

  /// Triggers standard NATIVE Google Sign-In on device. Never calls browser redirect.
  Future<bool> signInWithGoogle() async {
    state = state.copyWith(isGoogleLoading: true, clearError: true);

    try {
      final result = await _authService.signInWithGoogle();
      _setStateAndSyncPush(
        AuthState(user: result.user, isLoading: false, isGoogleLoading: false),
      );
      return true;
    } catch (e) {
      final errStr = e.toString();
      if (errStr.contains('cancelled') || errStr.contains('canceled')) {
        if (kDebugMode) {
          print('[GOOGLE_AUTH] Native account selection cancelled by user');
        }
        _cancelGoogleOAuth();
        return false;
      }

      if (kDebugMode) {
        print('[GOOGLE_AUTH] Native sign-in failed: $e');
      }
      _cancelGoogleOAuth(reason: errStr);
      return false;
    }
  }

  Future<void> logout() async {
    state = state.copyWith(isLoading: true);
    try {
      await _messagingService.unregisterDeviceToken();
    } on DioException catch (error, stackTrace) {
      developer.log(
        'FCM device unregistration failed during logout.',
        name: 'gosika.push',
        error: error.response?.statusCode ?? error.type.name,
        stackTrace: stackTrace,
      );
    } on FirebaseException catch (error, stackTrace) {
      developer.log(
        'FCM device unregistration failed during logout.',
        name: 'gosika.push',
        error: error.code,
        stackTrace: stackTrace,
      );
    } on PlatformException catch (error, stackTrace) {
      developer.log(
        'FCM device unregistration failed during logout.',
        name: 'gosika.push',
        error: error.code,
        stackTrace: stackTrace,
      );
    }

    await _authService.logout();
    state = AuthState(user: null, isLoading: false, isGoogleLoading: false);
  }

  void _setStateAndSyncPush(AuthState next) {
    state = next;
    if (next.isAuthenticated) {
      unawaited(_registerPushToken());
    }
  }

  Future<void> _registerPushToken() async {
    try {
      await _messagingService.registerDeviceToken();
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
