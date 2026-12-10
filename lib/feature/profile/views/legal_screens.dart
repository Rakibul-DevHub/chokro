import 'package:flutter/material.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F9FC),
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF1A1F36)),
        title: const Text('Privacy Policy', style: TextStyle(color: Color(0xFF1A1F36), fontWeight: FontWeight.bold)),
      ),
      body: const SingleChildScrollView(
        padding: EdgeInsets.all(20),
        child: Text(
          'Privacy Policy\n'
              'Last Updated: 10-12-2026\n\n'
              'Welcome to Chokro ("Company," "we," "our," or "us"). We value your trust and are committed to protecting your personal information. This Privacy Policy explains how we collect, use, disclose, and safeguard your information when you use the Chokro mobile application, website, and related services (collectively, the "Platform").\n\n'
              'By creating an account, accessing, or using the Platform, you agree to the practices described in this Privacy Policy. If you do not agree, please do not use our services.\n\n'
              '1. Information We Collect\n'
              'To provide safe and reliable ride-sharing services, we collect the following types of information:\n'
              '• Account and Profile Information: Your full name, phone number, email address, profile photo, gender, and emergency contact details.\n'
              '• Driver Verification Information (For Drivers): National ID (NID), driving license, vehicle registration certificate, tax token, fitness certificate, insurance details, and vehicle photos.\n'
              '• Location Data: Precise real-time GPS location data collected when the app is running in the foreground (for Riders and Drivers) and in the background (for Drivers while online and available for trips).\n'
              '• Transaction and Payment Data: Payment method details (e.g., mobile financial services like bKash/Nagad, debit/credit cards, or cash preference), trip fares, promo code usage, and transaction history.\n'
              '• Device and Usage Information: Device model, operating system, IP address, app crash logs, and interaction history within the Platform.\n'
              '• Communications: In-app chat messages, call logs (masked/anonymized where applicable), and customer support inquiries.\n\n'
              '2. How We Use Your Information\n'
              'We use the information we collect to:\n'
              '• Facilitate Rides: Match Riders with nearby Drivers, calculate accurate routes and fares, and enable real-time trip tracking.\n'
              '• Verify Identity and Ensure Safety: Authenticate accounts via SMS OTP, verify Driver credentials, enable SOS/emergency sharing features, and investigate safety incidents.\n'
              '• Process Payments: Facilitate fare payments, Driver payouts, refunds, and applicable cancellation or cleaning fees.\n'
              '• Communicate With You: Send trip receipts, ride status notifications, security alerts, and customer support responses.\n'
              '• Improve the Platform: Analyze usage trends, fix technical bugs, and optimize dispatch algorithms.\n\n'
              '3. How We Share Your Information\n'
              'We do not sell your personal information to third parties. We only share your data in the following situations:\n'
              '• Between Riders and Drivers: Once a ride is matched, we share the Rider\'s name, photo, pickup/drop-off locations, and rating with the Driver, and we share the Driver\'s name, photo, vehicle details, license plate number, rating, and live location with the Rider.\n'
              '• Third-Party Service Providers: We work with trusted partners for cloud hosting, mapping/navigation APIs, SMS OTP delivery, and payment gateways. These partners only access data necessary to perform their specific functions.\n'
              '• Emergency Contacts: If you trigger an in-app safety or SOS feature, your live trip details and location may be shared with your designated emergency contacts or local authorities.\n'
              '• Legal Compliance: We may disclose information if required by applicable laws, court orders, or government authorities (such as BRTA or law enforcement agencies).\n\n'
              '4. Location Permissions and Controls\n'
              '• Riders: Location access is required to detect your pickup point and track your ride. You can disable location permissions in your device settings, though doing so will prevent you from requesting rides.\n'
              '• Drivers: Background location access is mandatory while your status is set to "Online" so the Platform can assign nearby trip requests and track active journeys. You can stop background tracking anytime by going "Offline" in the app.\n\n'
              '5. Data Retention and Security\n'
              '• Security Measures: We implement industry-standard encryption (HTTPS/TLS), secure authentication tokens, and restricted database access to protect your personal data from unauthorized access, alteration, or loss.\n'
              '• Retention Period: We retain your account and trip records for as long as your account remains active or as required to comply with local tax, financial, and regulatory obligations.\n\n'
              '6. Your Privacy Rights\n'
              'Depending on applicable local laws, you have the right to:\n'
              '• Access and Update: View and edit your profile information directly within the Chokro app settings.\n'
              '• Request Deletion: Request the permanent deletion of your account and personal data by contacting our support team (subject to retention required for unresolved disputes or legal compliance).\n'
              '• Opt-Out of Marketing: Unsubscribe from promotional notifications or SMS offers at any time.\n\n'
              '7. Children\'s Privacy\n'
              'Chokro is not intended for individuals under the age of 18. We do not knowingly collect personal information from minors. If we discover that a minor has created an account, we will promptly delete the account and associated data.\n\n'
              '8. Changes to This Privacy Policy\n'
              'We may update this Privacy Policy periodically to reflect new features, legal requirements, or operational changes. When we make significant updates, we will notify you through the app or via SMS/email. Your continued use of Chokro after any update constitutes acceptance of the revised policy.\n\n'
              '9. Contact Us\n'
              'If you have any questions, concerns, or data deletion requests regarding this Privacy Policy, please contact us at:\n'
              '• Email: [Support Email]\n'
              '• Phone: [Support Phone Number]\n'
              '• Address: [Company Physical Address, e.g., Dhaka, Bangladesh]',
          style: TextStyle(fontSize: 14, height: 1.6, color: Color(0xFF1A1F36)),
        ),
      ),
    );
  }
}

class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F9FC),
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF1A1F36)),
        title: const Text('Terms of Service', style: TextStyle(color: Color(0xFF1A1F36), fontWeight: FontWeight.bold)),
      ),
      body: const SingleChildScrollView(
        padding: EdgeInsets.all(20),
        child: Text(
          'Terms and Conditions\n'
              'Last Updated: 10-12-2026\n\n'
              'Welcome to Chokro ("Company," "we," "our," or "us"). These Terms and Conditions ("Terms") govern your access to and use of the Chokro mobile application, website, and related services (collectively, the "Platform").\n\n'
              'By creating an account, accessing, or using the Platform, you agree to be bound by these Terms. If you do not agree to these Terms, you may not access or use our services.\n\n'
              '1. Nature of the Platform\n'
              '• Chokro operates strictly as a technology platform that connects individuals seeking transportation ("Riders") with independent third-party transportation providers ("Drivers").\n'
              '• Chokro is not a transportation carrier, taxi operator, or employer of Drivers.\n'
              '• All rides are provided independently by Drivers, who are solely responsible for their vehicles, driving conduct, and compliance with Bangladesh Road Transport Authority (BRTA) regulations and local traffic laws.\n\n'
              '2. Eligibility and Account Registration\n'
              'To use the Platform, you must:\n'
              '• Be at least 18 years of age and legally capable of entering into a binding contract.\n'
              '• Register using a valid mobile phone number verified via SMS OTP and provide accurate, truthful personal details.\n'
              '• Maintain the confidentiality of your account credentials. You are solely responsible for all activity occurring under your account.\n'
              '• Maintain only one active Rider or Driver account unless expressly authorized by Chokro.\n\n'
              '3. User Conduct and Safety Rules\n'
              'Both Riders and Drivers must maintain a safe and respectful environment:\n'
              '• Compliance with Traffic Laws: All users must follow local traffic rules, including wearing helmets on motorbikes and seatbelts in cars.\n'
              '• Prohibited Items: Carrying illegal drugs, weapons, firearms, explosives, hazardous materials, or open containers of alcohol is strictly prohibited.\n'
              '• Zero Tolerance for Abuse: Harassment, threats, discrimination, abusive language, or physical violence will result in immediate permanent account termination and potential reporting to law enforcement.\n'
              '• Property and Vehicle Care: Riders must not damage, soil, or leave trash inside a Driver\'s vehicle. Cleaning or repair charges may be assessed for verified damages.\n'
              '• Personal Belongings: Riders are responsible for their personal items during and after a trip. Chokro is not liable for lost or left-behind items, though we will assist in connecting you with your Driver.\n\n'
              '4. Fares, Payments, and Cancellations\n'
              '• Fare Calculation: Estimated fares are shown before booking and are calculated based on distance, estimated trip duration, vehicle category, applicable tolls, and real-time demand (surge pricing).\n'
              '• Payment Methods: You agree to pay the full fare upon trip completion via your selected payment method, including cash, mobile financial services (such as bKash or Nagad), or debit/credit cards.\n'
              '• Cancellation Fees: You may cancel a ride prior to pickup; however, a cancellation fee may apply if you cancel after a Driver has accepted and traveled toward your pickup location, or if you fail to arrive within the designated waiting time.\n'
              '• Promo Codes and Discounts: Promotional offers are subject to specific terms, expiration dates, and usage limits, and cannot be exchanged for cash.\n\n'
              '5. Additional Obligations for Drivers\n'
              'If you register and operate as a Driver on Chokro, you represent and warrant that:\n'
              '• You hold a valid driving license, National ID (NID), vehicle registration certificate, tax token, fitness certificate, and any commercial/ride-sharing enlistment permits required by BRTA.\n'
              '• Your vehicle is safe, clean, roadworthy, and covered by valid motor vehicle insurance.\n'
              '• You operate as an independent contractor and not as an employee, agent, or representative of Chokro.\n'
              '• You will not solicit off-app cash rides from Chokro Riders or manipulate GPS/trip routes to inflate fares.\n\n'
              '6. Disclaimers and Limitation of Liability\n'
              '• As-Is Service: The Platform is provided on an "as is" and "as available" basis without warranties of any kind, express or implied.\n'
              '• No Guarantee of Availability: Chokro does not guarantee uninterrupted app access or that a Driver will always be available at your requested location or time.\n'
              '• Limitation of Liability: To the fullest extent permitted by law, Chokro shall not be liable for any indirect, incidental, special, or consequential damages, or for any personal injury, accident, property damage, or loss arising out of transportation services provided by independent Drivers.\n\n'
              '7. Account Suspension and Termination\n'
              'Chokro reserves the right to temporarily suspend or permanently terminate your account without prior notice if you violate these Terms, engage in fraudulent activity, fail document verification, receive consistently low safety ratings, or pose a risk to other users.\n\n'
              '8. Intellectual Property\n'
              'All trademarks, logos, software code, designs, and content on the Platform are the exclusive property of Chokro. You may not copy, modify, reverse-engineer, or distribute any part of the Platform without prior written permission.\n\n'
              '9. Governing Law and Dispute Resolution\n'
              'These Terms are governed by and construed in accordance with the laws of the People\'s Republic of Bangladesh. Any disputes arising from these Terms or your use of the Platform shall first be addressed through our customer support team. If unresolved, disputes shall be subject to the exclusive jurisdiction of the courts in Dhaka, Bangladesh.\n\n'
              '10. Modifications to Terms\n'
              'Chokro may revise these Terms at any time. Material updates will be communicated via in-app notification, SMS, or email. Continued use of the Platform after changes take effect constitutes your acceptance of the revised Terms.\n\n'
              '11. Contact Us\n'
              'For questions, complaints, or legal notices regarding these Terms, please contact us at:\n'
              '• Email: [Support Email]\n'
              '• Phone: [Support Phone Number]\n'
              '• Address: [Company Physical Address, Dhaka, Bangladesh]',

          style: TextStyle(fontSize: 14, height: 1.6, color: Color(0xFF1A1F36)),

        ),
      ),
    );
  }
}