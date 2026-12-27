import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';
import '../utils/formatters.dart';

/// Live Supabase data layer for SabkeSath.
///
/// Uses only the public anon/publishable key. All pricing, cutoff enforcement,
/// UTR uniqueness, role checks, and slot total recomputations run strictly
/// inside PostgreSQL RLS + SECURITY DEFINER RPCs.
class SupabaseRepository {
  SupabaseRepository(this._client);

  final SupabaseClient _client;

  User? get currentUser => _client.auth.currentUser;

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) =>
      _client.auth.signInWithPassword(email: email.trim(), password: password);

  Future<AuthResponse> signUp({
    required String email,
    required String password,
  }) =>
      _client.auth.signUp(email: email.trim(), password: password);

  Future<bool> signInWithGoogle() async {
    // Web uses clean origin+path without hash fragment; mobile uses custom scheme
    // registered in AndroidManifest.xml and Info.plist.
    final redirectTo = kIsWeb
        ? '${Uri.base.origin}${Uri.base.path}'
        : 'io.supabase.sabkesath://login-callback/';
    return _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: redirectTo,
    );
  }

  /// Resolves a 10-digit mobile number stored in `public.profiles.phone`
  /// to the linked `auth.users.email` (so Admin & Google accounts can log in
  /// with either their mobile number or email).
  Future<String?> resolveLoginEmailForPhone(String rawPhone) async {
    final digits = rawPhone.replaceAll(RegExp(r'\D'), '');
    final ten =
        digits.length >= 10 ? digits.substring(digits.length - 10) : digits;
    if (ten.length != 10) return null;
    try {
      final res = await _client.rpc(
        'resolve_login_email',
        params: {'p_phone': ten},
      );
      if (res is String && res.contains('@')) return res.trim();
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> signOut() => _client.auth.signOut();

  Future<UserProfile?> fetchProfile(String userId) async {
    final row = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    if (row == null) return null;
    return _mapProfile(row);
  }

  Future<UserProfile> upsertProfile({
    required String fullName,
    required String phone,
    required String hostelBlock,
    required int floorNumber,
    required String roomNumber,
    String? defaultUpiId,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError(
        'Your email is not confirmed or your session expired. Please verify your email and sign in again.',
      );
    }
    final uid = user.id;
    final cleanUpi = defaultUpiId?.trim().isEmpty == true ? null : defaultUpiId?.trim();
    final existing = await fetchProfile(uid);
    if (existing == null) {
      final inserted = await _client
          .from('profiles')
          .insert({
            'id': uid,
            'full_name': fullName.trim(),
            'phone': phone.trim(),
            'hostel_block': hostelBlock.trim(),
            'floor_number': floorNumber,
            'room_number': roomNumber.trim().toUpperCase(),
            'default_upi_id': cleanUpi,
          })
          .select()
          .single();
      return _mapProfile(inserted);
    } else {
      final updated = await _client
          .from('profiles')
          .update({
            'full_name': fullName.trim(),
            'phone': phone.trim(),
            'hostel_block': hostelBlock.trim(),
            'floor_number': floorNumber,
            'room_number': roomNumber.trim().toUpperCase(),
            'default_upi_id': cleanUpi,
          })
          .eq('id', uid)
          .select()
          .single();
      return _mapProfile(updated);
    }
  }

  Future<AppSettings> fetchSettings() async {
    final row = await _client.from('app_settings').select().eq('id', 1).single();
    return AppSettings(
      appName: row['app_name'] as String,
      defaultMinPoolPaise: row['default_min_pool_paise'] as int,
      enablePaisaOffset: row['enable_paisa_offset'] as bool? ?? false,
      requireScreenshot: row['require_payment_screenshot'] as bool? ?? false,
      convenienceFeePaise: row['convenience_fee_paise'] as int? ?? 0,
      roomDeliveryFeePaise: row['room_delivery_fee_paise'] as int? ?? 0,
      adminWhatsappPhone: row['admin_whatsapp_phone'] as String?,
      seasonTheme: (row['season_theme'] as String?) ?? 'auto',
    );
  }

  Future<List<DeliverySlot>> fetchUpcomingSlots() async {
    final cutoff = DateTime.now().toUtc().subtract(const Duration(hours: 6)).toIso8601String();
    final rows = await _client
        .from('delivery_slots')
        .select()
        .gte('drop_at', cutoff)
        .neq('status', 'cancelled')
        .order('drop_at', ascending: true)
        .limit(32);
    final slots = (rows as List)
        .map((r) => _mapSlot(r as Map<String, dynamic>))
        .toList();
    slots.sort((a, b) {
      final cmp = a.dropAt.compareTo(b.dropAt);
      if (cmp != 0) return cmp;
      final codeCmp = a.code.compareTo(b.code);
      if (codeCmp != 0) return codeCmp;
      return a.id.compareTo(b.id);
    });
    return slots;
  }

  Future<List<Product>> fetchProducts() async {
    final catRows = await _client.from('categories').select('id, slug, name');
    final catSlugById = <String, String>{
      for (final c in (catRows as List))
        c['id'] as String: c['slug'] as String,
    };

    final rows = await _client
        .from('products')
        .select()
        .eq('is_archived', false)
        .order('sort_order', ascending: true);

    return (rows as List).map((raw) {
      final r = raw as Map<String, dynamic>;
      return Product(
        id: r['id'] as String,
        skuCode: r['sku_code'] as String,
        categorySlug: catSlugById[r['category_id'] as String] ?? 'chips-namkeen',
        name: r['name'] as String,
        variantLabel: r['variant_label'] as String,
        brand: (r['brand'] as String?) ?? '',
        mrpPaise: r['mrp_paise'] as int,
        imagePath: r['image_path'] as String?,
        inStock: r['in_stock'] as bool? ?? true,
        sortOrder: r['sort_order'] as int? ?? 0,
      );
    }).toList();
  }

  Future<List<OrderRecord>> fetchOrders() async {
    final rows = await _client
        .from('orders')
        .select('''
          *,
          profiles!orders_user_id_fkey(full_name, phone),
          delivery_slots!orders_slot_id_fkey(label),
          order_items(*),
          custom_item_requests(*)
        ''')
        .order('created_at', ascending: false)
        .limit(100);

    return (rows as List).map((raw) {
      final r = raw as Map<String, dynamic>;
      final prof = r['profiles'] as Map<String, dynamic>?;
      final slot = r['delivery_slots'] as Map<String, dynamic>?;
      final catalogItems = (r['order_items'] as List? ?? []).map((it) {
        final m = it as Map<String, dynamic>;
        return OrderLineRecord(
          id: m['id'] as String,
          productId: m['product_id'] as String,
          name: m['product_name_snapshot'] as String,
          variantLabel: m['variant_label_snapshot'] as String,
          categoryName: 'Catalog',
          quantity: m['quantity'] as int,
          unitPricePaise: m['unit_price_paise_snapshot'] as int,
          status: _mapItemStatus(m['item_status'] as String),
          suggestedSwap: m['suggested_swap'] as String?,
        );
      });
      final customItems = (r['custom_item_requests'] as List? ?? []).map((it) {
        final m = it as Map<String, dynamic>;
        return OrderLineRecord(
          id: m['id'] as String,
          productId: 'custom-${m['id']}',
          name: m['item_name'] as String,
          variantLabel: m['brand_details'] as String? ?? 'Custom',
          categoryName: 'Custom Request',
          quantity: m['quantity'] as int,
          unitPricePaise: m['max_budget_paise'] as int,
          isCustom: true,
          productUrl: m['product_url'] as String?,
          status: _mapItemStatus(m['item_status'] as String),
        );
      });
      return OrderRecord(
        id: r['id'] as String,
        orderCode: r['order_code'] as String,
        slotId: r['slot_id'] as String,
        slotLabel: (slot?['label'] as String?) ?? 'Drop',
        userId: r['user_id'] as String,
        studentName: (prof?['full_name'] as String?) ?? 'Student',
        studentPhone: (prof?['phone'] as String?) ?? '',
        block: r['delivery_block'] as String,
        floor: r['delivery_floor'] as int,
        room: r['delivery_room'] as String,
        status: OrderStatus.fromDb(r['status'] as String),
        oosPreference: r['oos_preference'] == 'refund_upi'
            ? OosPreference.refundUpi
            : OosPreference.swapSimilar,
        items: [...catalogItems, ...customItems],
        subtotalPaise: (r['items_subtotal_paise'] as int) +
            (r['custom_budget_total_paise'] as int),
        paisaOffsetPaise: r['paisa_offset_paise'] as int? ?? 0,
        totalPayablePaise: r['total_payable_paise'] as int,
        utrNumber: (r['utr_number'] as String?) ?? '',
        createdAt: DateTime.parse(r['created_at'] as String),
        refundDuePaise: r['refund_due_paise'] as int? ?? 0,
        rejectionReason: r['rejection_reason'] as String?,
        hasDemoScreenshot: r['payment_screenshot_path'] != null,
        notes: r['notes'] as String?,
      );
    }).toList();
  }

  Future<Set<String>> fetchAdminBuyChecklist(String slotId) async {
    final rows = await _client
        .from('admin_buy_checklist')
        .select('slot_id, product_id, is_checked')
        .eq('slot_id', slotId)
        .eq('is_checked', true);
    return {
      for (final r in (rows as List))
        '${r['slot_id']}::${r['product_id']}',
    };
  }

  Future<CheckoutIntent> createCheckoutIntent({
    required String slotId,
    required List<CartItem> cartItems,
    required List<CustomItemDraft> customItems,
  }) async {
    final res = await _client.rpc('create_checkout_intent', params: {
      'p_slot_id': slotId,
      'p_items': [
        for (final i in cartItems)
          {'product_id': i.product.id, 'quantity': i.quantity},
      ],
      'p_custom_items': [
        for (final c in customItems)
          {
            'item_name': c.itemName,
            'brand_details': c.brandDetails,
            'quantity': c.quantity,
            'max_budget_paise': c.maxBudgetPaise,
            'product_url': c.productUrl,
          },
      ],
      'p_delivery_mode': 'room',
    }) as Map<String, dynamic>;

    return CheckoutIntent(
      intentId: res['intent_id'] as String,
      orderCode: res['order_code'] as String,
      slotId: res['slot_id'] as String,
      slotLabel: res['slot_label'] as String,
      merchantUpiId: res['merchant_upi_id'] as String,
      appName: res['app_name'] as String,
      itemsSubtotalPaise: res['items_subtotal_paise'] as int,
      customBudgetPaise: res['custom_budget_paise'] as int,
      paisaOffsetPaise: res['paisa_offset_paise'] as int? ?? 0,
      totalPayablePaise: res['total_payable_paise'] as int,
      upiUri: res['upi_uri'] as String,
      cutoffAt: DateTime.parse(res['cutoff_at'] as String),
      expiresAt: DateTime.parse(res['expires_at'] as String),
    );
  }

  Future<String?> uploadPaymentScreenshot({
    required String intentId,
    required Uint8List bytes,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) {
      throw StateError('Your session has expired. Please sign in again.');
    }
    final path = '$uid/$intentId.jpg';
    await _client.storage.from('payment-screenshots').uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true),
        );
    return path;
  }

  Future<Map<String, dynamic>> submitOrder({
    required String intentId,
    required String utrNumber,
    required OosPreference oosPreference,
    String? screenshotPath,
    String? notes,
    required String idempotencyKey,
  }) async {
    final res = await _client.rpc('submit_order', params: {
      'p_intent_id': intentId,
      'p_utr_number': utrNumber,
      'p_screenshot_path': screenshotPath,
      'p_oos_preference': oosPreference.dbValue,
      'p_notes': notes,
      'p_idempotency_key': idempotencyKey,
    });
    return res as Map<String, dynamic>;
  }

  Future<void> adminVerifyOrder({
    required String orderId,
    required bool approve,
    String? reason,
  }) async {
    await _client.rpc('admin_verify_order', params: {
      'p_order_id': orderId,
      'p_approve': approve,
      'p_rejection_reason': reason,
    });
  }

  Future<void> adminMarkDelivered(String orderId) async {
    await _client.rpc('admin_mark_order_delivered', params: {
      'p_order_id': orderId,
    });
  }

  Future<void> studentCancelPendingOrder(String orderId) async {
    await _client.rpc('student_cancel_pending_order', params: {
      'p_order_id': orderId,
    });
  }

  Future<void> studentUpdatePendingOrder({
    required String orderId,
    required String? notes,
    required OosPreference oosPreference,
  }) async {
    await _client.rpc('student_update_pending_order', params: {
      'p_order_id': orderId,
      'p_notes': notes,
      'p_oos_preference': oosPreference.dbValue,
    });
  }

  Future<void> adminSuggestItemSwap({
    required String itemId,
    required String swapName,
  }) async {
    await _client
        .from('order_items')
        .update({'suggested_swap': swapName.trim()})
        .eq('id', itemId);
  }

  Future<void> adminResolveItemSwap({
    required String itemId,
    required bool accept,
  }) async {
    await _client
        .from('order_items')
        .update({
          'suggested_swap': null,
          'item_status': accept ? 'oos_swapped' : 'oos_refund_pending',
        })
        .eq('id', itemId);
  }

  /// Creates EXACTLY ONE one-off delivery slot at the admin's chosen IST date & time.
  ///
  /// Uses a unique inactive template (`is_active = false`, code `CUSTOM-YYYYMMDD-HHMM`)
  /// so it NEVER overwrites an existing recurring template (like `7PM`) and
  /// `pg_cron` / `ensure_upcoming_slots` NEVER auto-generates extra copies on other days.
  Future<void> adminAddExtraSlot({
    required String code,
    required String label,
    required DateTime dropAt,
    required DateTime cutoffAt,
    required int minPoolPaise,
  }) async {
    final dropUtc = dropAt.toUtc();
    final cutoffUtc = cutoffAt.toUtc();
    if (!cutoffUtc.isBefore(dropUtc)) {
      throw ArgumentError('Cutoff time must be before drop time.');
    }
    final opensUtc = cutoffUtc.subtract(const Duration(hours: 4));
    final ist = dropUtc.add(const Duration(hours: 5, minutes: 30));
    final yyyy = ist.year.toString().padLeft(4, '0');
    final mm = ist.month.toString().padLeft(2, '0');
    final dd = ist.day.toString().padLeft(2, '0');
    final hh = ist.hour.toString().padLeft(2, '0');
    final min = ist.minute.toString().padLeft(2, '0');
    final slotDate = '$yyyy-$mm-$dd';

    final cleanCode = code.trim().toUpperCase();
    final cleanLabel = label.trim();
    final uniqueTemplateCode = 'CUSTOM-$yyyy$mm$dd-$hh$min';
    final leadMins = dropUtc.difference(cutoffUtc).inMinutes.clamp(1, 60);

    final tmpl = await _client
        .from('slot_templates')
        .upsert(
          {
            'code': uniqueTemplateCode,
            'label': cleanLabel,
            'drop_time_ist': '$hh:$min:00',
            'day_offset': 0,
            'cutoff_lead_mins': leadMins,
            'default_min_pool_paise': minPoolPaise,
            'sort_order': 999,
            'is_active': false, // CRITICAL: one-off only — never auto-repeat!
          },
          onConflict: 'code',
        )
        .select('id')
        .single();

    await _client.from('delivery_slots').upsert(
      {
        'template_id': tmpl['id'],
        'slot_date': slotDate,
        'code': cleanCode,
        'label': cleanLabel,
        'opens_at': opensUtc.toIso8601String(),
        'cutoff_at': cutoffUtc.toIso8601String(),
        'drop_at': dropUtc.toIso8601String(),
        'min_pool_paise': minPoolPaise,
        'status': 'open',
        'manual_override': true,
      },
      onConflict: 'template_id,slot_date',
    );
  }

  Future<void> adminMarkRefunded(String orderId) async {
    await _client
        .from('orders')
        .update({'status': 'refunded'})
        .eq('id', orderId);
  }

  Future<void> adminMarkItemOos({
    required bool isCustom,
    required String itemId,
    required bool refund,
  }) async {
    await _client.rpc('admin_mark_item_oos', params: {
      'p_item_type': isCustom ? 'custom' : 'catalog',
      'p_item_id': itemId,
      'p_action': refund ? 'refund' : 'swap',
    });
  }

  Future<void> adminToggleBuyCheck({
    required String slotId,
    required String productId,
    required bool isChecked,
  }) async {
    await _client.rpc('admin_toggle_buy_checklist', params: {
      'p_slot_id': slotId,
      'p_product_id': productId,
      'p_is_checked': isChecked,
    });
  }

  Future<void> adminSetSlotStatus(String slotId, SlotStatus status) async {
    await _client.rpc('admin_update_slot_status', params: {
      'p_slot_id': slotId,
      'p_new_status': status.name,
      'p_manual_override': true,
      // NEVER mutate cutoff_at or drop_at when toggling Open <-> Locked.
      // Admin edits slot timings explicitly via Edit Timing only.
      'p_extend_cutoff_mins': null,
    });
  }

  Future<void> adminUpdateSlotMinPool(String slotId, int minPoolPaise) async {
    await _client
        .from('delivery_slots')
        .update({'min_pool_paise': minPoolPaise})
        .eq('id', slotId);
  }

  /// Deletes an empty delivery slot, or cleanly hides (`status = 'cancelled'`)
  /// a slot that only has completed/cancelled historical orders (preserving receipts
  /// without violating Postgres FK constraints). Also disables its recurring template
  /// so `pg_cron` / `ensure_upcoming_slots` never recreates it automatically.
  ///
  /// Returns `true` if archived (had historical orders), `false` if hard-deleted.
  Future<bool> adminDeleteSlot(String slotId) async {
    final row = await _client
        .from('delivery_slots')
        .select('template_id')
        .eq('id', slotId)
        .maybeSingle();

    final templateId = row?['template_id'] as String?;
    var archived = false;

    try {
      await _client.from('delivery_slots').delete().eq('id', slotId);
    } on PostgrestException catch (e) {
      // FK violation (23503) means past orders/intents reference this slot.
      // Hide it cleanly from upcoming lists while keeping order history intact.
      if (e.code == '23503') {
        await _client
            .from('delivery_slots')
            .update({'status': 'cancelled', 'manual_override': true})
            .eq('id', slotId);
        archived = true;
      } else {
        rethrow;
      }
    }

    if (templateId != null && templateId.isNotEmpty) {
      // Stop pg_cron from regenerating this slot on future days.
      await _client
          .from('slot_templates')
          .update({'is_active': false})
          .eq('id', templateId);

      // Remove future auto-generated empty slots for the same template.
      try {
        await _client
            .from('delivery_slots')
            .delete()
            .eq('template_id', templateId)
            .eq('verified_order_count', 0)
            .eq('pending_order_count', 0)
            .gte('drop_at', DateTime.now().toUtc().toIso8601String());
      } catch (_) {
        // Ignore if any future copy already has a historical order FK.
      }
    }

    return archived;
  }

  Future<void> adminUpdateSlotTiming({
    required String slotId,
    required String code,
    required String label,
    required DateTime dropAt,
    required DateTime cutoffAt,
    int? minPoolPaise,
  }) async {
    final existing = await _client
        .from('delivery_slots')
        .select('opens_at')
        .eq('id', slotId)
        .maybeSingle();

    final dropUtc = dropAt.toUtc();
    final cutoffUtc = cutoffAt.toUtc();
    final ist = dropUtc.add(const Duration(hours: 5, minutes: 30));
    final slotDate =
        '${ist.year.toString().padLeft(4, '0')}-${ist.month.toString().padLeft(2, '0')}-${ist.day.toString().padLeft(2, '0')}';

    final payload = <String, dynamic>{
      'slot_date': slotDate,
      'code': code.trim().toUpperCase(),
      'label': label.trim(),
      'drop_at': dropUtc.toIso8601String(),
      'cutoff_at': cutoffUtc.toIso8601String(),
      'manual_override': true,
      'min_pool_paise': ?minPoolPaise,
    };

    // Keep Postgres CHECK (opens_at < cutoff_at AND cutoff_at < drop_at) valid
    if (existing != null && existing['opens_at'] is String) {
      final currentOpens = DateTime.parse(existing['opens_at'] as String).toUtc();
      if (!currentOpens.isBefore(cutoffAt.toUtc())) {
        payload['opens_at'] =
            cutoffAt.toUtc().subtract(const Duration(hours: 2)).toIso8601String();
      }
    }

    await _client.from('delivery_slots').update(payload).eq('id', slotId);
  }

  Future<void> adminRolloverSlot(String fromId, String toId) async {
    await _client.rpc('admin_rollover_slot', params: {
      'p_from_slot_id': fromId,
      'p_to_slot_id': toId,
      'p_include_pending': false,
    });
  }

  Future<void> adminCancelSlotForRefund(String slotId) async {
    await _client.rpc('admin_cancel_slot_for_refund', params: {
      'p_slot_id': slotId,
      'p_reason': 'Minimum pool target not reached',
    });
  }

  Future<void> adminToggleProductStock(String productId, bool inStock) async {
    await _client
        .from('products')
        .update({'in_stock': inStock})
        .eq('id', productId);
  }

  /// Soft-deletes (archives) a product so existing past orders remain intact.
  Future<void> adminArchiveProduct(String productId) async {
    await _client
        .from('products')
        .update({'is_archived': true, 'in_stock': false})
        .eq('id', productId);
  }

  /// Bulk-upserts SKUs via the existing SECURITY DEFINER RPC so Admin
  /// "Add SKU" and "CSV Import" persist permanently in Postgres.
  Future<void> adminBulkUpsertProducts(List<Product> products) async {
    if (products.isEmpty) return;
    final payload = [
      for (final p in products)
        {
          'sku_code': p.skuCode.trim().toUpperCase(),
          'category_slug': p.categorySlug.trim().toLowerCase(),
          'name': p.name.trim(),
          'variant_label': p.variantLabel.trim().isEmpty
              ? 'Standard'
              : p.variantLabel.trim(),
          'brand': p.brand.trim(),
          'mrp_rupees': (p.mrpPaise / 100.0),
          if (p.imagePath != null && p.imagePath!.trim().isNotEmpty)
            'image_path': p.imagePath!.trim(),
          'in_stock': p.inStock,
          'sort_order': p.sortOrder,
        },
    ];
    await _client.rpc('admin_bulk_upsert_products', params: {
      'p_rows': payload,
    });
  }

  /// Saves a push token (FCM / OneSignal) once remote push is enabled.
  Future<void> registerDeviceToken({
    required String userId,
    required String token,
    required String platform,
  }) async {
    await _client.from('device_tokens').upsert(
      {
        'user_id': userId,
        'token': token,
        'platform': platform,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'token',
    );
  }

  Future<void> adminUpdatePaisaOffset(bool enabled) async {
    await _client
        .from('app_settings')
        .update({'enable_paisa_offset': enabled})
        .eq('id', 1);
  }

  Future<void> adminUpdateWhatsappPhone(String rawPhone) async {
    final digits = rawPhone.replaceAll(RegExp(r'\D'), '');
    final value = digits.isEmpty ? null : (digits.length >= 10 ? digits.substring(digits.length - 10) : digits);
    await _client
        .from('app_settings')
        .update({'admin_whatsapp_phone': value})
        .eq('id', 1);
  }

  Future<void> adminUpdateSeasonTheme(String themeId) async {
    await _client
        .from('app_settings')
        .update({'season_theme': themeId})
        .eq('id', 1);
  }

  /// Reads explicit Working / Non-Working day presets for the upcoming days.
  /// Returns a map of `'YYYY-MM-DD' -> 'working' | 'non_working'`.
  Future<Map<String, String>> fetchDaySchedules({int days = 7}) async {
    final today = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    final start =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final endDt = today.add(Duration(days: days));
    final end =
        '${endDt.year.toString().padLeft(4, '0')}-${endDt.month.toString().padLeft(2, '0')}-${endDt.day.toString().padLeft(2, '0')}';
    try {
      final rows = await _client
          .from('day_schedules')
          .select('schedule_date, preset')
          .gte('schedule_date', start)
          .lte('schedule_date', end);
      return {
        for (final r in (rows as List))
          if (r is Map && r['schedule_date'] != null && r['preset'] != null)
            r['schedule_date'].toString(): r['preset'].toString(),
      };
    } catch (_) {
      return {};
    }
  }

  /// Applies either `'working'` or `'non_working'` preset slots for one IST date.
  Future<void> adminApplyDayPreset({
    required DateTime istDate,
    required String preset,
  }) async {
    final dateStr =
        '${istDate.year.toString().padLeft(4, '0')}-${istDate.month.toString().padLeft(2, '0')}-${istDate.day.toString().padLeft(2, '0')}';
    await _client.rpc('admin_apply_day_preset', params: {
      'p_date': dateStr,
      'p_preset': preset,
    });
  }

  Future<void> adminSetWhatsappVerified(String userId, bool verified) async {
    await _client.rpc('admin_set_whatsapp_verified', params: {
      'p_user_id': userId,
      'p_verified': verified,
    });
  }

  /// Dispatches a 6-digit SMS OTP via the `send-otp` Supabase Edge Function
  /// backed by Free-OTP-Gateway (API key never leaves Supabase).
  Future<void> sendSmsOtp(String phone) async {
    try {
      final res = await _client.functions.invoke(
        'send-otp',
        body: {'phone': phone},
      );
      if (res.status >= 400) {
        final data = res.data;
        final msg = data is Map && data['error'] is String
            ? data['error'] as String
            : 'Could not send OTP right now. Please try again.';
        throw StateError(friendlyErrorMessage(msg));
      }
    } catch (e) {
      throw StateError(
        friendlyErrorMessage(
          e,
          fallback: 'Could not send OTP right now. Please try again.',
        ),
      );
    }
  }

  /// Verifies a 6-digit SMS OTP via the `verify-otp` Supabase Edge Function.
  /// When called unauthenticated (Login/Signup), the Edge Function returns a
  /// one-time `token_hash` so we establish a real Supabase session with zero password.
  Future<void> verifySmsOtp({
    required String phone,
    required String code,
  }) async {
    try {
      final res = await _client.functions.invoke(
        'verify-otp',
        body: {'phone': phone, 'code': code},
      );
      if (res.status >= 400) {
        final data = res.data;
        final msg = data is Map && data['error'] is String
            ? data['error'] as String
            : 'Incorrect or expired OTP. Please try again.';
        throw StateError(friendlyErrorMessage(msg));
      }
      final data = res.data;
      if (data is Map && data['token_hash'] is String) {
        final tokenHash = data['token_hash'] as String;
        if (tokenHash.isNotEmpty) {
          try {
            await _client.auth.verifyOTP(
              type: OtpType.magiclink,
              tokenHash: tokenHash,
            );
          } catch (e) {
            throw StateError(
              friendlyErrorMessage(
                e,
                fallback: 'OTP verified, but sign-in failed. Please try again.',
              ),
            );
          }
        }
      }
    } catch (e) {
      throw StateError(
        friendlyErrorMessage(
          e,
          fallback: 'Could not verify OTP right now. Please try again.',
        ),
      );
    }
  }

  RealtimeChannel subscribeToLiveUpdates({
    required void Function() onSlotsChanged,
    required void Function() onOrdersChanged,
    void Function()? onSettingsChanged,
  }) {
    final channel = _client
        .channel('sabkesath-live')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'delivery_slots',
          callback: (_) => onSlotsChanged(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'orders',
          callback: (_) => onOrdersChanged(),
        );
    if (onSettingsChanged != null) {
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'app_settings',
        callback: (_) => onSettingsChanged(),
      );
    }
    return channel.subscribe();
  }

  UserProfile _mapProfile(Map<String, dynamic> r) => UserProfile(
        id: r['id'] as String,
        role: r['role'] == 'admin' ? UserRole.admin : UserRole.student,
        fullName: r['full_name'] as String,
        phone: r['phone'] as String,
        hostelBlock: r['hostel_block'] as String,
        floorNumber: r['floor_number'] as int,
        roomNumber: r['room_number'] as String,
        defaultUpiId: r['default_upi_id'] as String?,
        email: _client.auth.currentUser?.email,
        whatsappVerified: r['whatsapp_verified'] as bool? ?? false,
        phoneVerified: r['phone_verified'] as bool? ?? false,
      );

  /// Returns product IDs ordered by real verified/delivered hostel orders.
  /// Returns an empty list if there are no real orders yet (zero mock data).
  Future<List<String>> fetchTrendingProductIds({
    int limit = 8,
    int days = 14,
  }) async {
    try {
      final rows = await _client.rpc(
        'get_trending_products',
        params: {'p_limit': limit, 'p_days': days},
      );
      if (rows is List) {
        return rows
            .whereType<Map<String, dynamic>>()
            .map((r) => r['product_id'] as String?)
            .whereType<String>()
            .where((id) => id.isNotEmpty)
            .toList(growable: false);
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  /// Fetches privacy-safe Lucky Winter draw count and caller's own queue position.
  Future<LuckyWinterStatus?> fetchLuckyWinterStatus() async {
    try {
      final res = await _client.rpc('get_lucky_winter_status');
      if (res is! Map) return null;
      final m = Map<String, dynamic>.from(res);
      final drawRaw = m['draw_at'] as String?;
      return LuckyWinterStatus(
        totalRegistered: (m['total_registered'] as num?)?.toInt() ?? 0,
        userTicketNumber: (m['user_ticket_number'] as num?)?.toInt(),
        isRegistered: m['is_registered'] as bool? ?? false,
        hasPriorOrderBelowMin: m['has_prior_order_below_min'] as bool? ?? false,
        isAdminViewer: m['is_admin_viewer'] as bool? ?? false,
        qualifyingOrderCode: m['qualifying_order_code'] as String?,
        qualifyingAmountPaise: (m['qualifying_amount_paise'] as num?)?.toInt(),
        minOrderPaise: (m['min_order_paise'] as num?)?.toInt() ?? 3000,
        prizeRupees: (m['prize_rupees'] as num?)?.toInt() ?? 1000,
        drawAt: drawRaw != null
            ? DateTime.parse(drawRaw)
            : DateTime.utc(2027, 1, 3, 14, 30),
      );
    } catch (_) {
      return null;
    }
  }

  DeliverySlot _mapSlot(Map<String, dynamic> r) => DeliverySlot(
        id: r['id'] as String,
        code: r['code'] as String,
        label: r['label'] as String,
        dropAt: DateTime.parse(r['drop_at'] as String),
        cutoffAt: DateTime.parse(r['cutoff_at'] as String),
        minPoolPaise: r['min_pool_paise'] as int,
        status: SlotStatus.values.firstWhere(
          (s) => s.name == r['status'],
          orElse: () => SlotStatus.scheduled,
        ),
        verifiedTotalPaise: r['verified_total_paise'] as int? ?? 0,
        pendingTotalPaise: r['pending_total_paise'] as int? ?? 0,
        verifiedOrderCount: r['verified_order_count'] as int? ?? 0,
        pendingOrderCount: r['pending_order_count'] as int? ?? 0,
        manualOverride: r['manual_override'] as bool? ?? false,
      );

  ItemFulfillmentStatus _mapItemStatus(String s) => switch (s) {
        'fulfilled' => ItemFulfillmentStatus.fulfilled,
        'oos_swapped' => ItemFulfillmentStatus.oosSwapped,
        'oos_refund_pending' => ItemFulfillmentStatus.oosRefundPending,
        'oos_refunded' => ItemFulfillmentStatus.oosRefunded,
        _ => ItemFulfillmentStatus.pending,
      };
}
