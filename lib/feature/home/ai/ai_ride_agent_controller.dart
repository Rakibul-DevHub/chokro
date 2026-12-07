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

  // When set, the *next* utterance is applied directly to this field
  // instead of being re-extracted from the whole conversation. This is
  // what makes corrections deterministic.
  String? _pendingField;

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
    // Submit exactly once after the recognizer has finished, not on every
    // partial result or repeated done/notListening callback.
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
      // ---------- A. Correction while awaiting confirmation ----------
      if (awaitingConfirmation.value) {
        final intent = _service.interpretConfirmation(input);

        if (intent == ConfirmIntent.yes) {
          _finalizeBooking();
          return;
        }

        if (intent == ConfirmIntent.no) {
          awaitingConfirmation.value = false;
          _pendingField = _detectTargetField(input);
          if (_pendingField != null) {
            _askForField(_pendingField!);
          } else {
            _askWhichFieldToChange();
          }
          openAgentSheet();
          return;
        }

        // Unknown reply while awaiting confirmation → treat as a correction
        // attempt. The user is probably naming the field or its new value.
        awaitingConfirmation.value = false;
        _pendingField = _detectTargetField(input);
        if (_pendingField == null) {
          _askWhichFieldToChange();
          openAgentSheet();
          return;
        }
        await _applyDirectCorrection(input, _pendingField!);
        return;
      }

      // ---------- B. Direct correction to a pending field ----------
      if (_pendingField != null) {
        await _applyDirectCorrection(input, _pendingField!);
        return;
      }

      // ---------- C. Regular extraction ----------
      await _runExtraction(input);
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

  // -------------------- HELPERS --------------------

  /// True if [value] looks like a "current location" phrase instead of a
  /// real place name. Used as a safety net for cases where Gemini (or the
  /// local parser) leaves the phrase in the location string rather than
  /// setting the boolean flag.
  bool _looksLikeCurrentLocation(String? value) {
    if (value == null) return false;
    final v = value.trim().toLowerCase();
    if (v.isEmpty) return false;
    const needles = <String>[
      'current location', 'my location', 'my current location',
      'my place', 'my position', 'current position',
      'where i am', 'right here', 'this place', 'this location',
      'আমার লোকেশন', 'আমার লোকেশান', 'আমার অবস্থান', 'আমার বর্তমান',
      'বর্তমান লোকেশন', 'বর্তমান লোকেশান', 'বর্তমান অবস্থান',
      'এখন যেখানে আছি', 'আমি যেখানে আছি', 'আমি এখন যেখানে',
      'এই জায়গা', 'এই জায়গায়', 'এখান থেকে', 'এখানে',
      'amar location', 'amar lokation', 'amar lokashon',
      'amar obosthan', 'amar bortoman', 'bortoman location',
      'ekhane', 'ekhan theke', 'ei jayga', 'ami je khane',
      'ami ekhon je khane', 'ami ekhon je khane achi',
    ];
    return needles.any(v.contains);
  }

  /// Runs the normal "extract everything, then ask for missing fields" path.
  Future<void> _runExtraction(String input) async {
    Map<String, dynamic> extracted;
    final apiKey = geminiApiKey?.trim() ?? '';

    // Build context from the last few user utterances plus the accumulated
    // booking data, so Gemini can't resurrect a value from an old turn
    // that the user has since corrected.
    final latestHistory = <String>[
      for (final m in conversation.where((m) => m.role == AiRole.user))
        m.text,
    ];
    final contextTail = latestHistory.length <= 3
        ? latestHistory
        : latestHistory.sublist(latestHistory.length - 3);
    final extractionInput = contextTail.join('\n');

    try {
      extracted = apiKey.isNotEmpty
          ? await _service.callGeminiForJson(
        transcript: extractionInput,
        apiKey: apiKey,
        model: geminiModel,
      )
          : _service.parseBookingCommand(extractionInput);
    } catch (e) {
      debugPrint('AI parsing error; using local parser: $e');
      extracted = _service.parseBookingCommand(extractionInput);
    }

    _merge(extracted);
    await _advanceAfterExtraction();
  }

  /// Applies the next utterance *only* to `_pendingField`, then continues.
  Future<void> _applyDirectCorrection(String input, String field) async {
    final cleaned = _service.cleanLocationName(input);
    final rejectIntent = _service.interpretConfirmation(input);

    switch (field) {
      case 'pickup_location':
        if (rejectIntent == ConfirmIntent.no) {
          _askForField(field);
          openAgentSheet();
          return;
        }
        if (_looksLikeCurrentLocation(input) ||
            _looksLikeCurrentLocation(cleaned)) {
          bookingData['pickup_use_current_location'] = true;
          bookingData['pickup_location'] = null;
        } else if (cleaned != null && cleaned.isNotEmpty) {
          bookingData['pickup_location'] = cleaned;
          bookingData['pickup_use_current_location'] = false;
        }
        break;

      case 'dropoff_location':
        if (rejectIntent == ConfirmIntent.no) {
          _askForField(field);
          openAgentSheet();
          return;
        }
        if (_looksLikeCurrentLocation(input) ||
            _looksLikeCurrentLocation(cleaned)) {
          bookingData['dropoff_use_current_location'] = true;
          bookingData['dropoff_location'] = null;
        } else if (cleaned != null && cleaned.isNotEmpty) {
          bookingData['dropoff_location'] = cleaned;
          bookingData['dropoff_use_current_location'] = false;
        }
        break;

      case 'vehicle_type':
        final v = _service.parseBookingCommand(input)['vehicle_type'];
        if (v != null) bookingData['vehicle_type'] = v;
        break;

      case 'pool_type':
        final p = _service.parseBookingCommand(input)['pool_type'];
        if (p != null) bookingData['pool_type'] = p;
        break;

      case 'ride_type':
        final r = _service.parseBookingCommand(input)['ride_type'];
        if (r != null) {
          bookingData['ride_type'] = r;
          if (r == 'intercity') {
            bookingData['vehicle_type'] = 'car';
            bookingData['pool_type'] = null;
          } else if (r == 'ride_share') {
            bookingData['pool_type'] = null;
          }
        }
        break;
    }

    _pendingField = null;
    await _advanceAfterExtraction();
  }

  /// After every accepted utterance, ask for the next missing field (in a
  /// stable priority order) or show the confirmation summary.
  Future<void> _advanceAfterExtraction() async {
    final missing = _orderedMissingFields();
    generatedJson.value = Map<String, dynamic>.from(bookingData);

    if (missing.isNotEmpty) {
      final next = missing.first;
      _pendingField = next;
      _askForField(next);
      openAgentSheet();
      return;
    }

    // Nothing missing → confirmation summary.
    _pendingField = null;
    final summary = _confirmation();
    statusText.value = summary;
    conversation.add(AiChatMessage(role: AiRole.assistant, text: summary));
    awaitingConfirmation.value = true;
    await speak(summary);
    openAgentSheet();
  }

  /// Missing fields in a fixed order so the bot always asks for pickup
  /// before dropoff, dropoff before vehicle, etc.
  List<String> _orderedMissingFields() {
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

  void _askForField(String field) {
    final q = _questionForField(field);
    statusText.value = q;
    conversation.add(AiChatMessage(role: AiRole.assistant, text: q));
    speak(q);
  }

  void _askWhichFieldToChange() {
    final reply = selectedLocale.value == 'bn_BD'
        ? 'কোন তথ্যটি পরিবর্তন করতে চান? পিকআপ, গন্তব্য, যানবাহন, না রাইডের ধরন?'
        : 'Which field would you like to change: pickup, dropoff, vehicle, or ride type?';
    statusText.value = reply;
    conversation.add(AiChatMessage(role: AiRole.assistant, text: reply));
    speak(reply);
  }

  /// Looks for a field name in the user's correction. Returns null if none.
  String? _detectTargetField(String input) {
    final l = input.toLowerCase();

    bool has(List<String> words) => words.any(l.contains);

    if (has(const [
      'pickup',
      'pick up',
      'pick-up',
      'পিকআপ',
      'উঠা',
      'তোলা',
      'থেকে',
    ])) {
      return 'pickup_location';
    }
    if (has(const [
      'dropoff',
      'drop off',
      'drop-off',
      'drop',
      'destination',
      'গন্তব্য',
      'নামা',
      'নামব',
    ])) {
      return 'dropoff_location';
    }
    if (has(const [
      'vehicle',
      'যানবাহন',
      'গাড়ি',
      'বাইক',
      'সিএনজি',
      'কার',
      'bike',
      'cng',
      'car',
    ])) {
      return 'vehicle_type';
    }
    if (has(const [
      'ride type',
      'carpool',
      'intercity',
      'share',
      'রাইডের ধরন',
      'কারপুল',
      'ইন্টারসিটি',
    ])) {
      return 'ride_type';
    }
    if (has(const [
      'pool',
      'single day',
      'full month',
      'দৈনিক',
      'মাসিক',
    ])) {
      return 'pool_type';
    }
    return null;
  }

  void _finalizeBooking() {
    awaitingConfirmation.value = false;
    _pendingField = null;
    bookingConfirmed.value = true;
    final result = Map<String, dynamic>.from(bookingData);
    result['intent'] = 'book_ride';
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
    speak(reply);
    openAgentSheet();
  }

  void _merge(Map<String, dynamic> values) {
    // Safety net: if Gemini left "current location" in a location string
    // instead of setting the flag, promote it now.
    if (_looksLikeCurrentLocation(values['pickup_location']?.toString())) {
      values['pickup_use_current_location'] = true;
      values['pickup_location'] = null;
    }
    if (_looksLikeCurrentLocation(values['dropoff_location']?.toString())) {
      values['dropoff_use_current_location'] = true;
      values['dropoff_location'] = null;
    }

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
    _pendingField = null;
    liveTranscript.value = '';
    statusText.value = 'Drag or tap to speak (BN / EN)';
  }

  String prettyJson() => generatedJson.value == null
      ? ''
      : const JsonEncoder.withIndent('  ').convert(generatedJson.value);
}