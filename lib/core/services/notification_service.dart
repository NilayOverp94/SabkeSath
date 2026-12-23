import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../models/models.dart';
import '../utils/formatters.dart';

/// Local OS notifications triggered from live Supabase Realtime events
/// (order approved/rejected, out for lift delivery, OOS refunded, admin new-order pings).
///
/// Designed cleanly so FCM / OneSignal remote push can register its token into
/// `public.device_tokens` later with zero UI/state refactoring.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const _orderChannelId = 'sabkesath_orders';
  static const _adminChannelId = 'sabkesath_admin';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  bool enabled = true;

  Future<void> init() async {
    if (_initialized || kIsWeb) return;
    try {
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const settings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );
      await _plugin.initialize(settings: settings);
      _initialized = true;
    } catch (_) {
      // Gracefully skip in headless widget tests or unsupported platforms.
    }
  }

  Future<void> requestPermission() async {
    if (kIsWeb || !_initialized) return;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: true, sound: true);
    } catch (_) {}
  }

  Future<void> notifyOrderStatusChanged(OrderRecord order) async {
    if (!enabled || kIsWeb || !_initialized) return;
    final (title, body) = switch (order.status) {
      OrderStatus.verifiedQueued => (
          'Order confirmed! · ${order.orderCode}',
          'Payment verified and queued for ${order.slotLabel}. Zero delivery fees!',
        ),
      OrderStatus.slotLocked => (
          '${order.slotLabel} locked',
          'Order ${order.orderCode} is being placed on Zepto/Blinkit.',
        ),
      OrderStatus.orderedOnPlatform => (
          'Bulk order placed!',
          'Your ${order.slotLabel} order ${order.orderCode} is on the way to the hostel.',
        ),
      OrderStatus.outForDelivery => (
          'Coming up the lift!',
          'Order ${order.orderCode} is heading to Room ${order.roomTag}.',
        ),
      OrderStatus.delivered => (
          'Order delivered',
          '${order.orderCode} handed over to Room ${order.roomTag}. Enjoy!',
        ),
      OrderStatus.rejected => (
          'Order cancelled · ${order.orderCode}',
          order.rejectionReason ?? 'Payment could not be verified. Contact the hostel admin if you already paid.',
        ),
      OrderStatus.rolledOver => (
          'Rolled to ${order.slotLabel}',
          'Order ${order.orderCode} moved safely to the next drop slot.',
        ),
      OrderStatus.oosRefunded => (
          'Refund processed · ${order.orderCode}',
          'An out-of-stock item was refunded to your UPI.',
        ),
      OrderStatus.cancelledRefundPending => (
          'Order cancelled · Refund queued',
          '${order.orderCode} was cancelled; your refund will be sent to your UPI.',
        ),
      OrderStatus.refunded => (
          'Refund completed · ${order.orderCode}',
          'Amount refunded to your UPI.',
        ),
      OrderStatus.pendingVerification => (null, null),
    };
    if (title == null || body == null) return;
    await _show(
      id: order.id.hashCode & 0x7fffffff,
      title: title,
      body: body,
      channelId: _orderChannelId,
      channelName: 'Order Updates',
      channelDesc: 'Live updates for your SabkeSath hostel drop orders',
    );
  }

  Future<void> notifyAdminNewOrder(OrderRecord order) async {
    if (!enabled || kIsWeb || !_initialized) return;
    await _show(
      id: ('admin_${order.id}').hashCode & 0x7fffffff,
      title: 'New order to verify · ${formatRupees(order.totalPayablePaise)}',
      body:
          '${order.studentName} (${order.roomTag}) · ${order.orderCode} · ${order.slotLabel}',
      channelId: _adminChannelId,
      channelName: 'Admin Verification Alerts',
      channelDesc: 'Pings when students submit UPI orders for verification',
    );
  }

  Future<void> _show({
    required int id,
    required String title,
    required String body,
    required String channelId,
    required String channelName,
    required String channelDesc,
  }) async {
    try {
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: channelDesc,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: details,
      );
    } catch (_) {}
  }
}
