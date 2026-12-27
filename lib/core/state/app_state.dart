import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:csv/csv.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../config/app_config.dart';
import '../data/seed_catalog.dart';
import '../models/models.dart';
import '../services/analytics_service.dart';
import '../services/notification_service.dart';
import '../services/supabase_repository.dart';
import '../utils/formatters.dart';
import '../widgets/home_atmosphere.dart';

const _uuid = Uuid();

class SabkeState {
  const SabkeState({
    required this.themeMode,
    required this.settings,
    required this.slots,
    required this.activeSlotId,
    required this.products,
    required this.cart,
    required this.customItems,
    required this.orders,
    required this.buyChecklistKeys,
    required this.usedUtrs,
    this.favoriteProductIds = const {},
    this.recentlyViewedIds = const [],
    this.trendingProductIds = const [],
    this.luckyWinterStatus,
    this.notificationsEnabled = true,
    this.funNudgesEnabled = true,
    this.seasonTheme = SeasonTheme.auto,
    this.dayPresets = const {},
    this.profile,
    this.isOnboarded = false,
    this.isInitializing = false,
    this.isAdminViewMode = false,
    this.pendingReturnRoute,
    this.seqCounter = 4,
  });

  final ThemeMode themeMode;
  final UserProfile? profile;
  final bool isOnboarded;
  final bool isInitializing;
  final bool isAdminViewMode;
  final String? pendingReturnRoute;
  final AppSettings settings;
  final List<DeliverySlot> slots;
  final String activeSlotId;
  final List<Product> products;
  final Map<String, int> cart;
  final List<CustomItemDraft> customItems;
  final List<OrderRecord> orders;
  final Set<String> buyChecklistKeys; // "$slotId::$productId"
  final Set<String> usedUtrs;
  final Set<String> favoriteProductIds;
  final List<String> recentlyViewedIds;
  final List<String> trendingProductIds;
  final LuckyWinterStatus? luckyWinterStatus;
  final bool notificationsEnabled;
  final bool funNudgesEnabled;
  final SeasonTheme seasonTheme;
  final Map<String, String> dayPresets;
  final int seqCounter;

  DeliverySlot get activeSlot {
    if (slots.isEmpty) {
      final now = DateTime.now().toUtc();
      return DeliverySlot(
        id: '',
        code: '—',
        label: 'No drop scheduled',
        dropAt: now,
        cutoffAt: now,
        minPoolPaise: 0,
        status: SlotStatus.scheduled,
      );
    }
    return slots.firstWhere((s) => s.id == activeSlotId,
        orElse: () => slots.first);
  }

  List<CartItem> get cartItems {
    final map = {for (final p in products) p.id: p};
    final out = <CartItem>[];
    for (final entry in cart.entries) {
      final p = map[entry.key];
      if (p != null && entry.value > 0) {
        out.add(CartItem(product: p, quantity: entry.value));
      }
    }
    return out;
  }

  int get cartCount =>
      cart.values.fold<int>(0, (sum, q) => sum + q) +
      customItems.fold<int>(0, (sum, c) => sum + c.quantity);

  int get cartSubtotalPaise =>
      cartItems.fold<int>(0, (sum, i) => sum + i.lineTotalPaise) +
      customItems.fold<int>(0, (sum, c) => sum + c.lineTotalPaise);

  int qtyOf(String productId) => cart[productId] ?? 0;

  int get pendingVerifyCount => orders
      .where((o) =>
          o.slotId == activeSlotId && o.status == OrderStatus.pendingVerification)
      .length;

  SabkeState copyWith({
    ThemeMode? themeMode,
    UserProfile? profile,
    bool clearProfile = false,
    bool? isOnboarded,
    bool? isInitializing,
    bool? isAdminViewMode,
    String? pendingReturnRoute,
    bool clearPendingReturnRoute = false,
    AppSettings? settings,
    List<DeliverySlot>? slots,
    String? activeSlotId,
    List<Product>? products,
    Map<String, int>? cart,
    List<CustomItemDraft>? customItems,
    List<OrderRecord>? orders,
    Set<String>? buyChecklistKeys,
    Set<String>? usedUtrs,
    Set<String>? favoriteProductIds,
    List<String>? recentlyViewedIds,
    List<String>? trendingProductIds,
    LuckyWinterStatus? luckyWinterStatus,
    bool? notificationsEnabled,
    bool? funNudgesEnabled,
    SeasonTheme? seasonTheme,
    Map<String, String>? dayPresets,
    int? seqCounter,
  }) {
    return SabkeState(
      themeMode: themeMode ?? this.themeMode,
      profile: clearProfile ? null : (profile ?? this.profile),
      isOnboarded: isOnboarded ?? this.isOnboarded,
      isInitializing: isInitializing ?? this.isInitializing,
      isAdminViewMode: isAdminViewMode ?? this.isAdminViewMode,
      pendingReturnRoute: clearPendingReturnRoute
          ? null
          : (pendingReturnRoute ?? this.pendingReturnRoute),
      settings: settings ?? this.settings,
      slots: slots ?? this.slots,
      activeSlotId: activeSlotId ?? this.activeSlotId,
      products: products ?? this.products,
      cart: cart ?? this.cart,
      customItems: customItems ?? this.customItems,
      orders: orders ?? this.orders,
      buyChecklistKeys: buyChecklistKeys ?? this.buyChecklistKeys,
      usedUtrs: usedUtrs ?? this.usedUtrs,
      favoriteProductIds: favoriteProductIds ?? this.favoriteProductIds,
      recentlyViewedIds: recentlyViewedIds ?? this.recentlyViewedIds,
      trendingProductIds: trendingProductIds ?? this.trendingProductIds,
      luckyWinterStatus: luckyWinterStatus ?? this.luckyWinterStatus,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      funNudgesEnabled: funNudgesEnabled ?? this.funNudgesEnabled,
      seasonTheme: seasonTheme ?? this.seasonTheme,
      dayPresets: dayPresets ?? this.dayPresets,
      seqCounter: seqCounter ?? this.seqCounter,
    );
  }
}

/// Overridden in `main()` before `runApp` so auth & theme restore on frame 1.
final sharedPrefsProvider = Provider<SharedPreferences?>((ref) => null);

final sabkeProvider = NotifierProvider<SabkeController, SabkeState>(
  SabkeController.new,
);

class SabkeController extends Notifier<SabkeState> {
  static const _buyCheckPrefKey = 'sabkesath_buy_checklist_v1';
  static const _themePrefKey = 'sabkesath_theme_mode_v1';
  static const _cachedProfileKey = 'sabkesath_cached_profile_v1';
  static const _adminModePrefKey = 'sabkesath_admin_view_mode_v1';
  static const _favoritesPrefKey = 'sabkesath_favorites_v1';
  static const _recentPrefKey = 'sabkesath_recent_viewed_v1';
  static const _cartPrefKey = 'sabkesath_cart_v1';
  static const _customCartPrefKey = 'sabkesath_custom_cart_v1';
  static const _notifPrefKey = 'sabkesath_notifications_v1';
  static const _funNudgesPrefKey = 'sabkesath_fun_nudges_v1';
  static const _seasonThemePrefKey = 'sabkesath_season_theme_v1';
  static const _savedPhonesPrefKey = 'sabkesath_saved_phones_v1';
  static const _referralPrefKey = 'sabkesath_applied_referral_v1';

  Future<void> setSeasonTheme(SeasonTheme theme) async {
    state = state.copyWith(
      seasonTheme: theme,
      settings: state.settings.copyWith(seasonTheme: theme.id),
    );
    try {
      final prefs =
          ref.read(sharedPrefsProvider) ?? await SharedPreferences.getInstance();
      await prefs.setString(_seasonThemePrefKey, theme.id);
    } catch (_) {}
    final repo = _repo;
    if (repo != null && state.profile?.isAdmin == true) {
      await repo.adminUpdateSeasonTheme(theme.id);
    }
  }

  List<String> getSavedPhones() {
    try {
      final prefs = ref.read(sharedPrefsProvider);
      return prefs?.getStringList(_savedPhonesPrefKey) ?? const [];
    } catch (_) {
      return const [];
    }
  }

  Future<void> savePhoneForQuickLogin(String rawPhone) async {
    final digits = rawPhone.replaceAll(RegExp(r'\D'), '');
    final ten = digits.length >= 10
        ? digits.substring(digits.length - 10)
        : digits;
    if (ten.length != 10) return;
    try {
      final prefs =
          ref.read(sharedPrefsProvider) ?? await SharedPreferences.getInstance();
      final current = prefs.getStringList(_savedPhonesPrefKey) ?? <String>[];
      final next = [ten, ...current.where((p) => p != ten)].take(3).toList();
      await prefs.setStringList(_savedPhonesPrefKey, next);
    } catch (_) {}
  }

  String referralCodeFor(UserProfile profile) {
    final cleanRoom =
        profile.roomNumber.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    final suffix =
        (profile.id.hashCode.abs() % 0xFFFF).toRadixString(16).toUpperCase().padLeft(4, '0');
    return 'SS-${cleanRoom.isEmpty ? 'ROOM' : cleanRoom}-$suffix';
  }

  String? getAppliedReferralCode() {
    try {
      return ref.read(sharedPrefsProvider)?.getString(_referralPrefKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> applyReferralCode(String code) async {
    final clean = code.trim().toUpperCase();
    if (clean.length < 4) return;
    try {
      final prefs =
          ref.read(sharedPrefsProvider) ?? await SharedPreferences.getInstance();
      await prefs.setString(_referralPrefKey, clean);
    } catch (_) {}
  }

  /// Deterministic synthetic email mapping so 10-digit Indian mobile numbers
  /// work with Supabase Email/Password Auth at ₹0 SMS cost.
  static String phoneToAuthEmail(String rawPhone) {
    final digits = rawPhone.replaceAll(RegExp(r'\D'), '');
    final ten =
        digits.length >= 10 ? digits.substring(digits.length - 10) : digits;
    return '$ten@phone.sabkesath.app';
  }

  Map<String, int> _readCachedCart(SharedPreferences? prefs) {
    try {
      final raw = prefs?.getString(_cartPrefKey);
      if (raw == null || raw.isEmpty) return const {};
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final e in m.entries)
          if (e.value is num && (e.value as num).toInt() > 0)
            e.key: (e.value as num).toInt(),
      };
    } catch (_) {
      return const {};
    }
  }

  List<CustomItemDraft> _readCachedCustomItems(SharedPreferences? prefs) {
    try {
      final raw = prefs?.getString(_customCartPrefKey);
      if (raw == null || raw.isEmpty) return const [];
      final list = jsonDecode(raw) as List<dynamic>;
      return [
        for (final e in list)
          CustomItemDraft(
            id: (e as Map<String, dynamic>)['id'] as String,
            itemName: e['item_name'] as String,
            brandDetails: e['brand_details'] as String?,
            quantity: (e['quantity'] as num).toInt(),
            maxBudgetPaise: (e['max_budget_paise'] as num).toInt(),
            productUrl: e['product_url'] as String?,
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _persistCart(
      Map<String, int> cart, List<CustomItemDraft> customItems) async {
    try {
      final prefs =
          ref.read(sharedPrefsProvider) ?? await SharedPreferences.getInstance();
      if (cart.isEmpty) {
        await prefs.remove(_cartPrefKey);
      } else {
        await prefs.setString(_cartPrefKey, jsonEncode(cart));
      }
      if (customItems.isEmpty) {
        await prefs.remove(_customCartPrefKey);
      } else {
        await prefs.setString(
          _customCartPrefKey,
          jsonEncode([
            for (final c in customItems)
              {
                'id': c.id,
                'item_name': c.itemName,
                'brand_details': c.brandDetails,
                'quantity': c.quantity,
                'max_budget_paise': c.maxBudgetPaise,
                'product_url': c.productUrl,
              },
          ]),
        );
      }
    } catch (_) {}
  }

  Future<void> toggleNotifications() async {
    final next = !state.notificationsEnabled;
    NotificationService.instance.enabled = next;
    state = state.copyWith(notificationsEnabled: next);
    if (next) {
      await NotificationService.instance.requestPermission();
    }
    await NotificationService.instance.syncFunCravingNudges();
    try {
      final prefs =
          ref.read(sharedPrefsProvider) ?? await SharedPreferences.getInstance();
      await prefs.setBool(_notifPrefKey, next);
    } catch (_) {}
  }

  Future<void> toggleFunNudges() async {
    final next = !state.funNudgesEnabled;
    NotificationService.instance.funNudgesEnabled = next;
    state = state.copyWith(funNudgesEnabled: next);
    if (next && state.notificationsEnabled) {
      await NotificationService.instance.requestPermission();
    }
    await NotificationService.instance.syncFunCravingNudges();
    try {
      final prefs =
          ref.read(sharedPrefsProvider) ?? await SharedPreferences.getInstance();
      await prefs.setBool(_funNudgesPrefKey, next);
    } catch (_) {}
  }
  SupabaseRepository? _repo;
  RealtimeChannel? _liveChannel;
  StreamSubscription<AuthState>? _authSub;
  Timer? _adminPollTimer;
  final Set<String> _notifiedAdminOrderIds = <String>{};
  bool _loadingLive = false;

  void _disposeLiveChannel() {
    _adminPollTimer?.cancel();
    _adminPollTimer = null;
    final ch = _liveChannel;
    _liveChannel = null;
    if (ch == null) return;
    try {
      ch.unsubscribe();
      if (AppConfig.isSupabaseConfigured) {
        Supabase.instance.client.removeChannel(ch);
      }
    } catch (_) {}
  }

  Future<void> _notifyNewPendingOrders(
    List<OrderRecord> refreshed,
    Map<String, OrderRecord> prevById,
  ) async {
    final me = state.profile;
    if (me == null) return;
    for (final order in refreshed) {
      final prev = prevById[order.id];
      if (me.isAdmin &&
          order.status == OrderStatus.pendingVerification &&
          _notifiedAdminOrderIds.add(order.id)) {
        await NotificationService.instance.notifyAdminNewOrder(order);
      } else if (prev != null &&
          prev.status != order.status &&
          order.userId == me.id) {
        await NotificationService.instance.notifyOrderStatusChanged(order);
      }
    }
  }

  SupabaseRepository? get repo => _repo;

  UserProfile? _readCachedProfile() {
    try {
      final prefs = ref.read(sharedPrefsProvider);
      final raw = prefs?.getString(_cachedProfileKey);
      if (raw == null || raw.isEmpty) return null;
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return UserProfile(
        id: m['id'] as String,
        role: m['role'] == 'admin' ? UserRole.admin : UserRole.student,
        fullName: m['full_name'] as String,
        phone: m['phone'] as String,
        hostelBlock: m['hostel_block'] as String,
        floorNumber: m['floor_number'] as int,
        roomNumber: m['room_number'] as String,
        defaultUpiId: m['default_upi_id'] as String?,
        email: m['email'] as String?,
        whatsappVerified: m['whatsapp_verified'] as bool? ?? false,
        phoneVerified: m['phone_verified'] as bool? ?? false,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCachedProfile(UserProfile? profile) async {
    try {
      final prefs = ref.read(sharedPrefsProvider) ?? await SharedPreferences.getInstance();
      if (profile == null) {
        await prefs.remove(_cachedProfileKey);
      } else {
        await prefs.setString(
          _cachedProfileKey,
          jsonEncode({
            'id': profile.id,
            'role': profile.role.name,
            'full_name': profile.fullName,
            'phone': profile.phone,
            'hostel_block': profile.hostelBlock,
            'floor_number': profile.floorNumber,
            'room_number': profile.roomNumber,
            'default_upi_id': profile.defaultUpiId,
            'email': profile.email,
            'whatsapp_verified': profile.whatsappVerified,
            'phone_verified': profile.phoneVerified,
          }),
        );
      }
    } catch (_) {}
  }

  @override
  SabkeState build() {
    ref.onDispose(() {
      _disposeLiveChannel();
      _authSub?.cancel();
    });

    final slots = _buildIstSlots();
    final activeSlot = slots.firstWhere(
      (s) => s.status == SlotStatus.open,
      orElse: () => slots.first,
    );
    final prefs = ref.read(sharedPrefsProvider);
    final savedDark = prefs?.getBool(_themePrefKey);
    final savedAdminMode = prefs?.getBool(_adminModePrefKey);
    final savedChecks = prefs?.getStringList(_buyCheckPrefKey)?.toSet() ?? const {};
    final savedFavs = prefs?.getStringList(_favoritesPrefKey)?.toSet() ?? const {};
    final savedRecent = prefs?.getStringList(_recentPrefKey) ?? const [];
    final savedCart = _readCachedCart(prefs);
    final savedCustom = _readCachedCustomItems(prefs);
    final savedNotifs = prefs?.getBool(_notifPrefKey) ?? true;
    final savedFunNudges = prefs?.getBool(_funNudgesPrefKey) ?? true;
    final savedSeason = SeasonTheme.fromId(prefs?.getString(_seasonThemePrefKey));
    NotificationService.instance.enabled = savedNotifs;
    NotificationService.instance.funNudgesEnabled = savedFunNudges;
    unawaited(NotificationService.instance.syncFunCravingNudges());
    AnalyticsService.instance.attachPrefs(prefs);
    unawaited(AnalyticsService.instance.track('app_open'));
    final initialTheme =
        savedDark == true ? ThemeMode.dark : ThemeMode.light;

    if (AppConfig.isSupabaseConfigured) {
      final client = Supabase.instance.client;
      _repo = SupabaseRepository(client);
      final currentSession = client.auth.currentSession;
      final cachedProfile =
          currentSession != null ? _readCachedProfile() : null;
      final matchesSession = cachedProfile != null &&
          cachedProfile.id == currentSession?.user.id;
      final initialAdminMode = matchesSession &&
          cachedProfile.isAdmin &&
          (savedAdminMode ?? true);

      // Stay subscribed to auth state changes (token refresh, sign-out, expiry)
      _authSub = client.auth.onAuthStateChange.listen((event) {
        if (event.event == AuthChangeEvent.signedOut) {
          _disposeLiveChannel();
          _saveCachedProfile(null);
          state = state.copyWith(
            clearProfile: true,
            clearPendingReturnRoute: true,
            isOnboarded: false,
            isInitializing: false,
            isAdminViewMode: false,
            orders: const [],
            buyChecklistKeys: const {},
            usedUtrs: const {},
            cart: const {},
            customItems: const [],
            favoriteProductIds: const {},
            recentlyViewedIds: const [],
          );
        } else if (event.event == AuthChangeEvent.signedIn ||
            event.event == AuthChangeEvent.tokenRefreshed ||
            event.event == AuthChangeEvent.initialSession) {
          if (event.session != null && state.profile == null) {
            loadLiveData();
          }
        }
      });

      Future.microtask(_bootstrapSupabase);
      return SabkeState(
        themeMode: initialTheme,
        profile: matchesSession ? cachedProfile : null,
        isOnboarded: matchesSession,
        isAdminViewMode: initialAdminMode,
        // Instant home/admin boot when cached profile matches saved Supabase session!
        isInitializing: currentSession != null && !matchesSession,
        settings: const AppSettings(
          appName: AppConfig.appName,
          defaultMinPoolPaise: 19900,
        ),
        slots: const [],
        activeSlotId: '',
        products: List<Product>.from(kSeedProducts),
        cart: savedCart,
        customItems: savedCustom,
        orders: const [],
        buyChecklistKeys: savedChecks,
        usedUtrs: const {},
        favoriteProductIds: savedFavs,
        recentlyViewedIds: savedRecent,
        notificationsEnabled: savedNotifs,
        funNudgesEnabled: savedFunNudges,
        seasonTheme: savedSeason,
        seqCounter: 1,
      );
    }

    final seededOrders = _seedDemoOrders(activeSlot);
    final hydratedSlots = _recomputeSlots(slots, seededOrders);
    Future.microtask(_restorePrefs);

    return SabkeState(
      themeMode: initialTheme,
      profile: const UserProfile(
        id: 'demo-founder',
        role: UserRole.admin,
        fullName: 'Demo Admin',
        phone: '9000000000',
        hostelBlock: 'Cordoba',
        floorNumber: 3,
        roomNumber: '305',
        email: 'admin@sabkesath.local',
      ),
      isOnboarded: true,
      settings: const AppSettings(
        appName: AppConfig.appName,
        defaultMinPoolPaise: 19900,
        enablePaisaOffset: false,
        requireScreenshot: false,
      ),
      slots: hydratedSlots,
      activeSlotId: activeSlot.id,
      products: List<Product>.from(kSeedProducts),
      cart: savedCart,
      customItems: savedCustom,
      orders: seededOrders,
      buyChecklistKeys: savedChecks,
      usedUtrs: {for (final o in seededOrders) o.utrNumber},
      favoriteProductIds: savedFavs,
      recentlyViewedIds: savedRecent,
      notificationsEnabled: savedNotifs,
      funNudgesEnabled: savedFunNudges,
      seqCounter: seededOrders.length + 1,
    );
  }

  Future<void> _bootstrapSupabase() async {
    await _restorePrefs();
    final repo = _repo;
    if (repo == null) return;
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null || repo.currentUser == null) {
      // Guest-first: immediately load public catalog + live slots with NO login wall!
      if (state.profile == null) {
        state = state.copyWith(isInitializing: false);
      }
      await loadPublicCatalog();
      return;
    }
    try {
      await loadLiveData();
    } catch (_) {
      // Never erase an already-cached profile on a transient network hiccup!
      state = state.copyWith(isInitializing: false);
    }
  }

  /// Loads live public catalog, anonymized slots, and app config for guests
  /// (zero login required to browse!).
  Future<void> loadPublicCatalog() async {
    final repo = _repo;
    if (repo == null) return;
    final settingsFuture = repo.fetchSettings().then<AppSettings?>((v) => v).catchError((_) => null);
    final slotsFuture = repo.fetchUpcomingSlots().then<List<DeliverySlot>?>((v) => v).catchError((_) => null);
    final productsFuture = repo.fetchProducts().then<List<Product>?>((v) => v).catchError((_) => null);
    final trendingFuture = repo.fetchTrendingProductIds().catchError((_) => const <String>[]);
    final luckyFuture = repo.fetchLuckyWinterStatus().catchError((_) => null);

    final settings = await settingsFuture;
    final slots = await slotsFuture;
    final products = await productsFuture;
    final trendingIds = await trendingFuture;
    final luckyStatus = await luckyFuture;

    final nextSlots = _sortSlots(slots ?? state.slots);
    final activeSlot = nextSlots.isEmpty
        ? null
        : nextSlots.firstWhere(
            (s) => s.status == SlotStatus.open,
            orElse: () => nextSlots.first,
          );

    state = state.copyWith(
      settings: settings ?? state.settings,
      seasonTheme: settings != null
          ? SeasonTheme.fromId(settings.seasonTheme)
          : state.seasonTheme,
      slots: nextSlots,
      activeSlotId: activeSlot?.id ?? '',
      products: (products != null && products.isNotEmpty) ? products : state.products,
      trendingProductIds: trendingIds,
      luckyWinterStatus: luckyStatus ?? state.luckyWinterStatus,
    );
  }

  /// Refreshes the privacy-safe Lucky Winter draw count and caller's ticket.
  Future<void> refreshLuckyWinterStatus() async {
    final repo = _repo;
    if (repo == null) return;
    final status = await repo.fetchLuckyWinterStatus();
    if (status != null) {
      state = state.copyWith(luckyWinterStatus: status);
    }
  }

  void setPendingReturnRoute(String? route) {
    state = state.copyWith(
      pendingReturnRoute: route,
      clearPendingReturnRoute: route == null,
    );
  }

  String? consumePendingReturnRoute() {
    final r = state.pendingReturnRoute;
    if (r != null) {
      state = state.copyWith(clearPendingReturnRoute: true);
    }
    return r;
  }

  Future<void> loadLiveData() async {
    if (_loadingLive) return;
    final repo = _repo;
    if (repo == null) return;
    final user = repo.currentUser;
    if (user == null) {
      state = state.copyWith(isInitializing: false);
      return;
    }
    _loadingLive = true;
    try {
      await _loadLiveDataInner(repo, user);
    } finally {
      _loadingLive = false;
    }
  }

  Future<void> _loadLiveDataInner(SupabaseRepository repo, User user) async {

    UserProfile? profile;
    try {
      profile = await repo.fetchProfile(user.id);
    } catch (_) {
      // Keep cached profile if network blips on reopen.
      state = state.copyWith(isInitializing: false);
      return;
    }

    if (profile == null) {
      // Auth user exists, send to Hostel Room Onboarding screen
      state = state.copyWith(
        profile: UserProfile(
          id: user.id,
          role: UserRole.student,
          fullName: '',
          phone: '',
          hostelBlock: '',
          floorNumber: 1,
          roomNumber: '',
          email: user.email,
        ),
        isOnboarded: false,
        isInitializing: false,
      );
      return;
    }

    // Cache valid profile immediately so next cold start is instant!
    await _saveCachedProfile(profile);
    final savedAdminMode = ref.read(sharedPrefsProvider)?.getBool(_adminModePrefKey);
    state = state.copyWith(
      profile: profile,
      isOnboarded: true,
      isInitializing: false,
      // Default admins straight into Admin Mode (unless they previously toggled Shop Mode)
      isAdminViewMode: profile.isAdmin ? (savedAdminMode ?? true) : false,
    );

    // Fetch catalog, slots, settings, and orders independently so one slow/failed
    // query can NEVER kick the user back to /login.
    final settingsFuture = repo.fetchSettings().then<AppSettings?>((v) => v).catchError((_) => null);
    final slotsFuture = repo.fetchUpcomingSlots().then<List<DeliverySlot>?>((v) => v).catchError((_) => null);
    final productsFuture = repo.fetchProducts().then<List<Product>?>((v) => v).catchError((_) => null);
    final ordersFuture = repo.fetchOrders().then<List<OrderRecord>?>((v) => v).catchError((_) => null);
    final trendingFuture = repo.fetchTrendingProductIds().catchError((_) => const <String>[]);
    final schedulesFuture = repo.fetchDaySchedules(days: 7).catchError((_) => const <String, String>{});
    final luckyFuture = repo.fetchLuckyWinterStatus().catchError((_) => null);

    final settings = await settingsFuture;
    final slots = await slotsFuture;
    final products = await productsFuture;
    final orders = await ordersFuture;
    final trendingIds = await trendingFuture;
    final dayPresets = await schedulesFuture;
    final luckyStatus = await luckyFuture;

    final nextSlots = _sortSlots(slots ?? state.slots);
    final activeSlot = nextSlots.isEmpty
        ? null
        : nextSlots.firstWhere(
            (s) => s.status == SlotStatus.open,
            orElse: () => nextSlots.first,
          );

    Set<String> checklist = state.buyChecklistKeys;
    if (profile.isAdmin && activeSlot != null) {
      try {
        checklist = await repo.fetchAdminBuyChecklist(activeSlot.id);
      } catch (_) {}
    }

    state = state.copyWith(
      settings: settings ?? state.settings,
      seasonTheme: settings != null
          ? SeasonTheme.fromId(settings.seasonTheme)
          : state.seasonTheme,
      slots: nextSlots,
      activeSlotId: activeSlot?.id ?? '',
      products: (products != null && products.isNotEmpty) ? products : state.products,
      orders: orders ?? state.orders,
      trendingProductIds: trendingIds,
      luckyWinterStatus: luckyStatus ?? state.luckyWinterStatus,
      dayPresets: dayPresets.isNotEmpty ? dayPresets : state.dayPresets,
      buyChecklistKeys: checklist,
    );

    _disposeLiveChannel();
    // Seed known pending orders on fresh load so we don't spam old notifications,
    // then alert on every genuinely new customer order arriving live or via poll.
    if (profile.isAdmin && orders != null) {
      for (final o in orders) {
        if (o.status == OrderStatus.pendingVerification) {
          _notifiedAdminOrderIds.add(o.id);
        }
      }
    }
    _liveChannel = repo.subscribeToLiveUpdates(
      onSlotsChanged: () async {
        try {
          final refreshed = _sortSlots(await repo.fetchUpcomingSlots());
          if (ref.mounted) {
            final nextActive = refreshed.isEmpty
                ? ''
                : (refreshed.any((s) => s.id == state.activeSlotId)
                    ? state.activeSlotId
                    : refreshed
                        .firstWhere(
                          (s) => s.status == SlotStatus.open,
                          orElse: () => refreshed.first,
                        )
                        .id);
            state = state.copyWith(slots: refreshed, activeSlotId: nextActive);
          }
        } catch (_) {}
      },
      onOrdersChanged: () async {
        try {
          final prevById = {for (final o in state.orders) o.id: o};
          final refreshed = await repo.fetchOrders();
          if (!ref.mounted) return;
          state = state.copyWith(orders: refreshed);
          await _notifyNewPendingOrders(refreshed, prevById);
        } catch (_) {}
      },
      onSettingsChanged: () async {
        try {
          final refreshed = await repo.fetchSettings();
          if (!ref.mounted) return;
          final nextSeason = SeasonTheme.fromId(refreshed.seasonTheme);
          state = state.copyWith(
            settings: refreshed,
            seasonTheme: nextSeason,
          );
          final prefs = ref.read(sharedPrefsProvider) ??
              await SharedPreferences.getInstance();
          await prefs.setString(_seasonThemePrefKey, nextSeason.id);
        } catch (_) {}
      },
    );
    // Lightweight foreground fallback poll for admins in case Realtime drops
    if (profile.isAdmin) {
      _adminPollTimer = Timer.periodic(const Duration(seconds: 20), (_) async {
        if (!ref.mounted || state.profile?.isAdmin != true) return;
        try {
          final prevById = {for (final o in state.orders) o.id: o};
          final refreshed = await repo.fetchOrders();
          if (!ref.mounted) return;
          state = state.copyWith(orders: refreshed);
          await _notifyNewPendingOrders(refreshed, prevById);
        } catch (_) {}
      });
    }
    if (state.notificationsEnabled) {
      unawaited(NotificationService.instance.requestPermission());
    }
  }

  Future<void> _restorePrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedChecks = prefs.getStringList(_buyCheckPrefKey);
      final savedDark = prefs.getBool(_themePrefKey);
      if (savedChecks != null || savedDark != null) {
        state = state.copyWith(
          buyChecklistKeys: savedChecks?.toSet() ?? state.buyChecklistKeys,
          themeMode: savedDark == null
              ? state.themeMode
              : (savedDark ? ThemeMode.dark : ThemeMode.light),
        );
      }
    } catch (_) {
      // Non-fatal on restricted Web storage.
    }
  }

  List<DeliverySlot> _buildIstSlots() {
    final nowUtc = DateTime.now().toUtc();
    final istNow = nowUtc.add(const Duration(hours: 5, minutes: 30));

    // Mon–Fri only schedule (Dart weekday: 1 = Mon .. 5 = Fri, 6 = Sat, 7 = Sun).
    // Before 9 PM (6 PM, 7 PM): local shop run, no minimum cap (₹0).
    // 9 PM to 11:30 PM: online order, ₹200 minimum pool cap.
    DateTime nextWeekday = DateTime.utc(istNow.year, istNow.month, istNow.day);
    while (nextWeekday.weekday > DateTime.friday) {
      nextWeekday = nextWeekday.add(const Duration(days: 1));
    }

    DateTime atIst(DateTime day, int hour, int minute) =>
        DateTime.utc(day.year, day.month, day.day)
            .subtract(const Duration(hours: 5, minutes: 30))
            .add(Duration(hours: hour, minutes: minute));

    List<(String, String, String, DateTime, DateTime, int)> defsForDay(
      DateTime day, {
      String suffix = '',
      String labelSuffix = '',
    }) =>
        [
          (
            'slot-6pm$suffix',
            '6PM',
            '6:00 PM Drop$labelSuffix',
            atIst(day, 18, 0),
            atIst(day, 17, 50),
            0,
          ),
          (
            'slot-7pm$suffix',
            '7PM',
            '7:00 PM Drop$labelSuffix',
            atIst(day, 19, 0),
            atIst(day, 18, 50),
            0,
          ),
          (
            'slot-9pm$suffix',
            '9PM',
            '9:00 PM Drop$labelSuffix',
            atIst(day, 21, 0),
            atIst(day, 20, 50),
            20000,
          ),
          (
            'slot-1130pm$suffix',
            '1130PM',
            '11:30 PM Drop$labelSuffix',
            atIst(day, 23, 30),
            atIst(day, 23, 15),
            20000,
          ),
        ];

    final defs = defsForDay(nextWeekday);
    final out = <DeliverySlot>[];
    var assignedOpen = false;
    for (final (id, code, label, drop, cutoff, minPool) in defs) {
      SlotStatus status;
      if (nowUtc.isAfter(cutoff)) {
        status = SlotStatus.locked;
      } else if (!assignedOpen) {
        status = SlotStatus.open;
        assignedOpen = true;
      } else {
        status = SlotStatus.scheduled;
      }
      out.add(DeliverySlot(
        id: id,
        code: code,
        label: label,
        dropAt: drop,
        cutoffAt: cutoff,
        minPoolPaise: minPool,
        status: status,
      ));
    }

    // If past 11:15 PM IST on a weekday, roll preview to next weekday (Mon–Fri).
    if (!assignedOpen) {
      var following = nextWeekday.add(const Duration(days: 1));
      while (following.weekday > DateTime.friday) {
        following = following.add(const Duration(days: 1));
      }
      final dayTag = following.weekday == DateTime.monday &&
              nextWeekday.weekday == DateTime.friday
          ? ' (Mon)'
          : ' (Tmrw)';
      final nextDefs = defsForDay(
        following,
        suffix: '-next',
        labelSuffix: dayTag,
      );
      return [
        for (var i = 0; i < nextDefs.length; i++)
          DeliverySlot(
            id: nextDefs[i].$1,
            code: nextDefs[i].$2,
            label: nextDefs[i].$3,
            dropAt: nextDefs[i].$4,
            cutoffAt: nextDefs[i].$5,
            minPoolPaise: nextDefs[i].$6,
            status: i == 0 ? SlotStatus.open : SlotStatus.scheduled,
          ),
      ];
    }
    return out;
  }

  List<OrderRecord> _seedDemoOrders(DeliverySlot slot) {
    final now = DateTime.now();
    return [
      OrderRecord(
        id: 'ord-demo-1',
        orderCode: 'SS-2212-${slot.code}-001',
        slotId: slot.id,
        slotLabel: slot.label,
        userId: 'u-aarav',
        studentName: 'Aarav Sharma',
        studentPhone: '9876543210',
        block: 'B',
        floor: 1,
        room: '104',
        status: OrderStatus.verifiedQueued,
        oosPreference: OosPreference.swapSimilar,
        items: const [
          OrderLineRecord(
            id: 'li-1',
            productId: 'p1',
            name: "Lay's Magic Masala",
            variantLabel: '48g',
            categoryName: 'Chips & Namkeen',
            quantity: 2,
            unitPricePaise: 2000,
          ),
          OrderLineRecord(
            id: 'li-2',
            productId: 'p29',
            name: 'Coca-Cola Original Can',
            variantLabel: '300ml',
            categoryName: 'Cold Drinks & Energy',
            quantity: 1,
            unitPricePaise: 4000,
          ),
        ],
        subtotalPaise: 8000,
        paisaOffsetPaise: 0,
        totalPayablePaise: 8000,
        utrNumber: '435710293841',
        createdAt: now.subtract(const Duration(minutes: 42)),
        hasDemoScreenshot: true,
      ),
      OrderRecord(
        id: 'ord-demo-2',
        orderCode: 'SS-2212-${slot.code}-002',
        slotId: slot.id,
        slotLabel: slot.label,
        userId: 'u-priya',
        studentName: 'Rohan Verma',
        studentPhone: '9812345678',
        block: 'B',
        floor: 2,
        room: '208',
        status: OrderStatus.verifiedQueued,
        oosPreference: OosPreference.refundUpi,
        items: const [
          OrderLineRecord(
            id: 'li-3',
            productId: 'p15',
            name: 'Oreo Vanilla Creme',
            variantLabel: '120g',
            categoryName: 'Biscuits & Chocolates',
            quantity: 1,
            unitPricePaise: 3500,
          ),
          OrderLineRecord(
            id: 'li-4',
            productId: 'p43',
            name: 'Maggi Masala Noodles',
            variantLabel: '70g',
            categoryName: 'Instant Food & Midnight',
            quantity: 2,
            unitPricePaise: 1400,
          ),
        ],
        subtotalPaise: 6300,
        paisaOffsetPaise: 0,
        totalPayablePaise: 6300,
        utrNumber: '435710998812',
        createdAt: now.subtract(const Duration(minutes: 28)),
        hasDemoScreenshot: true,
      ),
      OrderRecord(
        id: 'ord-demo-3',
        orderCode: 'SS-2212-${slot.code}-003',
        slotId: slot.id,
        slotLabel: slot.label,
        userId: 'u-kabir',
        studentName: 'Kabir Mehta',
        studentPhone: '9822334455',
        block: 'B',
        floor: 3,
        room: '311',
        status: OrderStatus.pendingVerification,
        oosPreference: OosPreference.swapSimilar,
        items: const [
          OrderLineRecord(
            id: 'li-5',
            productId: 'p1',
            name: "Lay's Magic Masala",
            variantLabel: '48g',
            categoryName: 'Chips & Namkeen',
            quantity: 1,
            unitPricePaise: 2000,
          ),
          OrderLineRecord(
            id: 'li-6',
            productId: 'p53',
            name: 'Classmate Notebook',
            variantLabel: '172 Pages',
            categoryName: 'Stationery',
            quantity: 1,
            unitPricePaise: 5500,
          ),
        ],
        subtotalPaise: 7500,
        paisaOffsetPaise: 0,
        totalPayablePaise: 7500,
        utrNumber: '435711442290',
        createdAt: now.subtract(const Duration(minutes: 9)),
        hasDemoScreenshot: true,
      ),
      OrderRecord(
        id: 'ord-demo-4',
        orderCode: 'SS-2212-${slot.code}-004',
        slotId: slot.id,
        slotLabel: slot.label,
        userId: 'demo-founder',
        studentName: 'Demo User',
        studentPhone: '9000000000',
        block: 'B',
        floor: 3,
        room: '304',
        status: OrderStatus.pendingVerification,
        oosPreference: OosPreference.refundUpi,
        items: const [
          OrderLineRecord(
            id: 'li-7',
            productId: 'p35',
            name: 'Red Bull Energy',
            variantLabel: '250ml',
            categoryName: 'Cold Drinks & Energy',
            quantity: 1,
            unitPricePaise: 12500,
          ),
          OrderLineRecord(
            id: 'li-8',
            productId: 'c-demo-1',
            name: 'USB-C Braided Cable 1m',
            variantLabel: 'Custom · max ₹149',
            categoryName: 'Custom Request',
            quantity: 1,
            unitPricePaise: 14900,
            isCustom: true,
            productUrl: 'https://www.zeptonow.com',
          ),
        ],
        subtotalPaise: 27400,
        paisaOffsetPaise: 0,
        totalPayablePaise: 27400,
        utrNumber: '435711887733',
        createdAt: now.subtract(const Duration(minutes: 4)),
        hasDemoScreenshot: true,
      ),
    ];
  }

  List<DeliverySlot> _sortSlots(List<DeliverySlot> slots) {
    final sorted = List<DeliverySlot>.from(slots);
    sorted.sort((a, b) {
      final cmp = a.dropAt.compareTo(b.dropAt);
      if (cmp != 0) return cmp;
      final codeCmp = a.code.compareTo(b.code);
      if (codeCmp != 0) return codeCmp;
      return a.id.compareTo(b.id);
    });
    return sorted;
  }

  List<DeliverySlot> _recomputeSlots(
    List<DeliverySlot> slots,
    List<OrderRecord> orders,
  ) {
    return _sortSlots(slots.map((slot) {
      int verified = 0;
      int pending = 0;
      int vCount = 0;
      int pCount = 0;
      for (final o in orders) {
        if (o.slotId != slot.id) continue;
        if (o.status == OrderStatus.pendingVerification) {
          pending += o.subtotalPaise;
          pCount++;
        } else if (o.status == OrderStatus.verifiedQueued ||
            o.status == OrderStatus.slotLocked ||
            o.status == OrderStatus.orderedOnPlatform ||
            o.status == OrderStatus.outForDelivery ||
            o.status == OrderStatus.delivered) {
          verified += o.subtotalPaise;
          vCount++;
        }
      }
      return slot.copyWith(
        verifiedTotalPaise: verified,
        pendingTotalPaise: pending,
        verifiedOrderCount: vCount,
        pendingOrderCount: pCount,
      );
    }).toList());
  }

  // ---- Preferences & Auth ----

  Future<void> setAdminViewMode(bool enabled) async {
    if (state.profile?.isAdmin != true) return;
    state = state.copyWith(isAdminViewMode: enabled);
    try {
      final prefs =
          ref.read(sharedPrefsProvider) ?? await SharedPreferences.getInstance();
      await prefs.setBool(_adminModePrefKey, enabled);
    } catch (_) {}
  }

  Future<void> toggleThemeMode() async {
    final next =
        state.themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    state = state.copyWith(themeMode: next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_themePrefKey, next == ThemeMode.dark);
    } catch (_) {}
  }

  void signInDemo({required String email}) {
    state = state.copyWith(
      profile: UserProfile(
        id: 'demo-founder',
        role: UserRole.admin,
        fullName: state.profile?.fullName ?? 'Nilay Raj',
        phone: state.profile?.phone ?? '9000000000',
        hostelBlock: state.profile?.hostelBlock ?? 'B',
        floorNumber: state.profile?.floorNumber ?? 3,
        roomNumber: state.profile?.roomNumber ?? '304',
        defaultUpiId: state.profile?.defaultUpiId,
        email: email.trim().isEmpty ? 'demo@sabkesath.local' : email.trim(),
      ),
      isOnboarded: true,
    );
  }

  Future<void> signInLive({
    required String email,
    required String password,
    required bool isSignUp,
    String? rawPhone,
  }) async {
    final repo = _repo;
    if (repo == null) {
      signInDemo(email: email);
      return;
    }
    var loginEmail = email;
    // When logging in with a mobile number, check if it's linked to a real email
    // (e.g. Admin Gmail or Google Auth account) before using the synthetic email.
    if (!isSignUp && rawPhone != null && rawPhone.trim().isNotEmpty) {
      final resolved = await repo.resolveLoginEmailForPhone(rawPhone);
      if (resolved != null && resolved.isNotEmpty) {
        loginEmail = resolved;
      }
    }
    if (isSignUp) {
      await repo.signUp(email: loginEmail, password: password);
    } else {
      await repo.signIn(email: loginEmail, password: password);
    }
    await loadLiveData();
  }

  Future<void> signInWithGoogle() async {
    final repo = _repo;
    if (repo == null) {
      signInDemo(email: 'student@sabkesath.app');
      return;
    }
    await repo.signInWithGoogle();
  }

  Future<void> completeOnboarding({
    required String fullName,
    required String phone,
    required String hostelBlock,
    required int floorNumber,
    required String roomNumber,
    String? defaultUpiId,
  }) async {
    final repo = _repo;
    if (repo == null) {
      updateProfile(state.profile!.copyWith(
        fullName: fullName,
        phone: phone,
        hostelBlock: hostelBlock,
        floorNumber: floorNumber,
        roomNumber: roomNumber,
        defaultUpiId: defaultUpiId,
      ));
      return;
    }
    await repo.upsertProfile(
      fullName: fullName,
      phone: phone,
      hostelBlock: hostelBlock,
      floorNumber: floorNumber,
      roomNumber: roomNumber,
      defaultUpiId: defaultUpiId,
    );
    await loadLiveData();
    if (state.profile != null) {
      await _saveCachedProfile(state.profile);
    }
  }

  Future<void> signOut() async {
    _disposeLiveChannel();
    _notifiedAdminOrderIds.clear();
    await _saveCachedProfile(null);
    await _repo?.signOut();
    state = state.copyWith(
      clearProfile: true,
      clearPendingReturnRoute: true,
      isOnboarded: false,
      isAdminViewMode: false,
      orders: const [],
      buyChecklistKeys: const {},
      usedUtrs: const {},
      cart: const {},
      customItems: const [],
      favoriteProductIds: const {},
      recentlyViewedIds: const [],
    );
  }

  void updateProfile(UserProfile updated) {
    state = state.copyWith(profile: updated, isOnboarded: true);
  }

  void selectSlot(String slotId) {
    if (state.slots.any((s) => s.id == slotId)) {
      state = state.copyWith(activeSlotId: slotId);
    }
  }

  void toggleDemoRole() {
    if (!AppConfig.isDemoMode) return;
    final p = state.profile;
    if (p == null) return;
    final becomingAdmin = !p.isAdmin;
    state = state.copyWith(
      profile: p.copyWith(
        role: becomingAdmin ? UserRole.admin : UserRole.student,
      ),
      isAdminViewMode: becomingAdmin,
    );
  }

  // ---- Cart ----

  void setQty(String productId, int qty) {
    final next = Map<String, int>.from(state.cart);
    if (qty <= 0) {
      next.remove(productId);
    } else {
      next[productId] = qty.clamp(1, 50);
    }
    state = state.copyWith(cart: next);
    unawaited(_persistCart(next, state.customItems));
    if (qty > 0) unawaited(AnalyticsService.instance.track('add_to_cart'));
  }

  void increment(String productId) => setQty(productId, state.qtyOf(productId) + 1);

  void decrement(String productId) => setQty(productId, state.qtyOf(productId) - 1);

  void addCustomItem({
    required String itemName,
    String? brandDetails,
    required int quantity,
    required int maxBudgetPaise,
    String? productUrl,
  }) {
    final draft = CustomItemDraft(
      id: _uuid.v4(),
      itemName: itemName.trim(),
      brandDetails: brandDetails?.trim().isEmpty == true ? null : brandDetails?.trim(),
      quantity: quantity.clamp(1, 20),
      maxBudgetPaise: maxBudgetPaise,
      productUrl: productUrl?.trim().isEmpty == true ? null : productUrl?.trim(),
    );
    final nextCustom = [...state.customItems, draft];
    state = state.copyWith(customItems: nextCustom);
    unawaited(_persistCart(state.cart, nextCustom));
  }

  void removeCustomItem(String id) {
    final nextCustom = state.customItems.where((c) => c.id != id).toList();
    state = state.copyWith(customItems: nextCustom);
    unawaited(_persistCart(state.cart, nextCustom));
  }

  Future<void> toggleFavorite(String productId) async {
    final next = Set<String>.from(state.favoriteProductIds);
    if (!next.add(productId)) {
      next.remove(productId);
    }
    state = state.copyWith(favoriteProductIds: next);
    try {
      final prefs =
          ref.read(sharedPrefsProvider) ?? await SharedPreferences.getInstance();
      await prefs.setStringList(_favoritesPrefKey, next.toList());
    } catch (_) {}
  }

  Future<void> recordRecentlyViewed(String productId) async {
    final next = [
      productId,
      ...state.recentlyViewedIds.where((id) => id != productId),
    ].take(8).toList();
    state = state.copyWith(recentlyViewedIds: next);
    try {
      final prefs =
          ref.read(sharedPrefsProvider) ?? await SharedPreferences.getInstance();
      await prefs.setStringList(_recentPrefKey, next);
    } catch (_) {}
  }

  int reorderFrom(OrderRecord order) {
    final available = {
      for (final p in state.products)
        if (p.inStock) p.id: p,
    };
    final nextCart = Map<String, int>.from(state.cart);
    var added = 0;
    for (final it in order.items) {
      if (it.isCustom || it.unitPricePaise == 0) continue;
      if (available.containsKey(it.productId)) {
        nextCart[it.productId] = (nextCart[it.productId] ?? 0) + it.quantity;
        added += it.quantity;
      }
    }
    if (added > 0) {
      state = state.copyWith(cart: nextCart);
      unawaited(_persistCart(nextCart, state.customItems));
      unawaited(AnalyticsService.instance.track('reorder'));
    }
    return added;
  }

  Future<void> refreshLiveData() async {
    if (_repo == null) return;
    if (state.profile != null) {
      await loadLiveData();
    } else {
      await loadPublicCatalog();
    }
  }

  void clearCart() {
    state = state.copyWith(cart: const {}, customItems: const []);
    unawaited(_persistCart(const {}, const []));
  }

  // ---- Checkout & Order Submission ----

  CheckoutIntent createCheckoutIntent() {
    final slot = state.activeSlot;
    final subtotal = state.cartSubtotalPaise;
    var offset = 0;

    if (state.settings.enablePaisaOffset && subtotal > 10) {
      final activeAmounts = state.orders
          .where((o) =>
              o.slotId == slot.id &&
              (o.status == OrderStatus.pendingVerification ||
                  o.status == OrderStatus.verifiedQueued ||
                  o.status == OrderStatus.slotLocked))
          .map((o) => o.totalPayablePaise)
          .toSet();
      for (var i = 1; i <= 9; i++) {
        if (!activeAmounts.contains(subtotal - i)) {
          offset = i;
          break;
        }
      }
    }

    final total = subtotal - offset;
    final seq = state.seqCounter.toString().padLeft(3, '0');
    final ist = nowIst();
    final ddmm =
        '${ist.day.toString().padLeft(2, '0')}${ist.month.toString().padLeft(2, '0')}';
    final code = 'SS-$ddmm-${slot.code}-$seq';
    final amStr = (total / 100.0).toStringAsFixed(2);
    const demoUpi = 'demo@upi';
    final upiUri =
        'upi://pay?pa=$demoUpi&pn=${Uri.encodeComponent(state.settings.appName)}&am=$amStr&cu=INR&tn=$code';

    return CheckoutIntent(
      intentId: _uuid.v4(),
      orderCode: code,
      slotId: slot.id,
      slotLabel: slot.label,
      merchantUpiId: demoUpi,
      appName: state.settings.appName,
      itemsSubtotalPaise: state.cartItems.fold(0, (s, i) => s + i.lineTotalPaise),
      customBudgetPaise: state.customItems.fold(0, (s, c) => s + c.lineTotalPaise),
      paisaOffsetPaise: offset,
      totalPayablePaise: total,
      upiUri: upiUri,
      cutoffAt: slot.cutoffAt,
      expiresAt: DateTime.now().add(const Duration(minutes: 15)),
    );
  }

  Future<CheckoutIntent> createCheckoutIntentAsync() async {
    final repo = _repo;
    if (repo != null) {
      return repo.createCheckoutIntent(
        slotId: state.activeSlotId,
        cartItems: state.cartItems,
        customItems: state.customItems,
      );
    }
    return createCheckoutIntent();
  }

  Future<OrderRecord> submitOrderAsync({
    required CheckoutIntent intent,
    required String rawUtr,
    required OosPreference oosPreference,
    Uint8List? screenshotBytes,
    String? notes,
  }) async {
    final repo = _repo;
    if (repo != null) {
      String? screenshotPath;
      if (screenshotBytes != null) {
        screenshotPath = await repo.uploadPaymentScreenshot(
          intentId: intent.intentId,
          bytes: screenshotBytes,
        );
      }
      final res = await repo.submitOrder(
        intentId: intent.intentId,
        utrNumber: rawUtr,
        oosPreference: oosPreference,
        screenshotPath: screenshotPath,
        notes: notes,
        idempotencyKey: _uuid.v4(),
      );
      await loadLiveData();
      state = state.copyWith(cart: const {}, customItems: const []);
      unawaited(_persistCart(const {}, const []));
      unawaited(AnalyticsService.instance.track('submit_order'));
      final createdId = res['order_id'] as String?;
      return state.orders.firstWhere(
        (o) => o.id == createdId,
        orElse: () => OrderRecord(
          id: createdId ?? _uuid.v4(),
          orderCode: intent.orderCode,
          slotId: intent.slotId,
          slotLabel: intent.slotLabel,
          userId: state.profile!.id,
          studentName: state.profile!.fullName,
          studentPhone: state.profile!.phone,
          block: state.profile!.hostelBlock,
          floor: state.profile!.floorNumber,
          room: state.profile!.roomNumber,
          status: OrderStatus.pendingVerification,
          oosPreference: oosPreference,
          items: const [],
          subtotalPaise: intent.itemsSubtotalPaise + intent.customBudgetPaise,
          paisaOffsetPaise: intent.paisaOffsetPaise,
          totalPayablePaise: intent.totalPayablePaise,
          utrNumber: rawUtr,
          createdAt: DateTime.now(),
        ),
      );
    }
    return submitOrder(
      intent: intent,
      rawUtr: rawUtr,
      oosPreference: oosPreference,
      screenshotBytes: screenshotBytes,
      notes: notes,
    );
  }

  /// Validates UTR format, uniqueness, and slot cutoff, returning the created order.
  OrderRecord submitOrder({
    required CheckoutIntent intent,
    required String rawUtr,
    required OosPreference oosPreference,
    Uint8List? screenshotBytes,
    String? notes,
  }) {
    final slot = state.slots.firstWhere((s) => s.id == intent.slotId);
    if (!slot.isAcceptingOrders) {
      throw StateError('Cutoff passed — ${slot.label} is now locked.');
    }

    final utr = rawUtr.replaceAll(RegExp(r'[^0-9]'), '');
    if (utr.length != 12) {
      throw ArgumentError('Enter the exact 12-digit UTR / UPI reference number.');
    }
    if (state.usedUtrs.contains(utr)) {
      throw StateError('This 12-digit UTR has already been used. Contact admin if mistyped.');
    }

    final profile = state.profile!;
    final lines = <OrderLineRecord>[
      for (final ci in state.cartItems)
        OrderLineRecord(
          id: _uuid.v4(),
          productId: ci.product.id,
          name: ci.product.name,
          variantLabel: ci.product.variantLabel,
          categoryName: categoryNameOf(ci.product.categorySlug),
          quantity: ci.quantity,
          unitPricePaise: ci.product.mrpPaise,
        ),
      for (final c in state.customItems)
        OrderLineRecord(
          id: _uuid.v4(),
          productId: 'custom-${c.id}',
          name: c.itemName,
          variantLabel:
              'Custom${c.brandDetails != null ? ' · ${c.brandDetails}' : ''} · max ${formatRupees(c.maxBudgetPaise)}',
          categoryName: 'Custom Request',
          quantity: c.quantity,
          unitPricePaise: c.maxBudgetPaise,
          isCustom: true,
          productUrl: c.productUrl,
        ),
    ];

    final order = OrderRecord(
      id: _uuid.v4(),
      orderCode: intent.orderCode,
      slotId: intent.slotId,
      slotLabel: intent.slotLabel,
      userId: profile.id,
      studentName: profile.fullName,
      studentPhone: profile.phone,
      block: profile.hostelBlock,
      floor: profile.floorNumber,
      room: profile.roomNumber,
      status: OrderStatus.pendingVerification,
      oosPreference: oosPreference,
      items: lines,
      subtotalPaise: intent.itemsSubtotalPaise + intent.customBudgetPaise,
      paisaOffsetPaise: intent.paisaOffsetPaise,
      totalPayablePaise: intent.totalPayablePaise,
      utrNumber: utr,
      createdAt: DateTime.now(),
      screenshotBytes: screenshotBytes,
      notes: notes?.trim().isEmpty == true ? null : notes?.trim(),
    );

    final nextOrders = [order, ...state.orders];
    state = state.copyWith(
      orders: nextOrders,
      slots: _recomputeSlots(state.slots, nextOrders),
      usedUtrs: {...state.usedUtrs, utr},
      cart: const {},
      customItems: const [],
      seqCounter: state.seqCounter + 1,
    );
    unawaited(_persistCart(const {}, const []));
    return order;
  }

  // ---- Admin Actions ----

  void adminVerifyOrder(String orderId, {required bool approve, String? reason}) {
    final nextOrders = state.orders.map((o) {
      if (o.id != orderId || o.status != OrderStatus.pendingVerification) return o;
      final slot = state.slots.cast<DeliverySlot?>().firstWhere(
            (s) => s?.id == o.slotId,
            orElse: () => null,
          );
      final slotOpen = slot?.status == SlotStatus.open;
      return o.copyWith(
        status: approve
            ? (slotOpen ? OrderStatus.verifiedQueued : OrderStatus.slotLocked)
            : OrderStatus.rejected,
        rejectionReason: approve ? null : (reason ?? 'Payment not received in bank app'),
      );
    }).toList();

    state = state.copyWith(
      orders: nextOrders,
      slots: _recomputeSlots(state.slots, nextOrders),
    );
    _repo?.adminVerifyOrder(orderId: orderId, approve: approve, reason: reason);
  }

  void adminMarkOrderDelivered(String orderId) {
    final nextOrders = state.orders.map((o) {
      if (o.id != orderId) return o;
      return o.copyWith(
        status: OrderStatus.delivered,
        items: o.items
            .map((it) => it.status == ItemFulfillmentStatus.pending
                ? it.copyWith(status: ItemFulfillmentStatus.fulfilled)
                : it)
            .toList(),
      );
    }).toList();
    state = state.copyWith(
      orders: nextOrders,
      slots: _recomputeSlots(state.slots, nextOrders),
    );
    _repo?.adminMarkDelivered(orderId);
  }

  Future<void> studentCancelOrder(String orderId) async {
    final nextOrders = state.orders.map((o) {
      if (o.id != orderId) return o;
      return o.copyWith(
        status: OrderStatus.rejected,
        rejectionReason: 'Cancelled by student before cutoff',
      );
    }).toList();
    state = state.copyWith(
      orders: nextOrders,
      slots: _recomputeSlots(state.slots, nextOrders),
    );
    unawaited(AnalyticsService.instance.track('cancel_order'));
    await _repo?.studentCancelPendingOrder(orderId);
  }

  Future<void> studentUpdateOrder({
    required String orderId,
    required String? notes,
    required OosPreference oosPreference,
  }) async {
    final nextOrders = state.orders.map((o) {
      if (o.id != orderId) return o;
      return o.copyWith(
        notes: notes,
        clearNotes: notes == null,
        oosPreference: oosPreference,
      );
    }).toList();
    state = state.copyWith(orders: nextOrders);
    await _repo?.studentUpdatePendingOrder(
      orderId: orderId,
      notes: notes,
      oosPreference: oosPreference,
    );
  }

  Future<void> adminSuggestItemSwap({
    required String orderId,
    required String itemId,
    required String swapName,
  }) async {
    final nextOrders = state.orders.map((o) {
      if (o.id != orderId) return o;
      return o.copyWith(
        items: o.items
            .map((it) =>
                it.id == itemId ? it.copyWith(suggestedSwap: swapName) : it)
            .toList(),
      );
    }).toList();
    state = state.copyWith(orders: nextOrders);
    await _repo?.adminSuggestItemSwap(itemId: itemId, swapName: swapName);
  }

  Future<void> studentRespondToSwap({
    required String orderId,
    required String itemId,
    required bool accept,
  }) async {
    final nextOrders = state.orders.map((o) {
      if (o.id != orderId) return o;
      return o.copyWith(
        items: o.items
            .map((it) => it.id == itemId
                ? it.copyWith(
                    clearSuggestedSwap: true,
                    status: accept
                        ? ItemFulfillmentStatus.oosSwapped
                        : ItemFulfillmentStatus.oosRefundPending,
                  )
                : it)
            .toList(),
      );
    }).toList();
    state = state.copyWith(orders: nextOrders);
    if (accept) unawaited(AnalyticsService.instance.track('accept_swap'));
    await _repo?.adminResolveItemSwap(itemId: itemId, accept: accept);
  }

  String presetKeyForDate(DateTime istDate) =>
      '${istDate.year.toString().padLeft(4, '0')}-${istDate.month.toString().padLeft(2, '0')}-${istDate.day.toString().padLeft(2, '0')}';

  /// Effective preset for an IST date (`working` or `non_working`).
  /// Defaults to Mon–Fri = `working`, Sat–Sun = `non_working`.
  String presetForIstDate(DateTime istDate) {
    final saved = state.dayPresets[presetKeyForDate(istDate)];
    if (saved == 'working' || saved == 'non_working') return saved!;
    return (istDate.weekday == DateTime.saturday ||
            istDate.weekday == DateTime.sunday)
        ? 'non_working'
        : 'working';
  }

  /// Applies the `working` (4 slots) or `non_working` (5 slots) preset to one IST day.
  Future<void> adminSetDayPreset(DateTime istDate, String preset) async {
    final dateOnly = DateTime(istDate.year, istDate.month, istDate.day);
    final key = presetKeyForDate(dateOnly);
    final repo = _repo;
    if (repo != null) {
      await repo.adminApplyDayPreset(istDate: dateOnly, preset: preset);
      final refreshed = _sortSlots(await repo.fetchUpcomingSlots());
      final nextPresets = Map<String, String>.from(state.dayPresets)
        ..[key] = preset;
      final nextActive = refreshed.isEmpty
          ? ''
          : (refreshed.any((s) => s.id == state.activeSlotId)
              ? state.activeSlotId
              : refreshed
                  .firstWhere(
                    (s) => s.status == SlotStatus.open,
                    orElse: () => refreshed.first,
                  )
                  .id);
      state = state.copyWith(
        dayPresets: nextPresets,
        slots: refreshed,
        activeSlotId: nextActive,
      );
      return;
    }

    // Demo/offline fallback: materialize exact preset slots locally for that day.
    final specs = preset == 'working'
        ? const [
            (18, 0, 10, 0),
            (19, 0, 10, 0),
            (21, 0, 15, 20000),
            (23, 30, 15, 20000),
          ]
        : const [
            (12, 0, 10, 0),
            (15, 0, 10, 0),
            (18, 0, 10, 0),
            (21, 30, 15, 20000),
            (23, 30, 15, 20000),
          ];
    final kept = state.slots.where((s) {
      final ist = s.dropAt.toUtc().add(const Duration(hours: 5, minutes: 30));
      return !(ist.year == dateOnly.year &&
          ist.month == dateOnly.month &&
          ist.day == dateOnly.day);
    }).toList();
    final nowUtc = DateTime.now().toUtc();
    final generated = specs.map((sp) {
      final drop = istToUtc(dateOnly.year, dateOnly.month, dateOnly.day, sp.$1, sp.$2);
      final cutoff = drop.subtract(Duration(minutes: sp.$3));
      return DeliverySlot(
        id: _uuid.v4(),
        code: slotCodeFromIst(sp.$1, sp.$2),
        label: slotLabelFromIst(sp.$1, sp.$2),
        dropAt: drop,
        cutoffAt: cutoff,
        minPoolPaise: sp.$4,
        status: nowUtc.isAfter(cutoff) ? SlotStatus.locked : SlotStatus.open,
      );
    }).toList();
    final nextPresets = Map<String, String>.from(state.dayPresets)..[key] = preset;
    final nextSlots = _sortSlots([...kept, ...generated]);
    state = state.copyWith(
      dayPresets: nextPresets,
      slots: nextSlots,
      activeSlotId: nextSlots.first.id,
    );
  }

  Future<void> adminAddExtraSlot({
    required String code,
    required String label,
    required DateTime dropAt,
    required DateTime cutoffAt,
    required int minPoolPaise,
  }) async {
    final repo = _repo;
    if (repo != null) {
      await repo.adminAddExtraSlot(
        code: code,
        label: label,
        dropAt: dropAt,
        cutoffAt: cutoffAt,
        minPoolPaise: minPoolPaise,
      );
      final refreshed = _sortSlots(await repo.fetchUpcomingSlots());
      if (refreshed.isNotEmpty) {
        final nextActive = refreshed.any((s) => s.id == state.activeSlotId)
            ? state.activeSlotId
            : refreshed.first.id;
        state = state.copyWith(slots: refreshed, activeSlotId: nextActive);
      }
      return;
    }

    final newSlot = DeliverySlot(
      id: _uuid.v4(),
      code: code.trim().toUpperCase(),
      label: label.trim(),
      dropAt: dropAt.toUtc(),
      cutoffAt: cutoffAt.toUtc(),
      minPoolPaise: minPoolPaise,
      status: SlotStatus.open,
      manualOverride: true,
    );
    state = state.copyWith(slots: _sortSlots([...state.slots, newSlot]));
  }

  Future<void> adminMarkRefunded(String orderId) async {
    final nextOrders = state.orders.map((o) {
      if (o.id != orderId) return o;
      final nextItems = o.items
          .map((it) => it.status == ItemFulfillmentStatus.oosRefundPending
              ? it.copyWith(status: ItemFulfillmentStatus.oosRefunded)
              : it)
          .toList();
      final nextStatus = o.status == OrderStatus.cancelledRefundPending
          ? OrderStatus.refunded
          : (o.items.any((i) => i.status == ItemFulfillmentStatus.oosRefundPending)
              ? OrderStatus.oosRefunded
              : o.status);
      return o.copyWith(status: nextStatus, items: nextItems);
    }).toList();
    state = state.copyWith(orders: nextOrders);
    await _repo?.adminMarkRefunded(orderId);
  }

  void adminMarkItemOos({
    required String orderId,
    required String itemId,
    required bool refund,
  }) {
    var found = false;
    var isCustom = false;
    final nextOrders = state.orders.map((o) {
      if (o.id != orderId) return o;
      var delta = 0;
      final updatedItems = o.items.map((it) {
        if (it.id != itemId || it.status != ItemFulfillmentStatus.pending) return it;
        found = true;
        isCustom = it.isCustom;
        if (refund) delta += it.lineTotalPaise;
        return it.copyWith(
          status: refund
              ? ItemFulfillmentStatus.oosRefundPending
              : ItemFulfillmentStatus.oosSwapped,
        );
      }).toList();
      return o.copyWith(
        items: updatedItems,
        refundDuePaise: o.refundDuePaise + delta,
      );
    }).toList();
    if (!found) return;
    state = state.copyWith(orders: nextOrders);
    _repo?.adminMarkItemOos(isCustom: isCustom, itemId: itemId, refund: refund);
  }

  Future<void> adminToggleBuyCheck(String slotId, String productId) async {
    final key = '$slotId::$productId';
    final next = Set<String>.from(state.buyChecklistKeys);
    final checkedNow = !next.contains(key);
    if (checkedNow) {
      next.add(key);
    } else {
      next.remove(key);
    }
    state = state.copyWith(buyChecklistKeys: next);
    if (_repo != null) {
      await _repo!.adminToggleBuyCheck(
        slotId: slotId,
        productId: productId,
        isChecked: checkedNow,
      );
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_buyCheckPrefKey, next.toList());
    } catch (_) {}
  }

  List<BuyListAggregate> buyListForSlot(String slotId) {
    final counts = <String, int>{};
    final orderSets = <String, Set<String>>{};
    final sample = <String, OrderLineRecord>{};

    for (final o in state.orders) {
      if (o.slotId != slotId) continue;
      if (o.status != OrderStatus.verifiedQueued &&
          o.status != OrderStatus.slotLocked &&
          o.status != OrderStatus.orderedOnPlatform &&
          o.status != OrderStatus.outForDelivery) {
        continue;
      }
      for (final it in o.items) {
        if (it.isCustom) continue;
        if (it.status == ItemFulfillmentStatus.oosRefundPending ||
            it.status == ItemFulfillmentStatus.oosRefunded) {
          continue;
        }
        counts[it.productId] = (counts[it.productId] ?? 0) + it.quantity;
        orderSets.putIfAbsent(it.productId, () => <String>{}).add(o.id);
        sample[it.productId] = it;
      }
    }

    final list = counts.entries.map((e) {
      final it = sample[e.key]!;
      return BuyListAggregate(
        productId: e.key,
        name: it.name,
        variantLabel: it.variantLabel,
        categoryName: it.categoryName,
        unitPricePaise: it.unitPricePaise,
        totalQty: e.value,
        orderCount: orderSets[e.key]?.length ?? 1,
        isChecked: state.buyChecklistKeys.contains('$slotId::${e.key}'),
      );
    }).toList()
      ..sort((a, b) {
        final c = a.categoryName.compareTo(b.categoryName);
        return c != 0 ? c : a.name.compareTo(b.name);
      });
    return list;
  }

  Future<bool> adminDeleteSlot(String slotId) async {
    if (state.slots.length <= 1) {
      throw StateError(
        'Keep at least 1 active slot so students always have a drop. Edit or lock it instead.',
      );
    }
    final target = state.slots.where((s) => s.id == slotId).firstOrNull;
    // Only block when ACTIVE (in-flight) orders are still in this slot.
    // Completed/delivered/cancelled/refunded orders are preserved safely by archiving.
    final activeOrders = state.orders
        .where((o) => o.slotId == slotId && o.isActive)
        .length;
    if (activeOrders > 0) {
      throw StateError(
        'This slot still has $activeOrders active order(s). Deliver, cancel, or roll them over first.',
      );
    }
    final repo = _repo;
    if (repo != null) {
      final archived = await repo.adminDeleteSlot(slotId);
      final refreshed = _sortSlots(await repo.fetchUpcomingSlots());
      final nextSlots = refreshed.isNotEmpty
          ? refreshed
          : state.slots.where((s) => s.id != slotId).toList();
      final nextActive = nextSlots.isEmpty
          ? ''
          : (nextSlots.any((s) => s.id == state.activeSlotId)
              ? state.activeSlotId
              : nextSlots.first.id);
      state = state.copyWith(slots: nextSlots, activeSlotId: nextActive);
      return archived;
    }
    // Remove locally in demo/offline mode.
    final nextSlots = state.slots.where((s) => s.id != slotId).toList();
    final finalSlots = nextSlots.isEmpty
        ? (target != null ? [target] : state.slots)
        : _sortSlots(nextSlots);
    final nextActive = finalSlots.any((s) => s.id == state.activeSlotId)
        ? state.activeSlotId
        : finalSlots.first.id;
    state = state.copyWith(slots: finalSlots, activeSlotId: nextActive);
    return state.orders.any((o) => o.slotId == slotId);
  }

  void adminUpdateSlotMinPool(String slotId, int minPoolPaise) {
    state = state.copyWith(
      slots: state.slots
          .map((s) => s.id == slotId ? s.copyWith(minPoolPaise: minPoolPaise) : s)
          .toList(),
    );
    _repo?.adminUpdateSlotMinPool(slotId, minPoolPaise);
  }

  Future<void> adminUpdateSlotTiming({
    required String slotId,
    required String code,
    required String label,
    required DateTime dropAt,
    required DateTime cutoffAt,
    int? minPoolPaise,
  }) async {
    if (!cutoffAt.isBefore(dropAt)) {
      throw ArgumentError('Cutoff time must be before drop time.');
    }
    state = state.copyWith(
      slots: _sortSlots(
        state.slots
            .map((s) => s.id == slotId
                ? s.copyWith(
                    code: code.trim().toUpperCase(),
                    label: label.trim(),
                    dropAt: dropAt,
                    cutoffAt: cutoffAt,
                    minPoolPaise: minPoolPaise ?? s.minPoolPaise,
                    manualOverride: true,
                  )
                : s)
            .toList(),
      ),
    );
    await _repo?.adminUpdateSlotTiming(
      slotId: slotId,
      code: code,
      label: label,
      dropAt: dropAt,
      cutoffAt: cutoffAt,
      minPoolPaise: minPoolPaise,
    );
  }

  void adminSetSlotStatus(String slotId, SlotStatus status) {
    final sortedBefore = _sortSlots(state.slots);
    final targetSlot = sortedBefore.where((s) => s.id == slotId).firstOrNull;
    String? autoOpenedSlotId;

    final shouldAutoAdvance = status == SlotStatus.locked ||
        status == SlotStatus.ordered ||
        status == SlotStatus.delivering ||
        status == SlotStatus.completed;

    if (shouldAutoAdvance && targetSlot != null) {
      // Automatically open the very next chronological scheduled slot
      // so students always have the next drop open right when this one locks.
      final nextScheduled = sortedBefore
          .where((s) =>
              s.id != slotId &&
              s.dropAt.isAfter(targetSlot.dropAt) &&
              s.status == SlotStatus.scheduled)
          .firstOrNull;
      if (nextScheduled != null) {
        autoOpenedSlotId = nextScheduled.id;
      }
    }

    // NEVER mutate cutoffAt or dropAt when locking or reopening a slot!
    final nextSlots = state.slots.map((s) {
      if (s.id == slotId) {
        return s.copyWith(
          status: status,
          manualOverride: true,
        );
      }
      if (autoOpenedSlotId != null && s.id == autoOpenedSlotId) {
        return s.copyWith(
          status: SlotStatus.open,
          manualOverride: true,
        );
      }
      return s;
    }).toList();

    final nextOrders = state.orders.map((o) {
      if (o.slotId != slotId) return o;
      if (status == SlotStatus.locked && o.status == OrderStatus.verifiedQueued) {
        return o.copyWith(status: OrderStatus.slotLocked);
      }
      if (status == SlotStatus.ordered &&
          (o.status == OrderStatus.verifiedQueued || o.status == OrderStatus.slotLocked)) {
        return o.copyWith(status: OrderStatus.orderedOnPlatform);
      }
      if (status == SlotStatus.delivering &&
          (o.status == OrderStatus.orderedOnPlatform ||
              o.status == OrderStatus.slotLocked ||
              o.status == OrderStatus.verifiedQueued)) {
        return o.copyWith(status: OrderStatus.outForDelivery);
      }
      return o;
    }).toList();

    final recomputed = _recomputeSlots(nextSlots, nextOrders);
    // Keep activeSlotId pointing at an open slot if the current one just closed.
    var nextActive = state.activeSlotId;
    if (shouldAutoAdvance && state.activeSlotId == slotId) {
      final firstOpen = recomputed
          .where((s) => s.id != slotId && s.status == SlotStatus.open)
          .firstOrNull;
      if (firstOpen != null) {
        nextActive = firstOpen.id;
      }
    }

    state = state.copyWith(
      slots: recomputed,
      orders: nextOrders,
      activeSlotId: nextActive,
    );
    _repo?.adminSetSlotStatus(slotId, status);
    if (autoOpenedSlotId != null) {
      _repo?.adminSetSlotStatus(autoOpenedSlotId, SlotStatus.open);
    }
  }

  String adminRolloverSlot(String fromSlotId, String toSlotId) {
    final pending = state.orders
        .where((o) => o.slotId == fromSlotId && o.status == OrderStatus.pendingVerification)
        .length;
    if (pending > 0) {
      throw StateError('Verify or reject $pending pending order(s) first.');
    }
    if (fromSlotId == toSlotId) {
      throw StateError('Create another drop slot first before rolling over.');
    }
    final dest = state.slots.cast<DeliverySlot?>().firstWhere(
          (s) => s?.id == toSlotId,
          orElse: () => null,
        );
    final src = state.slots.cast<DeliverySlot?>().firstWhere(
          (s) => s?.id == fromSlotId,
          orElse: () => null,
        );
    if (dest == null || src == null) {
      throw StateError('Selected drop slot is no longer available.');
    }
    var moved = 0;
    final nextOrders = state.orders.map((o) {
      if (o.slotId != fromSlotId) return o;
      if (o.status == OrderStatus.verifiedQueued || o.status == OrderStatus.slotLocked) {
        moved++;
        return o.copyWith(
          slotId: dest.id,
          slotLabel: dest.label,
          originalSlotLabel: src.label,
          status: OrderStatus.verifiedQueued,
        );
      }
      return o;
    }).toList();

    final nextSlots = state.slots.map((s) {
      if (s.id == fromSlotId) return s.copyWith(status: SlotStatus.completed);
      return s;
    }).toList();

    state = state.copyWith(
      orders: nextOrders,
      slots: _recomputeSlots(nextSlots, nextOrders),
      activeSlotId: dest.id,
    );
    _repo?.adminRolloverSlot(fromSlotId, toSlotId);
    return 'Rolled $moved verified order(s) to ${dest.label}';
  }

  int adminCancelSlotForRefund(String slotId) {
    var flagged = 0;
    final nextOrders = state.orders.map((o) {
      if (o.slotId != slotId) return o;
      if (o.status == OrderStatus.verifiedQueued || o.status == OrderStatus.slotLocked) {
        flagged++;
        return o.copyWith(
          status: OrderStatus.cancelledRefundPending,
          refundDuePaise: o.totalPayablePaise,
          rejectionReason: 'Slot below minimum threshold',
        );
      }
      return o;
    }).toList();
    final nextSlots = state.slots
        .map((s) => s.id == slotId ? s.copyWith(status: SlotStatus.cancelled) : s)
        .toList();
    state = state.copyWith(
      orders: nextOrders,
      slots: _recomputeSlots(nextSlots, nextOrders),
    );
    _repo?.adminCancelSlotForRefund(slotId);
    return flagged;
  }

  void adminToggleProductStock(String productId) {
    bool newInStock = true;
    state = state.copyWith(
      products: state.products.map((p) {
        if (p.id != productId) return p;
        newInStock = !p.inStock;
        return p.copyWith(inStock: newInStock);
      }).toList(),
    );
    _repo?.adminToggleProductStock(productId, newInStock);
  }

  Future<void> adminDeleteProduct(String productId) async {
    final nextProducts = state.products.where((p) => p.id != productId).toList();
    final nextCart = Map<String, int>.from(state.cart)..remove(productId);
    state = state.copyWith(products: nextProducts, cart: nextCart);
    unawaited(_persistCart(nextCart, state.customItems));
    await _repo?.adminArchiveProduct(productId);
  }

  Future<void> adminUpsertProduct(Product product) async {
    final idx = state.products.indexWhere((p) => p.id == product.id);
    final next = List<Product>.from(state.products);
    if (idx >= 0) {
      next[idx] = product;
    } else {
      next.insert(0, product);
    }
    state = state.copyWith(products: next);

    final repo = _repo;
    if (repo != null) {
      await repo.adminBulkUpsertProducts([product]);
      final refreshed = await repo.fetchProducts();
      if (refreshed.isNotEmpty) {
        state = state.copyWith(products: refreshed);
      }
    }
  }

  void adminUpdateSettings(AppSettings next) {
    final offsetChanged = next.enablePaisaOffset != state.settings.enablePaisaOffset;
    final waChanged = next.adminWhatsappPhone != state.settings.adminWhatsappPhone;
    state = state.copyWith(settings: next);
    if (offsetChanged) {
      _repo?.adminUpdatePaisaOffset(next.enablePaisaOffset);
    }
    if (waChanged) {
      _repo?.adminUpdateWhatsappPhone(next.adminWhatsappPhone ?? '');
    }
  }

  Future<void> adminSetWhatsappVerified(String userId, bool verified) async {
    if (state.profile?.id == userId) {
      final updated = state.profile!.copyWith(whatsappVerified: verified);
      state = state.copyWith(profile: updated);
      await _saveCachedProfile(updated);
    }
    await _repo?.adminSetWhatsappVerified(userId, verified);
  }

  Future<void> sendSmsOtp(String phone) async {
    final repo = _repo;
    if (repo == null) return; // Demo mode no-op
    await repo.sendSmsOtp(phone);
  }

  Future<void> verifySmsOtp({
    required String phone,
    required String code,
  }) async {
    final repo = _repo;
    if (repo == null) {
      signInDemo(email: '$phone@phone.sabkesath.app');
      return;
    }
    await repo.verifySmsOtp(phone: phone, code: code);
    // If signing in via passwordless OTP, load full live profile & data immediately
    await loadLiveData();
    if (state.profile != null) {
      final updated = state.profile!.copyWith(
        phone: phone,
        phoneVerified: true,
      );
      state = state.copyWith(profile: updated);
      await _saveCachedProfile(updated);
    }
  }

  Future<int> adminImportCsv(List<int> bytes) async {
    final raw = utf8.decode(bytes);
    final rows = Csv().decode(raw);
    if (rows.length < 2) throw FormatException('CSV has no product rows.');
    final header = rows.first.map((h) => h.toString().trim().toLowerCase()).toList();
    int col(String name) => header.indexOf(name);
    final skuIdx = col('sku_code');
    final catIdx = col('category_slug');
    final nameIdx = col('name');
    final varIdx = col('variant_label');
    final brandIdx = col('brand');
    final mrpIdx = col('mrp_rupees');
    final stockIdx = col('in_stock');
    if (skuIdx < 0 || catIdx < 0 || nameIdx < 0 || mrpIdx < 0) {
      throw FormatException('Required columns: sku_code, category_slug, name, mrp_rupees');
    }

    final map = {for (final p in state.products) p.skuCode: p};
    final imported = <Product>[];
    for (final r in rows.skip(1)) {
      if (r.length <= math.max(skuIdx, mrpIdx)) continue;
      final sku = r[skuIdx].toString().trim().toUpperCase();
      if (sku.isEmpty) continue;
      final mrpRupees = double.tryParse(r[mrpIdx].toString().trim()) ?? 0;
      if (mrpRupees <= 0) continue;
      final existing = map[sku];
      final prod = Product(
        id: existing?.id ?? _uuid.v4(),
        skuCode: sku,
        categorySlug: r[catIdx].toString().trim(),
        name: r[nameIdx].toString().trim(),
        variantLabel: varIdx >= 0 ? r[varIdx].toString().trim() : 'Standard',
        brand: brandIdx >= 0 ? r[brandIdx].toString().trim() : '',
        mrpPaise: (mrpRupees * 100).round(),
        inStock: stockIdx >= 0
            ? r[stockIdx].toString().trim().toLowerCase() != 'false'
            : true,
      );
      map[sku] = prod;
      imported.add(prod);
    }
    state = state.copyWith(products: map.values.toList());

    final repo = _repo;
    if (repo != null && imported.isNotEmpty) {
      await repo.adminBulkUpsertProducts(imported);
      final refreshed = await repo.fetchProducts();
      if (refreshed.isNotEmpty) {
        state = state.copyWith(products: refreshed);
      }
    }
    return imported.length;
  }

  String buildOrdersCsv({String? slotId}) {
    final headers = [
      'Order Code',
      'Slot',
      'Status',
      'Student',
      'Phone',
      'Hostel Name',
      'Floor',
      'Room',
      'OOS Pref',
      'UTR',
      'Items',
      'Subtotal (INR)',
      'Total Paid (INR)',
      'Refund Due (INR)',
    ];
    final rows = <List<dynamic>>[headers];
    for (final o in state.orders) {
      if (slotId != null && o.slotId != slotId) continue;
      final itemsText = o.items.map((i) => '${i.quantity}x ${i.name} (${i.variantLabel})').join(' | ');
      rows.add([
        sanitizeCsvCell(o.orderCode),
        sanitizeCsvCell(o.slotLabel),
        sanitizeCsvCell(o.status.label),
        sanitizeCsvCell(o.studentName),
        sanitizeCsvCell(o.studentPhone),
        sanitizeCsvCell(o.block),
        o.floor,
        sanitizeCsvCell(o.room),
        sanitizeCsvCell(o.oosPreference.shortLabel),
        sanitizeCsvCell("'${o.utrNumber}"),
        sanitizeCsvCell(itemsText),
        (o.subtotalPaise / 100.0).toStringAsFixed(2),
        (o.totalPayablePaise / 100.0).toStringAsFixed(2),
        (o.refundDuePaise / 100.0).toStringAsFixed(2),
      ]);
    }
    return Csv().encode(rows);
  }
}
