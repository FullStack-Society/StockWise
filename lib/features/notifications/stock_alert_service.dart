import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../core/network/api_client.dart';
import '../../core/network/apis/inventory_api.dart';

class StockAlertTransition {
  const StockAlertTransition({
    required this.productId,
    required this.name,
    required this.sku,
    required this.quantity,
    required this.reorderPoint,
    required this.status,
  });

  final int productId;
  final String name;
  final String sku;
  final int quantity;
  final int reorderPoint;
  final String status;
}

String _stockStatus(Map<String, dynamic> product) {
  final quantity = int.tryParse('${product['quantity'] ?? 0}') ?? 0;
  return switch ('${product['status'] ?? ''}'.toLowerCase()) {
    'critical' || 'out-of-stock' => 'out-of-stock',
    'low stock' || 'low-stock' => 'low-stock',
    'in stock' || 'in-stock' => 'in-stock',
    _ => quantity <= 25
        ? 'out-of-stock'
        : quantity <= 50
        ? 'low-stock'
        : 'in-stock',
  };
}

List<StockAlertTransition> stockAlertTransitions(
  Map<int, String>? previous,
  List<Map<String, dynamic>> products,
) {
  final transitions = <StockAlertTransition>[];
  for (final product in products) {
    final id = int.tryParse('${product['product_id'] ?? product['id']}');
    if (id == null) continue;

    final quantity = int.tryParse('${product['quantity'] ?? 0}') ?? 0;
    final status = _stockStatus(product);
    final oldStatus = previous?[id];
    if (previous == null ||
        oldStatus == status ||
        (oldStatus == 'out-of-stock' && status == 'low-stock')) {
      continue;
    }

    transitions.add(
      StockAlertTransition(
        productId: id,
        name: '${product['product_name'] ?? product['name'] ?? 'Product'}',
        sku: '${product['sku'] ?? ''}',
        quantity: quantity,
        reorderPoint: int.tryParse(
              '${product['reorder_point'] ?? product['reorderPoint'] ?? 50}',
            ) ??
            50,
        status: status,
      ),
    );
  }
  return transitions;
}

class StockAlertService {
  StockAlertService._();

  static final StockAlertService instance = StockAlertService._();
  static const _channelId = 'stock_alerts';
  static const _channelName = 'Stock alerts';

  final _api = InventoryApi(ApiClient());
  final _notifications = FlutterLocalNotificationsPlugin();
  Future<void>? _initialization;
  Map<int, String>? _previousStatuses;
  int? _organizationId;
  void Function()? onNotificationTap;

  Future<void> initialize() {
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    await _notifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (_) => onNotificationTap?.call(),
    );
    final launchDetails = await _notifications.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp == true) {
      onNotificationTap?.call();
    }
  }

  Future<bool> requestPermission() async {
    await initialize();
    if (Platform.isAndroid) {
      final android = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android == null) return false;
      final enabled = await android.areNotificationsEnabled();
      if (enabled == true) return true;
      return await android.requestNotificationsPermission() ?? false;
    }
    if (Platform.isIOS) {
      final ios = _notifications
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await ios?.requestPermissions(
            alert: true,
            badge: false,
            sound: false,
          ) ??
          false;
    }
    return false;
  }

  void resetBaseline() {
    _previousStatuses = null;
    _organizationId = null;
  }

  Future<void> check(String token, int organizationId) async {
    if (_organizationId != organizationId) {
      _organizationId = organizationId;
      _previousStatuses = null;
    }
    final products = await _api.stockAlerts(token, organizationId);
    final previous = _previousStatuses;
    final transitions = stockAlertTransitions(previous, products);
    final nextStatuses = <int, String>{};
    for (final product in products) {
      final id = int.tryParse('${product['product_id'] ?? product['id']}');
      if (id == null) continue;
      nextStatuses[id] = _stockStatus(product);
    }
    _previousStatuses = nextStatuses;

    for (final transition in transitions) {
      final critical = transition.status == 'out-of-stock';
      final productName = transition.sku.isEmpty
          ? transition.name
          : '${transition.name} (${transition.sku})';
      await _notifications.show(
        id: Object.hash(
          organizationId,
          transition.productId,
          transition.status,
        ).abs(),
        title: critical ? 'Critical stock' : 'Low stock',
        body: critical
            ? '$productName: ${transition.quantity} remaining.'
            : '$productName: ${transition.quantity} remaining (reorder at ${transition.reorderPoint}).',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: 'Low and critical inventory stock changes',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: false,
            presentSound: false,
          ),
        ),
        payload: 'inventory',
      );
    }
  }
}
