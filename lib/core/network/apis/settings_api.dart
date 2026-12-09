import '../api_client.dart';
import '../api_response.dart';

class SettingsApi {
  SettingsApi(this.client);
  final ApiClient client;

  Future<Map<String, dynamic>> settings(String token) async =>
      mapFromApi(await client.get('/api/settings/', token: token));

  Future<Map<String, dynamic>> updateProfile(
    String token,
    String name,
    String timezone,
  ) async => mapFromApi(
    await client.put(
      '/api/settings/profile',
      token: token,
      body: {'name': name.trim(), 'timezone': timezone},
    ),
  );

  Future<Map<String, dynamic>> updateAvatar(
    String token,
    String? avatarData,
  ) async => mapFromApi(
    await client.put(
      '/api/settings/avatar',
      token: token,
      body: {'avatar_data': avatarData},
    ),
  );

  Future<void> updatePassword(
    String token,
    String currentPassword,
    String newPassword,
  ) async {
    await client.put(
      '/api/settings/password',
      token: token,
      body: {'current_password': currentPassword, 'new_password': newPassword},
    );
  }

  Future<void> updatePreferences(
    String token,
    Map<String, dynamic> input,
  ) async {
    await client.put('/api/settings/preferences', token: token, body: input);
  }

  Future<void> updateSecurityPreferences(
    String token,
    Map<String, dynamic> input,
  ) async {
    await client.put(
      '/api/settings/security-privacy-preferences',
      token: token,
      body: input,
    );
  }

  Future<Map<String, dynamic>> securityPreferences(String token) async =>
      mapFromApi(
        await client.get(
          '/api/settings/security-privacy-preferences',
          token: token,
        ),
      );

  Future<bool> usageAnalyticsConsent(String token) async {
    final data = mapFromApi(
      await client.get('/api/settings/usage-analytics-consent', token: token),
    );
    return data['enabled'] == true;
  }

  Future<void> updateUsageAnalyticsConsent(String token, bool enabled) async {
    await client.put(
      '/api/settings/usage-analytics-consent',
      token: token,
      body: {'enabled': enabled},
    );
  }

  Future<Map<String, dynamic>> twoFactorStatus(String token) async =>
      mapFromApi(await client.get('/api/settings/mfa', token: token));

  Future<Map<String, dynamic>> beginTwoFactor(String token) async =>
      mapFromApi(await client.post('/api/settings/mfa/enroll', token: token));

  Future<Map<String, dynamic>> confirmTwoFactor(
    String token,
    String code,
  ) async => mapFromApi(
    await client.post(
      '/api/settings/mfa/confirm',
      token: token,
      body: {'code': code.trim()},
    ),
  );

  Future<void> disableTwoFactor(String token, String code) async {
    await client.post(
      '/api/settings/mfa/disable',
      token: token,
      body: {'code': code.trim()},
    );
  }

  Future<void> deleteAccount(String token) async {
    await client.delete('/api/settings/account', token: token);
  }

  Future<Map<String, dynamic>> inventoryDefaults(String token) async =>
      mapFromApi(
        await client.get('/api/settings/inventory-defaults', token: token),
      );

  Future<void> updateInventoryDefaults(String token, int reorderPoint) async {
    await client.put(
      '/api/settings/inventory-defaults',
      token: token,
      body: {'default_reorder_point': reorderPoint},
    );
  }
}
