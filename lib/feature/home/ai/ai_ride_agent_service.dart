// import 'dart:convert';
// import 'package:http/http.dart' as http;
//
// /// Pure, stateless helpers: no Flutter, no GetX.
// /// Unit-testable in isolation.
// class AiRideAgentService {
//   const AiRideAgentService();
//
//   // -----------------------------------------------------------------
//   // GEMINI
//   // -----------------------------------------------------------------
//
//   Future<Map<String, dynamic>> callGeminiForJson({
//     required String transcript,
//     required String apiKey,
//     required String model,
//     Duration timeout = const Duration(seconds: 25),
//   }) async {
//     final uri = Uri.https(
//       'generativelanguage.googleapis.com',
//       '/v1beta/models/$model:generateContent',
//       {'key': apiKey},
//     );
//
//     final now = DateTime.now();
//     final prompt = _buildPrompt(transcript, now);
//
//     final response = await http
//         .post(
//       uri,
//       headers: {'Content-Type': 'application/json'},
//       body: jsonEncode({
//         'contents': [
//           {
//             'parts': [
//               {'text': prompt},
//             ],
//           },
//         ],
//         'generationConfig': {
//           'responseMimeType': 'application/json',
//           'temperature': 0.1,
//         },
//       }),
//     )
//         .timeout(timeout);
//
//     if (response.statusCode != 200) {
//       throw Exception('Gemini HTTP ${response.statusCode}: ${response.body}');
//     }
//
//     final decoded = jsonDecode(response.body) as Map<String, dynamic>;
//     final candidates = decoded['candidates'] as List<dynamic>? ?? [];
//     if (candidates.isEmpty) {
//       throw Exception('No Gemini candidates returned');
//     }
//
//     final content = candidates.first['content'] as Map<String, dynamic>?;
//     final parts = content?['parts'] as List<dynamic>? ?? [];
//     final responseText = parts.isNotEmpty
//         ? parts.first['text']?.toString() ?? ''
//         : '';
//
//     final cleaned =
//     responseText.replaceAll('```json', '').replaceAll('```', '').trim();
//     final parsed = jsonDecode(cleaned);
//     if (parsed is! Map) {
//       throw Exception('Invalid Gemini JSON response');
//     }
//
//     final fallback = parseBookingCommand(transcript);
//     final result = Map<String, dynamic>.from(parsed);
//
//     final rideType = result['ride_type'];
//     if (rideType != 'carpooling' &&
//         rideType != 'ride_share' &&
//         rideType != 'intercity') {
//       result['ride_type'] = fallback['ride_type'];
//     }
//
//     if (result['ride_type'] == 'intercity') {
//       result['vehicle_type'] = 'car';
//       result['pool_type'] = null;
//     } else {
//       final vehicle = result['vehicle_type'];
//       if (!['bike', 'cng', 'car'].contains(vehicle)) {
//         result['vehicle_type'] = fallback['vehicle_type'];
//       }
//       if (result['ride_type'] == 'carpooling') {
//         if (!['single_day', 'full_month'].contains(result['pool_type'])) {
//           result['pool_type'] = fallback['pool_type'];
//         }
//       } else {
//         result['pool_type'] = null;
//       }
//     }
//
//     result['intent'] = 'book_ride';
//     result['women_only'] = result['women_only'] == true;
//     result['pickup_location'] =
//         cleanLocationName(result['pickup_location']?.toString()) ??
//             fallback['pickup_location'];
//     result['dropoff_location'] =
//         cleanLocationName(result['dropoff_location']?.toString()) ??
//             fallback['dropoff_location'];
//     result['scheduled_time_iso'] ??= fallback['scheduled_time_iso'];
//     result['start_after_minutes'] ??= fallback['start_after_minutes'];
//     result['raw_transcript'] = transcript;
//
//     return result;
//   }
//
//   String _buildPrompt(String transcript, DateTime now) => '''
// You are Chokro's Bangla and English ride booking data extractor.
// Read the FULL conversation and merge all answers and corrections.
// Never invent or assume missing values. Return null for unknown values.
// Allowed ride_type: carpooling, ride_share, intercity.
// Allowed vehicle_type: bike, cng, car.
// Allowed pool_type: single_day, full_month.
// Intercity always uses car and pool_type null.
// For carpooling, pool_type is required if not stated.
// For ride_share, pool_type is null.
// women_only is true only when explicitly requested.
// Current local time: "${now.toIso8601String()}"
// Conversation:
// "$transcript"
// Return valid JSON only:
// {
//  "intent":"book_ride",
//  "ride_type":null,
//  "pool_type":null,
//  "vehicle_type":null,
//  "pickup_location":null,
//  "dropoff_location":null,
//  "start_after_minutes":null,
//  "scheduled_time_iso":null,
//  "women_only":false,
//  "raw_transcript":"$transcript"
// }
// ''';
//
//   // -----------------------------------------------------------------
//   // LOCAL PARSER
//   // -----------------------------------------------------------------
//
//   Map<String, dynamic> parseBookingCommand(String transcript) {
//     final normalized = normalizeBanglaNumbers(transcript);
//     final lower = normalized.toLowerCase();
//
//     String? vehicleType;
//     if (lower.contains('bike') ||
//         lower.contains('বাইক') ||
//         lower.contains('মোটরসাইকেল')) {
//       vehicleType = 'bike';
//     } else if (lower.contains('cng') ||
//         lower.contains('সিএনজি') ||
//         lower.contains('অটো')) {
//       vehicleType = 'cng';
//     } else if (lower.contains('car') ||
//         lower.contains('গাড়ি') ||
//         lower.contains('গাড়ি') ||
//         lower.contains('কার')) {
//       vehicleType = 'car';
//     }
//
//     String? rideType;
//     String? poolType;
//     if (lower.contains('carpool') ||
//         lower.contains('pool') ||
//         lower.contains('কারপুল') ||
//         lower.contains('পুল')) {
//       rideType = 'carpooling';
//       if (lower.contains('month') ||
//           lower.contains('মাস') ||
//           lower.contains('মাসিক')) {
//         poolType = 'full_month';
//       } else if (lower.contains('single day') ||
//           lower.contains('এক দিন') ||
//           lower.contains('একদিন') ||
//           lower.contains('দৈনিক')) {
//         poolType = 'single_day';
//       }
//     } else if (lower.contains('intercity') ||
//         lower.contains('ইন্টারসিটি') ||
//         lower.contains('চট্টগ্রাম') ||
//         lower.contains('সিলেট') ||
//         lower.contains('খুলনা') ||
//         lower.contains('রাজশাহী')) {
//       rideType = 'intercity';
//     } else if (lower.contains('ride share') ||
//         lower.contains('rideshare') ||
//         lower.contains('রাইড শেয়ার') ||
//         lower.contains('রাইড শেয়ার') ||
//         lower.contains('রাইড শেয়ারিং')) {
//       rideType = 'ride_share';
//     }
//
//     String? pickup;
//     String? dropoff;
//
//     final enMatch = RegExp(
//       r'\bfrom\s+(.+?)\s+\bto\s+(.+?)(?=\s+(?:in|after|at|today|tomorrow|morning|evening|night|with|by|book)\b|$)',
//       caseSensitive: false,
//     ).firstMatch(normalized);
//
//     if (enMatch != null) {
//       pickup = cleanLocationName(enMatch.group(1));
//       dropoff = cleanLocationName(enMatch.group(2));
//     }
//
//     if (pickup == null || dropoff == null) {
//       final bnMatch = RegExp(
//         r'(.+?)\s+থেকে\s+(.+?)(?=\s+(?:আজকে|আজ|আগামীকাল|কালকে|কাল|সকাল|সকালে|দুপুর|বিকাল|বিকালে|বিকেল|বিকেলে|সন্ধ্যা|রাত|রাতে|\d+|বাইক|সিএনজি|কার|গাড়ি|গাঢ়ি|দিয়ে|যাই|যাব|যেতে|চাই|বুক)\b|$)',
//       ).firstMatch(normalized);
//       if (bnMatch != null) {
//         pickup ??= cleanLocationName(bnMatch.group(1));
//         dropoff ??= cleanLocationName(bnMatch.group(2));
//       }
//     }
//
//     final now = DateTime.now();
//     int? delayMinutes;
//     DateTime? scheduledAt;
//
//     final relativeMinMatch = RegExp(
//       r'(\d+(?:\.\d+)?)\s*(?:মিনিট|minute|minutes|min|mins)\s*(?:পর|পরে|in|after)?',
//       caseSensitive: false,
//     ).firstMatch(lower);
//
//     final relativeHourMatch = RegExp(
//       r'(\d+(?:\.\d+)?)\s*(?:ঘণ্টা|ঘন্টা|hour|hours|hr|hrs)\s*(?:পর|পরে|in|after)',
//       caseSensitive: false,
//     ).firstMatch(lower);
//
//     if (relativeMinMatch != null) {
//       final minutes = double.tryParse(relativeMinMatch.group(1)!);
//       if (minutes != null) {
//         delayMinutes = minutes.round();
//         scheduledAt = now.add(Duration(minutes: delayMinutes));
//       }
//     } else if (relativeHourMatch != null) {
//       final hours = double.tryParse(relativeHourMatch.group(1)!);
//       if (hours != null) {
//         delayMinutes = (hours * 60).round();
//         scheduledAt = now.add(Duration(minutes: delayMinutes));
//       }
//     } else {
//       final clockMatch = RegExp(
//         r'(?:(\d{1,2})(?::(\d{2}))?\s*(?:টা|টার|টায়|am|pm|a\.m\.|p\.m\.))',
//         caseSensitive: false,
//       ).firstMatch(lower);
//
//       if (clockMatch != null) {
//         var hour = int.tryParse(clockMatch.group(1) ?? '') ?? 0;
//         final minute = int.tryParse(clockMatch.group(2) ?? '0') ?? 0;
//
//         final isAfternoon = lower.contains('বিকাল') ||
//             lower.contains('বিকালে') ||
//             lower.contains('বিকেল') ||
//             lower.contains('বিকেলে') ||
//             lower.contains('দুপুর') ||
//             lower.contains('afternoon') ||
//             lower.contains('pm');
//         final isEvening = lower.contains('সন্ধ্যা') ||
//             lower.contains('রাত') ||
//             lower.contains('রাতে') ||
//             lower.contains('evening') ||
//             lower.contains('night');
//
//         if ((isAfternoon || isEvening) && hour < 12) {
//           hour += 12;
//         } else if (lower.contains('সকাল') || lower.contains('morning')) {
//           if (hour == 12) hour = 0;
//         }
//
//         if (hour >= 0 && hour <= 23 && minute >= 0 && minute <= 59) {
//           var targetDay = DateTime(now.year, now.month, now.day, hour, minute);
//           if (lower.contains('আগামীকাল') ||
//               lower.contains('কালকে') ||
//               lower.contains('tomorrow')) {
//             targetDay = targetDay.add(const Duration(days: 1));
//           } else if (targetDay.isBefore(now)) {
//             targetDay = targetDay.add(const Duration(days: 1));
//           }
//           scheduledAt = targetDay;
//           final difference = targetDay.difference(now).inMinutes;
//           if (difference > 0) delayMinutes = difference;
//         }
//       }
//     }
//
//     return {
//       'intent': 'book_ride',
//       'ride_type': rideType,
//       'pool_type': rideType == 'carpooling' ? poolType : null,
//       'vehicle_type': rideType == 'intercity' ? 'car' : vehicleType,
//       'pickup_location': pickup,
//       'dropoff_location': dropoff,
//       'start_after_minutes': delayMinutes,
//       'scheduled_time_iso': scheduledAt?.toIso8601String(),
//       'women_only': lower.contains('women') ||
//           lower.contains('female') ||
//           lower.contains('মহিলা') ||
//           lower.contains('নারী'),
//       'raw_transcript': transcript,
//     };
//   }
//
//   // -----------------------------------------------------------------
//   // NORMALIZATION / CLEANUP
//   // -----------------------------------------------------------------
//
//   String normalizeBanglaNumbers(String input) {
//     const bnDigits = {
//       '০': '0', '১': '1', '২': '2', '৩': '3', '৪': '4',
//       '৫': '5', '৬': '6', '৭': '7', '৮': '8', '৯': '9',
//     };
//     var output = input;
//     bnDigits.forEach((bn, en) => output = output.replaceAll(bn, en));
//
//     const wordMap = <String, String>{
//       'পঁয়তাল্লিশ': '45', 'পয়তাল্লিশ': '45', 'চল্লিশ': '40',
//       'পঁয়ত্রিশ': '35', 'পয়ত্রিশ': '35', 'ত্রিশ': '30',
//       'পঁচিশ': '25', 'কুড়ি': '20', 'কুড়ি': '20',
//       'পনেরো': '15', 'পনের': '15', 'বারো': '12', 'বার': '12',
//       'এগারো': '11', 'এগার': '11', 'দশ': '10', 'নয়': '9', 'নয়': '9',
//       'আট': '8', 'সাত': '7', 'ছয়': '6', 'ছয়': '6', 'পাঁচ': '5',
//       'চার': '4', 'তিন': '3', 'দুই': '2', 'দু': '2', 'এক': '1',
//       'আধা': '0.5', 'দেড়': '1.5', 'দেড়': '1.5',
//       'আড়াই': '2.5', 'আড়াই': '2.5',
//     };
//     wordMap.forEach((bn, num) => output = output.replaceAll(bn, ' $num '));
//     return output;
//   }
//
//   String? cleanLocationName(String? raw) {
//     if (raw == null) return null;
//     var value = raw.trim();
//     if (value.isEmpty) return null;
//
//     const stopWords = [
//       'আজকে', 'আজ', 'আগামীকাল', 'কালকে', 'কাল', 'সকাল', 'সকালে',
//       'দুপুর', 'দুপুরে', 'বিকাল', 'বিকালে', 'বিকেল', 'বিকেলে',
//       'সন্ধ্যা', 'সন্ধ্যায়', 'সন্ধ্যায়', 'রাত', 'রাতে', 'সময়', 'সময়',
//       'পরে', 'পর', 'মিনিট', 'ঘণ্টা', 'ঘন্টা', 'দিয়ে', 'দিয়ে', 'নিয়ে',
//       'নিয়ে', 'যাই', 'যাব', 'যাবো', 'যেতে', 'চাই', 'বুক', 'করো',
//       'করুন', 'দিন', 'দাও', 'আমি',
//       'in', 'after', 'at', 'today', 'tomorrow', 'morning', 'afternoon',
//       'evening', 'night', 'minutes', 'mins', 'hours', 'book', 'ride',
//       'go', 'to', 'from',
//     ];
//
//     for (final word in stopWords) {
//       value = value
//           .replaceAll(
//         RegExp(r'(\s+' + RegExp.escape(word) + r')+$',
//             caseSensitive: false),
//         '',
//       )
//           .trim();
//       value = value
//           .replaceAll(
//         RegExp(r'^(' + RegExp.escape(word) + r'\s+)+',
//             caseSensitive: false),
//         '',
//       )
//           .trim();
//     }
//     return value.isEmpty ? null : value;
//   }
// }