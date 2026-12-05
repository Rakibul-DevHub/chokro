import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:get/get.dart';
import '../controller/location_controller.dart';
import '../theme/home_theme.dart';
import '../widget/ai_ride_agent_widget.dart';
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
  int _selectedRideType = 0;
  int _selectedVehicle = 0;
  bool _isWomenOnly = false;
  int _selectedPoolType = 0;

  DateTime _startDate = DateUtils.dateOnly(DateTime.now());
  DateTime _endDate =
  DateUtils.dateOnly(DateTime.now().add(const Duration(days: 30)));
  TimeOfDay _morningPickupTime = const TimeOfDay(hour: 8, minute: 30);
  TimeOfDay _eveningPickupTime = const TimeOfDay(hour: 18, minute: 0);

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
  }

  @override
  void dispose() {
    // Do NOT dispose controllers we don't own — GetX owns LocationController.
    if (_locController == null) {
      _pickupController.dispose();
      _dropoffController.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(today) ? today : initial,
      firstDate: today,
      lastDate: DateTime(2035, 12, 31),
    );
    if (picked == null || !mounted) return;

    if (!isStart && picked.isBefore(_startDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('End date cannot be before start date.')),
      );
      return;
    }

    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate.add(const Duration(days: 30));
        }
      } else {
        _endDate = picked;
      }
    });
  }

  Future<void> _pickTime({required bool isMorning}) async {
    final initial = isMorning ? _morningPickupTime : _eveningPickupTime;
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null) {
      setState(() {
        if (isMorning) {
          _morningPickupTime = picked;
        } else {
          _eveningPickupTime = picked;
        }
      });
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

  void _onVehicleSelected(int index) {
    setState(() {
      _selectedVehicle = index;
      if (index == 0) _isWomenOnly = false;
    });
  }

  void _onRideTypeSelected(int index) {
    setState(() {
      _selectedRideType = index;
      if (index == 0) _selectedPoolType = 0;
      if (index == 2) {
        _selectedVehicle = 2;
        _isWomenOnly = false;
      }
    });
  }

  void _searchRide() {
    // TODO: navigate to the ride search / results screen.
  }

  void _applyAgentBookingJson(Map<String, dynamic> data) {
    if (!mounted) return;

    setState(() {
      final rideType = data['ride_type']?.toString();
      switch (rideType) {
        case 'carpooling':
          _selectedRideType = 0;
          _selectedPoolType =
          data['pool_type']?.toString() == 'full_month' ? 1 : 0;
          break;
        case 'ride_share':
          _selectedRideType = 1;
          _selectedPoolType = 0;
          break;
        case 'intercity':
          _selectedRideType = 2;
          _selectedPoolType = 0;
          _selectedVehicle = 2;
          _isWomenOnly = false;
          break;
      }

      if (_selectedRideType != 2) {
        switch (data['vehicle_type']?.toString()) {
          case 'bike':
            _selectedVehicle = 0;
            break;
          case 'cng':
            _selectedVehicle = 1;
            break;
          case 'car':
            _selectedVehicle = 2;
            break;
        }
      }

      _isWomenOnly = false;
      if (_selectedRideType != 2 &&
          (_selectedVehicle == 1 || _selectedVehicle == 2) &&
          data['women_only'] == true) {
        _isWomenOnly = true;
      }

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
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isCarpooling = _selectedRideType == 0;
    final bool isFullMonth = isCarpooling && _selectedPoolType == 1;
    final bool showWomenOnly = _selectedVehicle == 1 || _selectedVehicle == 2;

    return Stack(
      children: [
        Scaffold(
          backgroundColor: HomeColors.bg,
          body: SafeArea(
            bottom: false,
            child: SingleChildScrollView(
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
                            isSelected: _selectedRideType == 0,
                            onTap: () => _onRideTypeSelected(0),
                          ),
                          const SizedBox(width: 10),
                          RideTypeCard(
                            title: 'Ride Share',
                            subtitle: 'Private Direct',
                            icon: Icons.bolt,
                            iconColor: Colors.deepOrange,
                            isSelected: _selectedRideType == 1,
                            onTap: () => _onRideTypeSelected(1),
                          ),
                          const SizedBox(width: 10),
                          RideTypeCard(
                            title: 'Intercity',
                            subtitle: 'City to City',
                            icon: Icons.landscape,
                            iconColor: Colors.blue,
                            isSelected: _selectedRideType == 2,
                            onTap: () => _onRideTypeSelected(2),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (isCarpooling) ...[
                    _safeBuild(
                          () => PoolTypeToggle(
                        selectedIndex: _selectedPoolType,
                        onChanged: (i) => setState(() => _selectedPoolType = i),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  _safeBuild(
                        () => VehicleSelection(
                      selectedRideType: _selectedRideType,
                      selectedVehicle: _selectedVehicle,
                      onVehicleSelected: _onVehicleSelected,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (showWomenOnly) ...[
                    _safeBuild(
                          () => WomenOnlyToggle(
                        value: _isWomenOnly,
                        onChanged: (val) =>
                            setState(() => _isWomenOnly = val),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  _safeBuild(
                        () => RideForm(
                      isCarpooling: isCarpooling,
                      isFullMonth: isFullMonth,
                      pickupController: _pickupController,
                      dropoffController: _dropoffController,
                      onMapPressed: _openMapPicker,
                      onLocationSubmitted: _onLocationSubmitted,
                      startDate: _startDate,
                      endDate: _endDate,
                      morningPickupTime: _morningPickupTime,
                      eveningPickupTime: _eveningPickupTime,
                      onStartDateTap: () => _pickDate(isStart: true),
                      onEndDateTap: () => _pickDate(isStart: false),
                      onMorningTimeTap: () => _pickTime(isMorning: true),
                      onEveningTimeTap: () => _pickTime(isMorning: false),
                      onSearchPressed: _searchRide,
                    ),
                  ),
                ],
              ),
            ),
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