import 'package:flutter/foundation.dart';

enum UserRole { student, admin }

enum SlotStatus {
  scheduled,
  open,
  locked,
  ordered,
  delivering,
  completed,
  cancelled,
}

enum OrderStatus {
  pendingVerification,
  verifiedQueued,
  slotLocked,
  orderedOnPlatform,
  outForDelivery,
  delivered,
  rejected,
  rolledOver,
  oosRefunded,
  cancelledRefundPending,
  refunded;

  String get dbValue => switch (this) {
        OrderStatus.pendingVerification => 'pending_verification',
        OrderStatus.verifiedQueued => 'verified_queued',
        OrderStatus.slotLocked => 'slot_locked',
        OrderStatus.orderedOnPlatform => 'ordered_on_platform',
        OrderStatus.outForDelivery => 'out_for_delivery',
        OrderStatus.delivered => 'delivered',
        OrderStatus.rejected => 'rejected',
        OrderStatus.rolledOver => 'rolled_over',
        OrderStatus.oosRefunded => 'oos_refunded',
        OrderStatus.cancelledRefundPending => 'cancelled_refund_pending',
        OrderStatus.refunded => 'refunded',
      };

  String get label => switch (this) {
        OrderStatus.pendingVerification => 'Verifying UPI',
        OrderStatus.verifiedQueued => 'Verified & Queued',
        OrderStatus.slotLocked => 'Slot Locked',
        OrderStatus.orderedOnPlatform => 'Ordered on Platform',
        OrderStatus.outForDelivery => 'Out for Room Drop',
        OrderStatus.delivered => 'Delivered',
        OrderStatus.rejected => 'Rejected',
        OrderStatus.rolledOver => 'Rolled to Next Slot',
        OrderStatus.oosRefunded => 'OOS Refunded',
        OrderStatus.cancelledRefundPending => 'Refund Queued',
        OrderStatus.refunded => 'Refunded',
      };

  static OrderStatus fromDb(String v) => switch (v) {
        'pending_verification' => OrderStatus.pendingVerification,
        'verified_queued' => OrderStatus.verifiedQueued,
        'slot_locked' => OrderStatus.slotLocked,
        'ordered_on_platform' => OrderStatus.orderedOnPlatform,
        'out_for_delivery' => OrderStatus.outForDelivery,
        'delivered' => OrderStatus.delivered,
        'rejected' => OrderStatus.rejected,
        'rolled_over' => OrderStatus.rolledOver,
        'oos_refunded' => OrderStatus.oosRefunded,
        'cancelled_refund_pending' => OrderStatus.cancelledRefundPending,
        'refunded' => OrderStatus.refunded,
        _ => OrderStatus.pendingVerification,
      };
}

enum OosPreference {
  swapSimilar,
  refundUpi;

  String get dbValue => this == swapSimilar ? 'swap_similar' : 'refund_upi';
  String get shortLabel => this == swapSimilar ? 'SWAP' : 'REFUND';
  String get label => this == swapSimilar
      ? 'Swap with similar flavor/brand'
      : 'Refund to my UPI';
}

enum ItemFulfillmentStatus {
  pending,
  fulfilled,
  oosSwapped,
  oosRefundPending,
  oosRefunded,
}

@immutable
class UserProfile {
  const UserProfile({
    required this.id,
    required this.role,
    required this.fullName,
    required this.phone,
    required this.hostelBlock,
    required this.floorNumber,
    required this.roomNumber,
    this.defaultUpiId,
    this.email,
    this.whatsappVerified = false,
    this.phoneVerified = false,
  });

  final String id;
  final UserRole role;
  final String fullName;
  final String phone;
  final String hostelBlock;
  final int floorNumber;
  final String roomNumber;
  final String? defaultUpiId;
  final String? email;
  final bool whatsappVerified;
  final bool phoneVerified;

  bool get isAdmin => role == UserRole.admin;
  bool get isPhoneVerified => phoneVerified || whatsappVerified;
  String get roomTag => '$hostelBlock-$roomNumber';

  /// Short deterministic verification code for Tap-to-Verify on WhatsApp.
  String get whatsappVerifyCode {
    final code = (id.hashCode.abs() % 9000) + 1000;
    return 'SS-$code';
  }

  UserProfile copyWith({
    UserRole? role,
    String? fullName,
    String? phone,
    String? hostelBlock,
    int? floorNumber,
    String? roomNumber,
    String? defaultUpiId,
    String? email,
    bool? whatsappVerified,
    bool? phoneVerified,
  }) {
    return UserProfile(
      id: id,
      role: role ?? this.role,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      hostelBlock: hostelBlock ?? this.hostelBlock,
      floorNumber: floorNumber ?? this.floorNumber,
      roomNumber: roomNumber ?? this.roomNumber,
      defaultUpiId: defaultUpiId ?? this.defaultUpiId,
      email: email ?? this.email,
      whatsappVerified: whatsappVerified ?? this.whatsappVerified,
      phoneVerified: phoneVerified ?? this.phoneVerified,
    );
  }
}

@immutable
class AppSettings {
  const AppSettings({
    required this.appName,
    required this.defaultMinPoolPaise,
    this.enablePaisaOffset = false,
    this.requireScreenshot = false,
    this.convenienceFeePaise = 0,
    this.roomDeliveryFeePaise = 0,
    this.adminWhatsappPhone,
    this.seasonTheme = 'auto',
  });

  final String appName;
  final int defaultMinPoolPaise;
  final bool enablePaisaOffset;
  final bool requireScreenshot;
  final int convenienceFeePaise;
  final int roomDeliveryFeePaise;
  final String? adminWhatsappPhone;
  final String seasonTheme;

  AppSettings copyWith({
    String? appName,
    int? defaultMinPoolPaise,
    bool? enablePaisaOffset,
    bool? requireScreenshot,
    int? convenienceFeePaise,
    int? roomDeliveryFeePaise,
    String? adminWhatsappPhone,
    String? seasonTheme,
  }) {
    return AppSettings(
      appName: appName ?? this.appName,
      defaultMinPoolPaise: defaultMinPoolPaise ?? this.defaultMinPoolPaise,
      enablePaisaOffset: enablePaisaOffset ?? this.enablePaisaOffset,
      requireScreenshot: requireScreenshot ?? this.requireScreenshot,
      convenienceFeePaise: convenienceFeePaise ?? this.convenienceFeePaise,
      roomDeliveryFeePaise: roomDeliveryFeePaise ?? this.roomDeliveryFeePaise,
      adminWhatsappPhone: adminWhatsappPhone ?? this.adminWhatsappPhone,
      seasonTheme: seasonTheme ?? this.seasonTheme,
    );
  }
}

@immutable
class DeliverySlot {
  const DeliverySlot({
    required this.id,
    required this.code,
    required this.label,
    required this.dropAt,
    required this.cutoffAt,
    required this.minPoolPaise,
    required this.status,
    this.verifiedTotalPaise = 0,
    this.pendingTotalPaise = 0,
    this.verifiedOrderCount = 0,
    this.pendingOrderCount = 0,
    this.manualOverride = false,
  });

  final String id;
  final String code;
  final String label;
  final DateTime dropAt;
  final DateTime cutoffAt;
  final int minPoolPaise;
  final SlotStatus status;
  final int verifiedTotalPaise;
  final int pendingTotalPaise;
  final int verifiedOrderCount;
  final int pendingOrderCount;
  final bool manualOverride;

  int get remainingPaise =>
      (minPoolPaise - verifiedTotalPaise).clamp(0, minPoolPaise);
  bool get isUnlocked => verifiedTotalPaise >= minPoolPaise;
  bool get isAcceptingOrders =>
      status == SlotStatus.open && DateTime.now().isBefore(cutoffAt);
  /// 9:00 PM – 11:30 PM IST slots are fulfilled via online order (min ₹200),
  /// where fresh/frozen/local-shop-only items are marked unavailable.
  bool get isOnlineSlot {
    if (code == '9PM' || code == '1130PM' || minPoolPaise >= 20000) return true;
    final ist = dropAt.toUtc().add(const Duration(hours: 5, minutes: 30));
    final mins = ist.hour * 60 + ist.minute;
    return mins >= 21 * 60 && mins <= 23 * 60 + 30;
  }
  double get verifiedProgress =>
      minPoolPaise <= 0 ? 1.0 : (verifiedTotalPaise / minPoolPaise).clamp(0.0, 1.0);
  double get combinedProgress => minPoolPaise <= 0
      ? 1.0
      : ((verifiedTotalPaise + pendingTotalPaise) / minPoolPaise).clamp(0.0, 1.0);

  DeliverySlot copyWith({
    String? code,
    String? label,
    DateTime? dropAt,
    DateTime? cutoffAt,
    int? minPoolPaise,
    SlotStatus? status,
    int? verifiedTotalPaise,
    int? pendingTotalPaise,
    int? verifiedOrderCount,
    int? pendingOrderCount,
    bool? manualOverride,
  }) {
    return DeliverySlot(
      id: id,
      code: code ?? this.code,
      label: label ?? this.label,
      dropAt: dropAt ?? this.dropAt,
      cutoffAt: cutoffAt ?? this.cutoffAt,
      minPoolPaise: minPoolPaise ?? this.minPoolPaise,
      status: status ?? this.status,
      verifiedTotalPaise: verifiedTotalPaise ?? this.verifiedTotalPaise,
      pendingTotalPaise: pendingTotalPaise ?? this.pendingTotalPaise,
      verifiedOrderCount: verifiedOrderCount ?? this.verifiedOrderCount,
      pendingOrderCount: pendingOrderCount ?? this.pendingOrderCount,
      manualOverride: manualOverride ?? this.manualOverride,
    );
  }
}

@immutable
class ProductCategory {
  const ProductCategory({
    required this.slug,
    required this.name,
    required this.shortLabel,
  });

  final String slug;
  final String name;
  final String shortLabel;
}

@immutable
class Product {
  const Product({
    required this.id,
    required this.skuCode,
    required this.categorySlug,
    required this.name,
    required this.variantLabel,
    required this.brand,
    required this.mrpPaise,
    this.imagePath,
    this.inStock = true,
    this.sortOrder = 0,
  });

  final String id;
  final String skuCode;
  final String categorySlug;
  final String name;
  final String variantLabel;
  final String brand;
  final int mrpPaise;
  final String? imagePath;
  final bool inStock;
  final int sortOrder;

  /// Fresh dairy, eggs, bread, produce, and frozen items are fulfilled only on
  /// local shop-run slots (6 PM / 7 PM) and hidden/disabled on 9–11:30 PM slots.
  bool get isShopOnly {
    final hay = '$name $brand $skuCode $categorySlug'.toLowerCase();
    if (hay.contains('goodlife') ||
        hay.contains('good life') ||
        hay.contains('trupti') ||
        hay.contains('taaza') ||
        hay.contains('uht') ||
        hay.contains('ghee')) {
      return false;
    }
    const shopKeywords = [
      'toned milk',
      'cow milk',
      'shubham milk',
      'n pro milk',
      'plain curd',
      'pouch curd',
      'buttermilk',
      'lassi',
      'paneer',
      'white eggs',
      'brown eggs',
      'eggs tray',
      'banana',
      'mccain',
      'aloo tikki',
      'white bread',
      'sweet bread',
    ];
    return shopKeywords.any(hay.contains);
  }

  bool isAvailableForSlot(DeliverySlot slot) =>
      inStock && !(slot.isOnlineSlot && isShopOnly);

  Product copyWith({
    String? name,
    String? variantLabel,
    String? brand,
    String? categorySlug,
    int? mrpPaise,
    String? imagePath,
    bool? inStock,
  }) {
    return Product(
      id: id,
      skuCode: skuCode,
      categorySlug: categorySlug ?? this.categorySlug,
      name: name ?? this.name,
      variantLabel: variantLabel ?? this.variantLabel,
      brand: brand ?? this.brand,
      mrpPaise: mrpPaise ?? this.mrpPaise,
      imagePath: imagePath ?? this.imagePath,
      inStock: inStock ?? this.inStock,
      sortOrder: sortOrder,
    );
  }
}

@immutable
class CustomItemDraft {
  const CustomItemDraft({
    required this.id,
    required this.itemName,
    this.brandDetails,
    required this.quantity,
    required this.maxBudgetPaise,
    this.productUrl,
  });

  final String id;
  final String itemName;
  final String? brandDetails;
  final int quantity;
  final int maxBudgetPaise;
  final String? productUrl;

  int get lineTotalPaise => maxBudgetPaise * quantity;
}

@immutable
class CartItem {
  const CartItem({required this.product, required this.quantity});
  final Product product;
  final int quantity;
  int get lineTotalPaise => product.mrpPaise * quantity;
}

@immutable
class CheckoutIntent {
  const CheckoutIntent({
    required this.intentId,
    required this.orderCode,
    required this.slotId,
    required this.slotLabel,
    required this.merchantUpiId,
    required this.appName,
    required this.itemsSubtotalPaise,
    required this.customBudgetPaise,
    required this.paisaOffsetPaise,
    required this.totalPayablePaise,
    required this.upiUri,
    required this.cutoffAt,
    required this.expiresAt,
  });

  final String intentId;
  final String orderCode;
  final String slotId;
  final String slotLabel;
  final String merchantUpiId;
  final String appName;
  final int itemsSubtotalPaise;
  final int customBudgetPaise;
  final int paisaOffsetPaise;
  final int totalPayablePaise;
  final String upiUri;
  final DateTime cutoffAt;
  final DateTime expiresAt;
}

@immutable
class OrderLineRecord {
  const OrderLineRecord({
    required this.id,
    required this.productId,
    required this.name,
    required this.variantLabel,
    required this.categoryName,
    required this.quantity,
    required this.unitPricePaise,
    this.isCustom = false,
    this.productUrl,
    this.status = ItemFulfillmentStatus.pending,
    this.suggestedSwap,
  });

  final String id;
  final String productId;
  final String name;
  final String variantLabel;
  final String categoryName;
  final int quantity;
  final int unitPricePaise;
  final bool isCustom;
  final String? productUrl;
  final ItemFulfillmentStatus status;
  final String? suggestedSwap;

  int get lineTotalPaise => unitPricePaise * quantity;

  OrderLineRecord copyWith({
    ItemFulfillmentStatus? status,
    String? suggestedSwap,
    bool clearSuggestedSwap = false,
  }) {
    return OrderLineRecord(
      id: id,
      productId: productId,
      name: name,
      variantLabel: variantLabel,
      categoryName: categoryName,
      quantity: quantity,
      unitPricePaise: unitPricePaise,
      isCustom: isCustom,
      productUrl: productUrl,
      status: status ?? this.status,
      suggestedSwap:
          clearSuggestedSwap ? null : (suggestedSwap ?? this.suggestedSwap),
    );
  }
}

@immutable
class OrderRecord {
  const OrderRecord({
    required this.id,
    required this.orderCode,
    required this.slotId,
    required this.slotLabel,
    required this.userId,
    required this.studentName,
    required this.studentPhone,
    required this.block,
    required this.floor,
    required this.room,
    required this.status,
    required this.oosPreference,
    required this.items,
    required this.subtotalPaise,
    required this.paisaOffsetPaise,
    required this.totalPayablePaise,
    required this.utrNumber,
    required this.createdAt,
    this.refundDuePaise = 0,
    this.rejectionReason,
    this.screenshotBytes,
    this.hasDemoScreenshot = false,
    this.notes,
    this.originalSlotLabel,
  });

  final String id;
  final String orderCode;
  final String slotId;
  final String slotLabel;
  final String userId;
  final String studentName;
  final String studentPhone;
  final String block;
  final int floor;
  final String room;
  final OrderStatus status;
  final OosPreference oosPreference;
  final List<OrderLineRecord> items;
  final int subtotalPaise;
  final int paisaOffsetPaise;
  final int totalPayablePaise;
  final String utrNumber;
  final DateTime createdAt;
  final int refundDuePaise;
  final String? rejectionReason;
  final Uint8List? screenshotBytes;
  final bool hasDemoScreenshot;
  final String? notes;
  final String? originalSlotLabel;

  String get roomTag => '$block-$room';
  bool get isActive => switch (status) {
        OrderStatus.pendingVerification ||
        OrderStatus.verifiedQueued ||
        OrderStatus.slotLocked ||
        OrderStatus.orderedOnPlatform ||
        OrderStatus.outForDelivery ||
        OrderStatus.rolledOver ||
        OrderStatus.cancelledRefundPending =>
          true,
        _ => false,
      };

  OrderRecord copyWith({
    String? slotId,
    String? slotLabel,
    OrderStatus? status,
    OosPreference? oosPreference,
    List<OrderLineRecord>? items,
    int? refundDuePaise,
    String? rejectionReason,
    String? notes,
    bool clearNotes = false,
    String? originalSlotLabel,
  }) {
    return OrderRecord(
      id: id,
      orderCode: orderCode,
      slotId: slotId ?? this.slotId,
      slotLabel: slotLabel ?? this.slotLabel,
      userId: userId,
      studentName: studentName,
      studentPhone: studentPhone,
      block: block,
      floor: floor,
      room: room,
      status: status ?? this.status,
      oosPreference: oosPreference ?? this.oosPreference,
      items: items ?? this.items,
      subtotalPaise: subtotalPaise,
      paisaOffsetPaise: paisaOffsetPaise,
      totalPayablePaise: totalPayablePaise,
      utrNumber: utrNumber,
      createdAt: createdAt,
      refundDuePaise: refundDuePaise ?? this.refundDuePaise,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      screenshotBytes: screenshotBytes,
      hasDemoScreenshot: hasDemoScreenshot,
      notes: clearNotes ? null : (notes ?? this.notes),
      originalSlotLabel: originalSlotLabel ?? this.originalSlotLabel,
    );
  }
}

@immutable
class BuyListAggregate {
  const BuyListAggregate({
    required this.productId,
    required this.name,
    required this.variantLabel,
    required this.categoryName,
    required this.unitPricePaise,
    required this.totalQty,
    required this.orderCount,
    required this.isChecked,
  });

  final String productId;
  final String name;
  final String variantLabel;
  final String categoryName;
  final int unitPricePaise;
  final int totalQty;
  final int orderCount;
  final bool isChecked;
}

/// Privacy-safe aggregate status for the Lucky Winter ₹1,000 draw.
/// Never contains other participants' names, phones, rooms, or order codes.
@immutable
class LuckyWinterStatus {
  const LuckyWinterStatus({
    required this.totalRegistered,
    required this.minOrderPaise,
    required this.prizeRupees,
    required this.drawAt,
    this.userTicketNumber,
    this.isRegistered = false,
    this.hasPriorOrderBelowMin = false,
    this.isAdminViewer = false,
    this.qualifyingOrderCode,
    this.qualifyingAmountPaise,
  });

  final int totalRegistered;
  final int? userTicketNumber;
  final bool isRegistered;
  final bool hasPriorOrderBelowMin;
  final bool isAdminViewer;
  final String? qualifyingOrderCode;
  final int? qualifyingAmountPaise;
  final int minOrderPaise;
  final int prizeRupees;
  final DateTime drawAt;

  /// Next queue position a new eligible order would receive.
  int get nextTicketPreview => totalRegistered + 1;

  factory LuckyWinterStatus.initial() => LuckyWinterStatus(
        totalRegistered: 0,
        minOrderPaise: 3000,
        prizeRupees: 1000,
        drawAt: DateTime.utc(2027, 1, 3, 14, 30),
      );
}

