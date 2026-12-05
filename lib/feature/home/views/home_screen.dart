import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controller/location_controller.dart';
import '../widget/ai_ride_agent_widget.dart';
import 'map_picker_screen.dart';

class HomeScreen extends StatefulWidget {
  final Function(int)? onTabChange;

  const HomeScreen({super.key, this.onTabChange});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final Color _bgColor = const Color(0xFFF7F9FC);
  final Color _textColor = const Color(0xFF1A1F36);
  final Color _labelColor = const Color(0xFF697386);
  final Color _greenColor = const Color(0xFF22C55E);
  final Color _lightGreenBg = const Color(0xFFE8F8F0);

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

  String _formatDate(DateTime date) =>
      DateFormat('dd - MMM - yyyy').format(date);

  String _formatTime(TimeOfDay time) {
    final now = DateTime.now();
    final dt = DateTime(now.year, now.month, now.day, time.hour, time.minute);
    return DateFormat('hh:mm a').format(dt);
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
    return Stack(
      children: [
        Scaffold(
          backgroundColor: _bgColor,
          body: SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _safeBuild(_buildHeader),
                  const SizedBox(height: 16),
                  _safeBuild(_buildRideTypes),
                  const SizedBox(height: 16),
                  if (_selectedRideType == 0) ...[
                    _safeBuild(_buildPoolTypeToggle),
                    const SizedBox(height: 16),
                  ],
                  _safeBuild(_buildVehicleSelection),
                  const SizedBox(height: 16),
                  if (_selectedVehicle == 1 || _selectedVehicle == 2) ...[
                    _safeBuild(_buildWomenOnlyToggle),
                    const SizedBox(height: 16),
                  ],
                  _safeBuild(_buildRideForm),
                ],
              ),
            ),
          ),
        ),
        AiRideAgentWidget(
          geminiApiKey: dotenv.isInitialized ? dotenv.env['GEMINI_API_KEY'] : null,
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

  Widget _buildHeader() {
    final user = Supabase.instance.client.auth.currentUser;

    return Container(
      padding: const EdgeInsets.only(left: 20, right: 20, top: 20, bottom: 24),
      decoration: BoxDecoration(
        color: _greenColor,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Text(
                    'Chokro',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Image.network(
                    'https://cdn-icons-png.flaticon.com/512/3097/3097180.png',
                    height: 24,
                    errorBuilder: (context, error, stackTrace) => const Icon(
                      Icons.directions_car,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          FutureBuilder<Map<String, dynamic>?>(
            future: user != null
                ? Supabase.instance.client
                .from('users')
                .select('name')
                .eq('id', user.id)
                .maybeSingle()
                : Future.value(null),
            builder: (context, snapshot) {
              String displayName = 'User';
              if (snapshot.hasData && snapshot.data != null) {
                displayName = snapshot.data!['name']?.toString() ?? 'User';
              }
              return Text(
                'Good morning, $displayName',
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRideTypes() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _buildRideTypeCard(
            0,
            'Carpooling',
            'Save up to 60%',
            Icons.eco,
            Colors.orange,
          ),
          const SizedBox(width: 10),
          _buildRideTypeCard(
            1,
            'Ride Share',
            'Private Direct',
            Icons.bolt,
            Colors.deepOrange,
          ),
          const SizedBox(width: 10),
          _buildRideTypeCard(
            2,
            'Intercity',
            'City to City',
            Icons.landscape,
            Colors.blue,
          ),
        ],
      ),
    );
  }

  Widget _buildRideTypeCard(
      int index,
      String title,
      String subtitle,
      IconData icon,
      Color iconColor,
      ) {
    final bool isSelected = _selectedRideType == index;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedRideType = index;
            if (index == 0) _selectedPoolType = 0;
            if (index == 2) {
              _selectedVehicle = 2;
              _isWomenOnly = false;
            }
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? _greenColor : Colors.grey.shade300,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: iconColor, size: 16),
                  const SizedBox(width: 4),
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: _textColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(fontSize: 10, color: _labelColor),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPoolTypeToggle() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          _buildPoolToggleItem(0, 'Single Day', Icons.calendar_today),
          _buildPoolToggleItem(1, 'Full Month', Icons.calendar_month),
        ],
      ),
    );
  }

  Widget _buildPoolToggleItem(int index, String text, IconData icon) {
    final bool isSelected = _selectedPoolType == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedPoolType = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? _bgColor : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected ? Colors.blue : Colors.grey,
              ),
              const SizedBox(height: 4),
              Text(
                text,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  fontSize: 11,
                  color: isSelected ? _textColor : _labelColor,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVehicleSelection() {
    if (_selectedRideType == 2) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            _buildVehicleCard(2, 'Car', Icons.directions_car, Colors.blue),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _buildVehicleCard(0, 'Bike', Icons.motorcycle, Colors.red),
          const SizedBox(width: 12),
          _buildVehicleCard(1, 'CNG', Icons.electric_rickshaw, Colors.green),
          const SizedBox(width: 12),
          _buildVehicleCard(2, 'Car', Icons.directions_car, Colors.blue),
        ],
      ),
    );
  }

  Widget _buildVehicleCard(
      int index,
      String label,
      IconData icon,
      Color iconColor,
      ) {
    final bool isSelected = _selectedVehicle == index;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedVehicle = index;
            if (index == 0) _isWomenOnly = false;
          });
        },
        child: Container(
          height: 80,
          decoration: BoxDecoration(
            color: isSelected ? _lightGreenBg : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? _greenColor : Colors.grey.shade300,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: iconColor, size: 32),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: _textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWomenOnlyToggle() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Text('👩‍🦰', style: TextStyle(fontSize: 24)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Women Only',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: _textColor,
                  ),
                ),
                Text(
                  'Trusted female co-riders',
                  style: TextStyle(fontSize: 11, color: _labelColor),
                ),
              ],
            ),
          ),
          Switch(
            value: _isWomenOnly,
            onChanged: (val) => setState(() => _isWomenOnly = val),
            activeColor: _greenColor,
          ),
        ],
      ),
    );
  }

  Widget _buildRideForm() {
    final bool isCarpooling = _selectedRideType == 0;
    final bool isFullMonth = isCarpooling && _selectedPoolType == 1;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.route, color: Colors.orange, size: 20),
              SizedBox(width: 6),
              Text(
                'Find a ride now',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'PICKUP',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 6),
          _buildLocationInput(
            controller: _pickupController,
            hint: 'Select pickup location',
            dotColor: Colors.green,
            isPickup: true,
          ),
          const SizedBox(height: 16),
          const Text(
            'DROPOFF',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 6),
          _buildLocationInput(
            controller: _dropoffController,
            hint: 'Select dropoff location',
            dotColor: Colors.red,
            isPickup: false,
          ),
          if (isCarpooling && !isFullMonth) ...[
            const SizedBox(height: 16),
            const Text(
              'COMMUTE DATE',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 6),
            _buildDateTimeInput(
              _formatDate(_startDate),
              Icons.calendar_today,
              onTap: () => _pickDate(isStart: true),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'MORNING PICKUP',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _buildDateTimeInput(
                        _formatTime(_morningPickupTime),
                        Icons.wb_sunny_outlined,
                        onTap: () => _pickTime(isMorning: true),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'EVENING PICKUP',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _buildDateTimeInput(
                        _formatTime(_eveningPickupTime),
                        Icons.nights_stay_outlined,
                        onTap: () => _pickTime(isMorning: false),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          if (isFullMonth) ...[
            const SizedBox(height: 16),
            const Text(
              'START DATE & MORNING PICKUP',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _buildDateTimeInput(
                    _formatDate(_startDate),
                    Icons.calendar_month,
                    onTap: () => _pickDate(isStart: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildDateTimeInput(
                    _formatTime(_morningPickupTime),
                    Icons.wb_sunny_outlined,
                    onTap: () => _pickTime(isMorning: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'END DATE & EVENING PICKUP',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _buildDateTimeInput(
                    _formatDate(_endDate),
                    Icons.calendar_month,
                    onTap: () => _pickDate(isStart: false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildDateTimeInput(
                    _formatTime(_eveningPickupTime),
                    Icons.nights_stay_outlined,
                    onTap: () => _pickTime(isMorning: false),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: () {},
              style: ElevatedButton.styleFrom(
                backgroundColor: _greenColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Search Ride',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationInput({
    required TextEditingController controller,
    required String hint,
    required Color dotColor,
    required bool isPickup,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: _bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.circle, color: dotColor, size: 12),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              style: TextStyle(color: _textColor, fontSize: 14),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(color: _labelColor, fontSize: 14),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onSubmitted: (value) {
                if (value.isNotEmpty && _locController != null) {
                  _locController!.searchQuery.value = value;
                  Get.to(
                        () => MapPickerScreen(
                      isPickup: isPickup,
                      controller: _locController!,
                    ),
                  );
                }
              },
            ),
          ),
          IconButton(
            icon: const Icon(Icons.map, color: Colors.blueGrey),
            onPressed: () {
              if (_locController != null) {
                _locController!.searchQuery.value = controller.text;
                Get.to(
                      () => MapPickerScreen(
                    isPickup: isPickup,
                    controller: _locController!,
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDateTimeInput(
      String text,
      IconData icon, {
        VoidCallback? onTap,
      }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: _bgColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                text,
                style: TextStyle(
                  color: _textColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            Icon(icon, color: _labelColor, size: 18),
          ],
        ),
      ),
    );
  }
}