import 'package:flutter/material.dart';
import '../../../passenger/screens/passenger_home_screen.dart';
import '../../../passenger/screens/passenger_rides_screen.dart';
import '../../../passenger/screens/passenger_profile_screen.dart';
import '../../../driver/screens/driver_home_screen.dart';
import '../../../driver/screens/driver_trips_screen.dart';
import '../../../driver/screens/driver_earnings_screen.dart';
import '../../../driver/screens/driver_profile_screen.dart';
import '../../core/models.dart';
import '../../core/models.dart';
import '../../core/models.dart';
import '../../widgets/app_header.dart';
import '../widgets/bottom_nav.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _passengerIdx = 0;
  int _driverIdx = 0;

  void _toggleMode() {
    setState(() {
      AppState.mode =
      AppState.mode == AppMode.passenger ? AppMode.driver : AppMode.passenger;
    });
  }

  @override
  Widget build(BuildContext context) {
    final driver = AppState.mode == AppMode.driver;
    final pages = driver
        ? const [
      DriverHomeScreen(),
      DriverTripsScreen(),
      DriverEarningsScreen(),
      DriverProfileScreen(),
    ]
        : const [
      PassengerHomeScreen(),
      PassengerRidesScreen(),
      PassengerProfileScreen(),
    ];
    final idx = driver ? _driverIdx : _passengerIdx;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppHeader(onToggleMode: _toggleMode),
            Expanded(child: IndexedStack(index: idx, children: pages)),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: BottomNav(
          passengerIndex: _passengerIdx,
          driverIndex: _driverIdx,
          onPassengerTap: (i) => setState(() => _passengerIdx = i),
          onDriverTap: (i) => setState(() => _driverIdx = i),
        ),
      ),
    );
  }
}