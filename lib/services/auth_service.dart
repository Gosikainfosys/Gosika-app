import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api_client.dart';
import '../core/constants.dart';
import '../models/user.dart';

class AuthService {
  final ApiClient _apiClient;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  AuthService(this._apiClient);

  Future<({User user, String token})> login({
    required String identifier,
    required String password,
  }) async {
    try {
      final response = await _apiClient.dio.post('/auth/login', data: {
        'identifier': identifier,
        'password': password,
        'device_name': 'Flutter',
      });

      final data = response.data['data'];
      final user = User.fromJson(data['user']);
      final token = data['token'].toString();

      await _storage.write(key: kTokenKey, value: token);
      return (user: user, token: token);
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<({User? user, String? token})> register({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    required String password,
    required String passwordConfirmation,
  }) async {
    try {
      final response = await _apiClient.dio.post('/auth/register', data: {
        'first_name': firstName,
        'last_name': lastName,
        'email': email,
        'phone': phone,
        'password': password,
        'password_confirmation': passwordConfirmation,
      });

      final data = response.data?['data'];
      User? user;
      String? token;

      if (data != null) {
        if (data['user'] != null) {
          user = User.fromJson(data['user']);
        }
        if (data['token'] != null) {
          token = data['token'].toString();
          await _storage.write(key: kTokenKey, value: token);
        }
      }

      return (user: user, token: token);
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<User?> getMe() async {
    final token = await _storage.read(key: kTokenKey);
    if (token == null) return null;

    try {
      final response = await _apiClient.dio.get('/auth/me');
      return User.fromJson(response.data['data']);
    } catch (e) {
      await logout();
      return null;
    }
  }

  Future<void> logout() async {
    try {
      await _apiClient.dio.post('/auth/logout');
    } catch (_) {
    } finally {
      await _storage.delete(key: kTokenKey);
    }
  }

  /// Performs REAL NATIVE Google Sign-In via `google_sign_in` plugin and authenticates with `POST /auth/google/native`.
  Future<({User user, String token})> signInWithGoogle() async {
    if (kDebugMode) {
      print('[GOOGLE_AUTH] Native sign-in service called');
    }

    try {
      final GoogleSignIn googleSignIn = GoogleSignIn(
        serverClientId: kGoogleWebClientId,
        scopes: ['email', 'profile'],
      );

      if (kDebugMode) {
        print('[GOOGLE_AUTH] Native account selection opened');
      }

      final GoogleSignInAccount? account = await googleSignIn.signIn();
      if (account == null) {
        if (kDebugMode) {
          print('[GOOGLE_AUTH] Native account selection cancelled by user');
        }
        throw 'Google Sign-In was cancelled.';
      }

      if (kDebugMode) {
        print('[GOOGLE_AUTH] Account selected');
      }

      final GoogleSignInAuthentication googleAuth = await account.authentication;
      final String? idToken = googleAuth.idToken ?? googleAuth.accessToken;

      if (idToken == null || idToken.isEmpty) {
        if (kDebugMode) {
          print('[GOOGLE_AUTH] ID token missing from authentication credentials');
        }
        throw 'Failed to obtain Google authentication ID token.';
      }

      if (kDebugMode) {
        print('[GOOGLE_AUTH] ID token received');
        print('[GOOGLE_AUTH] Backend request started');
      }

      Response response;
      try {
        response = await _apiClient.dio.post('/auth/google/native', data: {
          'id_token': idToken,
          'device_name': 'Flutter Native App',
        });
      } catch (dioErr) {
        if (dioErr is DioException && dioErr.response?.statusCode == 404) {
          response = await _apiClient.dio.post('/auth/google', data: {
            'id_token': idToken,
            'device_name': 'Flutter Native App',
          });
        } else {
          rethrow;
        }
      }

      if (kDebugMode) {
        print('[GOOGLE_AUTH] Backend authentication successful');
      }

      final resData = response.data;
      if (resData is Map && resData['success'] == true && resData['data'] is Map) {
        final data = resData['data'];
        final user = User.fromJson(data['user']);
        final token = data['token'].toString();

        if (user.roles.isNotEmpty &&
            !user.roles.contains('customer') &&
            !user.roles.contains('user')) {
          throw 'This account is assigned to a different portal. Please log in using the correct portal.';
        }

        if (user.status.toLowerCase() != 'active') {
          throw 'Your account is currently inactive. Please contact support.';
        }

        await _storage.write(key: kTokenKey, value: token);
        if (kDebugMode) {
          print('[GOOGLE_AUTH] Sanctum token stored');
        }

        return (user: user, token: token);
      } else {
        final msg = resData is Map && resData['message'] != null
            ? resData['message'].toString()
            : 'Google authentication failed.';
        throw msg;
      }
    } catch (e) {
      if (e is String) rethrow;
      throw ApiClient.parseError(e);
    }
  }

  /// Deprecated browser Socialite redirect launcher.
  /// Logged for auditing; NOT called by native Flutter login button.
  Future<bool> startGoogleOAuth() async {
    if (kDebugMode) {
      print('[GOOGLE_AUTH] WARNING: Old browser Socialite redirect route requested: /auth/google/redirect');
    }
    try {
      final url = Uri.parse('$kBaseUrl/auth/google/redirect?client=mobile');
      final launched = await launchUrl(
        url,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw 'Could not launch Google browser login.';
      }
      return launched;
    } catch (e) {
      if (e is String) rethrow;
      throw ApiClient.parseError(e);
    }
  }

  /// Exchanges a short-lived 48-character social login code for a Sanctum Bearer token.
  Future<({User user, String token})> exchangeSocialCode(String code) async {
    final trimmedCode = code.trim();
    if (trimmedCode.isEmpty) {
      throw 'Invalid social authentication code.';
    }

    try {
      final response = await _apiClient.dio.post(
        '/auth/social/exchange',
        data: {'code': trimmedCode},
      );

      final resData = response.data;
      if (resData is Map && resData['success'] == true && resData['data'] is Map) {
        final data = resData['data'];
        final user = User.fromJson(data['user']);
        final token = data['token'].toString();

        if (user.roles.isNotEmpty &&
            !user.roles.contains('customer') &&
            !user.roles.contains('user')) {
          throw 'This account is assigned to a different portal. Please log in using the correct portal.';
        }

        if (user.status.toLowerCase() != 'active') {
          throw 'Your account is currently inactive. Please contact support.';
        }

        await _storage.write(key: kTokenKey, value: token);
        return (user: user, token: token);
      } else {
        final msg = resData is Map && resData['message'] != null
            ? resData['message'].toString()
            : 'Failed to complete Google Sign-In.';
        throw msg;
      }
    } catch (e) {
      if (e is String) rethrow;
      throw ApiClient.parseError(e);
    }
  }

  Future<void> handleSocialToken(String token) async {
    await _storage.write(key: kTokenKey, value: token);
  }

  Future<String> forgotPassword(String email) async {
    try {
      final response = await _apiClient.dio.post('/auth/forgot-password', data: {
        'email': email,
      });
      return response.data?['message']?.toString() ??
          'Password reset link sent to your email!';
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<({User? user, String? token})> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    try {
      final response = await _apiClient.dio.post('/auth/email/verify', data: {
        'email': email,
        'code': code,
      });

      final data = response.data?['data'];
      User? user;
      String? token;

      if (data != null) {
        if (data['user'] != null) {
          user = User.fromJson(data['user']);
        }
        if (data['token'] != null) {
          token = data['token'].toString();
          await _storage.write(key: kTokenKey, value: token);
        }
      }

      return (user: user, token: token);
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<void> resendEmailVerification(String email) async {
    try {
      await _apiClient.dio.post('/auth/email/resend', data: {'email': email});
    } catch (_) {
      try {
        await _apiClient.dio.post('/auth/email/send', data: {'email': email});
      } catch (e) {
        throw ApiClient.parseError(e);
      }
    }
  }

  Future<void> sendPhoneOtp() async {
    try {
      await _apiClient.dio.post('/auth/phone/otp');
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<({User? user, String? token})> verifyPhoneOtp(String code) async {
    try {
      final response = await _apiClient.dio.post('/auth/phone/verify', data: {'code': code});
      final data = response.data?['data'];
      User? user;
      String? token;

      if (data != null) {
        if (data['user'] != null) {
          user = User.fromJson(data['user']);
        }
        if (data['token'] != null) {
          token = data['token'].toString();
          await _storage.write(key: kTokenKey, value: token);
        }
      }

      return (user: user, token: token);
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }
}
