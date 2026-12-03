import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';
import '../services/supabase_service.dart';
import '../services/notification_service.dart';
import '../core/cache_manager.dart';
import '../core/email_templates.dart';
import '../core/config.dart';
import '../services/biometric_service.dart';
import '../core/theme.dart';

// ─────────────────────────────────────────────────────────────────────────────
// AppState
// ─────────────────────────────────────────────────────────────────────────────

class AppState {
  final AppUser? currentUser;
  final List<AppUser> users;
  final List<BusinessProfile> businesses;
  final List<FoodDeal> deals;
  final List<Order> orders;
  final List<AppNotification> notifications;
  final List<DisputeTicket> disputes;
  final List<BasketItem> basket;
  final Set<String> favoriteBusinessIds;
  final int customerDreamPoints;
  final double customerReferralCredit;
  final List<String> referredEmails;
  final SustainabilityStats globalStats;
  final SustainabilityStats customerStats;
  final double commissionRate;
  final PlatformSettings platformSettings;
  final List<AuditLog> auditLogs;
  final List<Voucher> vouchers;
  final List<BroadcastMessage> broadcasts;
  final List<SupportTicket> supportTickets;
  final ThemeMode themeMode;
  final List<CategoryItem> categories;
  final List<Review> reviews;

  /// Every listing owned by the signed-in merchant, including paused and
  /// sold-out ones that [deals] deliberately hides from customers.
  final List<FoodDeal> merchantDeals;
  final bool isLoadingMerchantDeals;
  final String? merchantDealsError;
  final bool isLoading;
  final String? errorMessage;

  const AppState({
    required this.currentUser,
    required this.users,
    required this.businesses,
    required this.deals,
    required this.orders,
    required this.notifications,
    required this.disputes,
    required this.basket,
    required this.favoriteBusinessIds,
    required this.customerDreamPoints,
    required this.customerReferralCredit,
    required this.referredEmails,
    required this.globalStats,
    required this.customerStats,
    required this.platformSettings,
    this.categories = const [],
    this.auditLogs = const [],
    this.vouchers = const [],
    this.broadcasts = const [],
    this.supportTickets = const [],
    this.reviews = const [],
    this.merchantDeals = const [],
    this.isLoadingMerchantDeals = false,
    this.merchantDealsError,
    this.themeMode = ThemeMode.light,
    this.commissionRate = 0.15,
    this.isLoading = false,
    this.errorMessage,
  });

  static List<CategoryItem> defaultCategories() => [
        CategoryItem(
          id: 'all',
          name: 'All',
          imageUrl: 'https://images.unsplash.com/photo-1504674900247-0877df9cc836?w=400&auto=format&fit=crop',
          iconName: 'grid_view_rounded',
        ),
        CategoryItem(
          id: 'restaurant_meal',
          name: 'Restaurant Meal',
          imageUrl: 'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?w=400&auto=format&fit=crop',
          iconName: 'restaurant_rounded',
        ),
        CategoryItem(
          id: 'bakery_pack',
          name: 'Bakery Pack',
          imageUrl: 'https://images.unsplash.com/photo-1509440159596-0249088772ff?w=400&auto=format&fit=crop',
          iconName: 'bakery_dining_rounded',
        ),
        CategoryItem(
          id: 'grocery_bundle',
          name: 'Grocery Bundle',
          imageUrl: 'https://images.unsplash.com/photo-1610348725531-843dff563e2c?w=400&auto=format&fit=crop',
          iconName: 'local_grocery_store_rounded',
        ),
        CategoryItem(
          id: 'fruit_vegetable',
          name: 'Fruit & Vegetable Pack',
          imageUrl: 'https://images.unsplash.com/photo-1610832958506-aa56368176cf?w=400&auto=format&fit=crop',
          iconName: 'eco_rounded',
        ),
        CategoryItem(
          id: 'hotel_buffet',
          name: 'Hotel Buffet',
          imageUrl: 'https://images.unsplash.com/photo-1555396273-367ea4eb4db5?w=400&auto=format&fit=crop',
          iconName: 'room_service_rounded',
        ),
        CategoryItem(
          id: 'snacks_drinks',
          name: 'Snacks & Drinks',
          imageUrl: 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?w=400&auto=format&fit=crop',
          iconName: 'local_cafe_rounded',
        ),
      ];

  /// Factory for a fully empty/logged-out state.
  static AppState empty() => AppState(
        currentUser: null,
        users: const [],
        businesses: const [],
        deals: const [],
        orders: const [],
        notifications: const [],
        disputes: const [],
        basket: const [],
        favoriteBusinessIds: const {},
        customerDreamPoints: 0,
        customerReferralCredit: 0.0,
        referredEmails: const [],
        globalStats: SustainabilityStats.zero(),
        customerStats: SustainabilityStats.zero(),
        platformSettings: PlatformSettings.defaultSettings(),
        categories: defaultCategories(),
        auditLogs: const [],
        vouchers: const [],
        broadcasts: const [],
        supportTickets: const [],
        reviews: const [],
        merchantDeals: const [],
        themeMode: ThemeMode.light,
        commissionRate: 0.15,
        isLoading: false,
        errorMessage: null,
      );

  AppState copyWith({
    AppUser? currentUser,
    bool nullCurrentUser = false,
    List<AppUser>? users,
    List<BusinessProfile>? businesses,
    List<FoodDeal>? deals,
    List<Order>? orders,
    List<AppNotification>? notifications,
    List<DisputeTicket>? disputes,
    List<BasketItem>? basket,
    Set<String>? favoriteBusinessIds,
    int? customerDreamPoints,
    double? customerReferralCredit,
    List<String>? referredEmails,
    SustainabilityStats? globalStats,
    SustainabilityStats? customerStats,
    double? commissionRate,
    PlatformSettings? platformSettings,
    List<CategoryItem>? categories,
    List<AuditLog>? auditLogs,
    List<Voucher>? vouchers,
    List<BroadcastMessage>? broadcasts,
    List<SupportTicket>? supportTickets,
    List<Review>? reviews,
    List<FoodDeal>? merchantDeals,
    bool? isLoadingMerchantDeals,
    String? merchantDealsError,
    bool clearMerchantDealsError = false,
    ThemeMode? themeMode,
    bool? isLoading,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return AppState(
      currentUser: nullCurrentUser ? null : (currentUser ?? this.currentUser),
      users: users ?? this.users,
      businesses: businesses ?? this.businesses,
      deals: deals ?? this.deals,
      orders: orders ?? this.orders,
      notifications: notifications ?? this.notifications,
      disputes: disputes ?? this.disputes,
      basket: basket ?? this.basket,
      favoriteBusinessIds: favoriteBusinessIds ?? this.favoriteBusinessIds,
      customerDreamPoints: customerDreamPoints ?? this.customerDreamPoints,
      customerReferralCredit:
          customerReferralCredit ?? this.customerReferralCredit,
      referredEmails: referredEmails ?? this.referredEmails,
      globalStats: globalStats ?? this.globalStats,
      customerStats: customerStats ?? this.customerStats,
      commissionRate: commissionRate ?? this.commissionRate,
      platformSettings: platformSettings ?? this.platformSettings,
      categories: categories ?? this.categories,
      auditLogs: auditLogs ?? this.auditLogs,
      vouchers: vouchers ?? this.vouchers,
      broadcasts: broadcasts ?? this.broadcasts,
      supportTickets: supportTickets ?? this.supportTickets,
      reviews: reviews ?? this.reviews,
      merchantDeals: merchantDeals ?? this.merchantDeals,
      isLoadingMerchantDeals: isLoadingMerchantDeals ?? this.isLoadingMerchantDeals,
      merchantDealsError: clearMerchantDealsError
          ? null
          : (merchantDealsError ?? this.merchantDealsError),
      themeMode: themeMode ?? this.themeMode,
      isLoading: isLoading ?? this.isLoading,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }


  double get basketTotal =>
      basket.fold(0.0, (sum, item) => sum + item.totalPrice);

  int get basketItemCount =>
      basket.fold(0, (sum, item) => sum + item.quantity);

  int get unreadNotificationCount =>
      notifications.where((n) => !n.isRead).length;
}

// ─────────────────────────────────────────────────────────────────────────────
// AppStateManager
// ─────────────────────────────────────────────────────────────────────────────

class AppStateManager extends Notifier<AppState> {
  final _supa = SupabaseService();

  List<BasketItem> _basket = [];
  double _commissionRate = 0.15;
  BusinessProfile? _merchantBusiness;
  bool _isManualAuthenticating = false;
  bool get isManualAuthenticating => _isManualAuthenticating;

  RealtimeChannel? _dealsSub;
  RealtimeChannel? _ordersSub;
  RealtimeChannel? _notificationsSub;
  Timer? _refreshTimer;

  // ─── build ────────────────────────────────────────────────────

  @override
  AppState build() {
    final cache = CacheManager();
    final cachedUser = cache.getCurrentUser();
    final cachedDeals = cache.getDeals();
    final cachedBusinesses = cache.getBusinesses();
    final cachedOrders = cache.getOrders();
    final cachedFavorites = cache.getFavorites();
    final cachedCustomerStats = cache.getCustomerStats();
    final cachedGlobalStats = cache.getGlobalStats();
    final cachedDreamPoints = cache.getDreamPoints();
    final cachedReferralCredit = cache.getReferralCredit();
    final cachedDisputes = cache.getDisputes();
    final cachedNotifications = cache.getNotifications();
    final cachedCategories = cache.getCategories();
    final categories = cachedCategories.isNotEmpty ? cachedCategories : AppState.defaultCategories();
    _basket = cache.getBasket();
    _commissionRate = 0.15;

    // Fire-and-forget async hydration from Supabase.
    Future.microtask(() => _hydrate());

    return AppState(
      currentUser: cachedUser,
      users: const [],
      businesses: cachedBusinesses,
      deals: cachedDeals,
      orders: cachedOrders,
      notifications: cachedNotifications,
      disputes: cachedDisputes,
      categories: categories,
      basket: List.from(_basket),
      favoriteBusinessIds: cachedFavorites,
      customerDreamPoints: cachedDreamPoints,
      customerReferralCredit: cachedReferralCredit,
      referredEmails: const [],
      globalStats: cachedGlobalStats,
      customerStats: cachedCustomerStats,
      commissionRate: _commissionRate,
      platformSettings: PlatformSettings.defaultSettings(),
      isLoading: false,
      errorMessage: null,
    );
  }

  // ─── Hydration ────────────────────────────────────────────────

  Future<void> _hydrate() async {
    if (!_supa.isAuthenticated) {
      // Even if not logged in, fetch platform settings for version check/maintenance
      try {
        final settings = await _supa.fetchPlatformSettings();
        state = state.copyWith(platformSettings: settings);
      } catch (_) {}
      return;
    }
    try {
      // Phase 1: Load critical landing data (Profile, Businesses, Deals, Settings) in parallel.
      final results = await Future.wait([
        _supa.getCurrentUserProfile(),
        _supa.fetchBusinesses(),
        _supa.fetchDeals(),
        _supa.fetchPlatformSettings(),
      ]);

      final profile = results[0] as AppUser?;
      if (profile != null && profile.isSuspended) {
        const suspendedMsg = 'Your account has been suspended by administration. Please contact support.';
        await signOut(errorMessage: suspendedMsg);
        return;
      }

      final businesses = List<BusinessProfile>.from(results[1] as List<BusinessProfile>);
      final deals = results[2] as List<FoodDeal>;
      final platformSettings = results[3] as PlatformSettings;

      if (profile?.role == 'merchant') {
        try {
          final biz = await _supa.fetchMerchantBusiness(profile!.id);
          if (biz != null) {
            _merchantBusiness = biz;
            if (!businesses.any((b) => b.id == biz.id)) {
              businesses.add(biz);
            }
          }
        } catch (_) {}
        // Load the merchant's full catalogue (incl. paused / sold out).
        unawaited(loadMerchantDeals());
      }

      _commissionRate = platformSettings.commissionRate;

      // Instantly update the state with core data so navigation / UI can load immediately!
      state = state.copyWith(
        currentUser: profile,
        businesses: businesses,
        deals: deals,
        platformSettings: platformSettings,
        commissionRate: _commissionRate,
        clearErrorMessage: true,
      );

      // Save initial cache to prevent empty screen flashes
      _updateCache();

      // Phase 2: Load secondary data in the background (non-blocking)
      _hydrateBackground(profile);
      startBackgroundRefresh();
    } catch (_) {
      // Silently fail — cached data remains visible.
    }
  }

  Future<void> _hydrateBackground(AppUser? profile) async {
    if (profile == null) return;

    try {
      // 1. Setup Realtime Subscriptions (Parallel & Non-blocking)
      if (_notificationsSub != null) Supabase.instance.client.removeChannel(_notificationsSub!);
      if (_dealsSub != null) Supabase.instance.client.removeChannel(_dealsSub!);
      if (_ordersSub != null) Supabase.instance.client.removeChannel(_ordersSub!);

      _notificationsSub = _supa.subscribeToNotifications(_supa.currentUserId!, (updatedNotifs) {
        state = state.copyWith(notifications: updatedNotifs);
        CacheManager().saveNotifications(updatedNotifs);
      });

      _dealsSub = _supa.subscribeToDeals((updatedDeals) {
        state = state.copyWith(deals: updatedDeals);
        CacheManager().saveDeals(updatedDeals);
      });

      _ordersSub = _supa.subscribeToOrders(_supa.currentUserId!, profile.role, (updatedOrders) {
        SustainabilityStats customerStats = state.customerStats;
        if (profile.role == 'customer') {
          customerStats = SustainabilityStats.zero();
          for (final o in updatedOrders) {
            if (o.status != 'cancelled') {
              final savings = o.originalPrice - o.price;
              customerStats = customerStats.addMeal(savings > 0 ? savings : 0, o.price);
            }
          }
        }
        state = state.copyWith(orders: updatedOrders, customerStats: customerStats);
        CacheManager().saveOrders(updatedOrders);
        CacheManager().saveCustomerStats(customerStats);
      });

      // 2. Parallel Data Fetching
      final List<Order> orders;
      final List<AppNotification> notifications;
      final Set<String> favorites;

      final backgroundResults = await Future.wait([
        _supa.fetchNotifications(_supa.currentUserId!),
        _supa.fetchFavorites(_supa.currentUserId!),
        if (profile.role == 'customer')
          _supa.fetchCustomerOrders(_supa.currentUserId!)
        else if (profile.role == 'merchant')
           (getMerchantBusiness()?.id.isNotEmpty == true)
               ? _supa.fetchMerchantOrders(getMerchantBusiness()!.id)
               : Future.value(<Order>[])
        else
          _supa.fetchAllOrders(),
      ]);

      notifications = backgroundResults[0] as List<AppNotification>;
      favorites = backgroundResults[1] as Set<String>;
      orders = backgroundResults[2] as List<Order>;

      List<DisputeTicket> disputes = [];
      List<AppUser> users = [];
      List<AuditLog> auditLogs = [];
      List<Voucher> vouchers = [];
      List<BroadcastMessage> broadcasts = [];
      List<SupportTicket> supportTickets = [];

      if (profile.role == 'admin' || profile.role == 'super_admin') {
        final adminResults = await Future.wait([
          _supa.fetchDisputes(),
          _supa.fetchAllUsers(),
          _supa.fetchAuditLogs(),
          _supa.fetchVouchers(),
          _supa.fetchBroadcasts(),
          _supa.fetchSupportTickets(),
        ]);
        disputes = adminResults[0] as List<DisputeTicket>;
        users = adminResults[1] as List<AppUser>;
        auditLogs = adminResults[2] as List<AuditLog>;
        vouchers = adminResults[3] as List<Voucher>;
        broadcasts = adminResults[4] as List<BroadcastMessage>;
        supportTickets = adminResults[5] as List<SupportTicket>;
      }

      // 3. Merchant Specific (Conditional)
      if (profile.role == 'merchant' && _merchantBusiness == null) {
        final merchantBusiness = await _supa.fetchMerchantBusiness(_supa.currentUserId!);
        if (merchantBusiness != null) {
          _merchantBusiness = merchantBusiness;
          final merchantOrders = await _supa.fetchMerchantOrders(merchantBusiness.id);

          final currentBusinesses = List<BusinessProfile>.from(state.businesses);
          if (!currentBusinesses.any((b) => b.id == merchantBusiness.id)) {
            currentBusinesses.add(merchantBusiness);
          }
          state = state.copyWith(businesses: currentBusinesses, orders: merchantOrders);
        }
      }

      // Calculate Stats
      SustainabilityStats globalStats = state.globalStats;
      if (profile.role == 'admin' || profile.role == 'super_admin') {
        globalStats = SustainabilityStats.zero();
        for (final o in orders) {
          if (o.status == 'collected' || o.status == 'reserved') {
            final savings = o.originalPrice - o.price;
            globalStats = globalStats.addMeal(savings > 0 ? savings : 0, o.price);
          }
        }
      }

      SustainabilityStats customerStats = SustainabilityStats.zero();
      if (profile.role == 'customer') {
        for (final o in orders) {
          if (o.status != 'cancelled') {
            final savings = o.originalPrice - o.price;
            customerStats = customerStats.addMeal(savings > 0 ? savings : 0, o.price);
          }
        }
      }

      state = state.copyWith(
        orders: orders,
        notifications: notifications,
        favoriteBusinessIds: favorites,
        disputes: disputes,
        users: users,
        auditLogs: auditLogs,
        vouchers: vouchers,
        broadcasts: broadcasts,
        supportTickets: supportTickets,
        customerDreamPoints: profile.dreamPoints,
        customerReferralCredit: profile.referralCredit,
        customerStats: profile.role == 'customer' ? customerStats : state.customerStats,
        globalStats: (profile.role == 'admin' || profile.role == 'super_admin') ? globalStats : state.globalStats,
      );

      _updateCache();
    } catch (e) {
      debugPrint('Background hydration error: $e');
    }
  }


  // ─── Cache helpers ────────────────────────────────────────────

  void _updateCache() {
    final cache = CacheManager();
    cache.saveCurrentUser(state.currentUser);
    cache.saveDeals(state.deals);
    cache.saveBusinesses(state.businesses);
    cache.saveOrders(state.orders);
    cache.saveDisputes(state.disputes);
    cache.saveFavorites(state.favoriteBusinessIds);
    cache.saveCustomerStats(state.customerStats);
    cache.saveGlobalStats(state.globalStats);
    cache.saveDreamPoints(state.customerDreamPoints);
    cache.saveReferralCredit(state.customerReferralCredit);
    cache.saveBasket(_basket);
  }

  void _syncBasket() {
    state = state.copyWith(basket: List.from(_basket));
    CacheManager().saveBasket(_basket);
  }

  // ─── Getters ─────────────────────────────────────────────────

  AppUser? get currentUser => state.currentUser;
  List<AppUser> get users => state.users;
  List<BusinessProfile> get businesses => state.businesses;
  List<FoodDeal> get deals => state.deals;
  List<Order> get orders => state.orders;
  List<DisputeTicket> get disputes => state.disputes;
  List<BasketItem> get basket => _basket;
  Set<String> get favoriteBusinessIds => state.favoriteBusinessIds;
  int get customerDreamPoints => state.customerDreamPoints;
  double get customerReferralCredit => state.customerReferralCredit;
  List<String> get referredEmails => state.referredEmails;
  SustainabilityStats get globalStats => state.globalStats;
  SustainabilityStats get customerStats => state.customerStats;
  double get commissionRate => _commissionRate;

  BusinessProfile? getMerchantBusiness() {
    if (_merchantBusiness != null) return _merchantBusiness;
    final uid = state.currentUser?.id ?? _supa.currentUserId;
    if (uid != null && uid.isNotEmpty) {
      for (final b in state.businesses) {
        if (b.ownerId == uid) {
          _merchantBusiness = b;
          return b;
        }
      }
    }
    return null;
  }

  // ─────────────────────────────────────────────────────────────
  // AUTH
  // ─────────────────────────────────────────────────────────────

  /// Returns null on success, error message string on failure.
  Future<String?> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
    String? phone,
    String? referralCode,
    String? businessName,
    String? businessDescription,
    String? businessCategory,
    String? vehicleType,
    String? licenseNumber,
  }) async {
    _isManualAuthenticating = true;
    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    try {
      final error = await _supa.signUp(
        name: name,
        email: email,
        password: password,
        role: role,
        phone: phone,
        referralCode: referralCode,
        businessName: businessName,
        businessDescription: businessDescription,
        businessCategory: businessCategory,
        vehicleType: vehicleType,
        licenseNumber: licenseNumber,
      );
      if (error == 'needs_confirmation') {
        if (email.isNotEmpty) {
          unawaited(
            NotificationService()
                .sendWelcomeEmail(email: email, name: name)
                .catchError((_) {}),
          );
        }
        state = state.copyWith(isLoading: false);
        return 'needs_confirmation';
      }
      if (error != null) {
        state = state.copyWith(isLoading: false, errorMessage: error);
        return error;
      }

      // Send Polished Welcome Email (if email provided)
      if (email.isNotEmpty) {
        try {
          await NotificationService().sendWelcomeEmail(email: email, name: name);
        } catch (_) {}
      }

      await _hydrate();
      state = state.copyWith(isLoading: false);
      return null;
    } catch (e) {
      final msg = e.toString();
      state = state.copyWith(isLoading: false, errorMessage: msg);
      return msg;
    } finally {
      Future.delayed(const Duration(milliseconds: 2500), () {
        _isManualAuthenticating = false;
      });
    }
  }

  /// Returns null on success, error message string on failure.
  Future<String?> signIn({
    required String identifier,
    required String password,
  }) async {
    _isManualAuthenticating = true;
    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    try {
      final isEmail = identifier.contains('@');
      final String? email = isEmail ? identifier.trim() : null;
      final String? phone = isEmail ? null : identifier.trim();

      final error = await _supa.signIn(
        email: email,
        phone: phone,
        password: password,
      );
      if (error != null) {
        state = state.copyWith(isLoading: false, errorMessage: error);
        return error;
      }

      await _hydrate();

      if (state.errorMessage != null && state.errorMessage!.toLowerCase().contains('suspended')) {
        await signOut(errorMessage: state.errorMessage);
        return state.errorMessage;
      }

      if (state.currentUser == null || state.currentUser!.isSuspended) {
        const suspendedMsg = 'Your account has been suspended by administration. Please contact support.';
        await signOut(errorMessage: suspendedMsg);
        return suspendedMsg;
      }

      state = state.copyWith(isLoading: false);
      return null;
    } catch (e) {
      final msg = e.toString();
      state = state.copyWith(isLoading: false, errorMessage: msg);
      return msg;
    } finally {
      Future.delayed(const Duration(milliseconds: 2500), () {
        _isManualAuthenticating = false;
      });
    }
  }

  /// Restore a previously saved Supabase session from a refresh token.
  /// Used by Face ID sign-in so the account password is never needed.
  /// Returns null on success, error message string on failure.
  Future<String?> restoreSessionFromRefreshToken(String refreshToken) async {
    _isManualAuthenticating = true;
    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    try {
      final response = await Supabase.instance.client.auth.setSession(refreshToken);
      if (response.session == null || response.user == null) {
        const msg = 'Your saved session has expired. Please sign in with your password.';
        state = state.copyWith(isLoading: false, errorMessage: msg);
        return msg;
      }

      await _hydrate();

      if (state.errorMessage != null && state.errorMessage!.toLowerCase().contains('suspended')) {
        await signOut(errorMessage: state.errorMessage);
        return state.errorMessage;
      }

      if (state.currentUser == null || state.currentUser!.isSuspended) {
        const suspendedMsg = 'Your account has been suspended by administration. Please contact support.';
        await signOut(errorMessage: suspendedMsg);
        return suspendedMsg;
      }

      state = state.copyWith(isLoading: false);
      return null;
    } catch (e) {
      final msg = e.toString();
      state = state.copyWith(isLoading: false, errorMessage: msg);
      return msg;
    } finally {
      Future.delayed(const Duration(milliseconds: 2500), () {
        _isManualAuthenticating = false;
      });
    }
  }

  Future<String?> validateCurrentPassword({
    required String email,
    required String password,
  }) async {
    try {
      final client = SupabaseClient(AppConfig.supabaseUrl, AppConfig.supabaseAnonKey);
      final response = await client.auth.signInWithPassword(
        email: email,
        password: password,
      );
      if (response.user == null) {
        return 'Validation failed.';
      }
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> signInWithOAuth(OAuthProvider provider) async {
    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    try {
      await _supa.signInWithOAuth(provider);
      return null;
    } catch (e) {
      final msg = e.toString();
      state = state.copyWith(isLoading: false, errorMessage: msg);
      return msg;
    }
  }

  Future<AppUser?> handleOAuthSignedIn() async {
    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    await _hydrate();
    if (state.errorMessage != null && state.errorMessage!.toLowerCase().contains('suspended') ||
        state.currentUser?.isSuspended == true) {
      const suspendedMsg = 'Your account has been suspended by administration. Please contact support.';
      await signOut(errorMessage: suspendedMsg);
      return null;
    }
    state = state.copyWith(isLoading: false);
    return state.currentUser;
  }

  Future<void> signOut({String? errorMessage}) async {
    stopBackgroundRefresh();
    await _supa.signOut();
    _basket = [];
    _merchantBusiness = null;
    if (_dealsSub != null) Supabase.instance.client.removeChannel(_dealsSub!);
    if (_ordersSub != null) Supabase.instance.client.removeChannel(_ordersSub!);
    if (_notificationsSub != null) Supabase.instance.client.removeChannel(_notificationsSub!);
    await CacheManager().clearAll();
    state = errorMessage != null
        ? AppState.empty().copyWith(errorMessage: errorMessage)
        : AppState.empty();
  }

  Future<String?> resetPassword(String email) async {
    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    try {
      final error = await _supa.resetPasswordForEmail(email);
      state = state.copyWith(isLoading: false);
      if (error != null) {
        state = state.copyWith(errorMessage: error);
        return error;
      }
      return null;
    } catch (e) {
      final msg = e.toString();
      state = state.copyWith(isLoading: false, errorMessage: msg);
      return msg;
    }
  }

  Future<String?> updatePassword(String newPassword) async {
    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    try {
      final error = await _supa.updatePassword(newPassword);
      if (error != null) {
        state = state.copyWith(isLoading: false, errorMessage: error);
        return error;
      }

      await _hydrate();
      state = state.copyWith(isLoading: false);
      return null;
    } catch (e) {
      final msg = e.toString();
      state = state.copyWith(isLoading: false, errorMessage: msg);
      return msg;
    }
  }

  Future<String?> updateUserProfile({String? name, String? phone}) async {
    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    try {
      final error = await _supa.updateProfile(name: name, phone: phone);
      if (error != null) {
        state = state.copyWith(isLoading: false, errorMessage: error);
        return error;
      }

      await _hydrate();
      state = state.copyWith(isLoading: false);
      return null;
    } catch (e) {
      final msg = e.toString();
      state = state.copyWith(isLoading: false, errorMessage: msg);
      return msg;
    }
  }

  // ─────────────────────────────────────────────────────────────
  // BASKET
  // ─────────────────────────────────────────────────────────────

  void addToBasket(FoodDeal deal, {int qty = 1}) {
    final idx = _basket.indexWhere((i) => i.deal.id == deal.id);
    if (idx != -1) {
      _basket[idx] =
          _basket[idx].copyWith(quantity: _basket[idx].quantity + qty);
    } else {
      _basket.add(BasketItem(deal: deal, quantity: qty));
    }
    _syncBasket();
  }

  void updateBasketQuantity(String dealId, int qty) {
    if (qty <= 0) {
      removeFromBasket(dealId);
      return;
    }
    final idx = _basket.indexWhere((i) => i.deal.id == dealId);
    if (idx != -1) {
      _basket[idx] = _basket[idx].copyWith(quantity: qty);
      _syncBasket();
    }
  }

  void removeFromBasket(String dealId) {
    _basket.removeWhere((i) => i.deal.id == dealId);
    _syncBasket();
  }

  void clearBasket() {
    _basket = [];
    _syncBasket();
  }

  // ─────────────────────────────────────────────────────────────
  // PURCHASE
  // ─────────────────────────────────────────────────────────────

  /// Creates a single order. Returns the new [Order] or null on failure.
  Future<Order?> purchase(
    FoodDeal deal,
    String paymentMethod,
    String paymentReference, {
    String fulfillmentType = 'pickup',
    String? deliveryAddress,
    double deliveryFee = 0.0,
  }) async {
    try {
      // 1. Check if order already exists (e.g. created by webhook)
      final existing = state.orders.where((o) => o.paymentReference == paymentReference);
      if (existing.isNotEmpty) return existing.first;

      final user = state.currentUser!;
      final order = await _supa.createOrder(
        dealId: deal.id,
        dealTitle: deal.title,
        businessId: deal.businessId,
        businessName: deal.businessName,
        customerId: user.id,
        customerName: user.name,
        price: deal.discountedPrice,
        originalPrice: deal.originalPrice,
        category: deal.category,
        paymentMethod: paymentMethod,
        paymentReference: paymentReference,
        fulfillmentType: fulfillmentType,
        deliveryAddress: deliveryAddress,
        deliveryFee: deliveryFee,
      );


      final savings = deal.originalPrice - deal.discountedPrice;
      final newCustomerStats = state.customerStats.addMeal(savings > 0 ? savings : 0, deal.discountedPrice);
      final newGlobalStats = state.globalStats.addMeal(savings > 0 ? savings : 0, deal.discountedPrice);
      // DreamPoints are granted by the database once the order is collected.
      final newPoints = state.customerDreamPoints;

      final updatedDeals = state.deals.map((d) {
        if (d.id == deal.id && d.quantityRemaining > 0) {
          return d.copyWith(quantityRemaining: d.quantityRemaining - 1);
        }
        return d;
      }).toList();

      final updatedUser = state.currentUser?.copyWith(dreamPoints: newPoints);

      state = state.copyWith(
        currentUser: updatedUser,
        orders: [order, ...state.orders],
        deals: updatedDeals,
        customerStats: newCustomerStats,
        globalStats: newGlobalStats,
        customerDreamPoints: newPoints,
      );

      removeFromBasket(deal.id);
      _updateCache();

      // Send Notifications (Background)
      _sendPurchaseNotifications(order, deal);

      return order;
    } catch (e) {
      debugPrint('Purchase error: $e');
      return null;
    }
  }

  Future<void> _sendPurchaseNotifications(Order order, FoodDeal deal) async {
    final notif = NotificationService();

    // 1. In-app and device push for customer
    if (state.currentUser != null) {
      await dispatchNotification(
        userId: state.currentUser!.id,
        title: 'Order Confirmed! 🛍️',
        body: "Your reservation for '${deal.title}' at ${deal.businessName} is confirmed. Collection code: ${order.collectionCode}",
        type: 'order',
        data: {'screen': 'track_order', 'orderId': order.id},
      );
    }

    // 2. Notify Customer via Email
    await notif.notifyCustomerOrderConfirmed(
      customerEmail: state.currentUser?.email ?? '',
      customerName: state.currentUser?.name ?? 'Hero',
      dealTitle: deal.title,
      businessName: deal.businessName,
      collectionCode: order.collectionCode,
      price: "GHS ${order.price.toStringAsFixed(2)}",
      paymentMethod: order.paymentMethod,
      orderId: order.id,
      pickupWindow: deal.pickupWindow,
    );

    // 3. Notify Merchant
    try {
      final merchantBusiness = state.businesses.firstWhere((b) => b.id == deal.businessId);

      if (merchantBusiness.ownerId.isNotEmpty) {
        await dispatchNotification(
          userId: merchantBusiness.ownerId,
          title: 'New Order Received! 🔔',
          body: "A new order for '${deal.title}' was placed. Total: GHS ${order.price.toStringAsFixed(2)}",
          type: 'order',
          data: {'screen': 'merchant_orders', 'orderId': order.id},
        );
      }

      // Try to find the merchant's email from the users list
      String merchantEmail = '';
      try {
        final merchantUser = state.users.firstWhere((u) => u.id == merchantBusiness.ownerId);
        merchantEmail = merchantUser.email;
      } catch (_) {
        // If not found in local state, fallback
      }

      await notif.notifyMerchantNewOrder(
        merchantFcmToken: '', // Backend handles via business_id
        merchantEmail: merchantEmail,
        merchantName: merchantBusiness.name,
        customerName: state.currentUser?.name ?? 'A Customer',
        dealTitle: deal.title,
        collectionCode: order.collectionCode,
        price: "GHS ${order.price.toStringAsFixed(2)}",
        paymentMethod: order.paymentMethod,
        orderId: order.id,
      );
    } catch (_) {}
  }

  /// Purchases every item in the current basket.
  Future<List<Order>> purchaseBasket(
      String paymentMethod, String paymentReference) async {
    final created = <Order>[];
    for (final item in List<BasketItem>.from(_basket)) {
      for (var i = 0; i < item.quantity; i++) {
        final order =
            await purchase(item.deal, paymentMethod, paymentReference);
        if (order != null) created.add(order);
      }
    }
    return created;
  }

  // ─────────────────────────────────────────────────────────────
  // CUSTOMER ACTIONS
  // ─────────────────────────────────────────────────────────────

  Future<void> toggleFavorite(String businessId) async {
    final before = Set<String>.from(state.favoriteBusinessIds);
    final updated = Set<String>.from(before);
    if (updated.contains(businessId)) {
      updated.remove(businessId);
    } else {
      updated.add(businessId);
    }
    // Optimistic update.
    state = state.copyWith(favoriteBusinessIds: updated);
    try {
      await _supa.toggleFavorite(_supa.currentUserId!, businessId);
      CacheManager().saveFavorites(state.favoriteBusinessIds);
    } catch (_) {
      // Rollback.
      state = state.copyWith(favoriteBusinessIds: before);
    }
  }

  Future<void> cancelOrder(String orderId) async {
    await _supa.updateOrderStatus(orderId, 'cancelled');
    final updated = state.orders.map((o) {
      if (o.id == orderId) return o.copyWith(status: 'cancelled');
      return o;
    }).toList();
    state = state.copyWith(orders: updated);
    CacheManager().saveOrders(state.orders);
  }

  Future<void> submitReview({
    required String orderId,
    required String businessId,
    required int rating,
    String? comment,
  }) async {
    await _supa.submitReview(
      orderId: orderId,
      businessId: businessId,
      rating: rating,
      comment: comment,
    );

    // Award DreamPoints for Review

    // Update local orders list to show it's now rated
    final updatedOrders = state.orders.map((o) {
      if (o.id == orderId) return o.copyWith(isRated: true);
      return o;
    }).toList();

    final newPoints = state.customerDreamPoints + 20;
    final updatedUser = state.currentUser?.copyWith(dreamPoints: newPoints);

    state = state.copyWith(
      orders: updatedOrders,
      customerDreamPoints: newPoints,
      currentUser: updatedUser,
    );
    CacheManager().saveOrders(state.orders);

    // We might want to re-fetch businesses to get the new average rating
    final businesses = await _supa.fetchBusinesses();
    state = state.copyWith(businesses: businesses);
    CacheManager().saveBusinesses(state.businesses);
  }

  Future<void> updatePayoutStatus(String orderId, String status) async {
    try {
      await _supa.updateOrderPayoutStatus(orderId, status);
    } catch (e) {
      debugPrint('Supabase payout update failed or offline, updating local ledger state: $e');
    }
    final updatedOrders = state.orders.map((o) {
      if (o.id == orderId) return o.copyWith(payoutStatus: status);
      return o;
    }).toList();
    state = state.copyWith(orders: updatedOrders);
    CacheManager().saveOrders(state.orders);
  }

  Future<void> createDispute({
    required String orderId,
    required String merchantId,
    required String issueDescription,
  }) async {
    await _supa.createDispute(
      orderId: orderId,
      merchantId: merchantId,
      issueDescription: issueDescription,
    );
    // Optionally re-fetch disputes if customer can see them (though currently mostly admin sees them)
  }

  // ─────────────────────────────────────────────────────────────
  // MERCHANT ACTIONS
  // ─────────────────────────────────────────────────────────────

  /// Loads every listing owned by the signed-in merchant, including paused and
  /// sold-out ones that the customer-facing [AppState.deals] list filters out.
  Future<void> loadMerchantDeals() async {
    final biz = getMerchantBusiness();
    if (biz == null) {
      state = state.copyWith(merchantDeals: [], clearMerchantDealsError: true);
      return;
    }
    state = state.copyWith(isLoadingMerchantDeals: true, clearMerchantDealsError: true);
    try {
      final deals = await _supa.fetchMerchantDeals(biz.id);
      state = state.copyWith(merchantDeals: deals, isLoadingMerchantDeals: false, clearMerchantDealsError: true);
    } catch (e) {
      state = state.copyWith(
        isLoadingMerchantDeals: false,
        merchantDealsError: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<void> addDeal({
    required String title,
    required String description,
    required String category,
    required double originalPrice,
    required double discountedPrice,
    required String pickupWindow,
    required int quantity,
    String imageUrl = '',
  }) async {
    final biz = getMerchantBusiness();
    if (biz == null) return;
    await _supa.createDeal(
      businessId: biz.id,
      businessName: biz.name,
      title: title,
      description: description,
      category: category,
      originalPrice: originalPrice,
      discountedPrice: discountedPrice,
      pickupWindow: pickupWindow,
      quantity: quantity,
      imageUrl: imageUrl,
    );
    final deals = await _supa.fetchDeals();
    state = state.copyWith(deals: deals);
    CacheManager().saveDeals(state.deals);
    await loadMerchantDeals();
    try {
      final newDeal = deals.firstWhere((d) => d.title == title);
      final discountPct = originalPrice > 0 ? (((originalPrice - discountedPrice) / originalPrice) * 100).round() : 0;
      await NotificationService().showLocalNotification(
        title: 'New Discount Product! 🏷️',
        body: '${biz.name} listed "$title" ($discountPct% off) for GHS ${discountedPrice.toStringAsFixed(2)}!',
        data: {'screen': 'deal_detail', 'dealId': newDeal.id},
      );
      if (state.currentUser != null) {
        await dispatchNotification(
          userId: state.currentUser!.id,
          title: 'Deal Listed Successfully! 🎉',
          body: '"$title" is now live and discoverable by food rescuers nearby.',
          type: 'deal',
          data: {'screen': 'deal_detail', 'dealId': newDeal.id},
        );
      }
    } catch (_) {}
  }

  Future<void> updateDeal({
    required String dealId,
    required String title,
    required String description,
    required String category,
    required double originalPrice,
    required double discountedPrice,
    required String pickupWindow,
    required int quantity,
    String? imageUrl,
  }) async {
    await _supa.updateDeal(
      dealId: dealId,
      title: title,
      description: description,
      category: category,
      originalPrice: originalPrice,
      discountedPrice: discountedPrice,
      pickupWindow: pickupWindow,
      quantity: quantity,
      imageUrl: imageUrl,
    );
    final deals = await _supa.fetchDeals();
    state = state.copyWith(deals: deals);
    CacheManager().saveDeals(state.deals);
    await loadMerchantDeals();
  }

  Future<void> deleteDeal(String dealId) async {
    await _supa.deleteDeal(dealId);
    final deals = await _supa.fetchDeals();
    state = state.copyWith(deals: deals);
    CacheManager().saveDeals(state.deals);
    await loadMerchantDeals();
  }

  Future<void> confirmCollection(String orderId) async {
    await updateMerchantOrderStatus(
      orderId: orderId,
      status: 'collected',
    );
  }

  Future<void> updateMerchantOrderStatus({
    required String orderId,
    required String status,
    String? fulfillmentType,
    String? courierName,
    String? courierPhone,
    String? trackingNotes,
  }) async {
    await _supa.updateOrderStatus(
      orderId,
      status,
      fulfillmentType: fulfillmentType,
      courierName: courierName,
      courierPhone: courierPhone,
      trackingNotes: trackingNotes,
    );

    final updated = state.orders.map((o) {
      if (o.id == orderId) {
        return o.copyWith(
          status: status,
          fulfillmentType: fulfillmentType ?? o.fulfillmentType,
          courierName: courierName ?? o.courierName,
          courierPhone: courierPhone ?? o.courierPhone,
          trackingNotes: trackingNotes ?? o.trackingNotes,
        );
      }
      return o;
    }).toList();

    state = state.copyWith(orders: updated);
    CacheManager().saveOrders(state.orders);

    // 1. Notify Customer
    try {
      final order = state.orders.firstWhere((o) => o.id == orderId);
      final notifTitle = status == 'ready'
          ? 'Your Food Rescue is Ready! 📦'
          : (status == 'out_for_delivery'
              ? 'Courier on the Way! 🛵'
              : (status == 'preparing'
                  ? 'Kitchen is Preparing Your Pack 🍳'
                  : (status == 'collected'
                      ? 'Order Collected! Enjoy Your Meal 🌿'
                      : (status == 'cancelled' || status == 'rejected'
                          ? 'Order Not Completed ⚠️'
                          : 'Order Status Update'))));
      final shortId = order.id.length > 8 ? order.id.shortId(8) : order.id;
      final notifBody =
          'Your pack "${order.dealTitle}" is now ${status.replaceAll('_', ' ')}. #$shortId · code ${order.collectionCode}.';

      await dispatchNotification(
        userId: order.customerId,
        title: notifTitle,
        body: notifBody,
        type: 'order',
        data: {
          'screen': 'track_order',
          'orderId': order.id,
        },
      );

      // Also send Order Status Update email to customer
      try {
        final custProfile = await _supa.fetchProfile(order.customerId);
        final custEmail = custProfile?.email.trim() ?? '';
        if (custEmail.isNotEmpty) {
          final statusLabel = status.replaceAll('_', ' ').toUpperCase();
          await NotificationService().sendEmail(
            to: custEmail,
            subject: '$notifTitle — ${order.dealTitle}',
            html: '''
<div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; max-width: 560px; margin: 0 auto; background: #ffffff; border-radius: 16px; border: 1px solid #e5e7eb; overflow: hidden;">
  <div style="background: #0F3D26; padding: 24px 28px; color: #ffffff;">
    <div style="font-size: 12px; font-weight: 800; letter-spacing: 1px; color: #B9F562; text-transform: uppercase;">SaverEats Order Update</div>
    <h2 style="margin: 8px 0 0; font-size: 22px;">$notifTitle</h2>
  </div>
  <div style="padding: 24px 28px; color: #1f2937; line-height: 1.6;">
    <p style="margin: 0 0 14px;">Hi ${order.customerName.isNotEmpty ? order.customerName : 'there'},</p>
    <p style="margin: 0 0 16px;">Your meal rescue <strong>${order.dealTitle}</strong> from <strong>${order.businessName}</strong> is now <strong>$statusLabel</strong>.</p>
    <div style="background: #f0fdf4; border: 1px solid #bbf7d0; border-radius: 12px; padding: 14px 16px; margin-bottom: 18px;">
      <div style="font-size: 12px; color: #166534; font-weight: 700;">COLLECTION CODE</div>
      <div style="font-size: 22px; font-weight: 900; color: #0F3D26; letter-spacing: 1px;">${order.collectionCode}</div>
    </div>
    <p style="margin: 0; font-size: 13px; color: #6b7280;">Need help? Reply to this email or call/WhatsApp 059 1953 409.</p>
  </div>
</div>
''',
          );
        }
      } catch (e) {
        debugPrint('Order status email failed: $e');
      }

      // 2. Notify Merchant so merchant alerts & bell icon are always up to date
      final business = state.businesses.cast<BusinessProfile?>().firstWhere(
            (b) => b?.id == order.businessId,
            orElse: () => _merchantBusiness,
          );
      final merchantOwnerId = business?.ownerId ?? (state.currentUser?.role == 'merchant' ? state.currentUser?.id : null);

      if (merchantOwnerId != null && merchantOwnerId.isNotEmpty) {
        final merchantNotifTitle = status == 'collected'
            ? 'Order Collected Successfully! ✅'
            : (status == 'ready'
                ? 'Order Marked Ready 📦'
                : (status == 'cancelled' || status == 'rejected'
                    ? 'Order Rejected / Cancelled ⚠️'
                    : 'Order Status Updated'));
        final merchantNotifBody =
            'Order #${order.collectionCode} (${order.dealTitle}) for ${order.customerName} marked as ${status.replaceAll('_', ' ')}.';

        await dispatchNotification(
          userId: merchantOwnerId,
          title: merchantNotifTitle,
          body: merchantNotifBody,
          type: 'order',
          data: {
            'screen': 'merchant_orders',
            'orderId': order.id,
          },
        );
      }
    } catch (_) {}
  }

  // ─────────────────────────────────────────────────────────────
  // CATEGORY MANAGEMENT (ADMIN ACTIONS)
  // ─────────────────────────────────────────────────────────────

  Future<void> addCategory({
    required String name,
    required String imageUrl,
    String? iconName,
  }) async {
    final newCat = CategoryItem(
      id: 'cat_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      imageUrl: imageUrl,
      iconName: iconName ?? 'restaurant_rounded',
    );
    final updated = [...state.categories, newCat];
    state = state.copyWith(categories: updated);
    await CacheManager().saveCategories(updated);
  }

  Future<void> updateCategory({
    required String id,
    required String name,
    required String imageUrl,
    String? iconName,
  }) async {
    final updated = state.categories.map((c) {
      if (c.id == id) {
        return CategoryItem(
          id: id,
          name: name,
          imageUrl: imageUrl,
          iconName: iconName ?? c.iconName,
        );
      }
      return c;
    }).toList();
    state = state.copyWith(categories: updated);
    await CacheManager().saveCategories(updated);
  }

  Future<void> deleteCategory(String id) async {
    final updated = state.categories.where((c) => c.id != id).toList();
    state = state.copyWith(categories: updated);
    await CacheManager().saveCategories(updated);
  }

  Future<void> broadcastAnnouncement({
    required String title,
    required String message,
    required String audience, // 'all', 'customers', 'merchants'
    bool sendPush = true,
    bool sendEmail = false,
  }) async {
    state = state.copyWith(isLoading: true);
    try {
      final notif = NotificationService();

      String topic = 'all_users';
      if (audience == 'customers') topic = 'all_customers';
      if (audience == 'merchants') topic = 'all_merchants';

      if (sendPush) {
        await notif.showLocalNotification(
          title: '📢 $title',
          body: message,
          data: {'screen': 'home'},
        );
        if (state.currentUser != null) {
          await dispatchNotification(
            userId: state.currentUser!.id,
            title: '📢 $title',
            body: message,
            type: 'broadcast',
            data: {'screen': 'home'},
          );
        }
        await notif.sendNotification({
          'topic': topic,
          'title': title,
          'body': message,
          'screen': 'home',
        }, type: 'broadcast');
      }

      if (sendEmail) {
        // Use Polished HTML for Broadcast
        final polishedHtml = EmailTemplates.base('''
          <h1>$title</h1>
          <p>$message</p>
          <p>Target Audience: ${audience.toUpperCase()}</p>
          <a href="https://savereats.com" class="button">Open SaverEats</a>
        ''');

        await _supa.sendGlobalEmail(
          subject: title,
          content: message, // Still send text version
          html: polishedHtml, // Pass HTML version
          audience: audience,
        );
      }

      // Save to History
      await _supa.createBroadcast(title: title, message: message, audience: audience);
      final updatedBroadcasts = await _supa.fetchBroadcasts();

      state = state.copyWith(isLoading: false, broadcasts: updatedBroadcasts);
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      rethrow;
    }
  }

  // ─── Notification Actions ──────────────────

  Future<void> dispatchNotification({
    required String userId,
    required String title,
    required String body,
    String type = 'general',
    Map<String, dynamic>? data,
  }) async {
    // 1. Show immediate heads-up banner on device if this user is current user
    if (state.currentUser?.id == userId) {
      await NotificationService().showLocalNotification(
        title: title,
        body: body,
        data: data,
      );
    }

    // 2. Persist to Supabase notifications table
    final screen = data?['screen'] as String?;
    final dataId = (data?['orderId'] ?? data?['dealId']) as String?;

    AppNotification? createdNotif;
    try {
      createdNotif = await _supa.createNotification(
        userId: userId,
        title: title,
        body: body,
        screen: screen,
        dataId: dataId,
      );
    } catch (_) {}

    // 3. Fallback to local in-memory notification if offline/errored
    createdNotif ??= AppNotification(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      userId: userId,
      title: title,
      body: body,
      screen: screen,
      dataId: dataId,
      isRead: false,
      createdAt: DateTime.now(),
    );

    // 4. Update in-memory state & cache immediately for current user
    if (state.currentUser?.id == userId) {
      final updatedList = [createdNotif, ...state.notifications];
      state = state.copyWith(notifications: updatedList);
      CacheManager().saveNotifications(updatedList);
    }
  }

  Future<void> markNotificationAsRead(String id) async {
    await _supa.markNotificationAsRead(id);
    final updated = state.notifications.map((n) {
      if (n.id == id) return n.copyWith(isRead: true);
      return n;
    }).toList();
    state = state.copyWith(notifications: updated);
    CacheManager().saveNotifications(updated);
  }

  Future<void> markAllNotificationsAsRead() async {
    final uid = _supa.currentUserId;
    if (uid == null) return;
    await _supa.markAllNotificationsAsRead(uid);
    final updated = state.notifications.map((n) => n.copyWith(isRead: true)).toList();
    state = state.copyWith(notifications: updated);
    CacheManager().saveNotifications(updated);
  }

  // ─────────────────────────────────────────────────────────────
  // ADMIN ACTIONS
  // ─────────────────────────────────────────────────────────────

  Future<void> setMerchantApproval(String businessId, bool approved) async {
    final biz = state.businesses.firstWhere((b) => b.id == businessId);
    await _supa.updateBusinessApproval(businessId, approved);

    // Audit Log
    await _supa.logAction(
      action: approved ? 'approve_merchant' : 'suspend_merchant',
      entityType: 'merchant',
      entityId: businessId,
      description: '${approved ? "Approved" : "Suspended"} merchant: ${biz.name}',
      metadata: {'name': biz.name},
    );

    if (approved) {
      // Send Polished Approval Email
      try {
        final biz = state.businesses.firstWhere((b) => b.id == businessId);
        final user = state.users.firstWhere((u) => u.id == biz.ownerId);
        await NotificationService().sendMerchantApprovalEmail(
          email: user.email,
          merchantName: biz.name,
        );
      } catch (_) {}
    }

    final updated = state.businesses.map((b) {
      if (b.id == businessId) return b.copyWith(isApproved: approved);
      return b;
    }).toList();
    state = state.copyWith(businesses: updated);
    CacheManager().saveBusinesses(state.businesses);
  }

  Future<void> updateBusinessBranding(String businessId, {String? logoUrl, String? coverUrl}) async {
    await _supa.updateBusinessBranding(businessId, logoUrl: logoUrl, coverUrl: coverUrl);
    final businesses = await _supa.fetchBusinesses();
    state = state.copyWith(businesses: businesses);

    if (_merchantBusiness?.id == businessId) {
       _merchantBusiness = businesses.firstWhere((b) => b.id == businessId);
    }

    CacheManager().saveBusinesses(state.businesses);
  }

  Future<void> updateBusinessProfile(
    String businessId, {
    String? name,
    String? description,
    String? category,
    String? location,
    String? phone,
    double? lat,
    double? lng,
    String? payoutProvider,
    String? payoutAccountName,
    String? payoutAccountNumber,
  }) async {
    await _supa.updateBusinessProfile(
      businessId,
      name: name,
      description: description,
      category: category,
      location: location,
      phone: phone,
      lat: lat,
      lng: lng,
      payoutProvider: payoutProvider,
      payoutAccountName: payoutAccountName,
      payoutAccountNumber: payoutAccountNumber,
    );
    final businesses = await _supa.fetchBusinesses();
    state = state.copyWith(businesses: businesses);

    if (_merchantBusiness?.id == businessId) {
       _merchantBusiness = businesses.firstWhere((b) => b.id == businessId);
    }

    CacheManager().saveBusinesses(state.businesses);
  }

  /// Drops the memoised merchant business so the next [getMerchantBusiness]
  /// call resolves against freshly fetched businesses.
  void resetMerchantBusiness() {
    _merchantBusiness = null;
  }

  /// Re-fetches the merchant's business row (e.g. right after registration).
  /// Returns the business, or null when none is owned by this account yet.
  Future<BusinessProfile?> refreshMerchantBusiness() async {
    if (!_supa.isAuthenticated) return null;
    final businesses = await _supa.fetchBusinesses();
    state = state.copyWith(businesses: businesses);
    CacheManager().saveBusinesses(businesses);
    resetMerchantBusiness();
    final biz = getMerchantBusiness();
    if (biz != null) await loadMerchantDeals();
    return biz;
  }

  /// Sends the customer a real pickup / status reminder notification.
  Future<void> sendOrderReminder(Order order) async {
    final ready = order.status == 'ready' || order.status == 'out_for_delivery';
    await dispatchNotification(
      userId: order.customerId,
      title: ready
          ? 'Ready for you from ${order.businessName} ⏰'
          : 'Update from ${order.businessName} 🍽️',
      body: ready
          ? 'Your order "${order.dealTitle}" is ready. Come grab it before the pickup window closes!'
          : 'Your order "${order.dealTitle}" is moving along. Tap to see the latest status.',
      type: 'order',
      data: {'screen': 'track_order', 'orderId': order.id},
    );
  }

  Future<Map<String, MerchantDocument>> fetchMerchantDocuments(String businessId) =>
      _supa.fetchMerchantDocuments(businessId);

  Future<void> saveMerchantDocument(
    String businessId, {
    required String docType,
    required String fileUrl,
    String referenceNumber = '',
  }) =>
      _supa.saveMerchantDocument(
        businessId,
        docType: docType,
        fileUrl: fileUrl,
        referenceNumber: referenceNumber,
      );

  Future<String?> toggleUserSuspension(String userId) async {
    try {
      final user = state.users.firstWhere((u) => u.id == userId);
      final newSuspended = !user.isSuspended;
      await _supa.toggleUserSuspension(userId, newSuspended);

      // Audit Log
      await _supa.logAction(
        action: newSuspended ? 'suspend_user' : 'activate_user',
        entityType: 'user',
        entityId: userId,
        description: '${newSuspended ? "Suspended" : "Activated"} ${user.role}: ${user.name}',
        metadata: {'name': user.name, 'role': user.role},
      );
      final updated = state.users.map((u) {
        if (u.id == userId) return u.copyWith(isSuspended: newSuspended);
        return u;
      }).toList();
      state = state.copyWith(users: updated);
      return null;
    } catch (e) {
      debugPrint('Error toggling user suspension: $e');
      return e.toString();
    }
  }

  Future<void> updateUserRole(String userId, String newRole) async {
    final user = state.users.firstWhere((u) => u.id == userId);
    final oldRole = user.role;
    await _supa.updateUserRole(userId, newRole);

    // Audit Log
    await _supa.logAction(
      action: 'update_role',
      entityType: 'user',
      entityId: userId,
      description: 'Changed role of ${user.name} from $oldRole to $newRole',
      metadata: {'name': user.name, 'old': oldRole, 'new': newRole},
    );

    final updated = state.users.map((u) {
      if (u.id == userId) return u.copyWith(role: newRole);
      return u;
    }).toList();
    state = state.copyWith(users: updated);
  }

  Future<void> resolveDispute(String disputeId) async {
    final ticket = state.disputes.firstWhere((d) => d.id == disputeId);
    await _supa.resolveDisputeById(disputeId);

    // Audit Log
    await _supa.logAction(
      action: 'resolve_dispute',
      entityType: 'dispute',
      entityId: disputeId,
      description: 'Resolved dispute for order: ${ticket.orderId}',
      metadata: {'customer': ticket.customerName, 'merchant': ticket.merchantName},
    );

    // Send Polished Resolution Email
    try {
      final ticket = state.disputes.firstWhere((d) => d.id == disputeId);
      final order = state.orders.firstWhere((o) => o.id == ticket.orderId);
      final customer = state.users.firstWhere((u) => u.id == order.customerId);

      await NotificationService().sendDisputeResolvedEmail(
        email: customer.email,
        ticketId: disputeId.shortId(8),
        resolution: "Your issue has been resolved. If a refund was requested, it is being processed.",
      );
    } catch (_) {}

    final updated = state.disputes.map((d) {
      if (d.id == disputeId) return d.copyWith(status: 'resolved');
      return d;
    }).toList();
    state = state.copyWith(disputes: updated);
    CacheManager().saveDisputes(state.disputes);
  }

  Future<void> setCommissionRate(double rate) async {
    final oldRate = _commissionRate;
    _commissionRate = rate.clamp(0.0, 1.0);
    await _supa.updateCommissionRate(_commissionRate);
    state = state.copyWith(
      commissionRate: _commissionRate,
      platformSettings: state.platformSettings.copyWith(commissionRate: _commissionRate),
    );

    // Audit Log
    await _supa.logAction(
      action: 'update_commission',
      entityType: 'setting',
      entityId: 'commission_rate',
      description: 'Updated system commission from ${(oldRate * 100).toInt()}% to ${(rate * 100).toInt()}%',
      metadata: {'old': oldRate, 'new': rate},
    );
  }

  Future<void> toggleMaintenanceMode(bool active) async {
    await _supa.updatePlatformSettings(maintenanceMode: active);
    state = state.copyWith(platformSettings: state.platformSettings.copyWith(maintenanceMode: active));

    await _supa.logAction(
      action: 'toggle_maintenance',
      entityType: 'setting',
      entityId: 'maintenance_mode',
      description: '${active ? "Enabled" : "Disabled"} global maintenance mode.',
    );
  }

  Future<void> updateMinAppVersion(String version) async {
    await _supa.updatePlatformSettings(minVersion: version);
    state = state.copyWith(platformSettings: state.platformSettings.copyWith(minAppVersion: version));

    await _supa.logAction(
      action: 'update_min_version',
      entityType: 'setting',
      entityId: 'min_app_version',
      description: 'Updated minimum required app version to $version.',
    );
  }

  Future<void> createVoucher({
    required String code,
    required double amount,
    required String type,
    required int limit,
    required String fundedBy,
    DateTime? expiry,
  }) async {
    await _supa.createVoucher(code: code, amount: amount, type: type, limit: limit, fundedBy: fundedBy, expiry: expiry);
    final vouchers = await _supa.fetchVouchers();
    state = state.copyWith(vouchers: vouchers);

    await _supa.logAction(
      action: 'create_voucher',
      entityType: 'voucher',
      entityId: code,
      description: 'Created new $type voucher: $code (GHS $amount)',
    );
  }

  Future<void> toggleVoucher(String id, bool active) async {
    await _supa.toggleVoucherStatus(id, active);
    final vouchers = state.vouchers.map((v) => v.id == id ? Voucher(id: v.id, code: v.code, discountAmount: v.discountAmount, discountType: v.discountType, expiresAt: v.expiresAt, usageLimit: v.usageLimit, usageCount: v.usageCount, isActive: active, fundedBy: v.fundedBy) : v).toList();
    state = state.copyWith(vouchers: vouchers);
  }

  // ---------------------------------------------------------------------------
  // SUPPORT TICKETS
  // ---------------------------------------------------------------------------

  Future<void> replyToTicket(String ticketId, String message, {bool isStaff = true}) async {
    await _supa.sendTicketReply(ticketId: ticketId, message: message, isStaff: isStaff);
    final updatedTickets = await _supa.fetchSupportTickets();
    state = state.copyWith(supportTickets: updatedTickets);
  }

  Future<void> resolveTicket(String ticketId) async {
    await _supa.updateTicketStatus(ticketId, 'resolved');
    final updatedTickets = await _supa.fetchSupportTickets();
    state = state.copyWith(supportTickets: updatedTickets);
  }

  Future<void> createSupportTicket({
    required String subject,
    required String message,
  }) async {
    await _supa.createSupportTicket(subject: subject, message: message);
    final updatedTickets = await _supa.fetchSupportTickets();
    state = state.copyWith(supportTickets: updatedTickets);
  }

  Future<String?> createStaffAccount({
    required String name,
    required String email,
    required String password,
    required List<String> privileges,
  }) async {
    try {
      final url = '${AppConfig.supabaseUrl}/auth/v1/signup';
      final response = await http.post(
        Uri.parse(url),
        headers: {
          'apikey': AppConfig.supabaseAnonKey,
          'Authorization': 'Bearer ${AppConfig.supabaseAnonKey}',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'email': email,
          'password': password,
          'data': {
            'name': name,
            'role': 'admin',
            'phone': 'PRIVS:${privileges.join(',')}',
          }
        }),
      );

      if (response.statusCode != 200 && response.statusCode != 201) {
        final err = jsonDecode(response.body);
        return err['msg'] ?? err['error_description'] ?? 'Registration failed.';
      }

      final users = await _supa.fetchAllUsers();
      state = state.copyWith(users: users);
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  void setThemeMode(ThemeMode mode) {
    // Dark mode permanently disabled
    state = state.copyWith(themeMode: ThemeMode.light);
  }

  Future<void> toggleDealStatus(String dealId, bool active) async {
    await _supa.updateDealStatus(dealId, active);
    final deals = await _supa.fetchDeals();
    state = state.copyWith(deals: deals);
    CacheManager().saveDeals(deals);
    await loadMerchantDeals();
  }

  /// Re-fetches the current user profile from Supabase and updates state.
  /// Useful after mutations like avatar upload.
  Future<void> refreshCurrentUser() async {
    if (!_supa.isAuthenticated) return;
    try {
      final profile = await _supa.getCurrentUserProfile();
      if (profile != null) {
        state = state.copyWith(currentUser: profile);
      }
    } catch (_) {}
  }

  Future<void> refreshOrders() async {
    if (!_supa.isAuthenticated) return;
    try {
      final user = state.currentUser;
      if (user == null) return;

      List<Order> orders = [];
      if (user.role == 'customer') {
        orders = await _supa.fetchCustomerOrders(_supa.currentUserId!);
      } else if (user.role == 'merchant') {
        final biz = getMerchantBusiness();
        if (biz != null) orders = await _supa.fetchMerchantOrders(biz.id);
      } else {
        orders = await _supa.fetchAllOrders();
      }

      state = state.copyWith(orders: orders);
      CacheManager().saveOrders(orders);
    } catch (_) {}
  }

  Future<void> adminRefresh() async {
    state = state.copyWith(isLoading: true);
    try {
      final results = await Future.wait([
        _supa.fetchAllUsers(),
        _supa.fetchBusinesses(),
        _supa.fetchAllOrders(),
        _supa.fetchDisputes(),
        _supa.fetchPlatformSettings(),
        _supa.fetchAuditLogs(),
        _supa.fetchVouchers(),
        _supa.fetchBroadcasts(),
        _supa.fetchSupportTickets(),
      ]);
      final settings = results[4] as PlatformSettings;
      _commissionRate = settings.commissionRate;
      state = state.copyWith(
        isLoading: false,
        users: results[0] as List<AppUser>,
        businesses: results[1] as List<BusinessProfile>,
        orders: results[2] as List<Order>,
        disputes: results[3] as List<DisputeTicket>,
        platformSettings: settings,
        commissionRate: _commissionRate,
        auditLogs: results[5] as List<AuditLog>,
        vouchers: results[6] as List<Voucher>,
        broadcasts: results[7] as List<BroadcastMessage>,
        supportTickets: results[8] as List<SupportTicket>,
      );
    } catch (_) {
      state = state.copyWith(isLoading: false);
    }
  }


  // ─── Referral / Rewards ───────────────────────

  /// Applies a referral code. Returns true on success.
  Future<bool> applyReferral(String code) async {
    final success = await _supa.applyReferralCode(code);
    if (success) {
      await _hydrate(); // Refresh profile to get new points/credit
      return true;
    }
    return false;
  }

  /// Redeems DreamPoints for a reward. Returns true if enough points.
  Future<bool> redeemReward(int pointsCost, String rewardName) async {
    final success = await _supa.redeemPoints(pointsCost);
    if (success) {
      await _hydrate(); // Refresh profile
      return true;
    }
    return false;
  }

  Future<RewardRedemption> redeemRewardVoucher({
    required int pointsCost,
    required String rewardName,
    required double discount,
  }) async {
    final res = await _supa.redeemRewardVoucher(pointsCost: pointsCost, rewardName: rewardName, discount: discount);
    if (res.status == 'issued') await _hydrate();
    return res;
  }

  Future<VoucherCheck> validateVoucher(String code) => _supa.validateVoucher(code);

  Future<void> consumeVoucher(String code) => _supa.consumeVoucher(code);

  void startBackgroundRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (timer) async {
      await performBackgroundRefresh();
    });
  }

  void stopBackgroundRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
  }

  Future<void> performBackgroundRefresh() async {
    if (!_supa.isAuthenticated) {
      stopBackgroundRefresh();
      return;
    }

    final user = state.currentUser;
    if (user == null) return;

    try {
      final profile = await _supa.getCurrentUserProfile();
      if (profile != null && profile.isSuspended) {
        const suspendedMsg = 'Your account has been suspended by administration. Please contact support.';
        await signOut(errorMessage: suspendedMsg);
        return;
      }

      final updatedBusinesses = await _supa.fetchBusinesses();
      if (updatedBusinesses.isNotEmpty) {
        state = state.copyWith(businesses: updatedBusinesses);
        CacheManager().saveBusinesses(updatedBusinesses);
      }

      if (user.role == 'customer') {
        final profile = await _supa.getCurrentUserProfile();
        if (profile != null) {
          state = state.copyWith(
            currentUser: profile,
            customerDreamPoints: profile.dreamPoints,
            customerReferralCredit: profile.referralCredit,
          );
        }
      } else if (user.role == 'merchant') {
        final updatedBiz = await _supa.fetchMerchantBusiness(_supa.currentUserId!);
        if (updatedBiz != null) {
          _merchantBusiness = updatedBiz;
        }
      } else if (user.role == 'admin' || user.role == 'super_admin') {
        final results = await Future.wait([
          _supa.fetchAllUsers(),
          _supa.fetchAllOrders(),
          _supa.fetchDisputes(),
          _supa.fetchPlatformSettings(),
          _supa.fetchAuditLogs(),
          _supa.fetchVouchers(),
          _supa.fetchBroadcasts(),
          _supa.fetchSupportTickets(),
        ]);
        
        final settings = results[3] as PlatformSettings;
        _commissionRate = settings.commissionRate;
        
        state = state.copyWith(
          users: results[0] as List<AppUser>,
          orders: results[1] as List<Order>,
          disputes: results[2] as List<DisputeTicket>,
          platformSettings: settings,
          commissionRate: _commissionRate,
          auditLogs: results[4] as List<AuditLog>,
          vouchers: results[5] as List<Voucher>,
          broadcasts: results[6] as List<BroadcastMessage>,
          supportTickets: results[7] as List<SupportTicket>,
        );
      }
    } catch (_) {
      // Suppress background errors
    }
  }

  // ── RIDER FLEET METHODS ───────────────────────────────────────────────

  /// Toggle rider online/offline status and update GPS
  Future<void> setRiderOnline(bool isOnline, {double lat = 5.6037, double lng = -0.1870}) async {
    final current = state.currentUser;
    if (current == null) return;
    final updated = current.copyWith(
      isOnline: isOnline,
      currentLat: lat,
      currentLng: lng,
    );
    state = state.copyWith(currentUser: updated);
    await _supa.riderUpdateLocation(lat: lat, lng: lng, isOnline: isOnline);
  }

  /// Rider claims a delivery
  Future<void> riderAcceptDelivery(String orderId) async {
    await _supa.riderAcceptDelivery(orderId);
    final current = state.currentUser;
    final updatedOrders = state.orders.map((o) {
      if (o.id == orderId) {
        return o.copyWith(
          courierId: current?.id,
          courierName: current?.name ?? 'Assigned Courier',
          courierPhone: current?.phone ?? '',
          courierVehicle: current?.vehicleType ?? 'Motorbike',
          deliveryStatus: 'assigned',
        );
      }
      return o;
    }).toList();
    state = state.copyWith(orders: updatedOrders);
  }

  /// Rider updates delivery progress (picked_up, in_transit, delivered, failed)
  Future<void> riderUpdateDeliveryStatus({
    required String orderId,
    required String status,
    String pin = '',
    String proofUrl = '',
    String reason = '',
  }) async {
    await _supa.riderUpdateDeliveryStatus(
      orderId: orderId,
      status: status,
      pin: pin,
      proofUrl: proofUrl,
      reason: reason,
    );
    final updatedOrders = state.orders.map((o) {
      if (o.id == orderId) {
        return o.copyWith(
          deliveryStatus: status,
          status: status == 'delivered' ? 'collected' : (status == 'failed' ? 'cancelled' : o.status),
          deliveryProofUrl: proofUrl.isNotEmpty ? proofUrl : o.deliveryProofUrl,
          deliveryFailureReason: reason.isNotEmpty ? reason : o.deliveryFailureReason,
        );
      }
      return o;
    }).toList();
    state = state.copyWith(orders: updatedOrders);
  }

  // ── ADMIN FLEET & ROLE METHODS ──────────────────────────────────────────

  /// Admin manually dispatches a rider to an order
  Future<void> adminAssignRider({
    required String orderId,
    required AppUser rider,
  }) async {
    await _supa.adminAssignRider(orderId: orderId, rider: rider);
    final updatedOrders = state.orders.map((o) {
      if (o.id == orderId) {
        return o.copyWith(
          courierId: rider.id,
          courierName: rider.name,
          courierPhone: rider.phone,
          courierVehicle: rider.vehicleType,
          deliveryStatus: 'assigned',
        );
      }
      return o;
    }).toList();
    state = state.copyWith(orders: updatedOrders);
  }

  /// Admin alters a user's role (customer, merchant, rider, admin, super_admin)
  Future<void> adminUpdateUserRole(String targetUserId, String newRole) async {
    await _supa.adminUpdateUserRole(targetUserId: targetUserId, newRole: newRole);
    final updatedUsers = state.users.map((u) {
      if (u.id == targetUserId) {
        return u.copyWith(role: newRole);
      }
      return u;
    }).toList();
    state = state.copyWith(users: updatedUsers);
  }

  /// Admin approves or rejects a rider
  Future<void> adminApproveRider(String riderId, bool isApproved) async {
    await _supa.adminApproveRider(riderId: riderId, isApproved: isApproved);
    final updatedUsers = state.users.map((u) {
      if (u.id == riderId) {
        return u.copyWith(isApproved: isApproved);
      }
      return u;
    }).toList();
    state = state.copyWith(users: updatedUsers);
  }

  /// Admin marks an order as refunded
  Future<void> adminProcessOrderRefund(String orderId, {String reason = 'Admin approved refund'}) async {
    await _supa.adminProcessOrderRefund(orderId: orderId, reason: reason);
    final updatedOrders = state.orders.map((o) {
      if (o.id == orderId) {
        return o.copyWith(
          isRefunded: true,
          refundReason: reason,
          status: 'cancelled',
        );
      }
      return o;
    }).toList();
    state = state.copyWith(orders: updatedOrders);
  }

  Future<bool> deleteAccount() async {
    state = state.copyWith(isLoading: true);
    final success = await _supa.deleteUserAccount();
    if (success) {
      await BiometricService.setBiometricEnabled(false);
      await BiometricService.clearSavedCredentials();
    }
    state = state.copyWith(isLoading: false);
    return success;
  }
}


// ─────────────────────────────────────────────────────────────────────────────
// Provider
// ─────────────────────────────────────────────────────────────────────────────

final appStateProvider = NotifierProvider<AppStateManager, AppState>(() {
  return AppStateManager();
});

class CustomerTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  @override
  set state(int value) => super.state = value;
}

final customerTabProvider = NotifierProvider<CustomerTabNotifier, int>(() {
  return CustomerTabNotifier();
});
