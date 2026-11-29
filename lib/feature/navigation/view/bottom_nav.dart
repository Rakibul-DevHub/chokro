import 'package:flutter/material.dart';
import '../../home/views/home_screen.dart';
import '../../profile/views/profile_screen.dart';
import '../../riders/views/riders_screen.dart';


// ==========================================
// MAIN NAVIGATION WIDGET
// ==========================================
class BottomNavBar extends StatefulWidget {
  // Allow passing an initial screen when navigating from OTP
  final Widget? initialScreen;

  const BottomNavBar({super.key, this.initialScreen});

  @override
  State<BottomNavBar> createState() => _BottomNavBarState();
}

class _BottomNavBarState extends State<BottomNavBar> {
  late Widget _currentScreen;

  // Theme Colors
  final Color _greenColor = const Color(0xFF22C55E);
  final Color _labelColor = const Color(0xFF697386);
  final Color _lightGreenBg = const Color(0xFFE8F8F0);

  @override
  void initState() {
    super.initState();
    // Default to HomeScreen if none is passed
    _currentScreen = widget.initialScreen ?? const HomeScreen();
  }

  // Helper function to determine active index based on the screen type
  int _getCurrentIndex() {
    if (_currentScreen is HomeScreen) return 0;
    if (_currentScreen is RidesScreen) return 1;
    if (_currentScreen is ProfileScreen) return 2;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 1. The Body displays whatever screen is currently selected
      body: _currentScreen,

      // 2. The Bottom Navigation Bar
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
          child: BottomNavigationBar(
            currentIndex: _getCurrentIndex(), // Automatically detects the active tab
            onTap: (index) {
              // Update the screen based on the tapped index
              setState(() {
                if (index == 0) {
                  _currentScreen = const HomeScreen();
                } else if (index == 1) {
                  _currentScreen = const RidesScreen();
                } else if (index == 2) {
                  _currentScreen = const ProfileScreen();
                }
              });
            },
            backgroundColor: Colors.white,
            selectedItemColor: _greenColor,
            unselectedItemColor: _labelColor,
            showUnselectedLabels: true,
            selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.normal, fontSize: 12),
            elevation: 0,
            type: BottomNavigationBarType.fixed,
            items: [
              BottomNavigationBarItem(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _getCurrentIndex() == 0 ? _lightGreenBg : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.home),
                ),
                label: 'Home',
              ),
              BottomNavigationBarItem(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _getCurrentIndex() == 1 ? _lightGreenBg : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.directions_car),
                ),
                label: 'Rides',
              ),
              BottomNavigationBarItem(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _getCurrentIndex() == 2 ? _lightGreenBg : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.person),
                ),
                label: 'Profile',
              ),
            ],
          ),
        ),
      ),
    );
  }
}