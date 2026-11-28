// lib/shared/screens/main_shell.dart
import 'package:flutter/material.dart';
import '../../core/app_models.dart';
import '../../passenger/screens/passenger_home_screen.dart';
import '../../passenger/screens/passenger_rides_screen.dart';
import '../../passenger/screens/passenger_profile_screen.dart';
import '../../driver/screens/driver_home_screen.dart';
import '../../driver/screens/driver_trips_screen.dart';
import '../../driver/screens/driver_earnings_screen.dart';
import '../../driver/screens/driver_profile_screen.dart';
import '../widgets/app_header.dart';
import '../widgets/bottom_nav.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _passengerIdx = 0;
  int _driverIdx = 0;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppState(),          // 👈 listens to global mode
      builder: (context, _) {
        final driver = AppState().mode == AppMode.driver;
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
                AppHeader(onToggleMode: () => AppState().toggleMode()),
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
      },
    );
  }
}