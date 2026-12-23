import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../models/models.dart';
import '../utils/formatters.dart';

/// Local OS notifications triggered from live Supabase Realtime events
/// (order approved/rejected, out for lift delivery, OOS refunded, admin new-order pings)
/// plus witty, sarcastic Blinkit/Zepto-style scheduled hostel craving nudges.
///
/// Designed cleanly so FCM / OneSignal remote push can register its token into
/// `public.device_tokens` later with zero UI/state refactoring.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const _orderChannelId = 'sabkesath_orders';
  static const _adminChannelId = 'sabkesath_admin';
  static const _nudgesChannelId = 'sabkesath_nudges';

  static const _afternoonNudgeId = 9101;
  static const _eveningNudgeId = 9102;
  static const _midnightNudgeId = 9103;

  static const _afternoonLines = <(String, String)>[
    (
      'Post-lunch nap hitting hard?',
      'Cold coffee won’t order itself. 3 PM drop locks at 2:50 PM.',
    ),
    (
      'Attendance low, energy lower',
      'Fix at least one of those before 2:50 PM. ₹0 delivery fee.',
    ),
    (
      'Professor: "Any doubts?"',
      'Only doubt is Magic Masala or Cream & Onion. 3 PM pool closes soon.',
    ),
    (
      'Afternoon brain fog alert',
      'Chips + chilled drink solves 80% of engineering problems. Locks 2:50 PM.',
    ),
  ];

  static const _eveningLines = <(String, String)>[
    (
      'Mess food looking suspicious again?',
      '8 PM drop locks at 7:50 PM. Save yourself before dinner hits.',
    ),
    (
      'Stop paying ₹40 delivery for ₹20 Kurkure',
      'Pool it in the 8 PM hostel drop. Your wallet just said thank you.',
    ),
    (
      '7:35 PM reminder nobody asked for',
      '8 PM drop locks in 15 mins. Please don’t DM the admin at 7:51 PM.',
    ),
    (
      'Your roommate definitely wants snacks too',
      'Order together in the 8 PM drop at exact MRP. Zero handling fee.',
    ),
  ];

  static const _midnightLines = <(String, String)>[
    (
      'Still "just watching one episode"?',
      'Liar. 12 AM drop locks at 11:50 PM — Maggi & Red Bull won’t judge.',
    ),
    (
      'POV: Hungry at midnight again',
      'Last drop of the day locks at 11:50 PM. Prevent a 1 AM regret.',
    ),
    (
      'Studying or staring at the ceiling?',
      'Either way, midnight snacks help. 12 AM pool closes in 15 mins.',
    ),
    (
      'Your future 1 AM self is begging you',
      'Grab Maggi, Oreo, or Sting before 11:50 PM. Zero late-night surge.',
    ),
  ];

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final _rng = Random();
  bool _initialized = false;
  bool enabled = true;
  bool funNudgesEnabled = true;

  Future<void> init() async {
    if (_initialized || kIsWeb) return;
    try {
      tz_data.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));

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

  /// Schedules witty daily reminders 15 minutes before each hostel drop cutoff
  /// (2:35 PM, 7:35 PM, and 11:35 PM IST). Works even when the app is closed.
  Future<void> syncFunCravingNudges() async {
    if (kIsWeb || !_initialized) return;
    if (!enabled || !funNudgesEnabled) {
      await cancelFunCravingNudges();
      return;
    }

    try {
      final a = _afternoonLines[_rng.nextInt(_afternoonLines.length)];
      final e = _eveningLines[_rng.nextInt(_eveningLines.length)];
      final m = _midnightLines[_rng.nextInt(_midnightLines.length)];

      await _scheduleDaily(
        id: _afternoonNudgeId,
        hour: 14,
        minute: 35,
        title: a.$1,
        body: a.$2,
      );
      await _scheduleDaily(
        id: _eveningNudgeId,
        hour: 19,
        minute: 35,
        title: e.$1,
        body: e.$2,
      );
      await _scheduleDaily(
        id: _midnightNudgeId,
        hour: 23,
        minute: 35,
        title: m.$1,
        body: m.$2,
      );
    } catch (_) {}
  }

  Future<void> cancelFunCravingNudges() async {
    if (kIsWeb || !_initialized) return;
    try {
      await _plugin.cancel(id: _afternoonNudgeId);
      await _plugin.cancel(id: _eveningNudgeId);
      await _plugin.cancel(id: _midnightNudgeId);
    } catch (_) {}
  }

  /// Fires one random fun craving notification immediately for preview/testing.
  Future<void> sendSampleFunNudge() async {
    if (kIsWeb || !_initialized) return;
    const all = [..._afternoonLines, ..._eveningLines, ..._midnightLines];
    final pick = all[_rng.nextInt(all.length)];
    await _show(
      id: 9199,
      title: pick.$1,
      body: pick.$2,
      channelId: _nudgesChannelId,
      channelName: 'Craving Nudges',
      channelDesc: 'Fun, sarcastic reminders before hostel drop slots close',
    );
  }

  tz.TZDateTime _nextIstTime(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  Future<void> _scheduleDaily({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _nudgesChannelId,
        'Craving Nudges',
        channelDescription:
            'Fun, sarcastic reminders before hostel drop slots close',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: false,
        presentSound: true,
      ),
    );
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: _nextIstTime(hour, minute),
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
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
          order.rejectionReason ??
              'Payment could not be verified. Contact the hostel admin if you already paid.',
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
