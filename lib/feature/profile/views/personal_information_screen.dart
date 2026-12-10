import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum Gender {
  male('male', 'Male'),
  female('female', 'Female'),
  other('other', 'Other');

  const Gender(this.dbValue, this.label);
  final String dbValue;
  final String label;

  /// Tolerant of casing, whitespace, and the shorthand variants some
  /// backends store (m/f/o, M/F/O, "Male"/"Female"/"Other").
  static Gender? fromDb(String? raw) {
    if (raw == null) return null;
    final v = raw.trim().toLowerCase();
    switch (v) {
      case 'male':
      case 'm':
        return Gender.male;
      case 'female':
      case 'f':
        return Gender.female;
      case 'other':
      case 'o':
      case 'prefer not to say':
      case 'prefer_not_to_say':
        return Gender.other;
      default:
        return null;
    }
  }
}

class PersonalInformationScreen extends StatefulWidget {
  final String currentName;
  final String currentPhone;
  final String currentNid;
  final String currentGender;

  const PersonalInformationScreen({
    super.key,
    required this.currentName,
    required this.currentPhone,
    required this.currentNid,
    this.currentGender = '',
  });

  @override
  State<PersonalInformationScreen> createState() =>
      _PersonalInformationScreenState();
}

class _PersonalInformationScreenState extends State<PersonalInformationScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _nidController;

  Gender? _gender;
  bool _isLoading = false;
  bool _isFetching = false;

  /// Prevents the server refresh from stomping on whatever the user is
  /// currently typing. Set to true on the first edit.
  bool _hasUserEdited = false;

  // Theme Colors
  final Color _bgColor = const Color(0xFFF7F9FC);
  final Color _textColor = const Color(0xFF1A1F36);
  final Color _labelColor = const Color(0xFF697386);
  final Color _greenColor = const Color(0xFF22C55E);

  @override
  void initState() {
    super.initState();
    // Hydrate immediately from the values the parent already had, so the
    // screen never flashes empty.
    _nameController = TextEditingController(text: widget.currentName);
    _phoneController = TextEditingController(text: widget.currentPhone);
    _nidController = TextEditingController(text: widget.currentNid);
    _gender = Gender.fromDb(widget.currentGender);

    // Then refresh from the server (authoritative).
    _loadProfileFromServer();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _nidController.dispose();
    super.dispose();
  }

  // -----------------------------------------------------------------
  // LOAD FROM SERVER
  // -----------------------------------------------------------------

  Future<void> _loadProfileFromServer() async {
    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser;
    if (user == null) return;

    setState(() => _isFetching = true);
    try {
      final row = await supabase
          .from('users')
          .select('name, phone, nid, gender')
          .eq('id', user.id)
          .maybeSingle();

      if (!mounted || row == null) return;

      final name = (row['name'] as String?)?.trim() ?? '';
      final phone = (row['phone'] as String?)?.trim() ?? '';
      final nid = (row['nid'] as String?)?.trim() ?? '';
      final genderRaw = row['gender'] as String?;

      setState(() {
        // Only overwrite fields the user hasn't touched yet, so an in-flight
        // edit isn't lost. (In practice this screen opens fresh, but be safe.)
        if (!_hasUserEdited) {
          if (name.isNotEmpty) _nameController.text = name;
          if (nid.isNotEmpty) _nidController.text = nid;
        }
        if (phone.isNotEmpty) _phoneController.text = phone;

        // Gender is a dropdown selection, not free text — always take the
        // server value when present. DropdownButtonFormField will rebuild
        // because `_gender` changed inside setState.
        final parsed = Gender.fromDb(genderRaw);
        if (parsed != null) {
          _gender = parsed;
        } else if (genderRaw != null && genderRaw.trim().isNotEmpty) {
          // Server has something we don't recognise. Leave _gender as-is
          // (likely from widget.currentGender) so the user can still pick.
          debugPrint('Unknown gender value from server: "$genderRaw"');
        }
      });
    } catch (e) {
      debugPrint('Failed to load profile from server: $e');
    } finally {
      if (mounted) setState(() => _isFetching = false);
    }
  }

  // -----------------------------------------------------------------
  // VALIDATION HELPERS
  // -----------------------------------------------------------------

  String? _validateNid(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return null;
    if (!RegExp(r'^\d+$').hasMatch(v)) {
      return 'NID must contain digits only';
    }
    const allowed = {10, 13, 17};
    if (!allowed.contains(v.length)) {
      return 'NID must be 10, 13, or 17 digits';
    }
    return null;
  }

  String? _validateGender(Gender? value) {
    if (value == null) return 'Please select your gender';
    return null;
  }

  // -----------------------------------------------------------------
  // SAVE FLOW
  // -----------------------------------------------------------------

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    final newName = _nameController.text.trim();
    final newNid = _nidController.text.trim();
    final newGender = _gender!;

    final confirmed = await _showConfirmDialog(
      newName: newName,
      newNid: newNid,
      newGender: newGender,
    );
    if (confirmed != true) return;

    final finalConfirm = await _showFinalVerifyAlert(
      newName: newName,
      newNid: newNid,
      newGender: newGender,
    );
    if (finalConfirm != true) return;

    await _persistProfile(
      newName: newName,
      newNid: newNid,
      newGender: newGender,
    );
  }

  Future<bool?> _showConfirmDialog({
    required String newName,
    required String newNid,
    required Gender newGender,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Confirm changes',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Please review your updated details:',
              style: TextStyle(fontSize: 13.5, color: Color(0xFF697386)),
            ),
            const SizedBox(height: 12),
            _summaryRow('Name', newName),
            const SizedBox(height: 6),
            _summaryRow('NID', newNid.isEmpty ? '—' : newNid),
            const SizedBox(height: 6),
            _summaryRow('Gender', newGender.label),
            const SizedBox(height: 6),
            _summaryRow(
              'Phone',
              widget.currentPhone.isEmpty ? '—' : widget.currentPhone,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _greenColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  Future<bool?> _showFinalVerifyAlert({
    required String newName,
    required String newNid,
    required Gender newGender,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon: const Icon(Icons.verified_user_outlined,
            color: Color(0xFF22C55E), size: 36),
        title: const Text(
          'Final verification',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Are you sure you want to submit these details?\n\n'
              'Name: $newName\n'
              'NID: ${newNid.isEmpty ? '—' : newNid}\n'
              'Gender: ${newGender.label}\n\n'
              'This action will update your profile.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13.5, height: 1.45),
        ),
        actionsAlignment: MainAxisAlignment.spaceBetween,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Go back'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _greenColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Yes, submit'),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 60,
          child: Text(
            '$label:',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF697386),
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: Color(0xFF1A1F36),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _persistProfile({
    required String newName,
    required String newNid,
    required Gender newGender,
  }) async {
    setState(() => _isLoading = true);

    try {
      final supabase = Supabase.instance.client;
      final user = supabase.auth.currentUser;

      if (user != null) {
        await supabase.from('users').update({
          'name': newName,
          'nid': newNid,
          'gender': newGender.dbValue,
        }).eq('id', user.id);

        Get.back();

        Get.snackbar(
          'Success',
          'Information updated successfully',
          backgroundColor: _greenColor,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM,
          duration: const Duration(seconds: 3),
          margin: const EdgeInsets.all(16),
          borderRadius: 12,
        );
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to update information: $e',
        backgroundColor: Colors.red,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        margin: const EdgeInsets.all(16),
        borderRadius: 12,
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // -----------------------------------------------------------------
  // BUILD
  // -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      appBar: AppBar(
        backgroundColor: _bgColor,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Color(0xFF1A1F36), size: 20),
          onPressed: () => Get.back(),
        ),
        title: Text(
          'Personal Information',
          style: TextStyle(
            color: _textColor,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    Center(
                      child: Container(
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
                            _nameController.text.trim().isNotEmpty
                                ? _nameController.text.trim()[0].toUpperCase()
                                : 'U',
                            style: const TextStyle(
                              fontSize: 40,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('Full Name'),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            style: TextStyle(
                                color: _textColor,
                                fontSize: 15,
                                fontWeight: FontWeight.w500),
                            decoration: _buildInputDecoration(
                              icon: Icons.person_outline,
                              hint: 'Enter your full name',
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Name cannot be empty';
                              }
                              if (value.trim().length < 3) {
                                return 'Name must be at least 3 characters';
                              }
                              return null;
                            },
                            onChanged: (val) {
                              _hasUserEdited = true;
                              setState(() {});
                            },
                          ),
                          const SizedBox(height: 20),

                          _buildLabel('Gender'),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<Gender>(
                            // `value` is the single source of truth. Because
                            // `_loadProfileFromServer` updates `_gender` inside
                            // setState, the dropdown reflects the server value
                            // on the next rebuild.
                            value: _gender,
                            isExpanded: true,
                            decoration: _buildInputDecoration(
                              icon: Icons.wc_outlined,
                              hint: 'Select your gender',
                            ),
                            icon: const Icon(Icons.keyboard_arrow_down,
                                color: Color(0xFF697386)),
                            style: TextStyle(
                                color: _textColor,
                                fontSize: 15,
                                fontWeight: FontWeight.w500),
                            items: [
                              for (final g in Gender.values)
                                DropdownMenuItem<Gender>(
                                  value: g,
                                  child: Text(g.label),
                                ),
                            ],
                            onChanged: (val) {
                              _hasUserEdited = true;
                              setState(() => _gender = val);
                            },
                            validator: _validateGender,
                          ),
                          const SizedBox(height: 20),

                          _buildLabel('Phone Number'),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _phoneController,
                            enabled: false,
                            style: TextStyle(
                                color: _labelColor,
                                fontSize: 15,
                                fontWeight: FontWeight.w500),
                            decoration: _buildInputDecoration(
                              icon: Icons.phone_outlined,
                              isDisabled: true,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Phone number cannot be changed.',
                            style: TextStyle(
                                fontSize: 11,
                                color: _labelColor,
                                fontStyle: FontStyle.italic),
                          ),
                          const SizedBox(height: 20),

                          _buildLabel('National ID (NID)'),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _nidController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(17),
                            ],
                            style: TextStyle(
                                color: _textColor,
                                fontSize: 15,
                                fontWeight: FontWeight.w500),
                            decoration: _buildInputDecoration(
                              icon: Icons.badge_outlined,
                              hint: 'Enter 10, 13, or 17 digit NID',
                            ),
                            validator: _validateNid,
                            onChanged: (_) => _hasUserEdited = true,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'NID must be 10, 13, or 17 digits (numbers only).',
                            style: TextStyle(
                                fontSize: 11,
                                color: _labelColor,
                                fontStyle: FontStyle.italic),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 40),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _saveProfile,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _greenColor,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          disabledBackgroundColor:
                          _greenColor.withOpacity(0.5),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2.5),
                        )
                            : const Text(
                          'Save Changes',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_isFetching)
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(minHeight: 2),
              ),
          ],
        ),
      ),
    );
  }

  // --- HELPER WIDGETS ---

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: TextStyle(
          fontSize: 13, fontWeight: FontWeight.w600, color: _labelColor),
    );
  }

  InputDecoration _buildInputDecoration({
    required IconData icon,
    String? hint,
    bool isDisabled = false,
  }) {
    return InputDecoration(
      prefixIcon: Icon(icon,
          color: isDisabled ? Colors.grey.shade400 : _greenColor, size: 20),
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
      filled: true,
      fillColor: isDisabled ? Colors.grey.shade100 : _bgColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade200),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _greenColor, width: 1.5),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade200),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red, width: 1),
      ),
    );
  }
}