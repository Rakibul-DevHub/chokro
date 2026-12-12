import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/services/storage_service.dart';
import '../controller/home_controller.dart';
import '../controller/location_controller.dart';
import '../theme/home_theme.dart';
import '../widget/pool_type_toggle.dart';
import '../widget/ride_form.dart';
import '../widget/ride_type_card.dart';
import '../widget/vehicle_selection.dart';
import '../widget/women_only_toggle.dart';
import 'map_picker_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Dedicated screen for entering pickup/dropoff, selecting vehicle & schedule,
/// viewing the distance-based fare estimate, and posting the ride request.
class RideBookingScreen extends StatefulWidget {
  final String? initialDropoff;

  const RideBookingScreen({super.key, this.initialDropoff});

  @override
  State<RideBookingScreen> createState() => _RideBookingScreenState();
}

class _RideBookingScreenState extends State<RideBookingScreen> {
  late final HomeController _controller;
  late final TextEditingController _pickupController;
  late final TextEditingController _dropoffController;
  LocationController? _locController;
  List<Map<String, dynamic>> _savedPlaces = const [];

  @override
  void initState() {
    super.initState();

    _controller = Get.isRegistered<HomeController>()
        ? Get.find<HomeController>()
        : Get.put(HomeController());

    _pickupController = TextEditingController();
    _dropoffController = TextEditingController();

    try {
      _locController = Get.isRegistered<LocationController>()
          ? Get.find<LocationController>()
          : Get.put(LocationController());

      _pickupController.text = _locController!.pickupController.text;
      _dropoffController.text =
          widget.initialDropoff ?? _locController!.dropoffController.text;

      _pickupController.addListener(_syncPickupToShared);
      _dropoffController.addListener(_syncDropoffToShared);
    } catch (_) {
      _locController = null;
      if (widget.initialDropoff != null) {
        _dropoffController.text = widget.initialDropoff!;
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadSavedPlaces();
      _controller.onLocationsChanged(
        _pickupController.text,
        _dropoffController.text,
      );
    });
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

    final picked = await showTimePicker(context: context, initialTime: initial);
    if (isMorning) {
      _controller.setMorningPickupTime(picked);
    } else {
      _controller.setEveningPickupTime(picked);
    }
  }

  Future<void> _openMapPicker(bool isPickup) async {
    final loc = _locController;
    if (loc == null) return;

    final textController = isPickup ? _pickupController : _dropoffController;
    loc.searchQuery.value = textController.text;

    final result = await Get.to<String>(
      () => MapPickerScreen(isPickup: isPickup, controller: loc),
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
      _pickupController.selection =
          TextSelection.collapsed(offset: trimmed.length);
    } else {
      _dropoffController.text = trimmed;
      _dropoffController.selection =
          TextSelection.collapsed(offset: trimmed.length);
    }
  }

  void _searchRide() {
    _controller.searchRide(
      _pickupController.text,
      _dropoffController.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HomeColors.bg,
      appBar: AppBar(
        backgroundColor: HomeColors.bg,
        elevation: 0,
        iconTheme: const IconThemeData(color: HomeColors.text),
        title: const Text(
          'Plan Your Ride',
          style: TextStyle(
            color: HomeColors.text,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ),
      body: SafeArea(
        child: Obx(() {
          final isCarpooling = _controller.selectedRideType.value == 0;
          final isFullMonth =
              isCarpooling && _controller.selectedPoolType.value == 1;
          final showWomenOnly = _controller.selectedRideType.value == 2;
          final active = _controller.activeRequest.value;

          return SingleChildScrollView(
            padding: const EdgeInsets.only(top: 8, bottom: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      RideTypeCard(
                        title: 'Carpooling',
                        subtitle: 'Shared ride',
                        badgeText: 'SAVE 20%',
                        icon: Icons.eco,
                        iconColor: Colors.orange,
                        isSelected: _controller.selectedRideType.value == 0,
                        onTap: () => _controller.selectRideType(0),
                      ),
                      const SizedBox(width: 10),
                      RideTypeCard(
                        title: 'Ride Share',
                        subtitle: 'Private direct',
                        badgeText: 'FASTEST',
                        icon: Icons.bolt,
                        iconColor: Colors.deepOrange,
                        isSelected: _controller.selectedRideType.value == 1,
                        onTap: () => _controller.selectRideType(1),
                      ),
                      const SizedBox(width: 10),
                      RideTypeCard(
                        title: 'Intercity',
                        subtitle: 'City to city',
                        badgeText: 'HIGHWAY',
                        icon: Icons.landscape,
                        iconColor: Colors.blue,
                        isSelected: _controller.selectedRideType.value == 2,
                        onTap: () => _controller.selectRideType(2),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (isCarpooling) ...[
                  PoolTypeToggle(
                    selectedIndex: _controller.selectedPoolType.value,
                    onChanged: _controller.selectPoolType,
                  ),
                  const SizedBox(height: 14),
                ],
                VehicleSelection(
                  selectedRideType: _controller.selectedRideType.value,
                  selectedVehicle: _controller.selectedVehicle.value,
                  onVehicleSelected: _controller.selectVehicle,
                ),
                const SizedBox(height: 14),
                if (showWomenOnly) ...[
                  WomenOnlyToggle(
                    value: _controller.isWomenOnly.value,
                    onChanged: _controller.setWomenOnly,
                  ),
                  const SizedBox(height: 14),
                ],
                Opacity(
                  opacity: active != null ? 0.55 : 1.0,
                  child: IgnorePointer(
                    ignoring: active != null,
                    child: RideForm(
                      isCarpooling: isCarpooling,
                      isFullMonth: isFullMonth,
                      isLoading: _controller.isSubmitting.value,
                      pickupController: _pickupController,
                      dropoffController: _dropoffController,
                      onMapPressed: _openMapPicker,
                      onLocationSubmitted: _onLocationSubmitted,
                      startDate: _controller.startDate.value,
                      endDate: _controller.endDate.value,
                      morningPickupTime: _controller.morningPickupTime.value,
                      eveningPickupTime: _controller.eveningPickupTime.value,
                      onStartDateTap: () => _pickDate(isStart: true),
                      onEndDateTap: () => _pickDate(isStart: false),
                      onMorningTimeTap: () => _pickTime(isMorning: true),
                      onEveningTimeTap: () => _pickTime(isMorning: false),
                      fareEstimate: _controller.fareEstimate.value,
                      isCalculatingFare: _controller.isCalculatingFare.value,
                      onSwapLocations: _swapLocations,
                      savedPlaces: _savedPlaces,
                      onSavedPlaceTap: _applySavedPlace,
                      onSearchPressed: _searchRide,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}
