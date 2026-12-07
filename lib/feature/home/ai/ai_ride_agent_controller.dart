/**
import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:get/get.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import 'ai_ride_agent_service.dart';

/// Interface so the controller can request the bottom sheet
/// without importing UI code.
abstract class AiSheetLauncher {
  Future<void> launch(AiRideAgentController c, {String? initialMessage});
}

/// Chat role enum + message model.
enum AiRole { user, assistant }

class AiChatMessage {
  final AiRole role;
  final String text;
  const AiChatMessage({required this.role, required this.text});
}

class AiRideAgentController extends GetxController {
  AiRideAgentController({
    required this.tag,
    required this.geminiApiKey,
    required this.onBookingJsonReady,
    this.geminiModel = 'gemini-2.0-flash-lite',
  });

  /// Unique per-widget tag so multiple instances don't collide.
  final String tag;
  final String? geminiApiKey;
  final void Function(Map<String, dynamic>)? onBookingJsonReady;
  final String geminiModel;

  // DI
  final AiRideAgentService _service = const AiRideAgentService();
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();

  // -------------------- OBSERVABLE STATE --------------------

  final RxList<AiChatMessage> conversation = <AiChatMessage>[].obs;
  final RxMap<String, dynamic> bookingData = <String, dynamic>{}.obs;
  final Rxn<Map<String, dynamic>> generatedJson = Rxn<Map<String, dynamic>>();

  final RxBool awaitingConfirmation = false.obs;
  final RxBool bookingConfirmed = false.obs;
  final RxBool isInitialized = false.obs;
  final RxBool isInitializing = false.obs;
  final RxBool isListening = false.obs;
  final RxBool isProcessing = false.obs;
  final RxBool sheetOpen = false.obs;
  final RxBool isPulsing = false.obs;
  final RxString selectedLocale = 'bn_BD'.obs;
  final RxString liveTranscript = ''.obs;
  final RxString statusText = 'Drag or tap to speak (BN / EN)'.obs;
  final RxnString lastSpeechError = RxnString();

  final Rx<Offset> position = const Offset(280, 560).obs;
  final RxList<stt.LocaleName> availableLocales = <stt.LocaleName>[].obs;

  // A single microphone session may produce several status callbacks.
  // These guards ensure that one utterance is submitted only once.
  bool _speechSessionActive = false;
  int _listenSession = 0;
  int _finalizedListenSession = -1;

  // -------------------- LIFECYCLE --------------------

  @override
  void onInit() {
    super.onInit();
    _configureTts();
    initSpeech();
  }

  @override
  void onClose() {
    _speech.stop();
    _tts.stop();
    super.onClose();
  }

  // -------------------- TTS --------------------

  Future<void> _configureTts() async {
    try {
      await _tts.setSpeechRate(0.46);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
    } catch (e) {
      debugPrint('TTS setup error: $e');
    }
  }

  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    try {
      await _tts.stop();
      final isBangla = RegExp(r'[\u0980-\u09FF]').hasMatch(text);
      await _tts.setLanguage(isBangla ? 'bn-BD' : 'en-US');
      final result = await _tts.speak(text);
      if (result != 1 && isBangla) {
        await _tts.setLanguage('en-US');
        await _tts.speak(text);
      }
    } catch (e) {
      debugPrint('TTS error: $e');
    }
  }

  // -------------------- LOCALE --------------------

  void toggleLocale() {
    selectedLocale.value =
    selectedLocale.value == 'bn_BD' ? 'en_US' : 'bn_BD';
  }

  String resolveLocaleId() {
    if (availableLocales.isEmpty) return selectedLocale.value;
    final target = selectedLocale.value.replaceAll('-', '_').toLowerCase();
    for (final l in availableLocales) {
      if (l.localeId.replaceAll('-', '_').toLowerCase() == target) {
        return l.localeId;
      }
    }
    final prefix = target.split('_').first;
    for (final l in availableLocales) {
      final id = l.localeId.replaceAll('-', '_').toLowerCase();
      if (id.startsWith('${prefix}_') || id == prefix) return l.localeId;
    }
    return selectedLocale.value;
  }

  // -------------------- SPEECH --------------------

  Future<void> initSpeech() async {
    if (isInitializing.value || isInitialized.value) return;
    isInitializing.value = true;
    try {
      final available = await _speech.initialize(
        debugLogging: false,
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            _finishListeningSession();
          }
        },
        onError: (error) {
          _speechSessionActive = false;
          isListening.value = false;
          _stopPulse();
          lastSpeechError.value = error.errorMsg;
          statusText.value = 'Mic error: ${error.errorMsg}';
        },
      );

      List<stt.LocaleName> locales = [];
      if (available) {
        try {
          locales = await _speech.locales();
        } catch (e) {
          debugPrint('Speech locale error: $e');
        }
      }

      isInitialized.value = available;
      availableLocales.assignAll(locales);
      if (available) {
        lastSpeechError.value = null;
        statusText.value = 'Tap the microphone and speak';
      } else {
        lastSpeechError.value = 'Speech recognition unavailable';
      }
    } catch (e) {
      isInitialized.value = false;
      lastSpeechError.value = e.toString();
    } finally {
      isInitializing.value = false;
    }
  }

  Future<void> toggleListening() async {
    if (isProcessing.value || isInitializing.value) return;

    if (isListening.value) {
      try {
        await _speech.stop();
      } catch (e) {
        debugPrint('Speech stop error: $e');
      }
      _finishListeningSession();
      return;
    }

    if (!isInitialized.value) await initSpeech();

    if (!isInitialized.value) {
      final detail = lastSpeechError.value != null
          ? 'Speech service unavailable (${lastSpeechError.value}). Type your command below.'
          : 'Speech service unavailable. Type your command below.';
      openAgentSheet(initialMessage: detail);
      return;
    }

    liveTranscript.value = '';
    generatedJson.value = null;
    lastSpeechError.value = null;
    _listenSession++;
    _speechSessionActive = true;
    isListening.value = true;
    statusText.value = selectedLocale.value == 'bn_BD'
        ? 'বাংলায় বলুন...'
        : 'Listening in English...';
    _startPulse();

    try {
      await _speech.listen(
        localeId: resolveLocaleId(),
        listenFor: const Duration(seconds: 60),
        pauseFor: const Duration(seconds: 8),
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.dictation,
          partialResults: true,
        ),
        onResult: (result) {
          if (!_speechSessionActive) return;
          final words = result.recognizedWords.trim();
          if (words.isNotEmpty) liveTranscript.value = words;
        },
      );
    } catch (e) {
      _speechSessionActive = false;
      isListening.value = false;
      _stopPulse();
      lastSpeechError.value = e.toString();
      statusText.value = 'Could not start microphone: $e';
    }
  }

  void _finishListeningSession() {
    if (!_speechSessionActive) return;

    _speechSessionActive = false;
    isListening.value = false;
    _stopPulse();

    final session = _listenSession;
    final transcript = liveTranscript.value.trim();
    if (transcript.isEmpty || _finalizedListenSession == session) {
      statusText.value = transcript.isEmpty
          ? 'No speech detected. Tap the microphone and try again.'
          : statusText.value;
      return;
    }

    _finalizedListenSession = session;
    unawaited(buildBookingJsonFromText(transcript));
  }

  void _startPulse() {
    isPulsing.value = true;
  }

  void _stopPulse() {
    isPulsing.value = false;
  }

  // -------------------- BOOKING PIPELINE --------------------

  Future<void> buildBookingJsonFromText(String transcript) async {
    final input = transcript.trim();
    if (isProcessing.value || input.isEmpty) return;

    isProcessing.value = true;
    statusText.value = 'Understanding your answer...';
    conversation.add(AiChatMessage(role: AiRole.user, text: input));

    // The AI keeps context through `conversation` and `bookingData`, not
    // through `liveTranscript`. Clear the pending buffer so the composer
    // in the UI empties as soon as the message is submitted.
    liveTranscript.value = '';

    try {
      // Confirmation is evaluated against only the newest user utterance.
      final confirmIntent = awaitingConfirmation.value
          ? _service.interpretConfirmation(input)
          : ConfirmIntent.unknown;

      if (confirmIntent == ConfirmIntent.yes) {
        awaitingConfirmation.value = false;
        bookingConfirmed.value = true;
        final result = Map<String, dynamic>.from(bookingData);
        result['intent'] = 'book_ride';
        result['raw_transcript'] = conversation
            .where((m) => m.role == AiRole.user)
            .map((m) => m.text)
            .join(' | ');
        generatedJson.value = result;
        statusText.value = 'Booking details confirmed';
        final reply = selectedLocale.value == 'bn_BD'
            ? 'ধন্যবাদ! আপনার তথ্য বুকিং ফর্মে পাঠানো হয়েছে।'
            : 'Thank you! Your details have been sent to the booking form.';
        conversation.add(AiChatMessage(role: AiRole.assistant, text: reply));
        onBookingJsonReady?.call(result);
        await speak(reply);
        openAgentSheet();
        return;
      }

      if (confirmIntent == ConfirmIntent.no) {
        awaitingConfirmation.value = false;
        final reply = selectedLocale.value == 'bn_BD'
            ? 'ঠিক আছে। কোন তথ্যটি পরিবর্তন করতে চান?'
            : 'No problem. What would you like to change?';
        conversation.add(AiChatMessage(role: AiRole.assistant, text: reply));
        await speak(reply);
        openAgentSheet();
        return;
      }

      awaitingConfirmation.value = false;

      Map<String, dynamic> extracted;
      final apiKey = geminiApiKey?.trim() ?? '';
      final fullText = conversation
          .where((m) => m.role == AiRole.user)
          .map((m) => m.text)
          .join('\n');

      try {
        extracted = apiKey.isNotEmpty
            ? await _service.callGeminiForJson(
          transcript: fullText,
          apiKey: apiKey,
          model: geminiModel,
        )
            : _service.parseBookingCommand(fullText);
      } catch (e) {
        debugPrint('AI parsing error; using local parser: $e');
        extracted = _service.parseBookingCommand(fullText);
      }

      _merge(extracted);
      final missing = _missingFields();
      generatedJson.value = Map<String, dynamic>.from(bookingData);

      if (missing.isNotEmpty) {
        final question = _questionForField(missing.first);
        statusText.value = question;
        conversation.add(
          AiChatMessage(role: AiRole.assistant, text: question),
        );
        await speak(question);
      } else {
        final summary = _confirmation();
        statusText.value = summary;
        conversation.add(
          AiChatMessage(role: AiRole.assistant, text: summary),
        );
        awaitingConfirmation.value = true;
        await speak(summary);
      }

      openAgentSheet();
    } catch (e, stack) {
      debugPrint('Booking conversation error: $e\n$stack');
      final reply = selectedLocale.value == 'bn_BD'
          ? 'দুঃখিত, আপনার কথা বুঝতে সমস্যা হয়েছে। আরেকবার বলবেন?'
          : 'Sorry, I could not understand that. Please say it once more.';
      statusText.value = reply;
      conversation.add(AiChatMessage(role: AiRole.assistant, text: reply));
      await speak(reply);
      openAgentSheet();
    } finally {
      isProcessing.value = false;
    }
  }

  void _merge(Map<String, dynamic> values) {
    for (final key in const [
      'ride_type',
      'pool_type',
      'vehicle_type',
      'pickup_location',
      'dropoff_location',
      'start_after_minutes',
      'scheduled_time_iso',
    ]) {
      final v = values[key];
      if (v != null && v.toString().trim().isNotEmpty) {
        bookingData[key] = v;
      }
    }
    if (values.containsKey('women_only')) {
      bookingData['women_only'] = values['women_only'] == true;
    }

    // Current-location hints (boolean; true wins over an empty string).
    if (values['pickup_use_current_location'] == true) {
      bookingData['pickup_use_current_location'] = true;
      bookingData['pickup_location'] = null;
    }
    if (values['dropoff_use_current_location'] == true) {
      bookingData['dropoff_use_current_location'] = true;
      bookingData['dropoff_location'] = null;
    }

    if (bookingData['ride_type'] == 'intercity') {
      bookingData['vehicle_type'] = 'car';
      bookingData['pool_type'] = null;
    } else if (bookingData['ride_type'] == 'ride_share') {
      bookingData['pool_type'] = null;
    }
    final p = _service.cleanLocationName(
      bookingData['pickup_location']?.toString(),
    );
    final d = _service.cleanLocationName(
      bookingData['dropoff_location']?.toString(),
    );
    if (p != null) bookingData['pickup_location'] = p;
    if (d != null) bookingData['dropoff_location'] = d;
  }

  List<String> _missingFields() {
    final m = <String>[];

    if (bookingData['ride_type'] == null) m.add('ride_type');

    final hasPickup = bookingData['pickup_location'] != null ||
        bookingData['pickup_use_current_location'] == true;
    if (!hasPickup) m.add('pickup_location');

    final hasDropoff = bookingData['dropoff_location'] != null ||
        bookingData['dropoff_use_current_location'] == true;
    if (!hasDropoff) m.add('dropoff_location');

    if (bookingData['ride_type'] != 'intercity' &&
        bookingData['vehicle_type'] == null) {
      m.add('vehicle_type');
    }
    if (bookingData['ride_type'] == 'carpooling' &&
        bookingData['pool_type'] == null) {
      m.add('pool_type');
    }
    return m;
  }

  // -------------------- PROMPTS --------------------

  String _questionForField(String field) {
    if (selectedLocale.value == 'bn_BD') {
      switch (field) {
        case 'ride_type':
          return 'আপনি কোন ধরনের রাইড চান—কারপুলিং, রাইড শেয়ার, নাকি ইন্টারসিটি?';
        case 'pickup_location':
          return 'আপনাকে কোথা থেকে পিকআপ করতে হবে?';
        case 'dropoff_location':
          return 'আপনি কোথায় যেতে চান? গন্তব্যের নাম বলুন।';
        case 'vehicle_type':
          return 'কোন যানবাহন চান—বাইক, সিএনজি, নাকি কার?';
        case 'pool_type':
          return 'কারপুলিংটি এক দিনের জন্য, নাকি পুরো মাসের জন্য?';
      }
    }
    switch (field) {
      case 'ride_type':
        return 'Which ride do you need: carpooling, ride share, or intercity?';
      case 'pickup_location':
        return 'Where should the driver pick you up?';
      case 'dropoff_location':
        return 'Where would you like to go?';
      case 'vehicle_type':
        return 'Which vehicle do you prefer: bike, CNG, or car?';
      case 'pool_type':
        return 'Is this carpool for a single day or a full month?';
      default:
        return 'Could you clarify that information?';
    }
  }

  String _confirmation() {
    final ride = bookingData['ride_type'];
    final pickup = bookingData['pickup_use_current_location'] == true
        ? (selectedLocale.value == 'bn_BD'
        ? 'আপনার বর্তমান অবস্থান'
        : 'your current location')
        : bookingData['pickup_location'];
    final dropoff = bookingData['dropoff_use_current_location'] == true
        ? (selectedLocale.value == 'bn_BD'
        ? 'আপনার বর্তমান অবস্থান'
        : 'your current location')
        : bookingData['dropoff_location'];
    final vehicle = bookingData['vehicle_type'];
    final pool = bookingData['pool_type'];

    if (selectedLocale.value == 'bn_BD') {
      final rideName = ride == 'carpooling'
          ? 'কারপুলিং'
          : ride == 'intercity'
          ? 'ইন্টারসিটি'
          : 'রাইড শেয়ার';
      return 'আপনার রাইড: $rideName। পিকআপ: $pickup। গন্তব্য: $dropoff। '
          '${ride == 'intercity' ? '' : 'যানবাহন: $vehicle।'}'
          '${ride == 'carpooling' ? 'কারপুল: ${pool == 'full_month' ? 'পুরো মাস' : 'এক দিন'}।' : ''}'
          ' তথ্যগুলো কি সঠিক? নিশ্চিত করতে হ্যাঁ বলুন, অথবা ভুল তথ্যটি বলুন।';
    }
    return 'Please confirm: $ride from $pickup to $dropoff'
        '${ride == 'intercity' ? '' : ' by $vehicle'}'
        '${ride == 'carpooling' ? ' ($pool)' : ''}. '
        'Is this correct? Say yes to confirm, or tell me what to change.';
  }

  // -------------------- SHEET / RESET --------------------

  void openAgentSheet({String? initialMessage}) {
    if (sheetOpen.value) return;
    if (_speechSessionActive) {
      _speechSessionActive = false;
      _speech.stop();
      isListening.value = false;
      _stopPulse();
    }
    sheetOpen.value = true;
    _showSheet(initialMessage: initialMessage).whenComplete(() {
      sheetOpen.value = false;
    });
  }

  Future<void> _showSheet({String? initialMessage}) async {
    final launcher = Get.find<AiSheetLauncher>(tag: tag);
    await launcher.launch(this, initialMessage: initialMessage);
  }

  void resetConversation() {
    if (_speechSessionActive) {
      _speechSessionActive = false;
      _speech.stop();
      isListening.value = false;
      _stopPulse();
    }
    conversation.clear();
    bookingData.clear();
    generatedJson.value = null;
    awaitingConfirmation.value = false;
    bookingConfirmed.value = false;
    liveTranscript.value = '';
    statusText.value = 'Drag or tap to speak (BN / EN)';
  }

  String prettyJson() => generatedJson.value == null
      ? ''
      : const JsonEncoder.withIndent('  ').convert(generatedJson.value);
}*/






import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:get/get.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import 'ai_ride_agent_service.dart';

/// Interface so the controller can request the bottom sheet
/// without importing UI code.
abstract class AiSheetLauncher {
  Future<void> launch(AiRideAgentController c, {String? initialMessage});
}

/// Chat role enum + message model.
enum AiRole { user, assistant }

class AiChatMessage {
  final AiRole role;
  final String text;
  const AiChatMessage({required this.role, required this.text});
}

class AiRideAgentController extends GetxController {
  AiRideAgentController({
    required this.tag,
    required this.geminiApiKey,
    required this.onBookingJsonReady,
    this.geminiModel = 'gemini-2.0-flash-lite',
  });

  /// Unique per-widget tag so multiple instances don't collide.
  final String tag;
  final String? geminiApiKey;
  final void Function(Map<String, dynamic>)? onBookingJsonReady;
  final String geminiModel;

  // DI
  final AiRideAgentService _service = const AiRideAgentService();
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();

  // -------------------- OBSERVABLE STATE --------------------

  final RxList<AiChatMessage> conversation = <AiChatMessage>[].obs;
  final RxMap<String, dynamic> bookingData = <String, dynamic>{}.obs;
  final Rxn<Map<String, dynamic>> generatedJson = Rxn<Map<String, dynamic>>();

  final RxBool awaitingConfirmation = false.obs;
  final RxBool bookingConfirmed = false.obs;
  final RxBool isInitialized = false.obs;
  final RxBool isInitializing = false.obs;
  final RxBool isListening = false.obs;
  final RxBool isProcessing = false.obs;
  final RxBool sheetOpen = false.obs;
  final RxBool isPulsing = false.obs;
  final RxString selectedLocale = 'bn_BD'.obs;
  final RxString liveTranscript = ''.obs;
  final RxString statusText = 'Drag or tap to speak (BN / EN)'.obs;
  final RxnString lastSpeechError = RxnString();

  final Rx<Offset> position = const Offset(280, 560).obs;
  final RxList<stt.LocaleName> availableLocales = <stt.LocaleName>[].obs;

  // A single microphone session may produce several status callbacks.
  // These guards ensure that one utterance is submitted only once.
  bool _speechSessionActive = false;
  int _listenSession = 0;
  int _finalizedListenSession = -1;

  // -------------------- LIFECYCLE --------------------

  @override
  void onInit() {
    super.onInit();
    _configureTts();
    initSpeech();
  }

  @override
  void onClose() {
    _speech.stop();
    _tts.stop();
    super.onClose();
  }

  // -------------------- TTS --------------------

  Future<void> _configureTts() async {
    try {
      await _tts.setSpeechRate(0.46);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
    } catch (e) {
      debugPrint('TTS setup error: $e');
    }
  }

  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    try {
      await _tts.stop();
      final isBangla = RegExp(r'[\u0980-\u09FF]').hasMatch(text);
      await _tts.setLanguage(isBangla ? 'bn-BD' : 'en-US');
      final result = await _tts.speak(text);
      if (result != 1 && isBangla) {
        await _tts.setLanguage('en-US');
        await _tts.speak(text);
      }
    } catch (e) {
      debugPrint('TTS error: $e');
    }
  }

  // -------------------- LOCALE --------------------

  void toggleLocale() {
    selectedLocale.value =
    selectedLocale.value == 'bn_BD' ? 'en_US' : 'bn_BD';
  }

  String resolveLocaleId() {
    if (availableLocales.isEmpty) return selectedLocale.value;
    final target = selectedLocale.value.replaceAll('-', '_').toLowerCase();
    for (final l in availableLocales) {
      if (l.localeId.replaceAll('-', '_').toLowerCase() == target) {
        return l.localeId;
      }
    }
    final prefix = target.split('_').first;
    for (final l in availableLocales) {
      final id = l.localeId.replaceAll('-', '_').toLowerCase();
      if (id.startsWith('${prefix}_') || id == prefix) return l.localeId;
    }
    return selectedLocale.value;
  }

  // -------------------- SPEECH --------------------

  Future<void> initSpeech() async {
    if (isInitializing.value || isInitialized.value) return;
    isInitializing.value = true;
    try {
      final available = await _speech.initialize(
        debugLogging: false,
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            _finishListeningSession();
          }
        },
        onError: (error) {
          _speechSessionActive = false;
          isListening.value = false;
          _stopPulse();
          lastSpeechError.value = error.errorMsg;
          statusText.value = 'Mic error: ${error.errorMsg}';
        },
      );

      List<stt.LocaleName> locales = [];
      if (available) {
        try {
          locales = await _speech.locales();
        } catch (e) {
          debugPrint('Speech locale error: $e');
        }
      }

      isInitialized.value = available;
      availableLocales.assignAll(locales);
      if (available) {
        lastSpeechError.value = null;
        statusText.value = 'Tap the microphone and speak';
      } else {
        lastSpeechError.value = 'Speech recognition unavailable';
      }
    } catch (e) {
      isInitialized.value = false;
      lastSpeechError.value = e.toString();
    } finally {
      isInitializing.value = false;
    }
  }

  Future<void> toggleListening() async {
    if (isProcessing.value || isInitializing.value) return;

    if (isListening.value) {
      try {
        await _speech.stop();
      } catch (e) {
        debugPrint('Speech stop error: $e');
      }
      _finishListeningSession();
      return;
    }

    if (!isInitialized.value) await initSpeech();

    if (!isInitialized.value) {
      final detail = lastSpeechError.value != null
          ? 'Speech service unavailable (${lastSpeechError.value}). Type your command below.'
          : 'Speech service unavailable. Type your command below.';
      openAgentSheet(initialMessage: detail);
      return;
    }

    liveTranscript.value = '';
    generatedJson.value = null;
    lastSpeechError.value = null;
    _listenSession++;
    _speechSessionActive = true;
    isListening.value = true;
    statusText.value = selectedLocale.value == 'bn_BD'
        ? 'বাংলায় বলুন...'
        : 'Listening in English...';
    _startPulse();

    try {
      await _speech.listen(
        localeId: resolveLocaleId(),
        listenFor: const Duration(seconds: 60),
        pauseFor: const Duration(seconds: 8),
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.dictation,
          partialResults: true,
        ),
        onResult: (result) {
          if (!_speechSessionActive) return;
          final words = result.recognizedWords.trim();
          if (words.isNotEmpty) liveTranscript.value = words;
        },
      );
    } catch (e) {
      _speechSessionActive = false;
      isListening.value = false;
      _stopPulse();
      lastSpeechError.value = e.toString();
      statusText.value = 'Could not start microphone: $e';
    }
  }

  void _finishListeningSession() {
    if (!_speechSessionActive) return;

    _speechSessionActive = false;
    isListening.value = false;
    _stopPulse();

    final session = _listenSession;
    final transcript = liveTranscript.value.trim();
    if (transcript.isEmpty || _finalizedListenSession == session) {
      statusText.value = transcript.isEmpty
          ? 'No speech detected. Tap the microphone and try again.'
          : statusText.value;
      return;
    }

    _finalizedListenSession = session;
    unawaited(buildBookingJsonFromText(transcript));
  }

  void _startPulse() {
    isPulsing.value = true;
  }

  void _stopPulse() {
    isPulsing.value = false;
  }

  // -------------------- BOOKING PIPELINE --------------------

  Future<void> buildBookingJsonFromText(String transcript) async {
    final input = transcript.trim();
    if (isProcessing.value || input.isEmpty) return;

    isProcessing.value = true;
    statusText.value = 'Understanding your answer...';
    conversation.add(AiChatMessage(role: AiRole.user, text: input));

    // The AI keeps context through `conversation` and `bookingData`, not
    // through `liveTranscript`. Clear the pending buffer so the composer
    // in the UI empties as soon as the message is submitted.
    liveTranscript.value = '';

    try {
      // Confirmation is evaluated against only the newest user utterance.
      final confirmIntent = awaitingConfirmation.value
          ? _service.interpretConfirmation(input)
          : ConfirmIntent.unknown;

      if (confirmIntent == ConfirmIntent.yes) {
        awaitingConfirmation.value = false;
        bookingConfirmed.value = true;
        final result = Map<String, dynamic>.from(bookingData);
        result['intent'] = 'book_ride';
        // Signal to the home screen: this booking is fully confirmed,
        // fill the fields and then auto-trigger "Search Ride".
        result['auto_submit'] = true;
        result['raw_transcript'] = conversation
            .where((m) => m.role == AiRole.user)
            .map((m) => m.text)
            .join(' | ');
        generatedJson.value = result;
        statusText.value = 'Booking details confirmed';
        final reply = selectedLocale.value == 'bn_BD'
            ? 'ধন্যবাদ! আপনার তথ্য বুকিং ফর্মে পাঠানো হয়েছে।'
            : 'Thank you! Your details have been sent to the booking form.';
        conversation.add(AiChatMessage(role: AiRole.assistant, text: reply));
        onBookingJsonReady?.call(result);
        await speak(reply);
        openAgentSheet();
        return;
      }

      if (confirmIntent == ConfirmIntent.no) {
        awaitingConfirmation.value = false;
        final reply = selectedLocale.value == 'bn_BD'
            ? 'ঠিক আছে। কোন তথ্যটি পরিবর্তন করতে চান?'
            : 'No problem. What would you like to change?';
        conversation.add(AiChatMessage(role: AiRole.assistant, text: reply));
        await speak(reply);
        openAgentSheet();
        return;
      }

      awaitingConfirmation.value = false;

      Map<String, dynamic> extracted;
      final apiKey = geminiApiKey?.trim() ?? '';
      final fullText = conversation
          .where((m) => m.role == AiRole.user)
          .map((m) => m.text)
          .join('\n');

      try {
        extracted = apiKey.isNotEmpty
            ? await _service.callGeminiForJson(
          transcript: fullText,
          apiKey: apiKey,
          model: geminiModel,
        )
            : _service.parseBookingCommand(fullText);
      } catch (e) {
        debugPrint('AI parsing error; using local parser: $e');
        extracted = _service.parseBookingCommand(fullText);
      }

      _merge(extracted);
      final missing = _missingFields();
      generatedJson.value = Map<String, dynamic>.from(bookingData);

      if (missing.isNotEmpty) {
        final question = _questionForField(missing.first);
        statusText.value = question;
        conversation.add(
          AiChatMessage(role: AiRole.assistant, text: question),
        );
        await speak(question);
      } else {
        final summary = _confirmation();
        statusText.value = summary;
        conversation.add(
          AiChatMessage(role: AiRole.assistant, text: summary),
        );
        awaitingConfirmation.value = true;
        await speak(summary);
      }

      openAgentSheet();
    } catch (e, stack) {
      debugPrint('Booking conversation error: $e\n$stack');
      final reply = selectedLocale.value == 'bn_BD'
          ? 'দুঃখিত, আপনার কথা বুঝতে সমস্যা হয়েছে। আরেকবার বলবেন?'
          : 'Sorry, I could not understand that. Please say it once more.';
      statusText.value = reply;
      conversation.add(AiChatMessage(role: AiRole.assistant, text: reply));
      await speak(reply);
      openAgentSheet();
    } finally {
      isProcessing.value = false;
    }
  }

  void _merge(Map<String, dynamic> values) {
    for (final key in const [
      'ride_type',
      'pool_type',
      'vehicle_type',
      'pickup_location',
      'dropoff_location',
      'start_after_minutes',
      'scheduled_time_iso',
    ]) {
      final v = values[key];
      if (v != null && v.toString().trim().isNotEmpty) {
        bookingData[key] = v;
      }
    }
    if (values.containsKey('women_only')) {
      bookingData['women_only'] = values['women_only'] == true;
    }

    // Current-location hints (boolean; true wins over an empty string).
    if (values['pickup_use_current_location'] == true) {
      bookingData['pickup_use_current_location'] = true;
      bookingData['pickup_location'] = null;
    }
    if (values['dropoff_use_current_location'] == true) {
      bookingData['dropoff_use_current_location'] = true;
      bookingData['dropoff_location'] = null;
    }

    if (bookingData['ride_type'] == 'intercity') {
      bookingData['vehicle_type'] = 'car';
      bookingData['pool_type'] = null;
    } else if (bookingData['ride_type'] == 'ride_share') {
      bookingData['pool_type'] = null;
    }
    final p = _service.cleanLocationName(
      bookingData['pickup_location']?.toString(),
    );
    final d = _service.cleanLocationName(
      bookingData['dropoff_location']?.toString(),
    );
    if (p != null) bookingData['pickup_location'] = p;
    if (d != null) bookingData['dropoff_location'] = d;
  }

  List<String> _missingFields() {
    final m = <String>[];

    if (bookingData['ride_type'] == null) m.add('ride_type');

    final hasPickup = bookingData['pickup_location'] != null ||
        bookingData['pickup_use_current_location'] == true;
    if (!hasPickup) m.add('pickup_location');

    final hasDropoff = bookingData['dropoff_location'] != null ||
        bookingData['dropoff_use_current_location'] == true;
    if (!hasDropoff) m.add('dropoff_location');

    if (bookingData['ride_type'] != 'intercity' &&
        bookingData['vehicle_type'] == null) {
      m.add('vehicle_type');
    }
    if (bookingData['ride_type'] == 'carpooling' &&
        bookingData['pool_type'] == null) {
      m.add('pool_type');
    }
    return m;
  }

  // -------------------- PROMPTS --------------------

  String _questionForField(String field) {
    if (selectedLocale.value == 'bn_BD') {
      switch (field) {
        case 'ride_type':
          return 'আপনি কোন ধরনের রাইড চান—কারপুলিং, রাইড শেয়ার, নাকি ইন্টারসিটি?';
        case 'pickup_location':
          return 'আপনাকে কোথা থেকে পিকআপ করতে হবে?';
        case 'dropoff_location':
          return 'আপনি কোথায় যেতে চান? গন্তব্যের নাম বলুন।';
        case 'vehicle_type':
          return 'কোন যানবাহন চান—বাইক, সিএনজি, নাকি কার?';
        case 'pool_type':
          return 'কারপুলিংটি এক দিনের জন্য, নাকি পুরো মাসের জন্য?';
      }
    }
    switch (field) {
      case 'ride_type':
        return 'Which ride do you need: carpooling, ride share, or intercity?';
      case 'pickup_location':
        return 'Where should the driver pick you up?';
      case 'dropoff_location':
        return 'Where would you like to go?';
      case 'vehicle_type':
        return 'Which vehicle do you prefer: bike, CNG, or car?';
      case 'pool_type':
        return 'Is this carpool for a single day or a full month?';
      default:
        return 'Could you clarify that information?';
    }
  }

  String _confirmation() {
    final ride = bookingData['ride_type'];
    final pickup = bookingData['pickup_use_current_location'] == true
        ? (selectedLocale.value == 'bn_BD'
        ? 'আপনার বর্তমান অবস্থান'
        : 'your current location')
        : bookingData['pickup_location'];
    final dropoff = bookingData['dropoff_use_current_location'] == true
        ? (selectedLocale.value == 'bn_BD'
        ? 'আপনার বর্তমান অবস্থান'
        : 'your current location')
        : bookingData['dropoff_location'];
    final vehicle = bookingData['vehicle_type'];
    final pool = bookingData['pool_type'];

    if (selectedLocale.value == 'bn_BD') {
      final rideName = ride == 'carpooling'
          ? 'কারপুলিং'
          : ride == 'intercity'
          ? 'ইন্টারসিটি'
          : 'রাইড শেয়ার';
      return 'আপনার রাইড: $rideName। পিকআপ: $pickup। গন্তব্য: $dropoff। '
          '${ride == 'intercity' ? '' : 'যানবাহন: $vehicle।'}'
          '${ride == 'carpooling' ? 'কারপুল: ${pool == 'full_month' ? 'পুরো মাস' : 'এক দিন'}।' : ''}'
          ' তথ্যগুলো কি সঠিক? নিশ্চিত করতে হ্যাঁ বলুন, অথবা ভুল তথ্যটি বলুন।';
    }
    return 'Please confirm: $ride from $pickup to $dropoff'
        '${ride == 'intercity' ? '' : ' by $vehicle'}'
        '${ride == 'carpooling' ? ' ($pool)' : ''}. '
        'Is this correct? Say yes to confirm, or tell me what to change.';
  }

  // -------------------- SHEET / RESET --------------------

  void openAgentSheet({String? initialMessage}) {
    if (sheetOpen.value) return;
    if (_speechSessionActive) {
      _speechSessionActive = false;
      _speech.stop();
      isListening.value = false;
      _stopPulse();
    }
    sheetOpen.value = true;
    _showSheet(initialMessage: initialMessage).whenComplete(() {
      sheetOpen.value = false;
    });
  }

  Future<void> _showSheet({String? initialMessage}) async {
    final launcher = Get.find<AiSheetLauncher>(tag: tag);
    await launcher.launch(this, initialMessage: initialMessage);
  }

  void resetConversation() {
    if (_speechSessionActive) {
      _speechSessionActive = false;
      _speech.stop();
      isListening.value = false;
      _stopPulse();
    }
    conversation.clear();
    bookingData.clear();
    generatedJson.value = null;
    awaitingConfirmation.value = false;
    bookingConfirmed.value = false;
    liveTranscript.value = '';
    statusText.value = 'Drag or tap to speak (BN / EN)';
  }

  String prettyJson() => generatedJson.value == null
      ? ''
      : const JsonEncoder.withIndent('  ').convert(generatedJson.value);
}