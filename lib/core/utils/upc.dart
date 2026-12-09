String? normalizeScannedUpc(String value) {
  final digits = value.trim().replaceAll(RegExp(r'\D'), '');
  final upc = digits.length == 13 && digits.startsWith('0')
      ? digits.substring(1)
      : digits;
  return upc.length == 12 ? upc : null;
}

bool isValidUpcA(String value) {
  if (!RegExp(r'^\d{12}$').hasMatch(value)) return false;
  final digits = value.codeUnits.map((digit) => digit - 48).toList();
  final weightedSum = digits
      .take(11)
      .toList()
      .asMap()
      .entries
      .fold<int>(
        0,
        (sum, entry) => sum + entry.value * (entry.key.isEven ? 3 : 1),
      );
  return digits.last == (10 - weightedSum % 10) % 10;
}
