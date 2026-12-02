import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth/controller/auth_controller.dart';
import '../../auth/views/signup.dart';
import 'edit_profile_screen.dart';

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

  // Dummy State for toggles
  bool _pushNotifications = true;
  bool _darkMode = false;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      // ✅ ডেটাবেস থেকে ডেটা আনবে
      future: _getUserProfile(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        final userData = snapshot.data;

        // ✅ ডেটাবেসে নাম থাকলে সেটা দেখাবে, না থাকলে ফোন নম্বরের শেষ ৪ ডিজিট দেখাবে
        String displayName = userData?['name'] ?? '';
        String displayPhone = userData?['phone'] ?? Supabase.instance.client.auth.currentUser?.phone ?? 'No phone';

        if (displayName.isEmpty) {
          displayName = displayPhone.length >= 4 ? 'User ${displayPhone.substring(displayPhone.length - 4)}' : 'User';
        }

        return Scaffold(
          backgroundColor: _bgColor,
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 30),
              child: Column(
                children: [
                  const SizedBox(height: 20),

                  // --- 1. PROFILE HEADER ---
                  _buildProfileHeader(displayName, displayPhone),
                  const SizedBox(height: 24),

                  // --- 2. STATS ROW ---
                  _buildStatsRow(),
                  const SizedBox(height: 24),

                  // --- 3. SETTINGS SECTIONS ---
                  _buildSectionTitle('Account Settings'),
                  _buildSettingsCard([
                    _buildSettingsTile(Icons.person_outline, 'Personal Information', 'Name, email, phone'),
                    _buildSettingsTile(Icons.account_balance_wallet_outlined, 'Payment Methods', 'bKash, Nagad, Cards'),
                    _buildSettingsTile(Icons.location_on_outlined, 'Saved Addresses', 'Home, Office'),
                  ]),

                  const SizedBox(height: 24),
                  _buildSectionTitle('Preferences'),
                  _buildSettingsCard([
                    _buildSwitchTile(Icons.notifications_none, 'Push Notifications', _pushNotifications, (val) {
                      setState(() => _pushNotifications = val);
                    }),
                  ]),

                  const SizedBox(height: 24),
                  _buildSectionTitle('Support & Legal'),
                  _buildSettingsCard([
                    _buildSettingsTile(Icons.help_outline, 'Help & Support', 'FAQ, Contact Us'),
                    _buildSettingsTile(Icons.shield_outlined, 'Safety Center', 'Emergency contacts'),
                    _buildSettingsTile(Icons.privacy_tip_outlined, 'Privacy Policy', ''),
                    _buildSettingsTile(Icons.description_outlined, 'Terms of Service', ''),
                  ]),

                  const SizedBox(height: 32),

                  // --- 4. LOGOUT BUTTON ---
                  Padding(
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
                                  child: const Text('Cancel'),
                                ),
                                TextButton(
                                  onPressed: () => Get.back(result: true),
                                  child: const Text('Logout', style: TextStyle(color: Colors.red)),
                                ),
                              ],
                            ),
                          );

                          if (shouldLogout == true) {
                            final authController = Get.find<AuthController>();
                            await authController.logout();
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Log Out',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Version 1.0.0',
                    style: TextStyle(color: _labelColor, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ✅ Supabase থেকে আসল ডেটা আনার ফাংশন
  Future<Map<String, dynamic>?> _getUserProfile() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return null;

    try {
      final response = await Supabase.instance.client
          .from('users')
          .select()
          .eq('id', user.id)
          .maybeSingle();
      return response;
    } catch (e) {
      print('Error fetching profile: $e');
      return null;
    }
  }

  // --- PROFILE HEADER ---
  Widget _buildProfileHeader(String name, String phone) {
    return Column(
      children: [
        // Avatar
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
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Center(
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : 'U',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 40,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Name & Phone
        Text(
          name,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: _textColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          phone,
          style: TextStyle(
            fontSize: 14,
            color: _labelColor,
          ),
        ),
        const SizedBox(height: 12),

        // Edit Profile Button
        TextButton(
          onPressed: () async {
            // ✅ Edit Profile স্ক্রিনে ডাইনামিক ডেটা পাস করা
            await Get.to(() => EditProfileScreen(
              currentName: name,
              currentPhone: phone,
            ));

            // এডিট করে ফিরে আসার পর স্ক্রিন রিফ্রেশ হবে
            if (mounted) setState(() {});
          },
          child: Text(
            'Edit Profile',
            style: TextStyle(
              color: _greenColor,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  // --- STATS ROW ---
  Widget _buildStatsRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          _buildStatItem('35', 'Total Rides'),
          Container(height: 30, width: 1, color: Colors.grey.shade300),
          _buildStatItem('TK 8480', 'Total Saved'),
          Container(height: 30, width: 1, color: Colors.grey.shade300),
          _buildStatItem("4.9", 'Rating'),
        ],
      ),
    );
  }

  Widget _buildStatItem(String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: _textColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: _labelColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // --- SECTION TITLE ---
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
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }

  // --- SETTINGS CARD WRAPPER ---
  Widget _buildSettingsCard(List<Widget> children) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: children,
      ),
    );
  }

  // --- SETTINGS TILE ---
  Widget _buildSettingsTile(IconData icon, String title, String subtitle) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: _lightGreenBg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: _greenColor, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: _textColor,
        ),
      ),
      subtitle: subtitle.isNotEmpty
          ? Text(
        subtitle,
        style: TextStyle(fontSize: 12, color: _labelColor),
      )
          : null,
      trailing: Icon(Icons.chevron_right, color: Colors.grey.shade400),
      onTap: () {
        // TODO: Navigate to respective screens
      },
    );
  }

  // --- SWITCH TILE ---
  Widget _buildSwitchTile(IconData icon, String title, bool value, Function(bool) onChanged) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: _lightGreenBg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: _greenColor, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: _textColor,
        ),
      ),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeColor: _greenColor,
      ),
    );
  }
}