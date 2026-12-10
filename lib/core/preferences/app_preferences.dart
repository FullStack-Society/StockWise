import 'package:material_ui/material_ui.dart';

class AppPreferences extends ChangeNotifier {
  String theme = 'dark';
  String dateFormat = 'mdy';
  String currency = 'PHP';
  String density = 'comfortable';
  bool autoSyncReports = false;
  bool autoSignOutIdle = false;
  bool invitationNotifications = true;
  bool prioritizeLowStock = true;
  bool analyticsConsent = false;
  bool stockAlertsEnabled = false;

  void update({
    String? theme,
    String? dateFormat,
    String? currency,
    String? density,
    bool? autoSyncReports,
    bool? autoSignOutIdle,
    bool? invitationNotifications,
    bool? prioritizeLowStock,
    bool? analyticsConsent,
    bool? stockAlertsEnabled,
  }) {
    var changed = false;
    if (theme != null && this.theme != theme) {
      this.theme = theme;
      changed = true;
    }
    if (dateFormat != null && this.dateFormat != dateFormat) {
      this.dateFormat = dateFormat;
      changed = true;
    }
    if (currency != null && this.currency != currency) {
      this.currency = currency;
      changed = true;
    }
    if (density != null && this.density != density) {
      this.density = density;
      changed = true;
    }
    if (autoSyncReports != null && this.autoSyncReports != autoSyncReports) {
      this.autoSyncReports = autoSyncReports;
      changed = true;
    }
    if (autoSignOutIdle != null && this.autoSignOutIdle != autoSignOutIdle) {
      this.autoSignOutIdle = autoSignOutIdle;
      changed = true;
    }
    if (invitationNotifications != null &&
        this.invitationNotifications != invitationNotifications) {
      this.invitationNotifications = invitationNotifications;
      changed = true;
    }
    if (prioritizeLowStock != null &&
        this.prioritizeLowStock != prioritizeLowStock) {
      this.prioritizeLowStock = prioritizeLowStock;
      changed = true;
    }
    if (analyticsConsent != null && this.analyticsConsent != analyticsConsent) {
      this.analyticsConsent = analyticsConsent;
      changed = true;
    }
    if (stockAlertsEnabled != null &&
        this.stockAlertsEnabled != stockAlertsEnabled) {
      this.stockAlertsEnabled = stockAlertsEnabled;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  String get currencySymbol => switch (currency) {
    'PHP' => '₱',
    'EUR' => '€',
    _ => r'$',
  };

  String formatMoney(num value) => '$currencySymbol${value.toStringAsFixed(2)}';

  String formatDate(Object? value) {
    final raw = value?.toString() ?? '';
    final date = DateTime.tryParse(raw.replaceFirst(' ', 'T'));
    if (date == null) return raw;
    final month = '${date.month}'.padLeft(2, '0');
    final day = '${date.day}'.padLeft(2, '0');
    final year = '${date.year}';
    return switch (dateFormat) {
      'dmy' => '$day/$month/$year',
      'ymd' => '$year-$month-$day',
      _ => '$month/$day/$year',
    };
  }
}

class AppPreferencesScope extends InheritedNotifier<AppPreferences> {
  const AppPreferencesScope({
    super.key,
    required AppPreferences preferences,
    required super.child,
  }) : super(notifier: preferences);

  AppPreferences get preferences => notifier!;

  static AppPreferences? maybeOf(BuildContext context, {bool listen = true}) {
    final scope = listen
        ? context.dependOnInheritedWidgetOfExactType<AppPreferencesScope>()
        : context.getInheritedWidgetOfExactType<AppPreferencesScope>();
    return scope?.preferences;
  }

  static AppPreferences of(BuildContext context) =>
      maybeOf(context) ??
      (throw StateError(
        'AppPreferencesScope is missing from the widget tree.',
      ));
}
