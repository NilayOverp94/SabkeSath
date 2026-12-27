import '../models/models.dart';
import 'app_config.dart';

/// Shared campaign constants for SabkeSath launch promotions.
/// Keeping them in one place ensures the Cart, Home Banner, Event Page,
/// and App-Open Popups always display identical thresholds and dates.
class PromoConfig {
  const PromoConfig._();

  /// Minimum order subtotal to unlock a free Coca-Cola can (₹200).
  static const int freeCokeMinPaise = 20000;
  static const String freeCokeSku = 'COKE-CAN-300ML';
  static const String freeCokeName = 'Coca-Cola Original Can';
  static const String freeCokeVariant = '300ml';
  static const String freeCokeFallbackImagePath = 'COKE-CAN-300ML.jpg';

  /// Lucky Winter Draw campaign defaults (mirrored by `get_lucky_winter_status` RPC).
  static const int luckyWinterMinOrderPaise = 3000; // ₹30
  static const int luckyWinterPrizeRupees = 1000; // ₹1,000

  /// Sunday, 3 Jan 2027 at 8:00 PM IST (14:30 UTC).
  static final DateTime luckyWinterDefaultDrawAt =
      DateTime.utc(2027, 1, 3, 14, 30);

  /// Resolves a real Coca-Cola studio photo URL from Supabase Storage.
  static String? resolveCokeImageUrl(List<Product> products) {
    String? path;
    for (final p in products) {
      if (p.skuCode == 'COKE-CAN-300ML' &&
          p.imagePath != null &&
          p.imagePath!.isNotEmpty) {
        path = p.imagePath;
        break;
      }
    }
    path ??= products
        .where((p) =>
            p.name.toLowerCase().contains('coca-cola') &&
            p.imagePath != null &&
            p.imagePath!.isNotEmpty)
        .map((p) => p.imagePath!)
        .firstOrNull;
    path ??= freeCokeFallbackImagePath;

    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    if (!AppConfig.isSupabaseConfigured) return null;
    final base = AppConfig.supabaseUrl.replaceAll(RegExp(r'/+$'), '');
    return '$base/storage/v1/object/public/product-images/$path';
  }
}
