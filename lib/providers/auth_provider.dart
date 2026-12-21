import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:app_links/app_links.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';
import '../models/user.dart';
import '../services/auth_service.dart';

final apiClientProvider = Provider((ref) => ApiClient());

final authServiceProvider = Provider((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AuthService(apiClient);
});

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final authService = ref.watch(authServiceProvider);
  return AuthNotifier(authService);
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

class AuthNotifier extends StateNotifier<AuthState> with WidgetsBindingObserver {
  final AuthService _authService;
  final AppLinks _appLinks = AppLinks();
  bool _isExchangingCode = false;
  bool _isGoogleOAuthPending = false;
  Timer? _oauthTimeoutTimer;

  AuthNotifier(this._authService) : super(AuthState(isLoading: true)) {
    WidgetsBinding.instance.addObserver(this);
    checkAuth();
    _initDeepLinks();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _oauthTimeoutTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _isGoogleOAuthPending) {
      // When user resumes Flutter app from browser, give deep link stream 2.5s to arrive
      Future.delayed(const Duration(milliseconds: 2500), () {
        if (_isGoogleOAuthPending && !_isExchangingCode && this.state.user == null) {
          _cancelGoogleOAuth(
            reason: 'Google Sign-In was not completed in the app. Please try again.',
          );
        }
      });
    }
  }

  void _cancelGoogleOAuth({String? reason}) {
    _isGoogleOAuthPending = false;
    _oauthTimeoutTimer?.cancel();
    state = state.copyWith(
      isGoogleLoading: false,
      error: reason,
    );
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

    final isMobileAuth = host == 'mobile-auth' ||
        path.startsWith('/mobile-auth') ||
        path.contains('mobile-auth');
    final isSocialAuth = host == 'social-auth' || path.startsWith('/social-auth') || path.contains('social-auth');
    final isVendorOrWeb = path.startsWith('/vendor') || path.startsWith('/admin');

    if (isMobileAuth || isSocialAuth || isVendorOrWeb) {
      final code = uri.queryParameters['code'];
      final token = uri.queryParameters['token'];
      final error = uri.queryParameters['error'] ?? uri.queryParameters['message'];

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
    _oauthTimeoutTimer?.cancel();
    state = state.copyWith(isGoogleLoading: true, clearError: true);

    try {
      final result = await _authService.exchangeSocialCode(code);
      _isGoogleOAuthPending = false;
      state = AuthState(
        user: result.user,
        isLoading: false,
        isGoogleLoading: false,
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
      _isGoogleOAuthPending = false;
      state = AuthState(
        user: user,
        isLoading: false,
        isGoogleLoading: false,
      );
    } catch (e) {
      _cancelGoogleOAuth(reason: e.toString());
    }
  }

  Future<void> checkAuth() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final user = await _authService.getMe();
    state = AuthState(
      user: user,
      isLoading: false,
      isGoogleLoading: false,
    );
  }

  void setUser(User? user) {
    state = AuthState(
      user: user,
      isLoading: false,
      isGoogleLoading: false,
    );
  }

  Future<void> login(String identifier, String password) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final result = await _authService.login(
        identifier: identifier,
        password: password,
      );
      state = AuthState(
        user: result.user,
        isLoading: false,
        isGoogleLoading: false,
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

  Future<bool> signInWithGoogle() async {
    _oauthTimeoutTimer?.cancel();
    _isGoogleOAuthPending = true;

    state = state.copyWith(isGoogleLoading: true, clearError: true);

    // 45s safety timeout
    _oauthTimeoutTimer = Timer(const Duration(seconds: 45), () {
      if (_isGoogleOAuthPending && !_isExchangingCode && state.user == null) {
        _cancelGoogleOAuth(
          reason: 'Google Sign-In timed out. Please tap Continue with Google again.',
        );
      }
    });

    try {
      final launched = await _authService.startGoogleOAuth();
      if (!launched) {
        _cancelGoogleOAuth(reason: 'Could not launch browser for Google Sign-In.');
        return false;
      }
      return true;
    } catch (e) {
      _cancelGoogleOAuth(reason: e.toString());
      return false;
    }
  }

  Future<void> logout() async {
    state = state.copyWith(isLoading: true);
    await _authService.logout();
    state = AuthState(
      user: null,
      isLoading: false,
      isGoogleLoading: false,
    );
  }
}
