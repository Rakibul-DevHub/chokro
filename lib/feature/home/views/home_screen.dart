import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:get/get.dart';
import '../controller/home_controller.dart';
import '../controller/location_controller.dart';
import '../theme/home_theme.dart';
import '../ai/ai_ride_agent_widget.dart';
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

  // Lazy controllers: fall back to plain TextEditingControllers if the
  // LocationController cannot be constructed (prevents white screen).
  late final TextEditingController _pickupController;
  late final TextEditingController _dropoffController;
  LocationController? _locController;

  @override
  void initState() {
    super.initState();
    _pickupController = TextEditingController();
    _dropoffController = TextEditingController();

    // Try to attach the shared LocationController. If it throws/hangs in its
    // onInit, we keep the fallback controllers so the UI still renders.
    try {
      _locController = Get.put(LocationController());
      _pickupController.text = _locController!.pickupController.text;
      _dropoffController.text = _locController!.dropoffController.text;
    } catch (_) {
      _locController = null;
    }

    // GetX state for selections, dates/times and the Supabase search call.
    _controller = Get.put(HomeController());
  }

  @override
  void dispose() {
    // Do NOT dispose controllers we don't own — GetX owns LocationController
    // and HomeController.
    if (_locController == null) {
      _pickupController.dispose();
      _dropoffController.dispose();
    }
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
        ? _controller.morningPickupTime.value
        : _controller.eveningPickupTime.value;
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null) {
      if (isMorning) {
        _controller.setMorningPickupTime(picked);
      } else {
        _controller.setEveningPickupTime(picked);
      }
    }
  }

  void _openMapPicker(bool isPickup) {
    if (_locController == null) return;
    final textController = isPickup ? _pickupController : _dropoffController;
    _locController!.searchQuery.value = textController.text;
    Get.to(
          () => MapPickerScreen(
        isPickup: isPickup,
        controller: _locController!,
      ),
    );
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

  void _applyAgentBookingJson(Map<String, dynamic> data) {
    if (!mounted) return;

    _controller.applyAgentBookingJson(data);

    final pickup = data['pickup_location']?.toString();
    if (pickup != null && pickup.trim().isNotEmpty) {
      _pickupController.text = pickup.trim();
      _locController?.pickupController.text = pickup.trim();
    }

    final dropoff = data['dropoff_location']?.toString();
    if (dropoff != null && dropoff.trim().isNotEmpty) {
      _dropoffController.text = dropoff.trim();
      _locController?.dropoffController.text = dropoff.trim();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          backgroundColor: HomeColors.bg,
          body: SafeArea(
            bottom: false,
            // Obx rebuilds the form whenever any .obs value in
            // HomeController changes — no setState needed anymore.
            child: Obx(() {
              final bool isCarpooling = _controller.selectedRideType.value == 0;
              final bool isFullMonth =
                  isCarpooling && _controller.selectedPoolType.value == 1;
              final bool showWomenOnly =
                  _controller.selectedVehicle.value == 1 ||
                      _controller.selectedVehicle.value == 2;

              return SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _safeBuild(() => const HomeHeader()),
                    const SizedBox(height: 16),
                    _safeBuild(
                          () => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            RideTypeCard(
                              title: 'Carpooling',
                              subtitle: 'Save up to 60%',
                              icon: Icons.eco,
                              iconColor: Colors.orange,
                              isSelected:
                              _controller.selectedRideType.value == 0,
                              onTap: () => _controller.selectRideType(0),
                            ),
                            const SizedBox(width: 10),
                            RideTypeCard(
                              title: 'Ride Share',
                              subtitle: 'Private Direct',
                              icon: Icons.bolt,
                              iconColor: Colors.deepOrange,
                              isSelected:
                              _controller.selectedRideType.value == 1,
                              onTap: () => _controller.selectRideType(1),
                            ),
                            const SizedBox(width: 10),
                            RideTypeCard(
                              title: 'Intercity',
                              subtitle: 'City to City',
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
                          selectedIndex: _controller.selectedPoolType.value,
                          onChanged: _controller.selectPoolType,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    _safeBuild(
                          () => VehicleSelection(
                        selectedRideType: _controller.selectedRideType.value,
                        selectedVehicle: _controller.selectedVehicle.value,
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
                    _safeBuild(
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
                        morningPickupTime: _controller.morningPickupTime.value,
                        eveningPickupTime: _controller.eveningPickupTime.value,
                        onStartDateTap: () => _pickDate(isStart: true),
                        onEndDateTap: () => _pickDate(isStart: false),
                        onMorningTimeTap: () => _pickTime(isMorning: true),
                        onEveningTimeTap: () => _pickTime(isMorning: false),
                        onSearchPressed: _searchRide,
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

  /// Wraps a builder method in try/catch so a single broken section cannot
  /// blank out the entire screen. Shows a small red error strip instead.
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