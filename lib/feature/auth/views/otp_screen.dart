// import 'dart:async';
// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import '../../home/views/home_screen.dart';
// import '../../navigation/view/bottom_nav.dart';
//
//
// class OtpScreen extends StatefulWidget {
//   final String mobileNumber;
//
//   const OtpScreen({super.key, required this.mobileNumber});
//
//   @override
//   State<OtpScreen> createState() => _OtpScreenState();
// }
//
// class _OtpScreenState extends State<OtpScreen> {
//   final List<TextEditingController> _controllers = List.generate(6, (_) => TextEditingController(text: "1"));
//   final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());
//
//   // Theme Colors
//   final Color _bgColor = const Color(0xFFF7F9FC);
//   final Color _textColor = const Color(0xFF1A1F36);
//   final Color _labelColor = const Color(0xFF697386);
//   final Color _greenColor = const Color(0xFF22C55E);
//
//   // Timer variables
//   int _secondsRemaining = 59;
//   Timer? _timer;
//   bool _isLoading = false;
//
//   @override
//   void initState() {
//     super.initState();
//     _startTimer();
//   }
//
//   void _startTimer() {
//     setState(() {
//       _secondsRemaining = 59;
//     });
//     _timer?.cancel();
//     _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
//       if (_secondsRemaining > 0) {
//         setState(() {
//           _secondsRemaining--;
//         });
//       } else {
//         _timer?.cancel();
//       }
//     });
//   }
//
//   @override
//   void dispose() {
//     for (var controller in _controllers) {
//       controller.dispose();
//     }
//     for (var node in _focusNodes) {
//       node.dispose();
//     }
//     _timer?.cancel();
//     super.dispose();
//   }
//
//   void _verifyOtp() {
//     // Collect the OTP string
//     String otp = _controllers.map((c) => c.text).join();
//
//     if (otp.length < 6) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(
//           content: Text('Please enter the complete 6-digit OTP'),
//           backgroundColor: Colors.red,
//         ),
//       );
//       return;
//     }
//
//     // Show loading state
//     setState(() => _isLoading = true);
//
//     // Simulate network request
//     Future.delayed(const Duration(seconds: 2), () {
//       if (!mounted) return;
//       setState(() => _isLoading = false);
//
//       // ✅ Navigate directly to the HomeScreen inside the BottomNavBar
//       Navigator.of(context).pushAndRemoveUntil(
//         MaterialPageRoute(
//           builder: (context) => const BottomNavBar(
//             initialScreen: HomeScreen(), // Opens directly on the Home tab
//           ),
//         ),
//             (Route<dynamic> route) => false, // Clears the entire back stack
//       );
//     });
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: _bgColor,
//       appBar: AppBar(
//         backgroundColor: _bgColor,
//         elevation: 0,
//         leading: IconButton(
//           icon: Icon(Icons.arrow_back, color: _textColor),
//           onPressed: () => Navigator.pop(context),
//         ),
//       ),
//       body: SafeArea(
//         child: Padding(
//           padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               const SizedBox(height: 20),
//
//               // Title
//               Text(
//                 'Verify Account',
//                 style: TextStyle(
//                   fontSize: 28,
//                   fontWeight: FontWeight.w800,
//                   color: _textColor,
//                 ),
//               ),
//               const SizedBox(height: 8),
//
//               // Subtitle with the phone number
//               Text(
//                 'Enter the 6-digit code sent to\n${widget.mobileNumber}',
//                 style: TextStyle(
//                   fontSize: 14,
//                   color: _labelColor,
//                   fontWeight: FontWeight.w500,
//                   height: 1.5,
//                 ),
//               ),
//               const SizedBox(height: 40),
//
//               // OTP Input Fields
//               Row(
//                 mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                 children: List.generate(6, (index) {
//                   return SizedBox(
//                     width: 48,
//                     height: 56,
//                     child: TextFormField(
//                       controller: _controllers[index],
//                       focusNode: _focusNodes[index],
//                       keyboardType: TextInputType.number,
//                       textAlign: TextAlign.center,
//                       style: TextStyle(
//                         fontSize: 20,
//                         fontWeight: FontWeight.bold,
//                         color: _textColor,
//                       ),
//                       inputFormatters: [
//                         FilteringTextInputFormatter.digitsOnly,
//                         LengthLimitingTextInputFormatter(1),
//                       ],
//                       decoration: InputDecoration(
//                         filled: true,
//                         fillColor: Colors.white,
//                         contentPadding: EdgeInsets.zero,
//                         border: OutlineInputBorder(
//                           borderRadius: BorderRadius.circular(12),
//                           borderSide: BorderSide(color: Colors.grey.shade300),
//                         ),
//                         enabledBorder: OutlineInputBorder(
//                           borderRadius: BorderRadius.circular(12),
//                           borderSide: BorderSide(color: Colors.grey.shade300),
//                         ),
//                         focusedBorder: OutlineInputBorder(
//                           borderRadius: BorderRadius.circular(12),
//                           borderSide: BorderSide(color: _greenColor, width: 1.5),
//                         ),
//                       ),
//                       onChanged: (value) {
//                         // Move to next field on input
//                         if (value.isNotEmpty && index < 5) {
//                           _focusNodes[index + 1].requestFocus();
//                         }
//                         // Move to previous field on backspace
//                         else if (value.isEmpty && index > 0) {
//                           _focusNodes[index - 1].requestFocus();
//                         }
//                         // Auto-verify if all 6 digits are filled
//                         if (index == 5 && value.isNotEmpty) {
//                           _verifyOtp();
//                         }
//                       },
//                     ),
//                   );
//                 }),
//               ),
//               const SizedBox(height: 30),
//
//               // Resend Timer
//               Center(
//                 child: Row(
//                   mainAxisAlignment: MainAxisAlignment.center,
//                   children: [
//                     Text(
//                       "Didn't receive the code? ",
//                       style: TextStyle(color: _labelColor, fontSize: 14),
//                     ),
//                     if (_secondsRemaining > 0)
//                       Text(
//                         "Resend in 00:${_secondsRemaining.toString().padLeft(2, '0')}",
//                         style: TextStyle(color: _labelColor, fontWeight: FontWeight.bold, fontSize: 14),
//                       )
//                     else
//                       GestureDetector(
//                         onTap: _startTimer,
//                         child: Text(
//                           "Resend Code",
//                           style: TextStyle(color: _greenColor, fontWeight: FontWeight.bold, fontSize: 14),
//                         ),
//                       ),
//                   ],
//                 ),
//               ),
//
//               const Spacer(),
//
//               // Verify Button
//               SizedBox(
//                 width: double.infinity,
//                 height: 54,
//                 child: ElevatedButton(
//                   onPressed: _isLoading ? null : _verifyOtp,
//                   style: ElevatedButton.styleFrom(
//                     backgroundColor: _greenColor,
//                     elevation: 0,
//                     shape: RoundedRectangleBorder(
//                       borderRadius: BorderRadius.circular(12),
//                     ),
//                   ),
//                   child: _isLoading
//                       ? const SizedBox(
//                     height: 24,
//                     width: 24,
//                     child: CircularProgressIndicator(
//                       color: Colors.white,
//                       strokeWidth: 2.5,
//                     ),
//                   )
//                       : const Text(
//                     'Verify & Proceed →',
//                     style: TextStyle(
//                       fontSize: 16,
//                       fontWeight: FontWeight.bold,
//                       color: Colors.white,
//                     ),
//                   ),
//                 ),
//               ),
//               const SizedBox(height: 20),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }




import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../controller/auth_controller.dart';

class OtpScreen extends StatefulWidget {
  final String mobileNumber;

  const OtpScreen({super.key, required this.mobileNumber});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  // Initialized empty
  final List<TextEditingController> _controllers = List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());

  final AuthController _authController = Get.find<AuthController>();

  final Color _bgColor = const Color(0xFFF7F9FC);
  final Color _textColor = const Color(0xFF1A1F36);
  final Color _labelColor = const Color(0xFF697386);
  final Color _greenColor = const Color(0xFF22C55E);

  int _secondsRemaining = 59;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    setState(() => _secondsRemaining = 59);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        _timer?.cancel();
      }
    });
  }

  @override
  void dispose() {
    for (var controller in _controllers) { controller.dispose(); }
    for (var node in _focusNodes) { node.dispose(); }
    _timer?.cancel();
    super.dispose();
  }

  void _verifyOtp() {
    String otp = _controllers.map((c) => c.text).join();

    // Calls the controller to verify with Supabase
    _authController.verifyOtp(widget.mobileNumber, otp);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      appBar: AppBar(
        backgroundColor: _bgColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: _textColor),
          onPressed: () => Get.back(),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              Text(
                'Verify Account',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: _textColor),
              ),
              const SizedBox(height: 8),
              Text(
                'Enter the 6-digit code sent to\n${widget.mobileNumber}',
                style: TextStyle(fontSize: 14, color: _labelColor, fontWeight: FontWeight.w500, height: 1.5),
              ),
              const SizedBox(height: 40),

              // OTP Inputs
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(6, (index) {
                  return SizedBox(
                    width: 48,
                    height: 56,
                    child: TextFormField(
                      controller: _controllers[index],
                      focusNode: _focusNodes[index],
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: _textColor),
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(1),
                      ],
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: EdgeInsets.zero,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: _greenColor, width: 1.5),
                        ),
                      ),
                      onChanged: (value) {
                        // Move focus
                        if (value.isNotEmpty && index < 5) {
                          _focusNodes[index + 1].requestFocus();
                        } else if (value.isEmpty && index > 0) {
                          _focusNodes[index - 1].requestFocus();
                        }

                        // Auto-submit on 6th digit
                        if (index == 5 && value.isNotEmpty) {
                          FocusScope.of(context).unfocus();
                          _verifyOtp();
                        }
                      },
                    ),
                  );
                }),
              ),
              const SizedBox(height: 30),

              // Resend Timer
              Center(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text("Didn't receive the code? ", style: TextStyle(color: _labelColor, fontSize: 14)),
                    if (_secondsRemaining > 0)
                      Text(
                        "Resend in 00:${_secondsRemaining.toString().padLeft(2, '0')}",
                        style: TextStyle(color: _labelColor, fontWeight: FontWeight.bold, fontSize: 14),
                      )
                    else
                      GestureDetector(
                        onTap: () {
                          _authController.sendOtp(widget.mobileNumber);
                          _startTimer();
                        },
                        child: Text(
                          "Resend Code",
                          style: TextStyle(color: _greenColor, fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                  ],
                ),
              ),

              const Spacer(),

              // Verify Button
              Obx(() => SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _authController.isLoading.value ? null : _verifyOtp,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _greenColor,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    disabledBackgroundColor: _greenColor.withOpacity(0.5),
                  ),
                  child: _authController.isLoading.value
                      ? const SizedBox(
                    height: 24,
                    width: 24,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                  )
                      : const Text(
                    'Verify & Proceed →',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
              )),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}