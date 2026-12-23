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
  static const _lateEveningNudgeId = 9104;

  static const _afternoonLines = <(String, String)>[
    (
      'Evening cravings hitting hard?',
      '6 PM drop locks at 5:50 PM. No min order — shop run!',
    ),
    (
      'Attendance low, energy lower',
      'Fix at least one before 5:50 PM. ₹0 delivery fee, no min cap.',
    ),
    (
      'Chai time without snacks?',
      'Criminal behaviour. 6 PM drop locks at 5:50 PM.',
    ),
  ];

  static const _eveningLines = <(String, String)>[
    (
      'Mess food looking suspicious again?',
      '7 PM drop locks at 6:50 PM. No min order, local shop run.',
    ),
    (
      'Stop paying ₹40 delivery for ₹20 Kurkure',
      'Pool it in the 7 PM hostel drop before 6:50 PM.',
    ),
    (
      'Your roommate definitely wants snacks too',
      '7 PM drop locks at 6:50 PM. Zero min order.',
    ),
  ];

  static const _lateEveningLines = <(String, String)>[
    (
      '9 PM online drop locks at 8:50 PM',
      '₹200 pool for online order — rally your floor and skip surge fees!',
    ),
    (
      '8:35 PM reminder nobody asked for',
      '9 PM online drop closes in 15 mins. Don’t DM the admin at 8:51 PM.',
    ),
  ];

  static const _midnightLines = <(String, String)>[
    (
      'Still "just watching one episode"?',
      'Liar. 11:30 PM online drop locks at 11:15 PM — Maggi & Red Bull won’t judge.',
    ),
    (
      'POV: Hungry at midnight again',
      'Last drop locks at 11:15 PM (₹200 online pool). Prevent a 1 AM regret.',
    ),
    (
      'Studying or staring at the ceiling?',
      'Either way, midnight snacks help. 11:30 PM drop closes at 11:15 PM.',
    ),
    (
      'Your future 1 AM self is begging you',
      'Grab Maggi, Oreo, or Sting before 11:15 PM. Zero late-night surge.',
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
  /// (5:35 PM, 6:35 PM, 8:35 PM, and 11:00 PM IST). Works even when the app is closed.
  Future<void> syncFunCravingNudges() async {
    if (kIsWeb || !_initialized) return;
    if (!enabled || !funNudgesEnabled) {
      await cancelFunCravingNudges();
      return;
    }

    try {
      final a = _afternoonLines[_rng.nextInt(_afternoonLines.length)];
      final e = _eveningLines[_rng.nextInt(_eveningLines.length)];
      final l = _lateEveningLines[_rng.nextInt(_lateEveningLines.length)];
      final m = _midnightLines[_rng.nextInt(_midnightLines.length)];

      await _scheduleDaily(
        id: _afternoonNudgeId,
        hour: 17,
        minute: 35,
        title: a.$1,
        body: a.$2,
      );
      await _scheduleDaily(
        id: _eveningNudgeId,
        hour: 18,
        minute: 35,
        title: e.$1,
        body: e.$2,
      );
      await _scheduleDaily(
        id: _lateEveningNudgeId,
        hour: 20,
        minute: 35,
        title: l.$1,
        body: l.$2,
      );
      await _scheduleDaily(
        id: _midnightNudgeId,
        hour: 23,
        minute: 0,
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
      await _plugin.cancel(id: _lateEveningNudgeId);
      await _plugin.cancel(id: _midnightNudgeId);
    } catch (_) {}
  }

  /// Fires one random fun craving notification immediately for preview/testing.
  Future<void> sendSampleFunNudge() async {
    if (kIsWeb || !_initialized) return;
    const all = [
      ..._afternoonLines,
      ..._eveningLines,
      ..._lateEveningLines,
      ..._midnightLines,
    ];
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
