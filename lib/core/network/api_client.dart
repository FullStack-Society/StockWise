import 'dart:convert';

import 'package:http/http.dart' as http;

const apiBaseUrl = String.fromEnvironment(
  'STOCKWISE_API_URL',
  defaultValue: 'http://10.0.2.2:8000',
);
const _requestTimeout = Duration(seconds: 60);

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  Uri get _baseUri => Uri.parse(apiBaseUrl);

  Future<dynamic> get(
    String path, {
    String? token,
    int? organizationId,
    Map<String, String>? query,
  }) => _request(
    'GET',
    path,
    token: token,
    organizationId: organizationId,
    query: query,
  );

  Future<dynamic> post(
    String path, {
    Object? body,
    String? token,
    int? organizationId,
    Map<String, String>? query,
    bool mobileAuth = false,
  }) => _request(
    'POST',
    path,
    body: body,
    token: token,
    organizationId: organizationId,
    query: query,
    mobileAuth: mobileAuth,
  );

  Future<dynamic> put(
    String path, {
    Object? body,
    required String token,
    int? organizationId,
    Map<String, String>? query,
  }) => _request(
    'PUT',
    path,
    body: body,
    token: token,
    organizationId: organizationId,
    query: query,
  );

  Future<dynamic> delete(
    String path, {
    required String token,
    int? organizationId,
    Map<String, String>? query,
  }) => _request(
    'DELETE',
    path,
    token: token,
    organizationId: organizationId,
    query: query,
  );

  Future<dynamic> _request(
    String method,
    String path, {
    Object? body,
    String? token,
    int? organizationId,
    Map<String, String>? query,
    bool mobileAuth = false,
  }) async {
    final uri = _baseUri.resolve(path).replace(queryParameters: query);
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
      if (organizationId != null)
        'X-Organization-ID': organizationId.toString(),
      if (mobileAuth) 'X-StockWise-Client': 'mobile',
    };
    try {
      final response = await http.Response.fromStream(
        await _client.send(
          http.Request(method, uri)
            ..headers.addAll(headers)
            ..body = body == null ? '' : jsonEncode(body),
        ),
      ).timeout(_requestTimeout);
      final dynamic payload = response.body.isEmpty
          ? null
          : jsonDecode(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          _message(payload, response.statusCode),
          statusCode: response.statusCode,
        );
      }
      return payload;
    } on ApiException {
      rethrow;
    } catch (error) {
      throw ApiException(
        'Unable to reach the StockWise API at $apiBaseUrl. $error',
      );
    }
  }

  String _message(dynamic payload, int statusCode) {
    if (payload is Map && payload['detail'] is String) {
      return payload['detail'] as String;
    }
    if (payload is Map && payload['detail'] is List) {
      return (payload['detail'] as List)
          .map(
            (item) => item is Map
                ? item['msg']?.toString() ?? 'Invalid value'
                : item.toString(),
          )
          .join('; ');
    }
    return 'Request failed ($statusCode).';
  }
}
