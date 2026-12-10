List<Map<String, dynamic>> rowsFromApi(dynamic data) {
  final rows = data is List
      ? data
      : data is Map && data['items'] is List
      ? data['items'] as List
      : throw const FormatException('Unexpected list response from the API.');
  if (rows.any((row) => row is! Map)) {
    throw const FormatException('Unexpected item in API list response.');
  }
  return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList();
}

Map<String, dynamic> mapFromApi(dynamic data) {
  if (data is! Map) {
    throw const FormatException('Unexpected object response from the API.');
  }
  return Map<String, dynamic>.from(data);
}
