import '../../core/models/organization.dart';
import '../../core/network/api_client.dart';
import '../../core/network/session_store.dart';

class AuthResult {
  const AuthResult({this.token, this.email, this.name, this.challengeToken});
  final String? token;
  final String? email;
  final String? name;
  final String? challengeToken;
  bool get requiresTwoFactor => challengeToken != null;
}

class AuthService {
  AuthService(this._api, this._store);
  final ApiClient _api;
  final SessionStore _store;

  Future<AuthResult> login(String email, String password) async {
    final deviceId = await _store.getOrCreateDeviceId();
    final response = await _api.post(
      '/api/auth/login',
      mobileAuth: true,
      body: {
        'email': email.trim(),
        'password': password,
        'device_id': deviceId,
      },
    );
    return _authResult(response);
  }

  Future<AuthResult> verifyTwoFactor(String challengeToken, String code) async {
    final deviceId = await _store.getOrCreateDeviceId();
    final response = await _api.post(
      '/api/auth/verify-2fa',
      mobileAuth: true,
      body: {
        'challenge_token': challengeToken,
        'code': code.trim(),
        'device_id': deviceId,
      },
    );
    return _authResult(response);
  }

  AuthResult _authResult(dynamic response) {
    if (response is! Map<String, dynamic>) {
      throw const ApiException(
        'The server returned an unexpected sign-in response.',
      );
    }
    if (response['two_factor_required'] == true) {
      return AuthResult(
        challengeToken: response['challenge_token']?.toString(),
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
