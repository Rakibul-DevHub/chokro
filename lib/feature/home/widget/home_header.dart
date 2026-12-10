// import 'package:flutter/material.dart';
// import 'package:supabase_flutter/supabase_flutter.dart';
//
// import '../theme/home_theme.dart';
//
//
// /// Green header block: app branding + greeting with the user's name
// /// fetched from Supabase.
// class HomeHeader extends StatelessWidget {
//   const HomeHeader({super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     final user = Supabase.instance.client.auth.currentUser;
//
//     return Container(
//       padding: const EdgeInsets.only(left: 20, right: 20, top: 20, bottom: 24),
//       decoration: BoxDecoration(
//         color: HomeColors.green,
//         borderRadius: const BorderRadius.only(
//           bottomLeft: Radius.circular(24),
//           bottomRight: Radius.circular(24),
//         ),
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Row(
//             mainAxisAlignment: MainAxisAlignment.spaceBetween,
//             children: [
//               Row(
//                 children: [
//                   const Text(
//                     'Chokro',
//                     style: TextStyle(
//                       fontSize: 22,
//                       fontWeight: FontWeight.w800,
//                       color: Colors.white,
//                     ),
//                   ),
//                   const SizedBox(width: 8),
//                   Image.network(
//                     'https://cdn-icons-png.flaticon.com/512/3097/3097180.png',
//                     height: 24,
//                     errorBuilder: (context, error, stackTrace) => const Icon(
//                       Icons.directions_car,
//                       color: Colors.white,
//                       size: 24,
//                     ),
//                   ),
//                 ],
//               ),
//             ],
//           ),
//           const SizedBox(height: 6),
//           FutureBuilder<Map<String, dynamic>?>(
//             future: user != null
//                 ? Supabase.instance.client
//                     .from('users')
//                     .select('name')
//                     .eq('id', user.id)
//                     .maybeSingle()
//                 : Future.value(null),
//             builder: (context, snapshot) {
//               String displayName = 'User';
//               if (snapshot.hasData && snapshot.data != null) {
//                 displayName = snapshot.data!['name']?.toString() ?? 'User';
//               }
//               return Text(
//                 'Good morning, $displayName',
//                 style: const TextStyle(color: Colors.white70, fontSize: 14),
//               );
//             },
//           ),
//         ],
//       ),
//     );
//   }
// }




import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../theme/home_theme.dart';
import '../../auth/controller/auth_controller.dart';

/// Green header block: app branding + greeting with the user's name
/// fetched instantly from the secure cache via AuthController.
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key});

  @override
  Widget build(BuildContext context) {
    // ✅ Finds the existing controller (created in main.dart or login)
    final authController = Get.find<AuthController>();

    return Container(
      padding: const EdgeInsets.only(left: 20, right: 20, top: 20, bottom: 24),
      decoration: const BoxDecoration(
        color: HomeColors.green,
        borderRadius: BorderRadius.only(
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

          // ✅ Instantly reads from the secure cache
          Obx(() {
            final cachedUser = authController.cachedUser;

            String displayName = cachedUser['name'] ?? '';
            if (displayName.isEmpty) {
              final phone = cachedUser['phone'] ?? 'User';
              displayName = phone.length >= 4 ? 'User ${phone.substring(phone.length - 4)}' : 'User';
            }

            return Text(
              'Good morning, $displayName',
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            );
          }),
        ],
      ),
    );
  }
}