import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth/controller/auth_controller.dart';
import '../../riders/controller/rides_controller.dart';
import 'personal_information_screen.dart';
import 'payment_methods_screen.dart';
import 'saved_addresses_screen.dart';
import 'help_support_screen.dart';
import 'safety/safety_center_screen.dart';
import 'legal_screens.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // Theme Colors
  final Color _bgColor = const Color(0xFFF7F9FC);
  final Color _textColor = const Color(0xFF1A1F36);
  final Color _labelColor = const Color(0xFF697386);
  final Color _greenColor = const Color(0xFF22C55E);
  final Color _lightGreenBg = const Color(0xFFE8F8F0);

  bool _pushNotifications = true;

  // ✅ Access the AuthController which holds the instant secure cache
  final AuthController _auth = Get.find<AuthController>();
  late final RidesController _ridesController;

  @override
  void initState() {
    super.initState();
    _ridesController = Get.isRegistered<RidesController>()
        ? Get.find<RidesController>()
        : Get.put(RidesController());
    _ridesController.fetchRides();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        // ✅ OBX listens to the cachedUser map. No loading needed.
        child: Obx(() {
          final user = _auth.cachedUser;

          // If cache is empty (e.g., first ever load or no internet), we fallback gracefully
          String displayName = user['name'] ?? 'User';
          String displayPhone = user['phone'] ??
              Supabase.instance.client.auth.currentUser?.phone ??
              'No phone';
          String displayNid = user['nid'] ?? '';

          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 30),
            child: Column(
              children: [
                const SizedBox(height: 20),
                _buildProfileHeader(displayName, displayPhone, displayNid),
                const SizedBox(height: 24),
                _buildStatsRow(),
                const SizedBox(height: 24),

                // --- ACCOUNT SETTINGS ---
                _buildSectionTitle('Account Settings'),
                _buildSettingsCard([
                  _buildSettingsTile(
                    Icons.person_outline,
                    'Personal Information',
                    'Name, phone, NID',
                    onTap: () async {
                      await Get.to(() => PersonalInformationScreen(
                        currentName: displayName,
                        currentPhone: displayPhone,
                        currentNid: displayNid,
                      ));
                      // ✅ Refresh cache in background after returning
                      _auth.refreshProfile();
                    },
                  ),
                  // _buildSettingsTile(
                  //   Icons.account_balance_wallet_outlined,
                  //   'Payment Methods',
                  //   'bKash, Nagad, Cards',
                  //   onTap: () => Get.to(() => const PaymentMethodsScreen()),
                  // ),
                  _buildSettingsTile(
                    Icons.location_on_outlined,
                    'Saved Addresses',
                    'Home, Office',
                    onTap: () => Get.to(() => const SavedAddressesScreen()),
                  ),
                ]),

                const SizedBox(height: 24),
                _buildSectionTitle('Preferences'),
                _buildSettingsCard([
                  _buildSwitchTile(
                      Icons.notifications_none,
                      'Push Notifications',
                      _pushNotifications, (val) {
                    setState(() => _pushNotifications = val);
                  }),
                ]),

                const SizedBox(height: 24),
                _buildSectionTitle('Support & Legal'),
                _buildSettingsCard([
                  _buildSettingsTile(
                    Icons.help_outline,
                    'Help & Support',
                    'FAQ, Contact Us',
                    onTap: () => Get.to(() => const HelpSupportScreen()),
                  ),
                  _buildSettingsTile(
                    Icons.shield_outlined,
                    'Safety Center',
                    'Emergency contacts',
                    onTap: () => Get.to(() => const SafetyCenterScreen()),
                  ),
                  _buildSettingsTile(
                    Icons.privacy_tip_outlined,
                    'Privacy Policy',
                    '',
                    onTap: () => Get.to(() => const PrivacyPolicyScreen()),
                  ),
                  _buildSettingsTile(
                    Icons.description_outlined,
                    'Terms of Service',
                    '',
                    onTap: () => Get.to(() => const TermsOfServiceScreen()),
                  ),
                ]),

                const SizedBox(height: 32),
                _buildLogoutButton(),
                const SizedBox(height: 10),
                Text('Version 2.0.1',
                    style: TextStyle(color: _labelColor, fontSize: 12)),
              ],
            ),
          );
        }),
      ),
    );
  }

  // --- WIDGET BUILDERS ---

  Widget _buildProfileHeader(String name, String phone, String nid) {
    return Column(
      children: [
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            color: _greenColor,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
            boxShadow: [
              BoxShadow(
                  color: _greenColor.withOpacity(0.3),
                  blurRadius: 15,
                  offset: const Offset(0, 5)),
            ],
          ),
          child: Center(
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : 'U',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 40,
                  fontWeight: FontWeight.bold),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(name,
            style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: _textColor)),
        const SizedBox(height: 4),
        Text(phone, style: TextStyle(fontSize: 14, color: _labelColor)),
      ],
    );
  }

  Widget _buildStatsRow() {
    final completedRides = _ridesController.isLoading.value &&
            _ridesController.rides.isEmpty
        ? '...'
        : '${_ridesController.completedCount}';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          children: [
            Text(
              completedRides,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: _textColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Completed Rides',
              style: TextStyle(
                fontSize: 12,
                color: _labelColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 24, bottom: 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: _labelColor,
              letterSpacing: 0.5),
        ),
      ),
    );
  }

  Widget _buildSettingsCard(List<Widget> children) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildSettingsTile(IconData icon, String title, String subtitle,
      {required VoidCallback onTap}) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
            color: _lightGreenBg, borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: _greenColor, size: 20),
      ),
      title: Text(title,
          style: TextStyle(
              fontSize: 15, fontWeight: FontWeight.w600, color: _textColor)),
      subtitle: subtitle.isNotEmpty
          ? Text(subtitle,
          style: TextStyle(fontSize: 12, color: _labelColor))
          : null,
      trailing: Icon(Icons.chevron_right, color: Colors.grey.shade400),
      onTap: onTap,
    );
  }

  Widget _buildSwitchTile(
      IconData icon, String title, bool value, Function(bool) onChanged) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
            color: _lightGreenBg, borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: _greenColor, size: 20),
      ),
      title: Text(title,
          style: TextStyle(
              fontSize: 15, fontWeight: FontWeight.w600, color: _textColor)),
      trailing: Switch(
          value: value, onChanged: onChanged, activeColor: _greenColor),
    );
  }

  Widget _buildLogoutButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: OutlinedButton(
          onPressed: () async {
            final shouldLogout = await Get.dialog<bool>(
              AlertDialog(
                title: const Text('Log Out'),
                content: const Text('Are you sure you want to log out?'),
                actions: [
                  TextButton(
                      onPressed: () => Get.back(result: false),
                      child: const Text('Cancel')),
                  TextButton(
                      onPressed: () => Get.back(result: true),
                      child: const Text('Logout',
                          style: TextStyle(color: Colors.red))),
                ],
              ),
            );
            if (shouldLogout == true) {
              await _auth.logout(); // ✅ Use the AuthController
            }
          },
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.red,
            side: const BorderSide(color: Colors.red),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text('Log Out',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }
}