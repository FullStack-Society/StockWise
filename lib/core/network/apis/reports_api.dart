import '../api_client.dart';
import '../api_response.dart';

class ReportsApi {
  ReportsApi(this.client);
  final ApiClient client;

  Future<Map<String, dynamic>> report(
    String token,
    int orgId,
    int days, {
    int offset = 0,
  }) async => mapFromApi(
    await client.get(
      '/api/reports/inventory',
      token: token,
      organizationId: orgId,
      query: {'days': '$days', 'offset': '$offset'},
    ),
  );

  Future<Map<String, dynamic>> usageAnalytics(
    String token,
    int orgId, {
    int days = 30,
  }) async => mapFromApi(
    await client.get(
      '/api/reports/usage-analytics',
      token: token,
      organizationId: orgId,
      query: {'days': '$days'},
    ),
  );

  Future<void> recordPageView(String token, int orgId, String page) async {
    await client.post(
      '/api/reports/usage-analytics/page-view',
      token: token,
      organizationId: orgId,
      body: {'page': page},
    );
  }
}
