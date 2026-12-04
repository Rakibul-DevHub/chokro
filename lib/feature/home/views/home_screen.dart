import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controller/location_controller.dart';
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

  // 0 = Single Day, 1 = Full Month
  int _selectedPoolType = 0;

  // Office commute dates & pickup times (used for both Single Day and Full Month)
  DateTime _startDate = DateTime(2026, 12, 5);
  DateTime _endDate = DateTime(2027, 1, 4);
  TimeOfDay _morningPickupTime = const TimeOfDay(hour: 8, minute: 30);
  TimeOfDay _eveningPickupTime = const TimeOfDay(hour: 18, minute: 0);

  final LocationController _locController = Get.put(LocationController());

  String _formatDate(DateTime date) {
    return DateFormat('dd - MMM - yyyy').format(date);
  }

  String _formatTime(TimeOfDay time) {
    final now = DateTime.now();
    final dt = DateTime(now.year, now.month, now.day, time.hour, time.minute);
    return DateFormat('hh:mm a').format(dt);
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const SizedBox(height: 16),
              _buildRideTypes(),
              const SizedBox(height: 16),
              if (_selectedRideType == 0) ...[
                _buildPoolTypeToggle(),
                const SizedBox(height: 16),
              ],
              _buildVehicleSelection(),
              const SizedBox(height: 16),
              if (_selectedVehicle == 1 || _selectedVehicle == 2) ...[
                _buildWomenOnlyToggle(),
                const SizedBox(height: 16),
              ],
              _buildRideForm(),
            ],
          ),
        ),
      ),
    );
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
            controller: _locController.pickupController,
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
            controller: _locController.dropoffController,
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
                if (value.isNotEmpty) {
                  _locController.searchQuery.value = value;
                  Get.to(
                    () => MapPickerScreen(
                      isPickup: isPickup,
                      controller: _locController,
                    ),
                  );
                }
              },
            ),
          ),
          IconButton(
            icon: const Icon(Icons.map, color: Colors.blueGrey),
            onPressed: () {
              _locController.searchQuery.value = controller.text;
              Get.to(
                () => MapPickerScreen(
                  isPickup: isPickup,
                  controller: _locController,
                ),
              );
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
