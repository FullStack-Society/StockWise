import '../../core/models/organization.dart';
import '../../core/network/api_client.dart';
import '../../core/network/session_store.dart';

import 'dart:math';
import 'dart:convert';

// Public OAuth client ID configured as GOOGLE_CLIENT_ID by the API.
// Keep it in sync with the backend if the OAuth client is changed.
const googleServerClientId = String.fromEnvironment(
  'GOOGLE_SERVER_CLIENT_ID',
  defaultValue: '443854584153-tgs8t2ed4kaugefi0b0vfum56hb0mqh7.apps.googleusercontent.com',
);
const googleIosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');

class AuthResult {
  const AuthResult({
    this.token,
    this.email,
    this.name,
    this.challengeToken,
    this.rememberMe = true,
  });
  final String? token;
  final String? email;
  final String? name;
  final String? challengeToken;
  final bool rememberMe;
  bool get requiresTwoFactor => challengeToken != null;
}

class AuthService {
  AuthService(this._api, this._store);
  final ApiClient _api;
  final SessionStore _store;

  Future<AuthResult> login(
    String email,
    String password, {
    bool rememberMe = false,
  }) async {
    final deviceId = await _store.getOrCreateDeviceId();
    final response = await _api.post(
      '/api/auth/login',
      mobileAuth: true,
      body: {
        'email': email.trim(),
        'password': password,
        'device_id': deviceId,
        'remember_me': rememberMe,
      },
    );
    return _authResult(response, rememberMe: rememberMe);
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await _api.post(
      '/api/auth/register',
      mobileAuth: true,
      body: {
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
      },
    );
  }

  Future<AuthResult> verifyRegistration(String email, String code) async {
    final response = await _api.post(
      '/api/auth/register/verify',
      mobileAuth: true,
      body: {'email': email.trim().toLowerCase(), 'code': code.trim()},
    );
    return _authResult(response);
  }

  Future<void> resendRegistrationCode(String email) async {
    await _api.post(
      '/api/auth/register/resend',
      mobileAuth: true,
      body: {'email': email.trim().toLowerCase()},
    );
  }

  Future<void> forgotPassword(String email) async {
    await _api.post(
      '/api/auth/forgot-password',
      mobileAuth: true,
      body: {'email': email.trim().toLowerCase()},
    );
  }

  Future<void> resetPassword(String token, String newPassword) async {
    await _api.post(
      '/api/auth/reset-password',
      mobileAuth: true,
      body: {'token': token, 'new_password': newPassword},
    );
  }

  Future<AuthResult> verifyTwoFactor(
    String challengeToken,
    String code, {
    bool rememberMe = false,
  }) async {
    final deviceId = await _store.getOrCreateDeviceId();
    final response = await _api.post(
      '/api/auth/verify-2fa',
      mobileAuth: true,
      body: {
        'challenge_token': challengeToken,
        'code': code.trim(),
        'device_id': deviceId,
        'remember_me': rememberMe,
      },
    );
    return _authResult(response, rememberMe: rememberMe);
  }

  Future<AuthResult> loginWithGoogle(
    String idToken,
    String nonce, {
    bool rememberMe = false,
  }) async {
    final deviceId = await _store.getOrCreateDeviceId();
    final response = await _api.post(
      '/api/auth/google',
      mobileAuth: true,
      body: {
        'credential': idToken,
        'nonce': nonce,
        'device_id': deviceId,
        'mode': 'login',
        'remember_me': rememberMe,
      },
    );
    if (response is Map<String, dynamic> &&
        response['registration_required'] == true) {
      throw const ApiException(
        'No StockWise account is linked to this Google account. Register on StockWise web first.',
      );
    }
    return _authResult(response, rememberMe: rememberMe);
  }

  Future<AuthResult?> googleLoginOrRegistrationRequired(
    String idToken,
    String nonce,
  ) async {
    final deviceId = await _store.getOrCreateDeviceId();
    final response = await _api.post(
      '/api/auth/google',
      mobileAuth: true,
      body: {
        'credential': idToken,
        'nonce': nonce,
        'device_id': deviceId,
        'mode': 'register',
      },
    );
    if (response is Map<String, dynamic> &&
        response['registration_required'] == true) {
      return null;
    }
    return _authResult(response);
  }

  Future<AuthResult> finishGoogleRegistration({
    required String idToken,
    required String nonce,
    required String password,
  }) async {
    final deviceId = await _store.getOrCreateDeviceId();
    final response = await _api.post(
      '/api/auth/google/register',
      mobileAuth: true,
      body: {
        'credential': idToken,
        'nonce': nonce,
        'password': password,
        'device_id': deviceId,
      },
    );
    return _authResult(response);
  }

  static String createGoogleNonce() {
    final random = Random.secure();
    return base64UrlEncode(List<int>.generate(32, (_) => random.nextInt(256)))
        .replaceAll('=', '');
  }

  AuthResult _authResult(dynamic response, {bool rememberMe = true}) {
    if (response is! Map<String, dynamic>) {
      throw const ApiException(
        'The server returned an unexpected sign-in response.',
      );
    }
    if (response['two_factor_required'] == true) {
      return AuthResult(
        challengeToken: response['challenge_token']?.toString(),
        rememberMe: rememberMe,
      );
    }
    final user = response['user'];
    final token = response['access_token']?.toString();
    if (user is! Map || token == null || token.isEmpty) {
      throw const ApiException(
        'The server did not return a mobile access token.',
      );
    }
    return AuthResult(
      token: token,
      email: user['email']?.toString(),
      name: user['name']?.toString() ?? 'StockWise user',
      rememberMe: rememberMe,
    );
  }

  Future<List<Organization>> organizations(String token, String email) async {
    final response = await _api.get(
      '/api/organizations/mine',
      token: token,
      query: {'email': email},
    );
    if (response is! List) {
      throw const ApiException(
        'The server returned an unexpected organization list.',
      );
    }
    return response
        .whereType<Map>()
        .map((item) => Organization.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<Organization> createOrganization(
    String token,
    String email,
    String name,
  ) async {
    final response = await _api.post(
      '/api/organizations/',
      token: token,
      body: {'email': email, 'organization_name': name.trim()},
    );
    if (response is! Map) {
      throw const ApiException(
        'The server returned an unexpected organization response.',
      );
    }
    return Organization.fromJson(Map<String, dynamic>.from(response));
  }
}
