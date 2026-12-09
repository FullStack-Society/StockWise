import 'package:flutter_test/flutter_test.dart';
import 'package:stockwise_mobile/core/utils/upc.dart';

void main() {
  group('normalizeScannedUpc', () {
    test('normalizes UPC-A and zero-prefixed EAN-13 scans', () {
      expect(normalizeScannedUpc('036000291452'), '036000291452');
      expect(normalizeScannedUpc('0036000291452'), '036000291452');
    });

    test('rejects unsupported or malformed scan lengths', () {
      expect(normalizeScannedUpc('12345'), isNull);
      expect(normalizeScannedUpc('1234567890123'), isNull);
    });
  });

  test('validates UPC-A check digits', () {
    expect(isValidUpcA('036000291452'), isTrue);
    expect(isValidUpcA('036000291453'), isFalse);
    expect(isValidUpcA('03600029145x'), isFalse);
  });
}
