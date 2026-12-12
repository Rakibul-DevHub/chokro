import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/ride_notification_service.dart';
import '../../../core/services/storage_service.dart';
import '../../profile/views/saved_addresses_screen.dart';
import '../ai/ai_ride_agent_widget.dart';
import '../controller/home_controller.dart';
import '../controller/location_controller.dart';
import '../theme/home_theme.dart';
import '../widget/active_ride_banner.dart';
import '../widget/home_header.dart';
import '../widget/ride_type_card.dart';
import 'ride_booking_screen.dart';

class HomeScreen extends StatefulWidget {
  final Function(int)? onTabChange;

  const HomeScreen({super.key, this.onTabChange});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final HomeController _controller;
  LocationController? _locController;

  Future<String?>? _pendingLocationResolve;
  List<Map<String, dynamic>> _savedPlaces = const [];

  @override
  void initState() {
    super.initState();

    _controller = Get.put(HomeController());

    try {
      _locController = Get.put(LocationController());
    } catch (_) {
      _locController = null;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        RideNotificationService.instance.requestPermission();
        _controller.refreshActiveRequest();
        _loadSavedPlaces();
      }
    });
  }

  Future<void> _loadSavedPlaces() async {
    String userId = 'guest';
    try {
      userId = Supabase.instance.client.auth.currentUser?.id ?? 'guest';
    } catch (_) {}

    final stored = await StorageService.getSavedAddresses(userId);
    if (!mounted) return;

    setState(() {
      _savedPlaces = (stored ?? const [])
          .where((e) => (e['address']?.toString().trim() ?? '').isNotEmpty)
          .toList();
    });
  }

  Future<void> _openBookingScreen({String? initialDropoff}) async {
    await Get.to(() => RideBookingScreen(initialDropoff: initialDropoff));
    if (mounted) {
      _controller.refreshActiveRequest();
      _loadSavedPlaces();
    }
  }

  Future<void> _applyAgentBookingJson(Map<String, dynamic> data) async {
    if (!mounted) return;

    _controller.applyAgentBookingJson(data);

    final loc = _locController;
    final pickupText = data['pickup_location']?.toString();
    if (loc != null && pickupText != null && pickupText.trim().isNotEmpty) {
      loc.pickupController.text = pickupText.trim();
    }
    final dropoffText = data['dropoff_location']?.toString();
    if (loc != null && dropoffText != null && dropoffText.trim().isNotEmpty) {
      loc.dropoffController.text = dropoffText.trim();
    }

    final needsPickup = data['pickup_use_current_location'] == true;
    final needsDropoff = data['dropoff_use_current_location'] == true;

    String? pickupResolveError;
    String? dropoffResolveError;

    if ((needsPickup || needsDropoff) && loc != null) {
      if (needsPickup) loc.pickupController.text = 'Finding your location…';
      if (needsDropoff) loc.dropoffController.text = 'Finding your location…';

      final address = await _resolveCurrentLocationAddress();
      if (!mounted) return;

      if (address == null) {
        if (needsPickup) {
          loc.pickupController.text = '';
          pickupResolveError = 'Could not get your pickup location.';
        }
        if (needsDropoff) {
          loc.dropoffController.text = '';
          dropoffResolveError = 'Could not get your dropoff location.';
        }
      } else {
        if (needsPickup) loc.pickupController.text = address;
        if (needsDropoff) loc.dropoffController.text = address;
      }
    }

    if (data['auto_submit'] != true) {
      await _openBookingScreen();
      return;
    }

    await _controller.refreshActiveRequest();
    if (!mounted) return;

    if (_controller.activeRequest.value != null) {
      Get.snackbar(
        'Active search exists',
        'Cancel your current ride search before starting a new one.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
        duration: const Duration(seconds: 5),
      );
      return;
    }

    final pickup = loc?.pickupController.text.trim() ?? '';
    final dropoff = loc?.dropoffController.text.trim() ?? '';

    if (pickup.isEmpty || dropoff.isEmpty) {
      final reason = pickupResolveError ?? dropoffResolveError;
      Get.snackbar(
        'Booking needs a location',
        reason != null
            ? '$reason Please pick it on the map, then tap Search Ride.'
            : 'Please fill both pickup and dropoff before searching.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
        duration: const Duration(seconds: 5),
      );
      await _openBookingScreen();
      return;
    }

    if (_controller.isSubmitting.value) return;
    await _controller.searchRide(pickup, dropoff);
  }

  Future<String?> _resolveCurrentLocationAddress() {
    final loc = _locController;
    if (loc == null) return Future.value(null);

    if (_isUsableAddress(loc.currentAddress.value)) {
      return Future.value(loc.currentAddress.value);
    }

    final pending = _pendingLocationResolve;
    if (pending != null) return pending;

    final completer = Completer<String?>();
    final future = completer.future;
    _pendingLocationResolve = future;

    late final Worker worker;
    late final Timer timeout;
    var closed = false;

    void finish(String? result) {
      if (closed) return;
      closed = true;
      if (!completer.isCompleted) completer.complete(result);
      worker.dispose();
      timeout.cancel();
      if (identical(_pendingLocationResolve, future)) {
        _pendingLocationResolve = null;
      }
    }

    worker = ever<String>(loc.currentAddress, (addr) {
      if (_isUsableAddress(addr)) finish(addr);
    });

    timeout = Timer(const Duration(seconds: 25), () => finish(null));

    unawaited(
      loc.getCurrentLocation().catchError((Object e) {
        debugPrint('GPS resolve error: $e');
        finish(null);
      }),
    );

    return future;
  }

  bool _isUsableAddress(String? addr) {
    if (addr == null) return false;
    final v = addr.trim();
    if (v.isEmpty) return false;
    const blocked = {
      'Select your location',
      'Finding location...',
      'Unknown location',
      'Unable to find address',
    };
    if (blocked.contains(v)) return false;
    if (v.startsWith('Network error')) return false;
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          backgroundColor: HomeColors.bg,
          body: SafeArea(
            bottom: false,
            child: Obx(() {
              final active = _controller.activeRequest.value;

              return SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    HomeHeader(onAddressesClosed: _loadSavedPlaces),
                    const SizedBox(height: 16),
                    if (active != null)
                      ActiveRideBanner(
                        row: active,
                        onCancel: _controller.cancelActiveRequest,
                      ),

                    // Minimal Uber/Pathao-style "Where to?" search bar
                    // Disabled while an active ride is searching or continuing.
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Opacity(
                        opacity: active != null ? 0.5 : 1.0,
                        child: IgnorePointer(
                          ignoring: active != null,
                          child: Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            elevation: active != null ? 0 : 2,
                            shadowColor: Colors.black12,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: active != null
                                  ? null
                                  : () => _openBookingScreen(),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: active != null
                                            ? Colors.grey.shade200
                                            : HomeColors.lightGreenBg,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        active != null
                                            ? Icons.lock_outline
                                            : Icons.search,
                                        color: active != null
                                            ? HomeColors.label
                                            : HomeColors.green,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        active != null
                                            ? 'Ride in progress'
                                            : 'Where to?',
                                        style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w700,
                                          color: active != null
                                              ? HomeColors.label
                                              : HomeColors.text,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: HomeColors.bg,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.schedule,
                                            size: 14,
                                            color: active != null
                                                ? HomeColors.label
                                                : HomeColors.text,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            active != null ? 'Active' : 'Now',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: active != null
                                                  ? HomeColors.label
                                                  : HomeColors.text,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Minimal service tiles
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'Services',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: HomeColors.text,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Opacity(
                      opacity: active != null ? 0.5 : 1.0,
                      child: IgnorePointer(
                        ignoring: active != null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              RideTypeCard(
                                title: 'Carpooling',
                                subtitle: 'Shared ride',
                                badgeText: 'SAVE 20%',
                                icon: Icons.eco,
                                iconColor: Colors.orange,
                                isSelected: false,
                                onTap: () {
                                  _controller.selectRideType(0);
                                  _openBookingScreen();
                                },
                              ),
                              const SizedBox(width: 10),
                              RideTypeCard(
                                title: 'Ride Share',
                                subtitle: 'Private direct',
                                badgeText: 'FASTEST',
                                icon: Icons.bolt,
                                iconColor: Colors.deepOrange,
                                isSelected: false,
                                onTap: () {
                                  _controller.selectRideType(1);
                                  _openBookingScreen();
                                },
                              ),
                              const SizedBox(width: 10),
                              RideTypeCard(
                                title: 'Intercity',
                                subtitle: 'City to city',
                                badgeText: 'HIGHWAY',
                                icon: Icons.landscape,
                                iconColor: Colors.blue,
                                isSelected: false,
                                onTap: () {
                                  _controller.selectRideType(2);
                                  _openBookingScreen();
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Saved places quick destinations
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Saved Places',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: HomeColors.text,
                            ),
                          ),
                          TextButton(
                            onPressed: () async {
                              await Get.to(() => const SavedAddressesScreen());
                              _loadSavedPlaces();
                            },
                            child: const Text(
                              'Manage',
                              style: TextStyle(
                                color: HomeColors.green,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (_savedPlaces.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.bookmark_add_outlined,
                                color: HomeColors.label,
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Text(
                                  'Add Home, Office, or frequent stops for 1-tap rides.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: HomeColors.label,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () async {
                                  await Get.to(
                                    () => const SavedAddressesScreen(),
                                  );
                                  _loadSavedPlaces();
                                },
                                child: const Text('Add'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Column(
                            children: List.generate(
                              _savedPlaces.length > 3 ? 3 : _savedPlaces.length,
                              (index) {
                                final place = _savedPlaces[index];
                                final label =
                                    place['label']?.toString() ?? 'Saved';
                                final address =
                                    place['address']?.toString() ?? '';
                                final type =
                                    place['type']?.toString() ?? 'other';
                                final icon = type == 'home'
                                    ? Icons.home_outlined
                                    : type == 'office'
                                        ? Icons.work_outline
                                        : Icons.place_outlined;

                                return Column(
                                  children: [
                                    if (index > 0)
                                      Divider(
                                        height: 1,
                                        color: Colors.grey.shade200,
                                      ),
                                    ListTile(
                                      leading: Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: const BoxDecoration(
                                          color: HomeColors.lightGreenBg,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          icon,
                                          color: HomeColors.green,
                                          size: 20,
                                        ),
                                      ),
                                      title: Text(
                                        label,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.5,
                                          color: HomeColors.text,
                                        ),
                                      ),
                                      subtitle: Text(
                                        address,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: HomeColors.label,
                                        ),
                                      ),
                                      trailing: const Icon(
                                        Icons.chevron_right,
                                        color: HomeColors.label,
                                      ),
                                      onTap: () => _openBookingScreen(
                                        initialDropoff: address,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            }),
          ),
        ),
        AiRideAgentWidget(
          geminiApiKey:
              dotenv.isInitialized ? dotenv.env['GEMINI_API_KEY'] : null,
          onBookingJsonReady: _applyAgentBookingJson,
        ),
      ],
    );
  }
}
