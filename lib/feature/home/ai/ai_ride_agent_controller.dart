// import 'dart:async';
// import 'dart:convert';
//
// import 'package:flutter/material.dart';
// import 'package:flutter_tts/flutter_tts.dart';
// import 'package:get/get.dart';
// import 'package:speech_to_text/speech_to_text.dart' as stt;
//
// import 'ai_ride_agent_service.dart';
//
// class AiRideAgentController extends GetxController
//     with SingleTickerProviderStateMixin {
//   AiRideAgentController({
//     required this.geminiApiKey,
//     required this.onBookingJsonReady,
//     this.geminiModel = 'gemini-2.0-flash-lite',
//   });
//
//   final String? geminiApiKey;
//   final void Function(Map<String, dynamic>)? onBookingJsonReady;
//   final String geminiModel;
//
//   // DI
//   final AiRideAgentService _service = const AiRideAgentService();
//   final stt.SpeechToText _speech = stt.SpeechToText();
//   final FlutterTts _tts = FlutterTts();
//
//   // -------------------- OBSERVABLE STATE --------------------
//
//   final RxList<AiChatMessage> conversation = <AiChatMessage>[].obs;
//   final RxMap<String, dynamic> bookingData = <String, dynamic>{}.obs;
//   final Rxn<Map<String, dynamic>> generatedJson = Rxn<Map<String, dynamic>>();
//
//   final RxBool awaitingConfirmation = false.obs;
//   final RxBool bookingConfirmed = false.obs;
//   final RxBool isInitialized = false.obs;
//   final RxBool isInitializing = false.obs;
//   final RxBool isListening = false.obs;
//   final RxBool isProcessing = false.obs;
//   final RxBool sheetOpen = false.obs;
//   final RxString selectedLocale = 'bn_BD'.obs;
//   final RxString liveTranscript = ''.obs;
//   final RxString statusText = 'Drag or tap to speak (BN / EN)'.obs;
//   final RxnString lastSpeechError = RxnString();
//
//   final Rx<Offset> position = const Offset(280, 560).obs;
//   final RxList<stt.LocaleName> availableLocales = <stt.LocaleName>[].obs;
//
//   // -------------------- LIFECYCLE --------------------
//
//   late final AnimationController pulseController;
//
//   @override
//   void onInit() {
//     super.onInit();
//     pulseController = AnimationController(
//       vsync: this,
//       duration: const Duration(milliseconds: 1100),
//     );
//     _configureTts();
//     initSpeech();
//   }
//
//   @override
//   void onClose() {
//     pulseController.dispose();
//     _speech.stop();
//     _tts.stop();
//     super.onClose();
//   }
//
//   // -------------------- TTS --------------------
//
//   Future<void> _configureTts() async {
//     try {
//       await _tts.setSpeechRate(0.46);
//       await _tts.setVolume(1.0);
//       await _tts.setPitch(1.0);
//     } catch (e) {
//       debugPrint('TTS setup error: $e');
//     }
//   }
//
//   Future<void> speak(String text) async {
//     if (text.trim().isEmpty) return;
//     try {
//       await _tts.stop();
//       // Follow the LANGUAGE OF THE TEXT, not the UI toggle
//       final isBangla = RegExp(r'[\u0980-\u09FF]').hasMatch(text);
//       await _tts.setLanguage(isBangla ? 'bn-BD' : 'en-US');
//       final result = await _tts.speak(text);
//       if (result != 1 && isBangla) {
//         await _tts.setLanguage('en-US');
//         await _tts.speak(text);
//       }
//     } catch (e) {
//       debugPrint('TTS error: $e');
//     }
//   }
//
//   // -------------------- LOCALE --------------------
//
//   void toggleLocale() {
//     selectedLocale.value =
//     selectedLocale.value == 'bn_BD' ? 'en_US' : 'bn_BD';
//   }
//
//   String resolveLocaleId() {
//     if (availableLocales.isEmpty) return selectedLocale.value;
//     final target = selectedLocale.value.replaceAll('-', '_').toLowerCase();
//     for (final l in availableLocales) {
//       if (l.localeId.replaceAll('-', '_').toLowerCase() == target) {
//         return l.localeId;
//       }
//     }
//     final prefix = target.split('_').first;
//     for (final l in availableLocales) {
//       final id = l.localeId.replaceAll('-', '_').toLowerCase();
//       if (id.startsWith('${prefix}_') || id == prefix) return l.localeId;
//     }
//     return selectedLocale.value;
//   }
//
//   // -------------------- SPEECH --------------------
//
//   Future<void> initSpeech() async {
//     if (isInitializing.value || isInitialized.value) return;
//     isInitializing.value = true;
//     try {
//       final available = await _speech.initialize(
//         debugLogging: true,
//         onStatus: (status) {
//           if (status == 'done' || status == 'notListening') {
//             final transcript = liveTranscript.value.trim();
//             isListening.value = false;
//             _stopPulse();
//             if (transcript.isNotEmpty && !isProcessing.value) {
//               buildBookingJsonFromText(transcript);
//             }
//           }
//         },
//         onError: (error) {
//           isListening.value = false;
//           _stopPulse();
//           lastSpeechError.value = error.errorMsg;
//           statusText.value = 'Mic error: ${error.errorMsg}';
//         },
//       );
//
//       List<stt.LocaleName> locales = [];
//       if (available) {
//         try {
//           locales = await _speech.locales();
//         } catch (e) {
//           debugPrint('Speech locale error: $e');
//         }
//       }
//
//       isInitialized.value = available;
//       availableLocales.assignAll(locales);
//       if (available) {
//         lastSpeechError.value = null;
//         statusText.value = 'Drag or tap to speak (BN / EN)';
//       } else {
//         lastSpeechError.value = 'Speech recognition unavailable';
//       }
//     } catch (e) {
//       isInitialized.value = false;
//       lastSpeechError.value = e.toString();
//     } finally {
//       isInitializing.value = false;
//     }
//   }
//
//   Future<void> toggleListening() async {
//     if (isProcessing.value || isInitializing.value) return;
//
//     if (isListening.value) {
//       await _speech.stop();
//       isListening.value = false;
//       _stopPulse();
//       return;
//     }
//
//     if (!isInitialized.value) await initSpeech();
//
//     if (!isInitialized.value) {
//       final detail = lastSpeechError.value != null
//           ? 'Speech service unavailable (${lastSpeechError.value}). Type your command or tap Retry.'
//           : 'Speech service unavailable. Type your command below.';
//       openAgentSheet(initialMessage: detail);
//       return;
//     }
//
//     liveTranscript.value = '';
//     generatedJson.value = null;
//     lastSpeechError.value = null;
//     isListening.value = true;
//     statusText.value = selectedLocale.value == 'bn_BD'
//         ? 'বাংলায় বলুন...'
//         : 'Listening in English...';
//     pulseController.repeat(reverse: true);
//
//     try {
//       await _speech.listen(
//         localeId: resolveLocaleId(),
//         listenOptions: stt.SpeechListenOptions(
//           listenMode: stt.ListenMode.dictation,
//           partialResults: true,
//         ),
//         onResult: (result) => liveTranscript.value = result.recognizedWords,
//       );
//     } catch (e) {
//       isListening.value = false;
//       _stopPulse();
//       statusText.value = 'Could not start microphone: $e';
//     }
//   }
//
//   void _stopPulse() {
//     pulseController.stop();
//     pulseController.reset();
//   }
//
//   // -------------------- BOOKING PIPELINE --------------------
//
//   Future<void> buildBookingJsonFromText(String transcript) async {
//     final input = transcript.trim();
//     if (isProcessing.value || input.isEmpty) return;
//
//     isProcessing.value = true;
//     statusText.value = 'Understanding your answer...';
//     conversation.add(AiChatMessage(role: AiRole.user, text: input));
//
//     final normalized = input.toLowerCase().trim();
//
//     if (awaitingConfirmation.value && _isYes(normalized)) {
//       awaitingConfirmation.value = false;
//       bookingConfirmed.value = true;
//       final result = Map<String, dynamic>.from(bookingData);
//       result['intent'] = 'book_ride';
//       result['raw_transcript'] =
//           conversation.where((m) => m.role == AiRole.user).map((m) => m.text).join(' | ');
//       generatedJson.value = result;
//       isProcessing.value = false;
//       statusText.value = 'Booking details confirmed';
//       final reply = selectedLocale.value == 'bn_BD'
//           ? 'ধন্যবাদ! আপনার তথ্য বুকিং ফর্মে পাঠানো হয়েছে।'
//           : 'Thank you! Your details have been sent to the booking form.';
//       conversation.add(AiChatMessage(role: AiRole.assistant, text: reply));
//       onBookingJsonReady?.call(result);
//       speak(reply);
//       openAgentSheet();
//       return;
//     }
//
//     if (awaitingConfirmation.value && _isNo(normalized)) {
//       awaitingConfirmation.value = false;
//       isProcessing.value = false;
//       final reply = selectedLocale.value == 'bn_BD'
//           ? 'ঠিক আছে। কোন তথ্যটি পরিবর্তন করতে চান?'
//           : 'No problem. What would you like to change?';
//       conversation.add(AiChatMessage(role: AiRole.assistant, text: reply));
//       speak(reply);
//       openAgentSheet();
//       return;
//     }
//     awaitingConfirmation.value = false;
//
//     Map<String, dynamic> extracted;
//     final apiKey = geminiApiKey?.trim() ?? '';
//     final fullText = conversation
//         .where((m) => m.role == AiRole.user)
//         .map((m) => m.text)
//         .join('\n');
//
//     try {
//       extracted = apiKey.isNotEmpty
//           ? await _service.callGeminiForJson(
//         transcript: fullText,
//         apiKey: apiKey,
//         model: geminiModel,
//       )
//           : _service.parseBookingCommand(fullText);
//     } catch (e) {
//       debugPrint('AI parsing error: $e');
//       extracted = _service.parseBookingCommand(fullText);
//     }
//
//     _merge(extracted);
//     final missing = _missingFields();
//
//     if (missing.isNotEmpty) {
//       final q = _questionForField(missing.first);
//       isProcessing.value = false;
//       generatedJson.value = Map<String, dynamic>.from(bookingData);
//       statusText.value = q;
//       conversation.add(AiChatMessage(role: AiRole.assistant, text: q));
//       await speak(q);
//     } else {
//       final summary = _confirmation();
//       isProcessing.value = false;
//       generatedJson.value = Map<String, dynamic>.from(bookingData);
//       statusText.value = summary;
//       conversation.add(AiChatMessage(role: AiRole.assistant, text: summary));
//       awaitingConfirmation.value = true;
//       await speak(summary);
//     }
//     openAgentSheet();
//   }
//
//   void _merge(Map<String, dynamic> values) {
//     for (final key in const [
//       'ride_type', 'pool_type', 'vehicle_type',
//       'pickup_location', 'dropoff_location',
//       'start_after_minutes', 'scheduled_time_iso',
//     ]) {
//       final v = values[key];
//       if (v != null && v.toString().trim().isNotEmpty) {
//         bookingData[key] = v;
//       }
//     }
//     if (values.containsKey('women_only')) {
//       bookingData['women_only'] = values['women_only'] == true;
//     }
//     if (bookingData['ride_type'] == 'intercity') {
//       bookingData['vehicle_type'] = 'car';
//       bookingData['pool_type'] = null;
//     } else if (bookingData['ride_type'] == 'ride_share') {
//       bookingData['pool_type'] = null;
//     }
//     final p = _service.cleanLocationName(bookingData['pickup_location']?.toString());
//     final d = _service.cleanLocationName(bookingData['dropoff_location']?.toString());
//     if (p != null) bookingData['pickup_location'] = p;
//     if (d != null) bookingData['dropoff_location'] = d;
//   }
//
//   List<String> _missingFields() {
//     final m = <String>[];
//     if (bookingData['ride_type'] == null) m.add('ride_type');
//     if (bookingData['pickup_location'] == null) m.add('pickup_location');
//     if (bookingData['dropoff_location'] == null) m.add('dropoff_location');
//     if (bookingData['ride_type'] != 'intercity' &&
//         bookingData['vehicle_type'] == null) {
//       m.add('vehicle_type');
//     }
//     if (bookingData['ride_type'] == 'carpooling' &&
//         bookingData['pool_type'] == null) {
//       m.add('pool_type');
//     }
//     return m;
//   }
//
//   // -------------------- YES / NO --------------------
//
//   bool _isYes(String text) {
//     final t = text.toLowerCase().trim();
//     if (RegExp(r'\b(no|not|change|wrong|ভুল|না|পরিবর্তন)\b').hasMatch(t)) {
//       return false;
//     }
//     return RegExp(
//       r'\b(yes|yeah|yep|yup|ok|okay|okey|sure|confirm|confirmed|correct|right|'
//       r'হ্যাঁ|হ্যা|জি|জ্বি|ঠিক|ঠিক আছে|নিশ্চিত|আচ্ছা|হুম)\b',
//       caseSensitive: false,
//     ).hasMatch(t);
//   }
//
//   bool _isNo(String text) {
//     final t = text.toLowerCase().trim();
//     return RegExp(
//       r'\b(no|nope|nah|not|wrong|change|incorrect|না|নাহ|ভুল|পরিবর্তন|বদল)\b',
//       caseSensitive: false,
//     ).hasMatch(t);
//   }
//
//   // -------------------- PROMPTS --------------------
//
//   String _questionForField(String field) {
//     if (selectedLocale.value == 'bn_BD') {
//       switch (field) {
//         case 'ride_type':
//           return 'আপনি কোন ধরনের রাইড চান—কারপুলিং, রাইড শেয়ার, নাকি ইন্টারসিটি?';
//         case 'pickup_location':
//           return 'আপনাকে কোথা থেকে পিকআপ করতে হবে?';
//         case 'dropoff_location':
//           return 'আপনি কোথায় যেতে চান? গন্তব্যের নাম বলুন।';
//         case 'vehicle_type':
//           return 'কোন যানবাহন চান—বাইক, সিএনজি, নাকি কার?';
//         case 'pool_type':
//           return 'কারপুলিংটি এক দিনের জন্য, নাকি পুরো মাসের জন্য?';
//       }
//     }
//     switch (field) {
//       case 'ride_type':
//         return 'Which ride do you need: carpooling, ride share, or intercity?';
//       case 'pickup_location':
//         return 'Where should the driver pick you up?';
//       case 'dropoff_location':
//         return 'Where would you like to go?';
//       case 'vehicle_type':
//         return 'Which vehicle do you prefer: bike, CNG, or car?';
//       case 'pool_type':
//         return 'Is this carpool for a single day or a full month?';
//       default:
//         return 'Could you clarify that information?';
//     }
//   }
//
//   String _confirmation() {
//     final ride = bookingData['ride_type'];
//     final pickup = bookingData['pickup_location'];
//     final dropoff = bookingData['dropoff_location'];
//     final vehicle = bookingData['vehicle_type'];
//     final pool = bookingData['pool_type'];
//     if (selectedLocale.value == 'bn_BD') {
//       final rideName = ride == 'carpooling'
//           ? 'কারপুলিং'
//           : ride == 'intercity'
//           ? 'ইন্টারসিটি'
//           : 'রাইড শেয়ার';
//       return 'আপনার রাইড: $rideName। পিকআপ: $pickup। গন্তব্য: $dropoff। '
//           '${ride == 'intercity' ? '' : 'যানবাহন: $vehicle।'}'
//           '${ride == 'carpooling' ? 'কারপুল: ${pool == 'full_month' ? 'পুরো মাস' : 'এক দিন'}।' : ''}'
//           ' তথ্যগুলো কি সঠিক? নিশ্চিত করতে হ্যাঁ বলুন, অথবা ভুল তথ্যটি বলুন।';
//     }
//     return 'Please confirm: $ride from $pickup to $dropoff'
//         '${ride == 'intercity' ? '' : ' by $vehicle'}'
//         '${ride == 'carpooling' ? ' ($pool)' : ''}. '
//         'Is this correct? Say yes to confirm, or tell me what to change.';
//   }
//
//   // -------------------- SHEET / RESET --------------------
//
//   void openAgentSheet({String? initialMessage}) {
//     if (sheetOpen.value) return;
//     if (isListening.value) {
//       _speech.stop();
//       isListening.value = false;
//       _stopPulse();
//     }
//     sheetOpen.value = true;
//     _showSheet(initialMessage: initialMessage).whenComplete(() {
//       sheetOpen.value = false;
//     });
//   }
//
//   Future<void> _showSheet({String? initialMessage}) async {
//     // Implemented in the widget file (needs BuildContext)
//     await Get.find<AiSheetLauncher>().launch(this, initialMessage: initialMessage);
//   }
//
//   void resetConversation() {
//     conversation.clear();
//     bookingData.clear();
//     generatedJson.value = null;
//     awaitingConfirmation.value = false;
//     bookingConfirmed.value = false;
//     liveTranscript.value = '';
//     statusText.value = 'Drag or tap to speak (BN / EN)';
//   }
//
//   String prettyJson() => generatedJson.value == null
//       ? ''
//       : const JsonEncoder.withIndent('  ').convert(generatedJson.value);
// }
//
// // -------------------- MODELS --------------------
//
// enum AiRole { user, assistant }
//
// class AiChatMessage {
//   final AiRole role;
//   final String text;
//   const AiChatMessage({required this.role, required this.text});
// }
//
// /// Small interface so the controller can open the sheet without importing UI.
// abstract class AiSheetLauncher {
//   Future<void> launch(AiRideAgentController c, {String? initialMessage});
// }