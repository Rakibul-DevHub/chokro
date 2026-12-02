import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../controller/auth_controller.dart';
import 'otp_screen.dart'; // 👈 OTP স্ক্রিনের সঠিক পাথ

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();

  // ডেমো টেস্টিংয়ের সুবিধার্থে ডিফল্ট ভ্যালু দেওয়া আছে, চাইলে খালিও করতে পারেন
  final _nameController = TextEditingController(text: "Tanvir");
  final _mobileController = TextEditingController(text: "01960630334");

  final AuthController _authController = Get.put(AuthController());

  final Color _bgColor = const Color(0xFFF7F9FC);
  final Color _textColor = const Color(0xFF1A1F36);
  final Color _labelColor = const Color(0xFF697386);
  final Color _greenColor = const Color(0xFF22C55E);

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      final mobile = _mobileController.text.trim();
      final name = _nameController.text.trim();

      // ১. Supabase-এ OTP পাঠানো (নাম সহ)
      _authController.sendOtp(mobile, name);

      // ২. OTP স্ক্রিনে যাওয়া (নাম এবং মোবাইল নম্বর পাস করে)
      Get.to(() => OtpScreen(
        mobileNumber: mobile,
        name: name,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 20),

                // Car Icon
                Center(
                  child: Image.network(
                    'https://cdn-icons-png.flaticon.com/512/3097/3097180.png',
                    height: 60,
                    errorBuilder: (context, error, stackTrace) {
                      return const Icon(Icons.directions_car, size: 60, color: Colors.green);
                    },
                  ),
                ),
                const SizedBox(height: 20),

                // Title
                Center(
                  child: Text(
                    'Create Account',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: _textColor),
                  ),
                ),
                const SizedBox(height: 8),

                // Subtitle
                Center(
                  child: Text(
                    'Ride together, save together',
                    style: TextStyle(fontSize: 14, color: _labelColor, fontWeight: FontWeight.w500),
                  ),
                ),
                const SizedBox(height: 40),

                // Full Name
                Text(
                  'FULL NAME',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _labelColor, letterSpacing: 0.5),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  style: TextStyle(color: _textColor, fontSize: 16),
                  decoration: _inputDecoration('John Doe'),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return 'Please enter your name';
                    return null;
                  },
                ),
                const SizedBox(height: 20),

                // Mobile Number
                Text(
                  'MOBILE NUMBER',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _labelColor, letterSpacing: 0.5),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _mobileController,
                  keyboardType: TextInputType.phone,
                  maxLength: 11,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: TextStyle(color: _textColor, fontSize: 16),
                  decoration: _inputDecoration('01XXXXXXXXX', hideCounter: true),
                  validator: (value) {
                    final v = value?.trim() ?? '';
                    if (v.isEmpty || !RegExp(r'^01\d{9}$').hasMatch(v)) {
                      return 'Phone must be 11 digits (starting with 01)';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),

                // Send OTP Button
                Obx(() => SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _authController.isLoading.value ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _greenColor,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      disabledBackgroundColor: _greenColor.withOpacity(0.5),
                    ),
                    child: _authController.isLoading.value
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text(
                      'Send OTP →',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ),
                )),
                const SizedBox(height: 20),

                // Footer Text
                Center(
                  child: Text.rich(
                    TextSpan(
                      text: 'By signing up you agree to our ',
                      style: TextStyle(color: _labelColor, fontSize: 12),
                      children: [
                        TextSpan(
                          text: 'Terms',
                          style: TextStyle(color: _textColor, fontWeight: FontWeight.bold, decoration: TextDecoration.underline),
                        ),
                        const TextSpan(text: ' & '),
                        TextSpan(
                          text: 'Privacy Policy',
                          style: TextStyle(color: _textColor, fontWeight: FontWeight.bold, decoration: TextDecoration.underline),
                        ),
                      ],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Custom Input Decoration
  InputDecoration _inputDecoration(String hint, {bool hideCounter = false}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: _labelColor.withOpacity(0.5)),
      filled: true,
      fillColor: Colors.white,
      counterText: hideCounter ? "" : null,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: _greenColor, width: 1.5)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.red)),
    );
  }
}