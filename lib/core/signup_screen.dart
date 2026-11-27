import 'package:chokro/core/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../shared/screens/main_shell.dart';
import 'models.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final List<TextEditingController> _otpCtrl =
  List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocus = List.generate(6, (_) => FocusNode());
  bool _otpStep = false;
  bool _verifying = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    for (final c in _otpCtrl) {
      c.dispose();
    }
    for (final f in _otpFocus) {
      f.dispose();
    }
    super.dispose();
  }

  void _sendOtp() {
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    debugPrint('[CB] sendOtp name=$name phone=$phone');

    if (name.length < 2) return _toast('Please enter your full name');
    if (!RegExp(r'^01\d{9}$').hasMatch(phone)) {
      return _toast('Phone must be 11 digits (starting with 01)');
    }

    AppState.userName = name;
    AppState.userPhone = phone;
    setState(() => _otpStep = true);
    _toast('OTP sent to $phone 📩');
  }

  Future<void> _verify() async {
    if (_verifying) return;

    // Flush focus so the last box's text is committed
    FocusScope.of(context).unfocus();

    final code = _otpCtrl.map((c) => c.text).join();
    debugPrint('[CB] verify code="$code" length=${code.length}');

    if (code.length < 6) {
      return _toast('Enter all 6 digits (got ${code.length})');
    }

    setState(() => _verifying = true);

    // Small delay so the "✅" tap is visible
    await Future.delayed(const Duration(milliseconds: 150));

    if (!mounted) return;

    // ✅ Direct navigation — does NOT depend on named routes
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const MainShell()),
    );
  }

  void _toast(String m) {
    debugPrint('[CB] toast: $m');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(m),
        behavior: SnackBarBehavior.floating,
        backgroundColor: CBColors.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CBColors.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 34, 28, 30),
          child: Column(
            children: [
              const Text('🚗', style: TextStyle(fontSize: 48)),
              const SizedBox(height: 10),
              const Text('Create Account',
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: CBColors.ink)),
              const SizedBox(height: 4),
              const Text('Ride together, save together',
                  style: TextStyle(fontSize: 12, color: CBColors.muted)),
              const SizedBox(height: 24),
              if (!_otpStep) _step1() else _step2(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _step1() {
    return Column(
      children: [
        _label('Full Name'),
        TextField(controller: _nameCtrl, decoration: _deco('Enter your full name')),
        const SizedBox(height: 12),
        _label('Mobile Number'),
        TextField(
          controller: _phoneCtrl,
          keyboardType: TextInputType.phone,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(11),
          ],
          decoration: _deco('01XXXXXXXXX'),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: CBColors.green,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: _sendOtp,
            child: const Text('Send OTP →',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ),
        const SizedBox(height: 14),
        const Text('By signing up you agree to our Terms & Privacy Policy',
            style: TextStyle(fontSize: 10, color: CBColors.muted)),
      ],
    );
  }

  Widget _step2() {
    return Column(
      children: [
        Text('Enter 6-digit OTP sent to ${AppState.userPhone}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: CBColors.slate)),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(6, (i) {
            return SizedBox(
              width: 46,
              height: 54,
              child: TextField(
                controller: _otpCtrl[i],
                focusNode: _otpFocus[i],
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                maxLength: 1,
                style: const TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w700),
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  counterText: '',
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: EdgeInsets.zero,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                    const BorderSide(color: CBColors.border, width: 2),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                    const BorderSide(color: CBColors.green, width: 2),
                  ),
                ),
                onChanged: (v) {
                  debugPrint('[CB] otp[$i]="$v"');
                  // Backspace → move back
                  if (v.isEmpty && i > 0) {
                    _otpFocus[i - 1].requestFocus();
                    return;
                  }
                  // Typed → advance
                  if (v.isNotEmpty) {
                    if (i < 5) {
                      _otpFocus[i + 1].requestFocus();
                    } else {
                      _otpFocus[i].unfocus();
                    }
                    // Auto-submit when all 6 filled
                    final all = _otpCtrl.map((c) => c.text).join();
                    if (all.length == 6) _verify();
                  }
                },
              ),
            );
          }),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: CBColors.green,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: _verifying ? null : _verify,
            child: Text(_verifying ? 'Verifying…' : 'Submit & Verify ✅',
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ),
        TextButton(
          onPressed: () => setState(() {
            _otpStep = false;
            for (final c in _otpCtrl) {
              c.clear();
            }
          }),
          child: const Text('← Edit Name or Number',
              style: TextStyle(
                  fontSize: 11,
                  color: CBColors.green,
                  fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }

  Widget _label(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(t.toUpperCase(),
          style: const TextStyle(
              fontSize: 10,
              color: CBColors.slate,
              fontWeight: FontWeight.w700)),
    ),
  );

  InputDecoration _deco(String hint) => InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: Colors.white,
    contentPadding:
    const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: CBColors.border, width: 2),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: CBColors.green, width: 2),
    ),
  );
}