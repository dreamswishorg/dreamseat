import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cancellable_tile_provider/flutter_map_cancellable_tile_provider.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../core/theme.dart';
import '../../core/ds_kit.dart';
import '../../models/models.dart';
import '../../providers/app_state.dart';
import '../../services/location_service.dart';
import '../auth/welcome_screen.dart';
import '../common/help_support_screen.dart';
import '../common/legal_screens.dart';
import '../common/notification_screen.dart';
import '../customer/avatar_picker.dart';
import '../customer/customer_settings_screen.dart';
import '../customer/privacy_security_screen.dart';
import 'rider_delivery_screen.dart';
import 'rider_pending_screen.dart';

class RiderDashboardScreen extends ConsumerStatefulWidget {
  const RiderDashboardScreen({super.key});

  @override
  ConsumerState<RiderDashboardScreen> createState() => _RiderDashboardScreenState();
}

class _RiderDashboardScreenState extends ConsumerState<RiderDashboardScreen> {
  static final LatLng _kAccra = LatLng(5.6037, -0.1870);

  final MapController _mapController = MapController();
  int _selectedNav = 0; // 0: Drive (Map), 1: Trips, 2: Earnings, 3: Account
  int _tripsFilter = 0; // 0: Available, 1: Active
  bool _isTogglingOnline = false;
  bool _isRefreshing = false;
  bool _isUploadingAvatar = false;
  Uint8List? _localAvatarBytes;
  LatLng _riderLocation = _kAccra;
  bool _hasLiveGpsFix = false;
  StreamSubscription<Position>? _positionSub;
  DateTime? _lastLocationSyncAt;

  @override
  void initState() {
    super.initState();
    _initLocationAndTracking();
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    super.dispose();
  }

  Future<void> _initLocationAndTracking() async {
    final user = ref.read(appStateProvider).currentUser;
    if (user?.isOnline == true) {
      // Already online from previous session — verify GPS and resume live stream
      final res = await LocationService().getPositionWithStatus();
      if (!mounted) return;
      if (res.status == 'success' && res.position != null) {
        final pos = res.position!;
        final next = LatLng(pos.latitude, pos.longitude);
        setState(() {
          _riderLocation = next;
          _hasLiveGpsFix = true;
        });
        if (_selectedNav == 0) {
          _mapController.move(next, 14.8);
        }
        await ref.read(appStateProvider.notifier).setRiderOnline(true, lat: pos.latitude, lng: pos.longitude);
        _startLiveTracking();
      } else {
        // Location revoked while closed — take rider offline safely
        await ref.read(appStateProvider.notifier).setRiderOnline(false);
      }
    } else {
      await _locateRider();
    }
  }

  Future<void> _locateRider() async {
    try {
      final pos = await LocationService().getCurrentPosition();
      if (pos != null && mounted) {
        final next = LatLng(pos.latitude, pos.longitude);
        setState(() {
          _riderLocation = next;
          _hasLiveGpsFix = true;
        });
        if (_selectedNav == 0) {
          _mapController.move(next, 14.5);
        }
      }
    } catch (_) {}
  }

  void _startLiveTracking() {
    _positionSub?.cancel();
    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 15, // emit whenever rider moves >= 15 meters
      ),
    ).listen((pos) {
      if (!mounted) return;
      final next = LatLng(pos.latitude, pos.longitude);
      setState(() {
        _riderLocation = next;
        _hasLiveGpsFix = true;
      });
      if (_selectedNav == 0) {
        try {
          _mapController.move(next, _mapController.camera.zoom);
        } catch (_) {}
      }
      // Throttle live Supabase GPS updates to at most once every 8 seconds
      final now = DateTime.now();
      if (_lastLocationSyncAt == null || now.difference(_lastLocationSyncAt!).inSeconds >= 8) {
        _lastLocationSyncAt = now;
        ref.read(appStateProvider.notifier).setRiderOnline(
              true,
              lat: pos.latitude,
              lng: pos.longitude,
            );
      }
    }, onError: (_) {});
  }

  void _stopLiveTracking() {
    _positionSub?.cancel();
    _positionSub = null;
  }

  Future<void> _showLocationRequiredDialog(String status) async {
    if (!mounted) return;
    final isGpsOff = status == 'gps_disabled';
    final isDeniedForever = status == 'permission_denied_forever';

    final title = isGpsOff ? 'Turn On Device GPS' : 'Live Location Required';
    final body = isGpsOff
        ? 'Please turn on your phone\'s Location / GPS services before going online so SaverEats can dispatch nearby meals and track deliveries live.'
        : isDeniedForever
            ? 'Location permission is blocked in your phone settings. Enable Location access for SaverEats to go online and receive delivery dispatches.'
            : 'SaverEats needs your live GPS location while you\'re online so we can assign nearby pickups and show live delivery tracking.';

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        icon: const Icon(Icons.location_on_rounded, color: AppTheme.primaryGreen, size: 42),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        content: Text(body, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5, height: 1.45, color: AppTheme.charcoal)),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Not Now'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              if (isGpsOff) {
                await Geolocator.openLocationSettings();
              } else if (isDeniedForever) {
                await Geolocator.openAppSettings();
              } else {
                await _toggleOnline(true);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.deepGreen,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(
              isGpsOff
                  ? 'Open GPS Settings'
                  : (isDeniedForever ? 'Open App Settings' : 'Allow Location'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _refreshAll() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    try {
      await ref.read(appStateProvider.notifier).refreshOrders();
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  Future<void> _toggleOnline(bool value) async {
    if (_isTogglingOnline) return;
    setState(() => _isTogglingOnline = true);
    try {
      if (value) {
        // Gate: Require live GPS permission & coordinates before going online
        final locResult = await LocationService().getPositionWithStatus();
        if (!mounted) return;
        if (locResult.status != 'success' || locResult.position == null) {
          await _showLocationRequiredDialog(locResult.status);
          return;
        }
        final pos = locResult.position!;
        final next = LatLng(pos.latitude, pos.longitude);
        setState(() {
          _riderLocation = next;
          _hasLiveGpsFix = true;
        });
        if (_selectedNav == 0) {
          _mapController.move(next, 14.8);
        }
        await ref.read(appStateProvider.notifier).setRiderOnline(
              true,
              lat: pos.latitude,
              lng: pos.longitude,
            );
        _lastLocationSyncAt = DateTime.now();
        _startLiveTracking();
        await ref.read(appStateProvider.notifier).refreshOrders();
      } else {
        _stopLiveTracking();
        await ref.read(appStateProvider.notifier).setRiderOnline(false);
      }
    } finally {
      if (mounted) setState(() => _isTogglingOnline = false);
    }
  }

  Future<void> _acceptOrder(BuildContext ctx, Order order) async {
    await ref.read(appStateProvider.notifier).riderAcceptDelivery(order.id);
    if (!ctx.mounted) return;
    ScaffoldMessenger.of(ctx).showSnackBar(
      const SnackBar(
        content: Text('Delivery accepted! Opening trip navigation...'),
        backgroundColor: AppTheme.primaryGreen,
      ),
    );
    Navigator.push(
      ctx,
      MaterialPageRoute(builder: (_) => RiderDeliveryScreen(order: order)),
    );
  }

  Future<void> _signOut() async {
    await ref.read(appStateProvider.notifier).signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Courier Account?', style: TextStyle(fontWeight: FontWeight.w900)),
        content: const Text(
          'This permanently deletes your SaverEats courier profile and account data. This action cannot be undone.',
          style: TextStyle(fontSize: 13.5, height: 1.45),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed, foregroundColor: Colors.white),
            child: const Text('Delete Forever', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await ref.read(appStateProvider.notifier).deleteAccount();
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
        (route) => false,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not delete account. Please contact support.'), backgroundColor: AppTheme.errorRed),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(appStateProvider.select((s) => s.currentUser));
    final orders = ref.watch(appStateProvider.select((s) => s.orders));
    final businesses = ref.watch(appStateProvider.select((s) => s.businesses));

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (!user.isApproved) {
      return const RiderPendingScreen();
    }

    final isOnline = user.isOnline;

    final availableOrders = orders
        .where((o) =>
            o.fulfillmentType == 'delivery' &&
            (o.courierId == null || o.courierId!.isEmpty) &&
            (o.status == 'reserved' || o.status == 'preparing' || o.status == 'ready'))
        .toList();

    final myActiveDeliveries = orders
        .where((o) =>
            o.courierId == user.id &&
            o.status != 'collected' &&
            o.status != 'cancelled' &&
            o.deliveryStatus != 'delivered' &&
            o.deliveryStatus != 'failed')
        .toList();

    final completedDeliveries = orders
        .where((o) =>
            o.courierId == user.id &&
            (o.deliveryStatus == 'delivered' || o.status == 'collected'))
        .toList();

    final totalEarnings = completedDeliveries.fold<double>(
      0.0,
      (sum, o) => sum + (o.deliveryFee > 0 ? o.deliveryFee : 12.0),
    );

    final pages = [
      _buildDriveMapTab(
        user: user,
        isOnline: isOnline,
        businesses: businesses,
        availableOrders: availableOrders,
        activeDeliveries: myActiveDeliveries,
        totalEarnings: totalEarnings,
      ),
      _buildTripsTab(
        isOnline: isOnline,
        availableOrders: availableOrders,
        activeDeliveries: myActiveDeliveries,
      ),
      _buildEarningsTab(
        user: user,
        completedDeliveries: completedDeliveries,
        totalEarnings: totalEarnings,
      ),
      _buildAccountTab(
        user: user,
        completedCount: completedDeliveries.length,
        totalEarnings: totalEarnings,
      ),
    ];

    return Scaffold(
      backgroundColor: AppTheme.cream,
      body: IndexedStack(index: _selectedNav, children: pages),
      bottomNavigationBar: _buildFloatingBottomNav(
        activeBadge: myActiveDeliveries.length + (isOnline ? availableOrders.length : 0),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // TAB 0: UBER DRIVER / BOLT COURIER MAP-FIRST HOME
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildDriveMapTab({
    required AppUser user,
    required bool isOnline,
    required List<BusinessProfile> businesses,
    required List<Order> availableOrders,
    required List<Order> activeDeliveries,
    required double totalEarnings,
  }) {
    final topPad = MediaQuery.paddingOf(context).top;

    return Stack(
      children: [
        // 1. Full-screen live map
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _riderLocation,
            initialZoom: 13.6,
            maxZoom: 18,
            minZoom: 10,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://mt{s}.google.com/vt/lyrs=m&x={x}&y={y}&z={z}',
              subdomains: const ['0', '1', '2', '3'],
              userAgentPackageName: 'com.savereats.app',
              tileProvider: CancellableNetworkTileProvider(),
            ),
            MarkerLayer(
              markers: [
                // Partner pickup hotspots
                for (final biz in businesses.take(15))
                  Marker(
                    point: LatLng(biz.latitude, biz.longitude),
                    width: 38,
                    height: 38,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppTheme.deepGreen,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 6, offset: const Offset(0, 2)),
                        ],
                      ),
                      child: const Icon(Icons.storefront_rounded, color: AppTheme.limeAccent, size: 17),
                    ),
                  ),
                // Rider live position puck
                Marker(
                  point: _riderLocation,
                  width: 52,
                  height: 52,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (isOnline)
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppTheme.primaryGreen.withValues(alpha: 0.22),
                          ),
                        ),
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: isOnline ? AppTheme.primaryGreen : AppTheme.charcoal,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 8),
                          ],
                        ),
                        child: const Icon(Icons.navigation_rounded, color: Colors.white, size: 15),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),

        // 2. Floating Top HUD (Status Pill • Earnings Pill • Action Buttons)
        Positioned(
          top: topPad + 12,
          left: 16,
          right: 16,
          child: Row(
            children: [
              // Status pill
              GestureDetector(
                onTap: () => _toggleOnline(!isOnline),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 12, offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isOnline ? AppTheme.primaryGreen : AppTheme.mutedGrey,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        isOnline ? 'Online' : 'Offline',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: isOnline ? AppTheme.deepGreen : AppTheme.charcoal,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),

              // Iconic Uber-style center earnings pill
              GestureDetector(
                onTap: () => setState(() => _selectedNav = 2),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppTheme.deepGreen,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 14, offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'GH₵ ',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.limeAccent),
                      ),
                      Text(
                        AppTheme.formatPrice(totalEarnings),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -0.3),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),

              // Floating refresh button
              _mapCircleButton(
                icon: _isRefreshing ? Icons.hourglass_top_rounded : Icons.refresh_rounded,
                onTap: _refreshAll,
              ),
            ],
          ),
        ),

        // 3. Floating recenter map button (above bottom card)
        Positioned(
          right: 16,
          bottom: isOnline && (availableOrders.isNotEmpty || activeDeliveries.isNotEmpty) ? 286 : 196,
          child: _mapCircleButton(
            icon: Icons.my_location_rounded,
            onTap: () {
              _mapController.move(_riderLocation, 14.2);
              _locateRider();
            },
          ),
        ),

        // 4. Floating Bottom Courier Sheet (Go Online / Live Dispatches / Active Trip)
        Positioned(
          left: 14,
          right: 14,
          bottom: 14,
          child: _buildMapBottomSheet(
            user: user,
            isOnline: isOnline,
            availableOrders: availableOrders,
            activeDeliveries: activeDeliveries,
          ),
        ),
      ],
    );
  }

  Widget _mapCircleButton({required IconData icon, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 10, offset: const Offset(0, 3)),
          ],
        ),
        child: Icon(icon, size: 20, color: AppTheme.charcoal),
      ),
    );
  }

  Widget _buildMapBottomSheet({
    required AppUser user,
    required bool isOnline,
    required List<Order> availableOrders,
    required List<Order> activeDeliveries,
  }) {
    // Priority 1: Active delivery in progress
    if (activeDeliveries.isNotEmpty) {
      final active = activeDeliveries.first;
      final fee = active.deliveryFee > 0 ? active.deliveryFee : 12.0;
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 24, offset: const Offset(0, 8)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppTheme.lightGreenBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.bolt_rounded, size: 14, color: AppTheme.primaryGreen),
                      const SizedBox(width: 4),
                      Text(
                        'ACTIVE TRIP • ${active.deliveryStatus.toUpperCase()}',
                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: AppTheme.deepGreen, letterSpacing: 0.4),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Text(
                  '+GH₵ ${AppTheme.formatPrice(fee)}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppTheme.primaryGreen),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _routeTimeline(
              pickupTitle: active.businessName,
              pickupSub: active.dealTitle,
              dropoffTitle: active.customerName,
              dropoffSub: active.deliveryAddress ?? 'Accra, Ghana',
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => RiderDeliveryScreen(order: active)),
                  );
                },
                icon: const Icon(Icons.navigation_rounded, size: 19),
                label: const Text('Resume Trip Navigation', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.deepGreen,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Priority 2: Offline — Iconic GO ONLINE sheet
    if (!isOnline) {
      return Container(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 24, offset: const Offset(0, 8)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: AppTheme.hairline, borderRadius: BorderRadius.circular(99)),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppTheme.lightGrey,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.two_wheeler_rounded, color: AppTheme.charcoal, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "You're offline",
                        style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900, color: AppTheme.charcoal),
                      ),
                      Text(
                        '${user.vehicleType} • Tap below to start receiving deliveries',
                        style: const TextStyle(fontSize: 12.5, color: AppTheme.mutedGrey, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 54,
              child: ElevatedButton(
                onPressed: _isTogglingOnline ? null : () => _toggleOnline(true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.deepGreen,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: _isTogglingOnline
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.power_settings_new_rounded, color: AppTheme.limeAccent, size: 22),
                          SizedBox(width: 10),
                          Text('GO ONLINE', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.8)),
                        ],
                      ),
              ),
            ),
          ],
        ),
      );
    }

    // Priority 3: Online with Available Dispatch Offer
    if (availableOrders.isNotEmpty) {
      final offer = availableOrders.first;
      final fee = offer.deliveryFee > 0 ? offer.deliveryFee : 12.0;
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 24, offset: const Offset(0, 8)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    availableOrders.length == 1
                        ? 'NEW DELIVERY REQUEST'
                        : '${availableOrders.length} REQUESTS NEARBY',
                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Color(0xFF92400E), letterSpacing: 0.5),
                  ),
                ),
                const Spacer(),
                Text(
                  '+GH₵ ${AppTheme.formatPrice(fee)}',
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AppTheme.primaryGreen),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _routeTimeline(
              pickupTitle: offer.businessName,
              pickupSub: offer.dealTitle,
              dropoffTitle: offer.customerName,
              dropoffSub: offer.deliveryAddress ?? 'Accra, Ghana',
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                if (availableOrders.length > 1) ...[
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 50,
                      child: OutlinedButton(
                        onPressed: () => setState(() {
                          _selectedNav = 1;
                          _tripsFilter = 0;
                        }),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.charcoal,
                          side: const BorderSide(color: AppTheme.hairline),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        child: Text('All (${availableOrders.length})', style: const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  flex: 4,
                  child: SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () => _acceptOrder(context, offer),
                      icon: const Icon(Icons.check_rounded, size: 20),
                      label: const Text('Accept Delivery', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryGreen,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    // Priority 4: Online & Searching Radar Sheet
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 24, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(color: AppTheme.hairline, borderRadius: BorderRadius.circular(99)),
          ),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppTheme.lightGreenBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.radar_rounded, color: AppTheme.primaryGreen, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "You're online",
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppTheme.deepGreen),
                    ),
                    Text(
                      _hasLiveGpsFix
                          ? 'Live GPS active • Finding nearby requests…'
                          : 'Finding nearby delivery requests…',
                      style: const TextStyle(fontSize: 12.5, color: AppTheme.mutedGrey, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: _isTogglingOnline ? null : () => _toggleOnline(false),
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.errorRed,
                  backgroundColor: const Color(0xFFFEF2F2),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                ),
                child: const Text('Go Offline', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // TAB 1: TRIPS (AVAILABLE & ACTIVE DISPATCH QUEUE)
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildTripsTab({
    required bool isOnline,
    required List<Order> availableOrders,
    required List<Order> activeDeliveries,
  }) {
    final showingAvailable = _tripsFilter == 0;
    final list = showingAvailable ? availableOrders : activeDeliveries;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Row(
              children: [
                const Text('Deliveries', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppTheme.charcoal, letterSpacing: -0.6)),
                const Spacer(),
                IconButton(
                  onPressed: _refreshAll,
                  icon: const Icon(Icons.refresh_rounded, color: AppTheme.charcoal),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: DsSegmented(
              labels: ['Available (${availableOrders.length})', 'Active (${activeDeliveries.length})'],
              selected: _tripsFilter,
              onChanged: (i) => setState(() => _tripsFilter = i),
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refreshAll,
              color: AppTheme.primaryGreen,
              child: showingAvailable && !isOnline
                  ? ListView(
                      padding: const EdgeInsets.all(28),
                      children: [
                        const SizedBox(height: 60),
                        const Icon(Icons.cloud_off_rounded, size: 52, color: AppTheme.mutedGrey),
                        const SizedBox(height: 14),
                        const Text("You're currently offline", textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 6),
                        const Text(
                          'Go online to receive and accept delivery dispatches near you.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppTheme.mutedGrey, fontSize: 13.5),
                        ),
                        const SizedBox(height: 20),
                        Center(
                          child: SizedBox(
                            height: 48,
                            child: ElevatedButton(
                              onPressed: () => _toggleOnline(true),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.deepGreen,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 28),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              child: const Text('GO ONLINE', style: TextStyle(fontWeight: FontWeight.w900)),
                            ),
                          ),
                        ),
                      ],
                    )
                  : list.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(32),
                          children: [
                            const SizedBox(height: 70),
                            Center(
                              child: Container(
                                width: 68,
                                height: 68,
                                decoration: const BoxDecoration(color: AppTheme.lightGreenBg, shape: BoxShape.circle),
                                child: Icon(
                                  showingAvailable ? Icons.two_wheeler_rounded : Icons.navigation_rounded,
                                  size: 32,
                                  color: AppTheme.primaryGreen,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              showingAvailable ? 'No unassigned deliveries right now' : 'No active trips right now',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: AppTheme.charcoal),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              showingAvailable
                                  ? 'Pull down to refresh — new requests appear here automatically.'
                                  : 'Accept a delivery request to start your next trip.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppTheme.mutedGrey, fontSize: 13),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                          itemCount: list.length,
                          itemBuilder: (ctx, i) {
                            final order = list[i];
                            final fee = order.deliveryFee > 0 ? order.deliveryFee : 12.0;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 14),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: showingAvailable ? AppTheme.hairline : AppTheme.primaryGreen.withValues(alpha: 0.4),
                                  width: showingAvailable ? 1 : 1.5,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: showingAvailable ? const Color(0xFFEFF6FF) : AppTheme.lightGreenBg,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          showingAvailable
                                              ? 'TRIP #${order.id.shortId(6).toUpperCase()}'
                                              : order.deliveryStatus.toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w900,
                                            color: showingAvailable ? const Color(0xFF2563EB) : AppTheme.deepGreen,
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        '+GH₵ ${AppTheme.formatPrice(fee)}',
                                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppTheme.primaryGreen),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  _routeTimeline(
                                    pickupTitle: order.businessName,
                                    pickupSub: order.dealTitle,
                                    dropoffTitle: order.customerName,
                                    dropoffSub: order.deliveryAddress ?? 'Accra, Ghana',
                                  ),
                                  const SizedBox(height: 14),
                                  SizedBox(
                                    height: 46,
                                    child: ElevatedButton.icon(
                                      onPressed: () {
                                        if (showingAvailable) {
                                          _acceptOrder(ctx, order);
                                        } else {
                                          Navigator.push(
                                            ctx,
                                            MaterialPageRoute(builder: (_) => RiderDeliveryScreen(order: order)),
                                          );
                                        }
                                      },
                                      icon: Icon(showingAvailable ? Icons.check_rounded : Icons.navigation_rounded, size: 18),
                                      label: Text(
                                        showingAvailable ? 'Accept Delivery' : 'Open Trip Navigation',
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: showingAvailable ? AppTheme.primaryGreen : AppTheme.deepGreen,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // TAB 2: EARNINGS & PAYOUT WALLET
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildEarningsTab({
    required AppUser user,
    required List<Order> completedDeliveries,
    required double totalEarnings,
  }) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          const Text('Earnings', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppTheme.charcoal, letterSpacing: -0.6)),
          const SizedBox(height: 16),

          // Hero dark-green wallet card
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: AppTheme.heroGradient,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TOTAL COURIER EARNINGS',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.mintGreen, letterSpacing: 1),
                ),
                const SizedBox(height: 6),
                Text(
                  'GH₵ ${AppTheme.formatPrice(totalEarnings)}',
                  style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -1),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    _walletStat('Trips Done', '${completedDeliveries.length}'),
                    const SizedBox(width: 24),
                    _walletStat('Rating', '${user.rating.toStringAsFixed(1)} ★'),
                    const SizedBox(width: 24),
                    _walletStat('Vehicle', user.vehicleType),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // MoMo payout info banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.lightGreenBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.mintGreen),
            ),
            child: const Row(
              children: [
                Icon(Icons.account_balance_wallet_outlined, color: AppTheme.primaryGreen, size: 22),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Earnings are settled daily to your registered Mobile Money number.',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.deepGreen, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          const Text('Completed Trips', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.charcoal)),
          const SizedBox(height: 10),

          if (completedDeliveries.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppTheme.hairline),
              ),
              child: const Column(
                children: [
                  Icon(Icons.receipt_long_rounded, size: 36, color: AppTheme.mutedGrey),
                  SizedBox(height: 10),
                  Text('No completed trips yet', style: TextStyle(fontWeight: FontWeight.w800, color: AppTheme.charcoal)),
                  SizedBox(height: 4),
                  Text(
                    'Completed deliveries and payouts will appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: AppTheme.mutedGrey),
                  ),
                ],
              ),
            )
          else
            ...completedDeliveries.map((o) {
              final fee = o.deliveryFee > 0 ? o.deliveryFee : 12.0;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.hairline),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(color: AppTheme.lightGreenBg, shape: BoxShape.circle),
                      child: const Icon(Icons.check_rounded, color: AppTheme.primaryGreen, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(o.businessName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                          Text('Delivered to ${o.customerName}', style: const TextStyle(fontSize: 12, color: AppTheme.mutedGrey)),
                        ],
                      ),
                    ),
                    Text(
                      '+GH₵ ${AppTheme.formatPrice(fee)}',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: AppTheme.primaryGreen),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _walletStat(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: AppTheme.mintGreen, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // TAB 3: COURIER ACCOUNT, VERIFICATION & COMPLIANCE
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildAccountTab({
    required AppUser user,
    required int completedCount,
    required double totalEarnings,
  }) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          Row(
            children: [
              const Text('Courier Account', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppTheme.charcoal, letterSpacing: -0.6)),
              const Spacer(),
              IconButton(
                tooltip: 'Notifications',
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationScreen())),
                icon: const Icon(Icons.notifications_none_rounded, color: AppTheme.charcoal),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Courier identity card with profile photo upload
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.deepGreen,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                DsAvatar(
                  name: user.name,
                  url: user.avatarUrl,
                  bytes: _localAvatarBytes,
                  size: 68,
                  busy: _isUploadingAvatar,
                  onEdit: () => changeProfilePhoto(
                    context,
                    ref,
                    onBusy: (v) {
                      if (mounted) setState(() => _isUploadingAvatar = v);
                    },
                    onPreview: (b) {
                      if (mounted) setState(() => _localAvatarBytes = b);
                    },
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name.isNotEmpty ? user.name : 'SaverEats Courier',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                      const SizedBox(height: 2),
                      Text(user.email, style: const TextStyle(fontSize: 12.5, color: AppTheme.mintGreen)),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Verified ${user.vehicleType} • ${user.rating.toStringAsFixed(1)} ★',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.limeAccent),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Vehicle & ID details
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.hairline),
            ),
            child: Column(
              children: [
                _accountInfoRow(Icons.two_wheeler_rounded, 'Vehicle Type', user.vehicleType),
                const Divider(height: 20),
                _accountInfoRow(Icons.phone_outlined, 'MoMo / Phone', user.phone ?? 'Not set'),
                if (user.licenseNumber.trim().isNotEmpty) ...[
                  const Divider(height: 20),
                  _accountInfoRow(Icons.badge_outlined, 'Verification ID', user.licenseNumber),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Account Management (Profile, Password, Security, Notifications)
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.hairline),
            ),
            child: Column(
              children: [
                _accountTile(
                  icon: Icons.settings_outlined,
                  iconBg: AppTheme.lightGreenBg,
                  iconColor: AppTheme.primaryGreen,
                  title: 'Account Settings',
                  subtitle: 'Edit name, phone / MoMo number, preferences',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CustomerSettingsScreen())),
                ),
                const Divider(height: 1, indent: 60),
                _accountTile(
                  icon: Icons.lock_outline_rounded,
                  iconBg: const Color(0xFFEFF6FF),
                  iconColor: const Color(0xFF2563EB),
                  title: 'Password & Security',
                  subtitle: 'Update password, Face ID / Fingerprint, privacy',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacySecurityScreen())),
                ),
                const Divider(height: 1, indent: 60),
                _accountTile(
                  icon: Icons.notifications_outlined,
                  iconBg: const Color(0xFFF3E8FF),
                  iconColor: const Color(0xFF7C3AED),
                  title: 'Notifications',
                  subtitle: 'Dispatch alerts & payout updates',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationScreen())),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Support & Legal
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.hairline),
            ),
            child: Column(
              children: [
                _accountTile(
                  icon: Icons.help_outline_rounded,
                  iconBg: const Color(0xFFFEF3C7),
                  iconColor: const Color(0xFFD97706),
                  title: 'Help & Support',
                  subtitle: 'FAQs, contact support, report an issue',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HelpSupportScreen())),
                ),
                const Divider(height: 1, indent: 60),
                _accountTile(
                  icon: Icons.description_outlined,
                  iconBg: AppTheme.lightGreenBg,
                  iconColor: AppTheme.primaryGreen,
                  title: 'Terms of Service',
                  subtitle: 'SaverEats Ghana marketplace agreement',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TermsOfServiceScreen())),
                ),
                const Divider(height: 1, indent: 60),
                _accountTile(
                  icon: Icons.shield_outlined,
                  iconBg: const Color(0xFFEFF6FF),
                  iconColor: const Color(0xFF2563EB),
                  title: 'Privacy Policy',
                  subtitle: 'How your courier data is protected',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen())),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Sign Out & Delete Account
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.hairline),
            ),
            child: Column(
              children: [
                _accountTile(
                  icon: Icons.logout_rounded,
                  iconBg: const Color(0xFFFEF2F2),
                  iconColor: AppTheme.errorRed,
                  title: 'Log Out',
                  subtitle: 'Sign out of your courier account',
                  titleColor: AppTheme.errorRed,
                  onTap: _signOut,
                ),
                const Divider(height: 1, indent: 60),
                _accountTile(
                  icon: Icons.delete_outline_rounded,
                  iconBg: const Color(0xFFFEF2F2),
                  iconColor: AppTheme.errorRed,
                  title: 'Delete Account',
                  subtitle: 'Permanently remove your account and data',
                  titleColor: AppTheme.errorRed,
                  onTap: _confirmDeleteAccount,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _accountInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 19, color: AppTheme.primaryGreen),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 11.5, color: AppTheme.mutedGrey, fontWeight: FontWeight.w600)),
              Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppTheme.charcoal)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _accountTile({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    Color? titleColor,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: titleColor ?? AppTheme.charcoal)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: AppTheme.mutedGrey)),
      trailing: const Icon(Icons.chevron_right_rounded, color: AppTheme.mutedGrey),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // SHARED ROUTE TIMELINE + FLOATING BOTTOM NAV
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _routeTimeline({
    required String pickupTitle,
    required String pickupSub,
    required String dropoffTitle,
    required String dropoffSub,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                const SizedBox(height: 4),
                Container(
                  width: 11,
                  height: 11,
                  decoration: const BoxDecoration(color: AppTheme.primaryGreen, shape: BoxShape.circle),
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: AppTheme.hairline,
                  ),
                ),
                const Icon(Icons.location_on_rounded, size: 15, color: AppTheme.errorRed),
                const SizedBox(height: 2),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('PICKUP', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppTheme.primaryGreen, letterSpacing: 0.6)),
                Text(pickupTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppTheme.charcoal)),
                Text(pickupSub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppTheme.mutedGrey)),
                const SizedBox(height: 10),
                const Text('DROP-OFF', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppTheme.errorRed, letterSpacing: 0.6)),
                Text(dropoffTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppTheme.charcoal)),
                Text(dropoffSub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppTheme.mutedGrey)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingBottomNav({required int activeBadge}) {
    const items = [
      (icon: Icons.map_outlined, activeIcon: Icons.map_rounded, label: 'Drive'),
      (icon: Icons.local_shipping_outlined, activeIcon: Icons.local_shipping_rounded, label: 'Trips'),
      (icon: Icons.account_balance_wallet_outlined, activeIcon: Icons.account_balance_wallet_rounded, label: 'Earnings'),
      (icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded, label: 'Account'),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: AppTheme.hairline)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 16, offset: const Offset(0, -4)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: List.generate(items.length, (i) {
              final selected = _selectedNav == i;
              final item = items[i];
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _selectedNav = i),
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                    decoration: BoxDecoration(
                      color: selected ? AppTheme.deepGreen : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Icon(
                              selected ? item.activeIcon : item.icon,
                              size: 20,
                              color: selected ? AppTheme.limeAccent : AppTheme.mutedGrey,
                            ),
                            if (i == 1 && activeBadge > 0)
                              Positioned(
                                right: -6,
                                top: -5,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                  decoration: const BoxDecoration(color: AppTheme.errorRed, shape: BoxShape.circle),
                                  child: Text(
                                    '$activeBadge',
                                    style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (selected) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
