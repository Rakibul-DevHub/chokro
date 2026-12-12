import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/ride_notification_service.dart';
import '../../../core/services/storage_service.dart';
import '../controller/home_controller.dart';
import '../controller/location_controller.dart';
import '../theme/home_theme.dart';
import '../ai/ai_ride_agent_widget.dart';
import '../widget/active_ride_banner.dart';
import '../widget/pool_type_toggle.dart';
import '../widget/ride_form.dart';
import '../widget/ride_type_card.dart';
import '../widget/vehicle_selection.dart';
import '../widget/women_only_toggle.dart';
import '../widget/home_header.dart';
import 'map_picker_screen.dart';

class HomeScreen extends StatefulWidget {
  final Function(int)? onTabChange;

  const HomeScreen({super.key, this.onTabChange});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final HomeController _controller;

  late final TextEditingController _pickupController;
  late final TextEditingController _dropoffController;

  LocationController? _locController;

  Future<String?>? _pendingLocationResolve;
  List<Map<String, dynamic>> _savedPlaces = const [];

  @override
  void initState() {
    super.initState();

    _pickupController = TextEditingController();
    _dropoffController = TextEditingController();
    _controller = Get.put(HomeController());

    try {
      _locController = Get.put(LocationController());

      _pickupController.text = _locController!.pickupController.text;
      _dropoffController.text = _locController!.dropoffController.text;

      _pickupController.addListener(_syncPickupToShared);
      _dropoffController.addListener(_syncDropoffToShared);
    } catch (_) {
      _locController = null;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        RideNotificationService.instance.requestPermission();
        _controller.refreshActiveRequest();
        _loadSavedPlaces();
        _controller.onLocationsChanged(
          _pickupController.text,
          _dropoffController.text,
        );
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

    final filtered = (stored ?? const [])
        .where((e) => (e['address']?.toString().trim() ?? '').isNotEmpty)
        .toList();
    setState(() {
      _savedPlaces = filtered;
    });
  }

  void _swapLocations() {
    final oldPickup = _pickupController.text;
    final oldDropoff = _dropoffController.text;
    final oldPickupPoint = _controller.pickupLatLng.value;
    final oldDropoffPoint = _controller.dropoffLatLng.value;

    _pickupController.text = oldDropoff;
    _dropoffController.text = oldPickup;

    _controller.setLocationPoint(
      isPickup: true,
      address: oldDropoff,
      point: oldDropoffPoint,
    );
    _controller.setLocationPoint(
      isPickup: false,
      address: oldPickup,
      point: oldPickupPoint,
    );
  }

  void _applySavedPlace(String address) {
    final trimmed = address.trim();
    if (trimmed.isEmpty) return;

    if (_pickupController.text.trim().isEmpty) {
      _pickupController.text = trimmed;
      _pickupController.selection = TextSelection.collapsed(
        offset: trimmed.length,
      );
    } else {
      _dropoffController.text = trimmed;
      _dropoffController.selection = TextSelection.collapsed(
        offset: trimmed.length,
      );
    }
  }

  void _syncPickupToShared() {
    final shared = _locController?.pickupController;
    if (shared != null && shared.text != _pickupController.text) {
      shared.text = _pickupController.text;
    }
    _controller.onLocationsChanged(
      _pickupController.text,
      _dropoffController.text,
    );
  }

  void _syncDropoffToShared() {
    final shared = _locController?.dropoffController;
    if (shared != null && shared.text != _dropoffController.text) {
      shared.text = _dropoffController.text;
    }
    _controller.onLocationsChanged(
      _pickupController.text,
      _dropoffController.text,
    );
  }

  @override
  void dispose() {
    _pickupController.removeListener(_syncPickupToShared);
    _dropoffController.removeListener(_syncDropoffToShared);
    _pickupController.dispose();
    _dropoffController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final initial =
    isStart ? _controller.startDate.value : _controller.endDate.value;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(today) ? today : initial,
      firstDate: today,
      lastDate: DateTime(2035, 12, 31),
    );
    if (picked == null || !mounted) return;

    if (!isStart && picked.isBefore(_controller.startDate.value)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('End date cannot be before start date.')),
      );
      return;
    }

    if (isStart) {
      _controller.setStartDate(picked);
    } else {
      _controller.setEndDate(picked);
    }
  }

  Future<void> _pickTime({required bool isMorning}) async {
    final initial = isMorning
        ? (_controller.morningPickupTime.value ??
        const TimeOfDay(hour: 8, minute: 0))
        : (_controller.eveningPickupTime.value ??
        const TimeOfDay(hour: 18, minute: 0));

    final picked =
    await showTimePicker(context: context, initialTime: initial);

    if (isMorning) {
      _controller.setMorningPickupTime(picked);
    } else {
      _controller.setEveningPickupTime(picked);
    }
  }

  Future<void> _openMapPicker(bool isPickup) async {
    final loc = _locController;
    if (loc == null) return;

    final textController =
    isPickup ? _pickupController : _dropoffController;

    loc.searchQuery.value = textController.text;

    final result = await Get.to<String>(
          () => MapPickerScreen(
        isPickup: isPickup,
        controller: loc,
      ),
    );

    if (!mounted) return;

    if (result != null && result.trim().isNotEmpty) {
      _controller.setLocationPoint(
        isPickup: isPickup,
        address: result,
        point: loc.mapCenter.value,
      );
      textController.text = result;
      textController.selection = TextSelection.collapsed(
        offset: textController.text.length,
      );
    }
  }

  void _onLocationSubmitted(bool isPickup, String value) {
    if (value.isNotEmpty) _openMapPicker(isPickup);
  }

  void _searchRide() {
    _controller.searchRide(
      _pickupController.text,
      _dropoffController.text,
    );
  }

  Future<void> _applyAgentBookingJson(Map<String, dynamic> data) async {
    if (!mounted) return;

    _controller.applyAgentBookingJson(data);

    final pickupText = data['pickup_location']?.toString();
    if (pickupText != null && pickupText.trim().isNotEmpty) {
      _pickupController.text = pickupText.trim();
    }
    final dropoffText = data['dropoff_location']?.toString();
    if (dropoffText != null && dropoffText.trim().isNotEmpty) {
      _dropoffController.text = dropoffText.trim();
    }

    final needsPickup = data['pickup_use_current_location'] == true;
    final needsDropoff = data['dropoff_use_current_location'] == true;

    String? pickupResolveError;
    String? dropoffResolveError;

    if (needsPickup || needsDropoff) {
      if (needsPickup) _pickupController.text = 'Finding your location…';
      if (needsDropoff) _dropoffController.text = 'Finding your location…';

      final address = await _resolveCurrentLocationAddress();
      if (!mounted) return;

      if (address == null) {
        if (needsPickup) {
          _pickupController.text = '';
          pickupResolveError = 'Could not get your pickup location.';
        }
        if (needsDropoff) {
          _dropoffController.text = '';
          dropoffResolveError = 'Could not get your dropoff location.';
        }
      } else {
        if (needsPickup) {
          _pickupController.text = address;
          _pickupController.selection = TextSelection.collapsed(
            offset: _pickupController.text.length,
          );
        }
        if (needsDropoff) {
          _dropoffController.text = address;
          _dropoffController.selection = TextSelection.collapsed(
            offset: _dropoffController.text.length,
          );
        }
      }
    }

    if (data['auto_submit'] != true) return;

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

    final pickup = _pickupController.text.trim();
    final dropoff = _dropoffController.text.trim();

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
      return;
    }

    if (_controller.isSubmitting.value) {
      return;
    }

    _searchRide();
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
              final bool isCarpooling =
                  _controller.selectedRideType.value == 0;
              final bool isFullMonth =
                  isCarpooling && _controller.selectedPoolType.value == 1;
              final bool showWomenOnly =
                  _controller.selectedRideType.value == 2;

              final active = _controller.activeRequest.value;

              return SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _safeBuild(() => HomeHeader(onAddressesClosed: _loadSavedPlaces)),
                    const SizedBox(height: 16),
                    if (active != null)
                      ActiveRideBanner(
                        row: active,
                        onCancel: _controller.cancelActiveRequest,
                      ),
                    _safeBuild(
                          () => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            RideTypeCard(
                              title: 'Carpooling',
                              subtitle: 'Shared ride',
                              badgeText: 'SAVE 20%',
                              icon: Icons.eco,
                              iconColor: Colors.orange,
                              isSelected:
                              _controller.selectedRideType.value == 0,
                              onTap: () => _controller.selectRideType(0),
                            ),
                            const SizedBox(width: 10),
                            RideTypeCard(
                              title: 'Ride Share',
                              subtitle: 'Private direct',
                              badgeText: 'FASTEST',
                              icon: Icons.bolt,
                              iconColor: Colors.deepOrange,
                              isSelected:
                              _controller.selectedRideType.value == 1,
                              onTap: () => _controller.selectRideType(1),
                            ),
                            const SizedBox(width: 10),
                            RideTypeCard(
                              title: 'Intercity',
                              subtitle: 'City to city',
                              badgeText: 'HIGHWAY',
                              icon: Icons.landscape,
                              iconColor: Colors.blue,
                              isSelected:
                              _controller.selectedRideType.value == 2,
                              onTap: () => _controller.selectRideType(2),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (isCarpooling) ...[
                      _safeBuild(
                            () => PoolTypeToggle(
                          selectedIndex:
                          _controller.selectedPoolType.value,
                          onChanged: _controller.selectPoolType,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    _safeBuild(
                          () => VehicleSelection(
                        selectedRideType:
                        _controller.selectedRideType.value,
                        selectedVehicle:
                        _controller.selectedVehicle.value,
                        onVehicleSelected: _controller.selectVehicle,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (showWomenOnly) ...[
                      _safeBuild(
                            () => WomenOnlyToggle(
                          value: _controller.isWomenOnly.value,
                          onChanged: _controller.setWomenOnly,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Opacity(
                      opacity: active != null ? 0.55 : 1.0,
                      child: IgnorePointer(
                        ignoring: active != null,
                        child: _safeBuild(
                              () => RideForm(
                            isCarpooling: isCarpooling,
                            isFullMonth: isFullMonth,
                            isLoading: _controller.isSubmitting.value,
                            pickupController: _pickupController,
                            dropoffController: _dropoffController,
                            onMapPressed: _openMapPicker,
                            onLocationSubmitted: _onLocationSubmitted,
                            startDate: _controller.startDate.value,
                            endDate: _controller.endDate.value,
                            morningPickupTime:
                            _controller.morningPickupTime.value,
                            eveningPickupTime:
                            _controller.eveningPickupTime.value,
                            onStartDateTap: () =>
                                _pickDate(isStart: true),
                            onEndDateTap: () =>
                                _pickDate(isStart: false),
                            onMorningTimeTap: () =>
                                _pickTime(isMorning: true),
                            onEveningTimeTap: () =>
                                _pickTime(isMorning: false),
                            fareEstimate: _controller.fareEstimate.value,
                            isCalculatingFare:
                                _controller.isCalculatingFare.value,
                            onSwapLocations: _swapLocations,
                            savedPlaces: _savedPlaces,
                            onSavedPlaceTap: _applySavedPlace,
                            onSearchPressed: _searchRide,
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

  Widget _safeBuild(Widget Function() builder) {
    try {
      return builder();
    } catch (e) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFEBEE),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          'Render error: $e',
          style: const TextStyle(color: Colors.red, fontSize: 11),
        ),
      );
    }
  }
}