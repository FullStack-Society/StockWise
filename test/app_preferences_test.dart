import 'package:flutter_test/flutter_test.dart';
import 'package:stockwise_mobile/core/preferences/app_preferences.dart';

void main() {
  test('formats preferred currency and date settings', () {
    final preferences = AppPreferences();

    expect(preferences.formatMoney(12.5), '₱12.50');
    expect(preferences.formatDate('2026-03-09T14:30:00Z'), '03/09/2026');

    preferences.update(currency: 'EUR', dateFormat: 'dmy');

    expect(preferences.formatMoney(12.5), '€12.50');
    expect(preferences.formatDate('2026-03-09T14:30:00Z'), '09/03/2026');
  });
}
