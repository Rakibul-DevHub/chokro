/**

import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:get/get.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../controller/location_controller.dart';
import 'ai_ride_agent_service.dart';

typedef JsonMap = Map<String, dynamic>;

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
  final void Function(JsonMap)? onBookingJsonReady;
  final String geminiModel;

  // DI
  final AiRideAgentService _service = const AiRideAgentService();
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();

  // -------------------- OBSERVABLE STATE --------------------

  final RxList<AiChatMessage> conversation = <AiChatMessage>[].obs;
  final RxMap<String, dynamic> bookingData = <String, dynamic>{}.obs;
  final Rxn<JsonMap> generatedJson = Rxn<JsonMap>();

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

  final Rx<Offset> position = const Offset(280, 380).obs;
  final RxList<stt.LocaleName> availableLocales = <stt.LocaleName>[].obs;

  bool _speechSessionActive = false;
  int _listenSession = 0;
  int _finalizedListenSession = -1;

  String? _pendingField;
  bool _awaitingFieldSelection = false;

  // -------------------- LIFECYCLE --------------------

  @override
  void onInit() {
    super.onInit();
    _initDefaultButtonPosition();
    _configureTts();
    initSpeech();
  }

  @override
  void onClose() {
    _speech.stop();
    _tts.stop();
    super.onClose();
  }

  void _initDefaultButtonPosition() {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final logicalSize = view.physicalSize / view.devicePixelRatio;
    final dx = (logicalSize.width - 76).clamp(16.0, (logicalSize.width - 76).clamp(16.0, double.infinity));
    final dy = (logicalSize.height - 190).clamp(80.0, (logicalSize.height - 190).clamp(80.0, double.infinity));
    position.value = Offset(dx, dy);
  }

  void updateButtonPosition(Offset nextPos, Size screenSize, {double buttonSize = 60}) {
    final maxX = (screenSize.width - buttonSize - 12).clamp(12.0, double.infinity);
    final maxY = (screenSize.height - buttonSize - 130).clamp(72.0, double.infinity);
    position.value = Offset(
      nextPos.dx.clamp(12.0, maxX),
      nextPos.dy.clamp(72.0, maxY),
    );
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

  // -------------------- NUMBER NORMALIZATION --------------------

  String _normalizeAllNumbers(String input) {
    var out = _service.normalizeBanglaNumbers(input);

    const numberWords = <String, String>{
      'শূন্য': '0',
      'জিরো': '0',
      'এক': '1',
      'একা': '1',
      'দুই': '2',
      'দু': '2',
      'তিন': '3',
      'চার': '4',
      'পাঁচ': '5',
      'পাচ': '5',
      'ছয়': '6',
      'ছয়': '6',
      'সাত': '7',
      'আট': '8',
      'নয়': '9',
      'নয়': '9',
      'দশ': '10',
      'এগারো': '11',
      'এগার': '11',
      'বারো': '12',
      'বার': '12',
      'তেরো': '13',
      'তের': '13',
      'চৌদ্দ': '14',
      'পনেরো': '15',
      'পনের': '15',
      'ষোল': '16',
      'ষোলো': '16',
      'সতেরো': '17',
      'সতের': '17',
      'আঠারো': '18',
      'আঠার': '18',
      'উনিশ': '19',
      'বিশ': '20',
      'ইকুশ': '21',
      'একুশ': '21',
      'বাইশ': '22',
      'তেইশ': '23',
      'চব্বিশ': '24',
      'পঁচিশ': '25',
      'পচিশ': '25',
      'ছাব্বিশ': '26',
      'সাতাশ': '27',
      'আঠাশ': '28',
      'ঊনত্রিশ': '29',
      'উনত্রিশ': '29',
      'ত্রিশ': '30',
      'চল্লিশ': '40',
      'পঞ্চাশ': '50',
      'ষাট': '60',
    };

    final entries = numberWords.entries.toList()
      ..sort((a, b) => b.key.length.compareTo(a.key.length));

    for (final e in entries) {
      out = out.replaceAll(e.key, ' ${e.value} ');
    }

    out = out.replaceAll(RegExp(r'\s+'), ' ').trim();
    return out;
  }

  // -------------------- BOOKING PIPELINE --------------------

  Future<void> buildBookingJsonFromText(String transcript) async {
    final rawInput = transcript.trim();
    if (isProcessing.value || rawInput.isEmpty) return;

    final input = _normalizeAllNumbers(rawInput);

    isProcessing.value = true;
    statusText.value = 'Understanding your answer...';
    conversation.add(AiChatMessage(role: AiRole.user, text: input));

    liveTranscript.value = '';

    try {
      if (awaitingConfirmation.value) {
        final intent = _service.interpretConfirmation(input);

        if (intent == ConfirmIntent.yes) {
          final hasVerifiedCoords = bookingData['pickup_lat'] != null &&
              bookingData['pickup_lng'] != null &&
              bookingData['dropoff_lat'] != null &&
              bookingData['dropoff_lng'] != null;

          if (!hasVerifiedCoords) {
            awaitingConfirmation.value = false;
            await _advanceAfterExtraction();
            return;
          }

          _finalizeBooking();
          return;
        }

        awaitingConfirmation.value = false;

        if (intent == ConfirmIntent.no) {
          final targetField = _detectTargetField(input);
          if (targetField != null) {
            _pendingField = targetField;
            _awaitingFieldSelection = false;
            _resetLocationVerificationIfNeeded(targetField);
            _askForField(targetField);
          } else {
            _pendingField = null;
            _awaitingFieldSelection = true;
            _askWhichFieldToChange();
          }
          openAgentSheet();
          return;
        }

        final targetField = _detectTargetField(input);
        if (targetField != null && _isOnlyFieldKeyword(input, targetField)) {
          _pendingField = targetField;
          _awaitingFieldSelection = false;
          _resetLocationVerificationIfNeeded(targetField);
          _askForField(targetField);
          openAgentSheet();
          return;
        }

        if (targetField != null) {
          _awaitingFieldSelection = false;
          await _applyDirectCorrection(input, targetField);
          return;
        }

        _pendingField = null;
        _awaitingFieldSelection = true;
        _askWhichFieldToChange();
        openAgentSheet();
        return;
      }

      if (_awaitingFieldSelection) {
        final targetField = _detectTargetField(input);
        if (targetField != null) {
          _awaitingFieldSelection = false;
          if (_isOnlyFieldKeyword(input, targetField)) {
            _pendingField = targetField;
            _resetLocationVerificationIfNeeded(targetField);
            _askForField(targetField);
            openAgentSheet();
            return;
          }
          await _applyDirectCorrection(input, targetField);
          return;
        }

        _askWhichFieldToChange();
        openAgentSheet();
        return;
      }

      if (_pendingField != null) {
        final field = _pendingField!;
        _awaitingFieldSelection = false;
        await _applyDirectCorrection(input, field);
        return;
      }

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

  bool _isOnlyFieldKeyword(String input, String field) {
    final cleaned = input
        .toLowerCase()
        .replaceAll(RegExp(r'[^\u0980-\u09FFa-z0-9\s]'), ' ')
        .trim();
    final words =
    cleaned.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty || words.length > 3) return false;

    const fieldWords = <String, Set<String>>{
      'pickup_location': {
        'pickup', 'pick', 'up', 'পিকআপ', 'উঠা', 'তোলা',
      },
      'dropoff_location': {
        'dropoff', 'drop', 'off', 'destination', 'গন্তব্য', 'নামা', 'নামব',
      },
      'vehicle_type': {
        'vehicle', 'যানবাহন', 'গাড়ি', 'বাইক', 'সিএনজি', 'কার', 'bike', 'cng', 'car',
      },
      'ride_type': {
        'ride', 'type', 'রাইডের', 'ধরন', 'রাইড',
      },
      'women_only': {
        'women', 'woman', 'female', 'ladies', 'ওমেন', 'মহিলা', 'নারী', 'লেডিস',
      },
      'pool_type': {
        'pool', 'পুল', 'পুলিং', 'সময়কাল',
      },
      'schedule_time': {
        'time', 'সময়', 'সময়', 'কয়টায়', 'কয়টায়',
      },
      'excluded_days': {
        'day', 'days', 'বার', 'দিন', 'ছুটি', 'বাদ',
      },
    };

    final allowed = fieldWords[field] ?? const <String>{};
    return words.every(allowed.contains);
  }

  bool? _parseWomenModeDirect(String input) {
    final l = input.toLowerCase().trim();
    final intent = _service.interpretConfirmation(input);
    if (intent == ConfirmIntent.no ||
        l.contains('যাব না') ||
        l.contains('যাবো না') ||
        l == 'না' ||
        l.startsWith('না ') ||
        l == 'no' ||
        l.contains('normal')) {
      return false;
    }
    if (intent == ConfirmIntent.yes ||
        l.contains('women mode') ||
        l.contains('women') ||
        l.contains('female') ||
        l.contains('ladies') ||
        l.contains('মহিলা') ||
        l.contains('নারী') ||
        l.contains('ওমেন') ||
        l.contains('যাব') ||
        l.contains('যাবো') ||
        l == 'হ্যাঁ' ||
        l == 'হ্যা' ||
        l == 'yes') {
      return true;
    }
    return null;
  }

  String? _parsePoolTypeDirect(String input) {
    final l = _normalizeAllNumbers(input).toLowerCase().trim();
    if (l.contains('full month') ||
        l.contains('full_month') ||
        l.contains('monthly') ||
        l.contains('পুরো মাস') ||
        l.contains('1 মাস') ||
        l.contains('মাসিক') ||
        l.contains('মাসের জন্য')) {
      return 'full_month';
    }
    if (l.contains('single day') ||
        l.contains('single_day') ||
        l.contains('one day') ||
        l.contains('daily') ||
        l.contains('1 দিন') ||
        l.contains('1দিনের') ||
        l.contains('দিনের জন্য')) {
      return 'single_day';
    }
    return _service.parseBookingCommand(l)['pool_type']?.toString();
  }

  String? _parseTimeInput(String input) {
    final normalized = _normalizeAllNumbers(input).trim();
    if (normalized.isEmpty) return null;
    return normalized;
  }

  List<String> _parseExcludedDays(String input) {
    final l = _normalizeAllNumbers(input).toLowerCase().trim();

    const noExcludePhrases = <String>[
      'না',
      'কোনো বার না',
      'কোন বার না',
      'কোনো দিন না',
      'কোন দিন না',
      'কোনো বার বাদ না',
      'কোন বার বাদ না',
      'কোনো দিন বাদ না',
      'কোন দিন বাদ না',
      'বাদ দেব না',
      'বাদ দিব না',
      'কিছু না',
      'সব দিন',
      'সব বার',
      'সবদিন',
      'সববার',
      'সব দিনই',
      'সব দিন চলবে',
      'সব দিন যাব',
      'no',
      'none',
      'nothing',
      'no day',
      'no days',
      'all days',
    ];

    if (noExcludePhrases.any((phrase) => l == phrase || l.contains(phrase))) {
      return const <String>[];
    }

    final found = <String>[];
    void addDay(String bnName, List<String> keys) {
      if (keys.any(l.contains) && !found.contains(bnName)) {
        found.add(bnName);
      }
    }

    addDay('শনিবার', ['শনিবার', 'শনি', 'saturday', 'sat']);
    addDay('রবিবার', ['রবিবার', 'রবি', 'sunday', 'sun']);
    addDay('সোমবার', ['সোমবার', 'সোম', 'monday', 'mon']);
    addDay('মঙ্গলবার', ['মঙ্গলবার', 'মঙ্গল', 'tuesday', 'tue']);
    addDay('বুধবার', ['বুধবার', 'বুধ', 'wednesday', 'wed']);
    addDay('বৃহস্পতিবার', ['বৃহস্পতিবার', 'বৃহস্পতি', 'thursday', 'thu']);
    addDay('শুক্রবার', ['শুক্রবার', 'শুক্র', 'friday', 'fri']);

    if (found.isNotEmpty) return found;
    return <String>[input.trim()];
  }

  void _resetLocationVerificationIfNeeded(String field) {
    if (field == 'pickup_location') {
      bookingData['pickup_lat'] = null;
      bookingData['pickup_lng'] = null;
      bookingData['pickup_verified_address'] = null;
      bookingData.remove('pickup_location_query');
    } else if (field == 'dropoff_location') {
      bookingData['dropoff_lat'] = null;
      bookingData['dropoff_lng'] = null;
      bookingData['dropoff_verified_address'] = null;
      bookingData.remove('dropoff_location_query');
    }
  }

  bool _looksLikeCurrentLocation(String? value) {
    if (value == null) return false;
    final v = _normalizeAllNumbers(value).trim().toLowerCase();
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

  Future<void> _runExtraction(String input) async {
    JsonMap extracted;
    final apiKey = geminiApiKey?.trim() ?? '';

    final latestHistory = <String>[
      for (final m in conversation.where((m) => m.role == AiRole.user))
        _normalizeAllNumbers(m.text),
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

  Future<void> _applyDirectCorrection(String input, String field) async {
    final normalized = _normalizeAllNumbers(input);
    final cleaned = _service.cleanLocationName(normalized);
    final rejectIntent = _service.interpretConfirmation(normalized);

    switch (field) {
      case 'pickup_location':
        if (rejectIntent == ConfirmIntent.no) {
          _pendingField = field;
          _resetLocationVerificationIfNeeded(field);
          _askForField(field);
          openAgentSheet();
          return;
        }
        _resetLocationVerificationIfNeeded(field);
        if (_looksLikeCurrentLocation(normalized) ||
            _looksLikeCurrentLocation(cleaned)) {
          bookingData['pickup_use_current_location'] = true;
          bookingData['pickup_location'] = null;
        } else if (cleaned != null && cleaned.isNotEmpty) {
          bookingData['pickup_location'] = cleaned;
          bookingData['pickup_use_current_location'] = false;
        } else {
          _pendingField = field;
          _askForField(field);
          openAgentSheet();
          return;
        }
        break;

      case 'dropoff_location':
        if (rejectIntent == ConfirmIntent.no) {
          _pendingField = field;
          _resetLocationVerificationIfNeeded(field);
          _askForField(field);
          openAgentSheet();
          return;
        }
        _resetLocationVerificationIfNeeded(field);
        if (_looksLikeCurrentLocation(normalized) ||
            _looksLikeCurrentLocation(cleaned)) {
          bookingData['dropoff_use_current_location'] = true;
          bookingData['dropoff_location'] = null;
        } else if (cleaned != null && cleaned.isNotEmpty) {
          bookingData['dropoff_location'] = cleaned;
          bookingData['dropoff_use_current_location'] = false;
        } else {
          _pendingField = field;
          _askForField(field);
          openAgentSheet();
          return;
        }
        break;

      case 'vehicle_type':
        final v = _service.parseBookingCommand(normalized)['vehicle_type'];
        if (v != null) {
          bookingData['vehicle_type'] = v;
        } else {
          _pendingField = field;
          _askForField(field);
          openAgentSheet();
          return;
        }
        break;

      case 'women_only':
        final w = _parseWomenModeDirect(normalized);
        if (w != null) {
          bookingData['women_only'] = w;
        } else {
          _pendingField = field;
          _askForField(field);
          openAgentSheet();
          return;
        }
        break;

      case 'pool_type':
        final p = _parsePoolTypeDirect(normalized);
        if (p != null) {
          bookingData['pool_type'] = p;
          if (p != 'full_month') {
            bookingData.remove('excluded_days');
          }
        } else {
          _pendingField = field;
          _askForField(field);
          openAgentSheet();
          return;
        }
        break;

      case 'schedule_time':
        final t = _parseTimeInput(normalized);
        if (t != null) {
          bookingData['schedule_time'] = t;
        } else {
          _pendingField = field;
          _askForField(field);
          openAgentSheet();
          return;
        }
        break;

      case 'excluded_days':
        bookingData['excluded_days'] = _parseExcludedDays(normalized);
        break;

      case 'ride_type':
        final r = _service.parseBookingCommand(normalized)['ride_type'];
        if (r != null) {
          bookingData['ride_type'] = r;
          if (r == 'intercity') {
            bookingData['vehicle_type'] = 'car';
            bookingData['pool_type'] = null;
            bookingData.remove('women_only');
            bookingData.remove('schedule_time');
            bookingData.remove('excluded_days');
          } else if (r == 'ride_share') {
            bookingData['pool_type'] = null;
            bookingData.remove('women_only');
            bookingData.remove('schedule_time');
            bookingData.remove('excluded_days');
          }
        } else {
          _pendingField = field;
          _askForField(field);
          openAgentSheet();
          return;
        }
        break;
    }

    _pendingField = null;
    await _advanceAfterExtraction();
  }

  Future<void> _advanceAfterExtraction() async {
    final missing = _orderedMissingFields();
    generatedJson.value = JsonMap.from(bookingData);

    if (missing.isNotEmpty) {
      final next = missing.first;
      _pendingField = next;
      _awaitingFieldSelection = false;
      _askForField(next);
      openAgentSheet();
      return;
    }

    final verified = await _verifyLocationsOnMap();
    if (!verified) return;

    _pendingField = null;
    _awaitingFieldSelection = false;
    generatedJson.value = JsonMap.from(bookingData);
    final summary = _confirmation();
    statusText.value = summary;
    conversation.add(AiChatMessage(role: AiRole.assistant, text: summary));
    awaitingConfirmation.value = true;
    await speak(summary);
    openAgentSheet();
  }

  Future<bool> _verifyLocationsOnMap() async {
    final locCtrl = Get.isRegistered<LocationController>()
        ? Get.find<LocationController>()
        : Get.put(LocationController());

    final checkingMsg = selectedLocale.value == 'bn_BD'
        ? 'ম্যাপে লোকেশন যাচাই করা হচ্ছে...'
        : 'Checking locations on map...';
    statusText.value = checkingMsg;

    final pickupOk = await _verifySingleLocation(
      locCtrl: locCtrl,
      isPickup: true,
    );
    if (!pickupOk) {
      final badPickup = bookingData['pickup_location']?.toString() ?? '';
      bookingData['pickup_location'] = null;
      bookingData['pickup_lat'] = null;
      bookingData['pickup_lng'] = null;
      bookingData['pickup_verified_address'] = null;
      _pendingField = 'pickup_location';

      final msg = selectedLocale.value == 'bn_BD'
          ? (badPickup.isNotEmpty
          ? '"$badPickup" — এই পিকআপ লোকেশনটি ম্যাপে পাওয়া যায়নি। সঠিক বা কাছের কোনো জায়গার নাম বলুন।'
          : 'পিকআপ লোকেশনটি ম্যাপে পাওয়া যায়নি। সঠিক বা কাছের কোনো জায়গার নাম বলুন।')
          : (badPickup.isNotEmpty
          ? 'Could not find "$badPickup" on the map. Please say a valid pickup place or nearby landmark.'
          : 'Could not verify your pickup location on the map. Please say a valid place.');
      statusText.value = msg;
      conversation.add(AiChatMessage(role: AiRole.assistant, text: msg));
      await speak(msg);
      openAgentSheet();
      return false;
    }

    final dropoffOk = await _verifySingleLocation(
      locCtrl: locCtrl,
      isPickup: false,
    );
    if (!dropoffOk) {
      final badDropoff = bookingData['dropoff_location']?.toString() ?? '';
      bookingData['dropoff_location'] = null;
      bookingData['dropoff_lat'] = null;
      bookingData['dropoff_lng'] = null;
      bookingData['dropoff_verified_address'] = null;
      _pendingField = 'dropoff_location';

      final msg = selectedLocale.value == 'bn_BD'
          ? (badDropoff.isNotEmpty
          ? '"$badDropoff" — এই গন্তব্যটি ম্যাপে পাওয়া যায়নি। সঠিক গন্তব্যের নাম বলুন।'
          : 'গন্তব্যটি ম্যাপে পাওয়া যায়নি। সঠিক গন্তব্যের নাম বলুন।')
          : (badDropoff.isNotEmpty
          ? 'Could not find "$badDropoff" on the map. Please say a valid destination.'
          : 'Could not verify your destination on the map. Please say a valid place.');
      statusText.value = msg;
      conversation.add(AiChatMessage(role: AiRole.assistant, text: msg));
      await speak(msg);
      openAgentSheet();
      return false;
    }

    return true;
  }

  Future<bool> _verifySingleLocation({
    required LocationController locCtrl,
    required bool isPickup,
  }) async {
    final useCurrentKey =
    isPickup ? 'pickup_use_current_location' : 'dropoff_use_current_location';
    final nameKey = isPickup ? 'pickup_location' : 'dropoff_location';
    final latKey = isPickup ? 'pickup_lat' : 'dropoff_lat';
    final lngKey = isPickup ? 'pickup_lng' : 'dropoff_lng';
    final verifiedAddrKey =
    isPickup ? 'pickup_verified_address' : 'dropoff_verified_address';

    if (bookingData[useCurrentKey] == true) {
      final gps = await locCtrl.resolveCurrentGpsPlace();
      if (gps == null) return false;
      final lat = (gps['lat'] as num?)?.toDouble();
      final lng = (gps['lng'] as num?)?.toDouble();
      final addr = gps['display_name']?.toString().trim();
      if (lat == null || lng == null || addr == null || addr.isEmpty) {
        return false;
      }
      bookingData[nameKey] = addr;
      bookingData[verifiedAddrKey] = addr;
      bookingData[latKey] = lat;
      bookingData[lngKey] = lng;
      bookingData['${nameKey}_query'] = addr;
      return true;
    }

    final rawName = _normalizeAllNumbers(
      bookingData[nameKey]?.toString().trim() ?? '',
    );
    if (rawName.isEmpty) return false;

    if (bookingData['${nameKey}_query'] == rawName &&
        bookingData[latKey] != null &&
        bookingData[lngKey] != null) {
      return true;
    }

    final queries = _buildSearchQueries(rawName);
    var matches = const <JsonMap>[];

    for (final q in queries) {
      final res = await locCtrl.searchPlacesOnce(q);
      if (res.isNotEmpty) {
        matches = res;
        break;
      }
    }

    if (matches.isEmpty) return false;

    final bestMatch = _pickBestPlaceMatch(rawName, matches) ?? matches.first;
    final lat = double.tryParse(bestMatch['lat']?.toString() ?? '');
    final lng = double.tryParse(bestMatch['lon']?.toString() ?? '');
    if (lat == null || lng == null) return false;

    final displayName = bestMatch['display_name']?.toString().trim();
    bookingData['${nameKey}_query'] = rawName;
    bookingData[verifiedAddrKey] =
    (displayName != null && displayName.isNotEmpty) ? displayName : rawName;
    bookingData[latKey] = lat;
    bookingData[lngKey] = lng;
    return true;
  }

  List<String> _buildSearchQueries(String rawName) {
    final out = <String>[];
    void addQuery(String? q) {
      if (q == null) return;
      final trimmed = _normalizeAllNumbers(q).trim().replaceAll(RegExp(r'\s+'), ' ');
      if (trimmed.isNotEmpty && !out.contains(trimmed)) {
        out.add(trimmed);
      }
    }

    addQuery(rawName);

    final withoutFiller = rawName
        .replaceAll(
      RegExp(r'\b(নাম্বার|নম্বর|এলাকা|গোল চত্বর|মোড়|মোড়|সেক্টর|ব্লক)\b'),
      ' ',
    )
        .trim();
    addQuery(withoutFiller);

    final englishQuery = _banglaToEnglishPlaceQuery(rawName);
    addQuery(englishQuery);

    final englishWithoutFiller = _banglaToEnglishPlaceQuery(withoutFiller);
    addQuery(englishWithoutFiller);

    return out;
  }

  String _banglaToEnglishPlaceQuery(String input) {
    var text = _normalizeAllNumbers(input).trim();

    const placeMap = <String, String>{
      'মিরপুর': 'Mirpur',
      'উত্তরা': 'Uttara',
      'ধানমন্ডি': 'Dhanmondi',
      'গুলশান': 'Gulshan',
      'বনানী': 'Banani',
      'মহাখালী': 'Mohakhali',
      'ফার্মগেট': 'Farmgate',
      'মোহাম্মদপুর': 'Mohammadpur',
      'বাড্ডা': 'Badda',
      'রামপুরা': 'Rampura',
      'যাত্রাবাড়ী': 'Jatrabari',
      'যাত্রাবাড়ী': 'Jatrabari',
      'মতিঝিল': 'Motijheel',
      'শাহবাগ': 'Shahbagh',
      'নিউমার্কেট': 'New Market',
      'নিউ মার্কেট': 'New Market',
      'আজিমপুর': 'Azimpur',
      'লালবাগ': 'Lalbagh',
      'সদরঘাট': 'Sadarghat',
      'খিলগাঁও': 'Khilgaon',
      'মালিবাগ': 'Malibagh',
      'শান্তিনগর': 'Shantinagar',
      'কাকরাইল': 'Kakrail',
      'তেজগাঁও': 'Tejgaon',
      'ক্যান্টনমেন্ট': 'Cantonment',
      'এয়ারপোর্ট': 'Airport',
      'এয়ারপোর্ট': 'Airport',
      'সাভার': 'Savar',
      'গাজীপুর': 'Gazipur',
      'নারায়ণগঞ্জ': 'Narayanganj',
      'নয়াবাজার': 'Nayabazar',
      'কলাবাগান': 'Kalabagan',
      'শ্যামলী': 'Shyamoli',
      'কল্যাণপুর': 'Kallyanpur',
      'গাবতলী': 'Gabtoli',
      'আগারগাঁও': 'Agargaon',
      'কাজিপাড়া': 'Kazipara',
      'কাজিপাড়া': 'Kazipara',
      'শেওড়াপাড়া': 'Shewrapara',
      'শেওড়াপাড়া': 'Shewrapara',
      'পল্লবী': 'Pallabi',
      'রূপনগর': 'Rupnagar',
      'দক্ষিণখান': 'Dakshin Khan',
      'উত্তরখান': 'Uttar Khan',
      'খিলক্ষেত': 'Khilkhet',
      'বসুন্ধরা': 'Bashundhara',
      'কুড়িল': 'Kuril',
      'কুড়িল': 'Kuril',
      'সেক্টর': 'Sector',
      'ব্লক': 'Block',
      'রোড': 'Road',
      'ঢাকা': 'Dhaka',
      'চট্টগ্রাম': 'Chattogram',
      'সিলেট': 'Sylhet',
      'রাজশাহী': 'Rajshahi',
      'খুলনা': 'Khulna',
      'রংপুর': 'Rangpur',
      'বরিশাল': 'Barishal',
      'ময়মনসিংহ': 'Mymensingh',
      'ময়মনসিংহ': 'Mymensingh',
      'কুমিল্লা': 'Cumilla',
      'কক্সবাজার': 'Coxs Bazar',
      'জামালপুর': 'Jamalpur',
      'সরিষাবাড়ী': 'Sarishabari',
      'সরিষাবাড়ী': 'Sarishabari',
    };

    placeMap.forEach((bn, en) {
      text = text.replaceAll(bn, ' $en ');
    });

    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return text;
  }

  JsonMap? _pickBestPlaceMatch(String query, List<JsonMap> candidates) {
    if (candidates.isEmpty) return null;

    final expandedQuery = _banglaToEnglishPlaceQuery(query);
    final normalizedQuery =
    _normalizeAllNumbers(expandedQuery).toLowerCase().trim();
    final queryTokens = normalizedQuery
        .split(RegExp(r'[\s,]+'))
        .where((t) => t.isNotEmpty)
        .toList();
    final queryNumbers = RegExp(r'\d+')
        .allMatches(normalizedQuery)
        .map((m) => m.group(0)!)
        .toList();

    JsonMap? best;
    int bestScore = -999999;

    for (var i = 0; i < candidates.length; i++) {
      final item = candidates[i];
      final rawText = [
        item['name']?.toString() ?? '',
        item['display_name']?.toString() ?? '',
      ].join(' ');
      final hay = _normalizeAllNumbers(rawText).toLowerCase();

      var score = 0;

      if (normalizedQuery.isNotEmpty && hay.contains(normalizedQuery)) {
        score += 40;
      }

      for (final token in queryTokens) {
        if (hay.contains(token)) {
          score += 12;
        }
      }

      for (final numStr in queryNumbers) {
        final regex = RegExp('(^|[^0-9])$numStr([^0-9]|\$)');
        if (regex.hasMatch(hay)) {
          score += 50;
        } else {
          score -= 35;
        }
      }

      score -= i * 2;

      if (score > bestScore) {
        bestScore = score;
        best = item;
      }
    }

    return best;
  }

  List<String> _orderedMissingFields() {
    final m = <String>[];

    if (bookingData['ride_type'] == null) m.add('ride_type');

    if (bookingData['ride_type'] == 'carpooling' &&
        !bookingData.containsKey('women_only')) {
      m.add('women_only');
    }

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

    if (bookingData['ride_type'] == 'carpooling') {
      if (bookingData['pool_type'] == null) {
        m.add('pool_type');
      } else {
        final timeStr = bookingData['schedule_time']?.toString().trim() ?? '';
        if (timeStr.isEmpty) {
          m.add('schedule_time');
        }
        if (bookingData['pool_type'] == 'full_month' &&
            !bookingData.containsKey('excluded_days')) {
          m.add('excluded_days');
        }
      }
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
        ? 'কোন তথ্যটি পরিবর্তন করতে চান? পিকআপ, গন্তব্য, যানবাহন, ওমেন মোড, সময়, বার, না রাইডের ধরন?'
        : 'Which field would you like to change: pickup, dropoff, vehicle, women mode, time, days, or ride type?';
    statusText.value = reply;
    conversation.add(AiChatMessage(role: AiRole.assistant, text: reply));
    speak(reply);
  }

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
      'women mode',
      'women',
      'woman',
      'female',
      'ladies',
      'ওমেন',
      'মহিলা',
      'নারী',
      'লেডিস',
    ])) {
      return 'women_only';
    }
    if (has(const [
      'schedule_time',
      'time',
      'সময়',
      'সময়',
      'কয়টায়',
      'কয়টায়',
    ])) {
      return 'schedule_time';
    }
    if (has(const [
      'excluded_days',
      'days',
      'বার',
      'দিন',
      'ছুটি',
      'বাদ',
    ])) {
      return 'excluded_days';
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
    _awaitingFieldSelection = false;
    bookingConfirmed.value = true;
    final result = JsonMap.from(bookingData);
    result['intent'] = 'book_ride';
    result['auto_submit'] = true;
    result['raw_transcript'] = conversation
        .where((m) => m.role == AiRole.user)
        .map((m) => m.text)
        .join(' | ');
    generatedJson.value = result;
    statusText.value = 'Booking details confirmed';
    final reply = selectedLocale.value == 'bn_BD'
        ? 'ধন্যবাদ! আপনার ম্যাপ-যাচাইকৃত তথ্য বুকিং ফর্মে পাঠানো হয়েছে।'
        : 'Thank you! Your map-verified details have been sent to the booking form.';
    conversation.add(AiChatMessage(role: AiRole.assistant, text: reply));
    onBookingJsonReady?.call(result);
    speak(reply);
    openAgentSheet();
  }

  void _merge(JsonMap values) {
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
      'schedule_time',
      'start_after_minutes',
      'scheduled_time_iso',
    ]) {
      final v = values[key];
      if (v != null && v.toString().trim().isNotEmpty) {
        final normalizedV = _normalizeAllNumbers(v.toString().trim());
        final prev = bookingData[key]?.toString().trim();
        bookingData[key] = normalizedV;
        if (key == 'pickup_location' && prev != normalizedV) {
          _resetLocationVerificationIfNeeded('pickup_location');
        } else if (key == 'dropoff_location' && prev != normalizedV) {
          _resetLocationVerificationIfNeeded('dropoff_location');
        }
      }
    }

    if (values.containsKey('excluded_days') && values['excluded_days'] != null) {
      bookingData['excluded_days'] = values['excluded_days'];
    }

    if (_pendingField == 'women_only' && values['women_only'] != null) {
      bookingData['women_only'] = values['women_only'] == true;
    } else if (values['women_only'] == true) {
      bookingData['women_only'] = true;
    }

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
      bookingData.remove('women_only');
      bookingData.remove('schedule_time');
      bookingData.remove('excluded_days');
    } else if (bookingData['ride_type'] == 'ride_share') {
      bookingData['pool_type'] = null;
      bookingData.remove('women_only');
      bookingData.remove('schedule_time');
      bookingData.remove('excluded_days');
    } else if (bookingData['ride_type'] == 'carpooling' &&
        bookingData['pool_type'] != 'full_month') {
      bookingData.remove('excluded_days');
    }

    final p = _service.cleanLocationName(
      bookingData['pickup_location']?.toString(),
    );
    final d = _service.cleanLocationName(
      bookingData['dropoff_location']?.toString(),
    );
    if (p != null) bookingData['pickup_location'] = _normalizeAllNumbers(p);
    if (d != null) bookingData['dropoff_location'] = _normalizeAllNumbers(d);
  }

  // -------------------- PROMPTS --------------------

  String _questionForField(String field) {
    if (selectedLocale.value == 'bn_BD') {
      switch (field) {
        case 'ride_type':
          return 'আপনি কোন ধরনের রাইড চান—কারপুলিং, রাইড শেয়ার, নাকি ইন্টারসিটি?';
        case 'women_only':
          return 'আপনি কি ওমেন মোডে যেতে চান? হ্যাঁ বা না বলুন।';
        case 'pickup_location':
          return 'আপনাকে কোথা থেকে পিকআপ করতে হবে?';
        case 'dropoff_location':
          return 'আপনি কোথায় যেতে চান? নতুন গন্তব্যের নাম বলুন।';
        case 'vehicle_type':
          return 'কোন যানবাহন চান—বাইক, সিএনজি, নাকি কার?';
        case 'pool_type':
          return 'কারপুলিংটি এক দিনের জন্য, নাকি পুরো মাসের জন্য?';
        case 'schedule_time':
          return 'রাইডটি কোন সময়ে শুরু করতে চান? সময় বলুন।';
        case 'excluded_days':
          return 'পুরো মাসে সপ্তাহে কোন বার বা দিন বাদ দেবেন? না থাকলে "না" বলুন।';
      }
    }
    switch (field) {
      case 'ride_type':
        return 'Which ride do you need: carpooling, ride share, or intercity?';
      case 'women_only':
        return 'Would you like to go in Women Mode? Please say yes or no.';
      case 'pickup_location':
        return 'Where should the driver pick you up?';
      case 'dropoff_location':
        return 'Where would you like to go? Please say the new destination.';
      case 'vehicle_type':
        return 'Which vehicle do you prefer: bike, CNG, or car?';
      case 'pool_type':
        return 'Is this carpool for a single day or a full month?';
      case 'schedule_time':
        return 'What time would you like the ride to start?';
      case 'excluded_days':
        return 'Which days of the week should be excluded for the monthly pool? Say none if no day is excluded.';
      default:
        return 'Could you clarify that information?';
    }
  }

  String _confirmation() {
    final ride = bookingData['ride_type'];
    final pickup = (bookingData['pickup_verified_address'] ??
        bookingData['pickup_location'] ??
        (selectedLocale.value == 'bn_BD'
            ? 'আপনার বর্তমান অবস্থান'
            : 'your current location'))
        .toString();
    final dropoff = (bookingData['dropoff_verified_address'] ??
        bookingData['dropoff_location'] ??
        (selectedLocale.value == 'bn_BD'
            ? 'আপনার বর্তমান অবস্থান'
            : 'your current location'))
        .toString();
    final vehicle = bookingData['vehicle_type'];
    final womenOnly = bookingData['women_only'] == true;
    final pool = bookingData['pool_type'];
    final timeStr = bookingData['schedule_time']?.toString() ?? '';
    final excludedList = (bookingData['excluded_days'] is List)
        ? List<String>.from(bookingData['excluded_days'] as List)
        : const <String>[];

    if (selectedLocale.value == 'bn_BD') {
      final rideName = ride == 'carpooling'
          ? 'কারপুলিং'
          : ride == 'intercity'
          ? 'ইন্টারসিটি'
          : 'রাইড শেয়ার';
      final poolPart = ride == 'carpooling'
          ? 'ওমেন মোড: ${womenOnly ? 'হ্যাঁ' : 'না'}। '
          'কারপুল: ${pool == 'full_month' ? 'পুরো মাস' : 'এক দিন'}।'
          '${timeStr.isNotEmpty ? ' সময়: $timeStr।' : ''}'
          '${pool == 'full_month' ? ' বাদ দেওয়া বার: ${excludedList.isEmpty ? 'নেই' : excludedList.join(', ')}।' : ''}'
          : '';
      return 'আপনার রাইড: $rideName। পিকআপ: $pickup। গন্তব্য: $dropoff। '
          '${ride == 'intercity' ? '' : 'যানবাহন: $vehicle।'}'
          '$poolPart'
          ' তথ্যগুলো কি সঠিক? নিশ্চিত করতে হ্যাঁ বলুন, অথবা ভুল তথ্যটি বলুন।';
    }
    final poolEn = ride == 'carpooling'
        ? ' (women mode: ${womenOnly ? 'yes' : 'no'}, $pool${timeStr.isNotEmpty ? ', time: $timeStr' : ''}${pool == 'full_month' ? ', excluded: ${excludedList.isEmpty ? 'none' : excludedList.join(', ')}' : ''})'
        : '';
    return 'Please confirm: $ride from $pickup to $dropoff'
        '${ride == 'intercity' ? '' : ' by $vehicle'}'
        '$poolEn. '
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
    _awaitingFieldSelection = false;
    liveTranscript.value = '';
    statusText.value = 'Drag or tap to speak (BN / EN)';
    _initDefaultButtonPosition();
  }

  String prettyJson() => generatedJson.value == null
      ? ''
      : const JsonEncoder.withIndent('  ').convert(generatedJson.value);
}*/




import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:get/get.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../controller/location_controller.dart';
import 'ai_ride_agent_service.dart';

typedef JsonMap = Map<String, dynamic>;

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
  final void Function(JsonMap)? onBookingJsonReady;
  final String geminiModel;

  // DI
  final AiRideAgentService _service = const AiRideAgentService();
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();

  // -------------------- OBSERVABLE STATE --------------------

  final RxList<AiChatMessage> conversation = <AiChatMessage>[].obs;
  final RxMap<String, dynamic> bookingData = <String, dynamic>{}.obs;
  final Rxn<JsonMap> generatedJson = Rxn<JsonMap>();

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

  final Rx<Offset> position = const Offset(280, 380).obs;
  final RxList<stt.LocaleName> availableLocales = <stt.LocaleName>[].obs;

  bool _speechSessionActive = false;
  int _listenSession = 0;
  int _finalizedListenSession = -1;

  String? _pendingField;
  bool _awaitingFieldSelection = false;

  // -------------------- LIFECYCLE --------------------

  @override
  void onInit() {
    super.onInit();
    _initDefaultButtonPosition();
    _configureTts();
    initSpeech();
  }

  @override
  void onClose() {
    _speech.stop();
    _tts.stop();
    super.onClose();
  }

  void _initDefaultButtonPosition() {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final logicalSize = view.physicalSize / view.devicePixelRatio;
    final dx = (logicalSize.width - 76).clamp(16.0, (logicalSize.width - 76).clamp(16.0, double.infinity));
    final dy = (logicalSize.height - 190).clamp(80.0, (logicalSize.height - 190).clamp(80.0, double.infinity));
    position.value = Offset(dx, dy);
  }

  void updateButtonPosition(Offset nextPos, Size screenSize, {double buttonSize = 60}) {
    final maxX = (screenSize.width - buttonSize - 12).clamp(12.0, double.infinity);
    final maxY = (screenSize.height - buttonSize - 130).clamp(72.0, double.infinity);
    position.value = Offset(
      nextPos.dx.clamp(12.0, maxX),
      nextPos.dy.clamp(72.0, maxY),
    );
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

  // -------------------- NUMBER NORMALIZATION --------------------

  String _normalizeAllNumbers(String input) {
    var out = _service.normalizeBanglaNumbers(input);

    const numberWords = <String, String>{
      'শূন্য': '0',
      'জিরো': '0',
      'এক': '1',
      'একা': '1',
      'দুই': '2',
      'দু': '2',
      'তিন': '3',
      'চার': '4',
      'পাঁচ': '5',
      'পাচ': '5',
      'ছয়': '6',
      'ছয়': '6',
      'সাত': '7',
      'আট': '8',
      'নয়': '9',
      'নয়': '9',
      'দশ': '10',
      'এগারো': '11',
      'এগার': '11',
      'বারো': '12',
      'বার': '12',
      'তেরো': '13',
      'তের': '13',
      'চৌদ্দ': '14',
      'পনেরো': '15',
      'পনের': '15',
      'ষোল': '16',
      'ষোলো': '16',
      'সতেরো': '17',
      'সতের': '17',
      'আঠারো': '18',
      'আঠার': '18',
      'উনিশ': '19',
      'বিশ': '20',
      'ইকুশ': '21',
      'একুশ': '21',
      'বাইশ': '22',
      'তেইশ': '23',
      'চব্বিশ': '24',
      'পঁচিশ': '25',
      'পচিশ': '25',
      'ছাব্বিশ': '26',
      'সাতাশ': '27',
      'আঠাশ': '28',
      'ঊনত্রিশ': '29',
      'উনত্রিশ': '29',
      'ত্রিশ': '30',
      'চল্লিশ': '40',
      'পঞ্চাশ': '50',
      'ষাট': '60',
    };

    final entries = numberWords.entries.toList()
      ..sort((a, b) => b.key.length.compareTo(a.key.length));

    for (final e in entries) {
      out = out.replaceAll(e.key, ' ${e.value} ');
    }

    out = out.replaceAll(RegExp(r'\s+'), ' ').trim();
    return out;
  }

  // -------------------- BOOKING PIPELINE --------------------

  Future<void> buildBookingJsonFromText(String transcript) async {
    final rawInput = transcript.trim();
    if (isProcessing.value || rawInput.isEmpty) return;

    final input = _normalizeAllNumbers(rawInput);

    isProcessing.value = true;
    statusText.value = 'Understanding your answer...';
    conversation.add(AiChatMessage(role: AiRole.user, text: input));

    liveTranscript.value = '';

    try {
      if (awaitingConfirmation.value) {
        final intent = _service.interpretConfirmation(input);

        if (intent == ConfirmIntent.yes) {
          final hasVerifiedCoords = bookingData['pickup_lat'] != null &&
              bookingData['pickup_lng'] != null &&
              bookingData['dropoff_lat'] != null &&
              bookingData['dropoff_lng'] != null;

          if (!hasVerifiedCoords) {
            awaitingConfirmation.value = false;
            await _advanceAfterExtraction();
            return;
          }

          _finalizeBooking();
          return;
        }

        awaitingConfirmation.value = false;

        if (intent == ConfirmIntent.no) {
          final targetField = _detectTargetField(input);
          if (targetField != null) {
            _pendingField = targetField;
            _awaitingFieldSelection = false;
            _resetLocationVerificationIfNeeded(targetField);
            _askForField(targetField);
          } else {
            _pendingField = null;
            _awaitingFieldSelection = true;
            _askWhichFieldToChange();
          }
          openAgentSheet();
          return;
        }

        final targetField = _detectTargetField(input);
        if (targetField != null && _isOnlyFieldKeyword(input, targetField)) {
          _pendingField = targetField;
          _awaitingFieldSelection = false;
          _resetLocationVerificationIfNeeded(targetField);
          _askForField(targetField);
          openAgentSheet();
          return;
        }

        if (targetField != null) {
          _awaitingFieldSelection = false;
          await _applyDirectCorrection(input, targetField);
          return;
        }

        _pendingField = null;
        _awaitingFieldSelection = true;
        _askWhichFieldToChange();
        openAgentSheet();
        return;
      }

      if (_awaitingFieldSelection) {
        final targetField = _detectTargetField(input);
        if (targetField != null) {
          _awaitingFieldSelection = false;
          if (_isOnlyFieldKeyword(input, targetField)) {
            _pendingField = targetField;
            _resetLocationVerificationIfNeeded(targetField);
            _askForField(targetField);
            openAgentSheet();
            return;
          }
          await _applyDirectCorrection(input, targetField);
          return;
        }

        _askWhichFieldToChange();
        openAgentSheet();
        return;
      }

      if (_pendingField != null) {
        final field = _pendingField!;
        _awaitingFieldSelection = false;
        await _applyDirectCorrection(input, field);
        return;
      }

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

  bool _isOnlyFieldKeyword(String input, String field) {
    final cleaned = input
        .toLowerCase()
        .replaceAll(RegExp(r'[^\u0980-\u09FFa-z0-9\s]'), ' ')
        .trim();
    final words =
    cleaned.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty || words.length > 3) return false;

    const fieldWords = <String, Set<String>>{
      'pickup_location': {
        'pickup', 'pick', 'up', 'পিকআপ', 'উঠা', 'তোলা',
      },
      'dropoff_location': {
        'dropoff', 'drop', 'off', 'destination', 'গন্তব্য', 'নামা', 'নামব',
      },
      'vehicle_type': {
        'vehicle', 'যানবাহন', 'গাড়ি', 'বাইক', 'সিএনজি', 'কার', 'bike', 'cng', 'car',
      },
      'ride_type': {
        'ride', 'type', 'রাইডের', 'ধরন', 'রাইড',
      },
      'women_only': {
        'women', 'woman', 'female', 'ladies', 'ওমেন', 'মহিলা', 'নারী', 'লেডিস',
      },
      'pool_type': {
        'pool', 'পুল', 'পুলিং', 'সময়কাল',
      },
      'schedule_time': {
        'time', 'সময়', 'সময়', 'কয়টায়', 'কয়টায়',
      },
      'excluded_days': {
        'day', 'days', 'বার', 'দিন', 'ছুটি', 'বাদ',
      },
    };

    final allowed = fieldWords[field] ?? const <String>{};
    return words.every(allowed.contains);
  }

  bool? _parseWomenModeDirect(String input) {
    final l = input.toLowerCase().trim();
    final intent = _service.interpretConfirmation(input);
    if (intent == ConfirmIntent.no ||
        l.contains('যাব না') ||
        l.contains('যাবো না') ||
        l == 'না' ||
        l.startsWith('না ') ||
        l == 'no' ||
        l.contains('normal')) {
      return false;
    }
    if (intent == ConfirmIntent.yes ||
        l.contains('women mode') ||
        l.contains('women') ||
        l.contains('female') ||
        l.contains('ladies') ||
        l.contains('মহিলা') ||
        l.contains('নারী') ||
        l.contains('ওমেন') ||
        l.contains('যাব') ||
        l.contains('যাবো') ||
        l == 'হ্যাঁ' ||
        l == 'হ্যা' ||
        l == 'yes') {
      return true;
    }
    return null;
  }

  String? _parsePoolTypeDirect(String input) {
    final l = _normalizeAllNumbers(input).toLowerCase().trim();
    if (l.contains('full month') ||
        l.contains('full_month') ||
        l.contains('monthly') ||
        l.contains('পুরো মাস') ||
        l.contains('1 মাস') ||
        l.contains('মাসিক') ||
        l.contains('মাসের জন্য')) {
      return 'full_month';
    }
    if (l.contains('single day') ||
        l.contains('single_day') ||
        l.contains('one day') ||
        l.contains('daily') ||
        l.contains('1 দিন') ||
        l.contains('1দিনের') ||
        l.contains('দিনের জন্য')) {
      return 'single_day';
    }
    return _service.parseBookingCommand(l)['pool_type']?.toString();
  }

  String? _parseTimeInput(String input) {
    final normalized = _normalizeAllNumbers(input).trim();
    if (normalized.isEmpty) return null;
    return normalized;
  }

  List<String> _parseExcludedDays(String input) {
    final l = _normalizeAllNumbers(input).toLowerCase().trim();

    const noExcludePhrases = <String>[
      'না',
      'কোনো বার না',
      'কোন বার না',
      'কোনো দিন না',
      'কোন দিন না',
      'কোনো বার বাদ না',
      'কোন বার বাদ না',
      'কোনো দিন বাদ না',
      'কোন দিন বাদ না',
      'বাদ দেব না',
      'বাদ দিব না',
      'কিছু না',
      'সব দিন',
      'সব বার',
      'সবদিন',
      'সববার',
      'সব দিনই',
      'সব দিন চলবে',
      'সব দিন যাব',
      'no',
      'none',
      'nothing',
      'no day',
      'no days',
      'all days',
    ];

    if (noExcludePhrases.any((phrase) => l == phrase || l.contains(phrase))) {
      return const <String>[];
    }

    final found = <String>[];
    void addDay(String bnName, List<String> keys) {
      if (keys.any(l.contains) && !found.contains(bnName)) {
        found.add(bnName);
      }
    }

    addDay('শনিবার', ['শনিবার', 'শনি', 'saturday', 'sat']);
    addDay('রবিবার', ['রবিবার', 'রবি', 'sunday', 'sun']);
    addDay('সোমবার', ['সোমবার', 'সোম', 'monday', 'mon']);
    addDay('মঙ্গলবার', ['মঙ্গলবার', 'মঙ্গল', 'tuesday', 'tue']);
    addDay('বুধবার', ['বুধবার', 'বুধ', 'wednesday', 'wed']);
    addDay('বৃহস্পতিবার', ['বৃহস্পতিবার', 'বৃহস্পতি', 'thursday', 'thu']);
    addDay('শুক্রবার', ['শুক্রবার', 'শুক্র', 'friday', 'fri']);

    if (found.isNotEmpty) return found;
    return <String>[input.trim()];
  }

  void _resetLocationVerificationIfNeeded(String field) {
    if (field == 'pickup_location') {
      bookingData['pickup_lat'] = null;
      bookingData['pickup_lng'] = null;
      bookingData['pickup_verified_address'] = null;
      bookingData.remove('pickup_location_query');
    } else if (field == 'dropoff_location') {
      bookingData['dropoff_lat'] = null;
      bookingData['dropoff_lng'] = null;
      bookingData['dropoff_verified_address'] = null;
      bookingData.remove('dropoff_location_query');
    }
  }

  bool _looksLikeCurrentLocation(String? value) {
    if (value == null) return false;
    final v = _normalizeAllNumbers(value).trim().toLowerCase();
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

  Future<void> _runExtraction(String input) async {
    JsonMap extracted;
    final apiKey = geminiApiKey?.trim() ?? '';

    final latestHistory = <String>[
      for (final m in conversation.where((m) => m.role == AiRole.user))
        _normalizeAllNumbers(m.text),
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

  Future<void> _applyDirectCorrection(String input, String field) async {
    final normalized = _normalizeAllNumbers(input);
    final cleaned = _service.cleanLocationName(normalized);
    final rejectIntent = _service.interpretConfirmation(normalized);

    switch (field) {
      case 'pickup_location':
        if (rejectIntent == ConfirmIntent.no) {
          _pendingField = field;
          _resetLocationVerificationIfNeeded(field);
          _askForField(field);
          openAgentSheet();
          return;
        }
        _resetLocationVerificationIfNeeded(field);
        if (_looksLikeCurrentLocation(normalized) ||
            _looksLikeCurrentLocation(cleaned)) {
          bookingData['pickup_use_current_location'] = true;
          bookingData['pickup_location'] = null;
        } else if (cleaned != null && cleaned.isNotEmpty) {
          bookingData['pickup_location'] = cleaned;
          bookingData['pickup_use_current_location'] = false;
        } else {
          _pendingField = field;
          _askForField(field);
          openAgentSheet();
          return;
        }
        break;

      case 'dropoff_location':
        if (rejectIntent == ConfirmIntent.no) {
          _pendingField = field;
          _resetLocationVerificationIfNeeded(field);
          _askForField(field);
          openAgentSheet();
          return;
        }
        _resetLocationVerificationIfNeeded(field);
        if (_looksLikeCurrentLocation(normalized) ||
            _looksLikeCurrentLocation(cleaned)) {
          bookingData['dropoff_use_current_location'] = true;
          bookingData['dropoff_location'] = null;
        } else if (cleaned != null && cleaned.isNotEmpty) {
          bookingData['dropoff_location'] = cleaned;
          bookingData['dropoff_use_current_location'] = false;
        } else {
          _pendingField = field;
          _askForField(field);
          openAgentSheet();
          return;
        }
        break;

      case 'vehicle_type':
        final v = _service.parseBookingCommand(normalized)['vehicle_type'];
        if (v != null) {
          bookingData['vehicle_type'] = v;
        } else {
          _pendingField = field;
          _askForField(field);
          openAgentSheet();
          return;
        }
        break;

      case 'women_only':
        final w = _parseWomenModeDirect(normalized);
        if (w != null) {
          bookingData['women_only'] = w;
        } else {
          _pendingField = field;
          _askForField(field);
          openAgentSheet();
          return;
        }
        break;

      case 'pool_type':
        final p = _parsePoolTypeDirect(normalized);
        if (p != null) {
          bookingData['pool_type'] = p;
          if (p != 'full_month') {
            bookingData.remove('excluded_days');
          }
        } else {
          _pendingField = field;
          _askForField(field);
          openAgentSheet();
          return;
        }
        break;

      case 'schedule_time':
        final t = _parseTimeInput(normalized);
        if (t != null) {
          bookingData['schedule_time'] = t;
        } else {
          _pendingField = field;
          _askForField(field);
          openAgentSheet();
          return;
        }
        break;

      case 'excluded_days':
        bookingData['excluded_days'] = _parseExcludedDays(normalized);
        break;

      case 'ride_type':
        final r = _service.parseBookingCommand(normalized)['ride_type'];
        if (r != null) {
          bookingData['ride_type'] = r;
          if (r == 'intercity') {
            bookingData['vehicle_type'] = 'car';
            bookingData['pool_type'] = null;
            bookingData.remove('women_only');
            bookingData.remove('schedule_time');
            bookingData.remove('excluded_days');
          } else if (r == 'ride_share') {
            bookingData['pool_type'] = null;
            bookingData.remove('women_only');
            bookingData.remove('schedule_time');
            bookingData.remove('excluded_days');
          }
        } else {
          _pendingField = field;
          _askForField(field);
          openAgentSheet();
          return;
        }
        break;
    }

    _pendingField = null;
    await _advanceAfterExtraction();
  }

  Future<void> _advanceAfterExtraction() async {
    final missing = _orderedMissingFields();
    generatedJson.value = JsonMap.from(bookingData);

    if (missing.isNotEmpty) {
      final next = missing.first;
      _pendingField = next;
      _awaitingFieldSelection = false;
      _askForField(next);
      openAgentSheet();
      return;
    }

    final verified = await _verifyLocationsOnMap();
    if (!verified) return;

    _pendingField = null;
    _awaitingFieldSelection = false;
    generatedJson.value = JsonMap.from(bookingData);
    final summary = _confirmation();
    statusText.value = summary;
    conversation.add(AiChatMessage(role: AiRole.assistant, text: summary));
    awaitingConfirmation.value = true;
    await speak(summary);
    openAgentSheet();
  }

  Future<bool> _verifyLocationsOnMap() async {
    final locCtrl = Get.isRegistered<LocationController>()
        ? Get.find<LocationController>()
        : Get.put(LocationController());

    final checkingMsg = selectedLocale.value == 'bn_BD'
        ? 'ম্যাপে লোকেশন যাচাই করা হচ্ছে...'
        : 'Checking locations on map...';
    statusText.value = checkingMsg;

    final pickupOk = await _verifySingleLocation(
      locCtrl: locCtrl,
      isPickup: true,
    );
    if (!pickupOk) {
      final badPickup = bookingData['pickup_location']?.toString() ?? '';
      bookingData['pickup_location'] = null;
      bookingData['pickup_lat'] = null;
      bookingData['pickup_lng'] = null;
      bookingData['pickup_verified_address'] = null;
      _pendingField = 'pickup_location';

      final msg = selectedLocale.value == 'bn_BD'
          ? (badPickup.isNotEmpty
          ? '"$badPickup" — এই পিকআপ লোকেশনটি ম্যাপে পাওয়া যায়নি। সঠিক বা কাছের কোনো জায়গার নাম বলুন।'
          : 'পিকআপ লোকেশনটি ম্যাপে পাওয়া যায়নি। সঠিক বা কাছের কোনো জায়গার নাম বলুন।')
          : (badPickup.isNotEmpty
          ? 'Could not find "$badPickup" on the map. Please say a valid pickup place or nearby landmark.'
          : 'Could not verify your pickup location on the map. Please say a valid place.');
      statusText.value = msg;
      conversation.add(AiChatMessage(role: AiRole.assistant, text: msg));
      await speak(msg);
      openAgentSheet();
      return false;
    }

    final dropoffOk = await _verifySingleLocation(
      locCtrl: locCtrl,
      isPickup: false,
    );
    if (!dropoffOk) {
      final badDropoff = bookingData['dropoff_location']?.toString() ?? '';
      bookingData['dropoff_location'] = null;
      bookingData['dropoff_lat'] = null;
      bookingData['dropoff_lng'] = null;
      bookingData['dropoff_verified_address'] = null;
      _pendingField = 'dropoff_location';

      final msg = selectedLocale.value == 'bn_BD'
          ? (badDropoff.isNotEmpty
          ? '"$badDropoff" — এই গন্তব্যটি ম্যাপে পাওয়া যায়নি। সঠিক গন্তব্যের নাম বলুন।'
          : 'গন্তব্যটি ম্যাপে পাওয়া যায়নি। সঠিক গন্তব্যের নাম বলুন।')
          : (badDropoff.isNotEmpty
          ? 'Could not find "$badDropoff" on the map. Please say a valid destination.'
          : 'Could not verify your destination on the map. Please say a valid place.');
      statusText.value = msg;
      conversation.add(AiChatMessage(role: AiRole.assistant, text: msg));
      await speak(msg);
      openAgentSheet();
      return false;
    }

    return true;
  }

  Future<bool> _verifySingleLocation({
    required LocationController locCtrl,
    required bool isPickup,
  }) async {
    final useCurrentKey =
    isPickup ? 'pickup_use_current_location' : 'dropoff_use_current_location';
    final nameKey = isPickup ? 'pickup_location' : 'dropoff_location';
    final latKey = isPickup ? 'pickup_lat' : 'dropoff_lat';
    final lngKey = isPickup ? 'pickup_lng' : 'dropoff_lng';
    final verifiedAddrKey =
    isPickup ? 'pickup_verified_address' : 'dropoff_verified_address';

    if (bookingData[useCurrentKey] == true) {
      final gps = await locCtrl.resolveCurrentGpsPlace();
      if (gps == null) return false;
      final lat = (gps['lat'] as num?)?.toDouble();
      final lng = (gps['lng'] as num?)?.toDouble();
      final addr = gps['display_name']?.toString().trim();
      if (lat == null || lng == null || addr == null || addr.isEmpty) {
        return false;
      }
      bookingData[nameKey] = addr;
      bookingData[verifiedAddrKey] = addr;
      bookingData[latKey] = lat;
      bookingData[lngKey] = lng;
      bookingData['${nameKey}_query'] = addr;
      return true;
    }

    final rawName = _normalizeAllNumbers(
      bookingData[nameKey]?.toString().trim() ?? '',
    );
    if (rawName.isEmpty) return false;

    if (bookingData['${nameKey}_query'] == rawName &&
        bookingData[latKey] != null &&
        bookingData[lngKey] != null) {
      return true;
    }

    final queries = _buildSearchQueries(rawName);
    var matches = const <JsonMap>[];

    for (final q in queries) {
      final res = await locCtrl.searchPlacesOnce(q);
      if (res.isNotEmpty) {
        matches = res;
        break;
      }
    }

    if (matches.isEmpty) return false;

    final bestMatch = _pickBestPlaceMatch(rawName, matches) ?? matches.first;
    final lat = double.tryParse(bestMatch['lat']?.toString() ?? '');
    final lng = double.tryParse(bestMatch['lon']?.toString() ?? '');
    if (lat == null || lng == null) return false;

    final displayName = bestMatch['display_name']?.toString().trim();
    bookingData['${nameKey}_query'] = rawName;
    bookingData[verifiedAddrKey] =
    (displayName != null && displayName.isNotEmpty) ? displayName : rawName;
    bookingData[latKey] = lat;
    bookingData[lngKey] = lng;
    return true;
  }

  List<String> _buildSearchQueries(String rawName) {
    final out = <String>[];
    void addQuery(String? q) {
      if (q == null) return;
      final trimmed = _normalizeAllNumbers(q).trim().replaceAll(RegExp(r'\s+'), ' ');
      if (trimmed.isNotEmpty && !out.contains(trimmed)) {
        out.add(trimmed);
      }
    }

    addQuery(rawName);

    final withoutFiller = rawName
        .replaceAll(
      RegExp(r'\b(নাম্বার|নম্বর|এলাকা|গোল চত্বর|মোড়|মোড়|সেক্টর|ব্লক)\b'),
      ' ',
    )
        .trim();
    addQuery(withoutFiller);

    final englishQuery = _banglaToEnglishPlaceQuery(rawName);
    addQuery(englishQuery);

    final englishWithoutFiller = _banglaToEnglishPlaceQuery(withoutFiller);
    addQuery(englishWithoutFiller);

    return out;
  }

  String _banglaToEnglishPlaceQuery(String input) {
    var text = _normalizeAllNumbers(input).trim();

    const placeMap = <String, String>{
      'মিরপুর': 'Mirpur',
      'উত্তরা': 'Uttara',
      'ধানমন্ডি': 'Dhanmondi',
      'গুলশান': 'Gulshan',
      'বনানী': 'Banani',
      'মহাখালী': 'Mohakhali',
      'ফার্মগেট': 'Farmgate',
      'মোহাম্মদপুর': 'Mohammadpur',
      'বাড্ডা': 'Badda',
      'রামপুরা': 'Rampura',
      'যাত্রাবাড়ী': 'Jatrabari',
      'যাত্রাবাড়ী': 'Jatrabari',
      'মতিঝিল': 'Motijheel',
      'শাহবাগ': 'Shahbagh',
      'নিউমার্কেট': 'New Market',
      'নিউ মার্কেট': 'New Market',
      'আজিমপুর': 'Azimpur',
      'লালবাগ': 'Lalbagh',
      'সদরঘাট': 'Sadarghat',
      'খিলগাঁও': 'Khilgaon',
      'মালিবাগ': 'Malibagh',
      'শান্তিনগর': 'Shantinagar',
      'কাকরাইল': 'Kakrail',
      'তেজগাঁও': 'Tejgaon',
      'ক্যান্টনমেন্ট': 'Cantonment',
      'এয়ারপোর্ট': 'Airport',
      'এয়ারপোর্ট': 'Airport',
      'সাভার': 'Savar',
      'গাজীপুর': 'Gazipur',
      'নারায়ণগঞ্জ': 'Narayanganj',
      'নয়াবাজার': 'Nayabazar',
      'কলাবাগান': 'Kalabagan',
      'শ্যামলী': 'Shyamoli',
      'কল্যাণপুর': 'Kallyanpur',
      'গাবতলী': 'Gabtoli',
      'আগারগাঁও': 'Agargaon',
      'কাজিপাড়া': 'Kazipara',
      'কাজিপাড়া': 'Kazipara',
      'শেওড়াপাড়া': 'Shewrapara',
      'শেওড়াপাড়া': 'Shewrapara',
      'পল্লবী': 'Pallabi',
      'রূপনগর': 'Rupnagar',
      'দক্ষিণখান': 'Dakshin Khan',
      'উত্তরখান': 'Uttar Khan',
      'খিলক্ষেত': 'Khilkhet',
      'বসুন্ধরা': 'Bashundhara',
      'কুড়িল': 'Kuril',
      'কুড়িল': 'Kuril',
      'সেক্টর': 'Sector',
      'ব্লক': 'Block',
      'রোড': 'Road',
      'ঢাকা': 'Dhaka',
      'চট্টগ্রাম': 'Chattogram',
      'সিলেট': 'Sylhet',
      'রাজশাহী': 'Rajshahi',
      'খুলনা': 'Khulna',
      'রংপুর': 'Rangpur',
      'বরিশাল': 'Barishal',
      'ময়মনসিংহ': 'Mymensingh',
      'ময়মনসিংহ': 'Mymensingh',
      'কুমিল্লা': 'Cumilla',
      'কক্সবাজার': 'Coxs Bazar',
      'জামালপুর': 'Jamalpur',
      'সরিষাবাড়ী': 'Sarishabari',
      'সরিষাবাড়ী': 'Sarishabari',
    };

    placeMap.forEach((bn, en) {
      text = text.replaceAll(bn, ' $en ');
    });

    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return text;
  }

  JsonMap? _pickBestPlaceMatch(String query, List<JsonMap> candidates) {
    if (candidates.isEmpty) return null;

    final expandedQuery = _banglaToEnglishPlaceQuery(query);
    final normalizedQuery =
    _normalizeAllNumbers(expandedQuery).toLowerCase().trim();
    final queryTokens = normalizedQuery
        .split(RegExp(r'[\s,]+'))
        .where((t) => t.isNotEmpty)
        .toList();
    final queryNumbers = RegExp(r'\d+')
        .allMatches(normalizedQuery)
        .map((m) => m.group(0)!)
        .toList();

    JsonMap? best;
    int bestScore = -999999;

    for (var i = 0; i < candidates.length; i++) {
      final item = candidates[i];
      final rawText = [
        item['name']?.toString() ?? '',
        item['display_name']?.toString() ?? '',
      ].join(' ');
      final hay = _normalizeAllNumbers(rawText).toLowerCase();

      var score = 0;

      if (normalizedQuery.isNotEmpty && hay.contains(normalizedQuery)) {
        score += 40;
      }

      for (final token in queryTokens) {
        if (hay.contains(token)) {
          score += 12;
        }
      }

      for (final numStr in queryNumbers) {
        final regex = RegExp('(^|[^0-9])$numStr([^0-9]|\$)');
        if (regex.hasMatch(hay)) {
          score += 50;
        } else {
          score -= 35;
        }
      }

      score -= i * 2;

      if (score > bestScore) {
        bestScore = score;
        best = item;
      }
    }

    return best;
  }

  List<String> _orderedMissingFields() {
    final m = <String>[];

    if (bookingData['ride_type'] == null) m.add('ride_type');

    if (bookingData['ride_type'] == 'carpooling' &&
        !bookingData.containsKey('women_only')) {
      m.add('women_only');
    }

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

    if (bookingData['ride_type'] == 'carpooling') {
      if (bookingData['pool_type'] == null) {
        m.add('pool_type');
      } else {
        final timeStr = bookingData['schedule_time']?.toString().trim() ?? '';
        if (timeStr.isEmpty) {
          m.add('schedule_time');
        }
        if (bookingData['pool_type'] == 'full_month' &&
            !bookingData.containsKey('excluded_days')) {
          m.add('excluded_days');
        }
      }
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
        ? 'কোন তথ্যটি পরিবর্তন করতে চান? পিকআপ, গন্তব্য, যানবাহন, ওমেন মোড, সময়, বার, না রাইডের ধরন?'
        : 'Which field would you like to change: pickup, dropoff, vehicle, women mode, time, days, or ride type?';
    statusText.value = reply;
    conversation.add(AiChatMessage(role: AiRole.assistant, text: reply));
    speak(reply);
  }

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
      'women mode',
      'women',
      'woman',
      'female',
      'ladies',
      'ওমেন',
      'মহিলা',
      'নারী',
      'লেডিস',
    ])) {
      return 'women_only';
    }
    if (has(const [
      'schedule_time',
      'time',
      'সময়',
      'সময়',
      'কয়টায়',
      'কয়টায়',
    ])) {
      return 'schedule_time';
    }
    if (has(const [
      'excluded_days',
      'days',
      'বার',
      'দিন',
      'ছুটি',
      'বাদ',
    ])) {
      return 'excluded_days';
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
    _awaitingFieldSelection = false;
    bookingConfirmed.value = true;
    final result = JsonMap.from(bookingData);
    result['intent'] = 'book_ride';
    result['auto_submit'] = true;
    result['raw_transcript'] = conversation
        .where((m) => m.role == AiRole.user)
        .map((m) => m.text)
        .join(' | ');
    generatedJson.value = result;
    statusText.value = 'Booking details confirmed';
    final reply = selectedLocale.value == 'bn_BD'
        ? 'ধন্যবাদ! আপনার ম্যাপ-যাচাইকৃত তথ্য বুকিং ফর্মে পাঠানো হয়েছে।'
        : 'Thank you! Your map-verified details have been sent to the booking form.';
    conversation.add(AiChatMessage(role: AiRole.assistant, text: reply));
    onBookingJsonReady?.call(result);
    speak(reply);
    openAgentSheet();
  }

  void _merge(JsonMap values) {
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
      'schedule_time',
      'start_after_minutes',
      'scheduled_time_iso',
    ]) {
      final v = values[key];
      if (v != null && v.toString().trim().isNotEmpty) {
        final normalizedV = _normalizeAllNumbers(v.toString().trim());
        final prev = bookingData[key]?.toString().trim();
        bookingData[key] = normalizedV;
        if (key == 'pickup_location' && prev != normalizedV) {
          _resetLocationVerificationIfNeeded('pickup_location');
        } else if (key == 'dropoff_location' && prev != normalizedV) {
          _resetLocationVerificationIfNeeded('dropoff_location');
        }
      }
    }

    if (values.containsKey('excluded_days') && values['excluded_days'] != null) {
      bookingData['excluded_days'] = values['excluded_days'];
    }

    if (_pendingField == 'women_only' && values['women_only'] != null) {
      bookingData['women_only'] = values['women_only'] == true;
    } else if (values['women_only'] == true) {
      bookingData['women_only'] = true;
    }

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
      bookingData.remove('women_only');
      bookingData.remove('schedule_time');
      bookingData.remove('excluded_days');
    } else if (bookingData['ride_type'] == 'ride_share') {
      bookingData['pool_type'] = null;
      bookingData.remove('women_only');
      bookingData.remove('schedule_time');
      bookingData.remove('excluded_days');
    } else if (bookingData['ride_type'] == 'carpooling' &&
        bookingData['pool_type'] != 'full_month') {
      bookingData.remove('excluded_days');
    }

    final p = _service.cleanLocationName(
      bookingData['pickup_location']?.toString(),
    );
    final d = _service.cleanLocationName(
      bookingData['dropoff_location']?.toString(),
    );
    if (p != null) bookingData['pickup_location'] = _normalizeAllNumbers(p);
    if (d != null) bookingData['dropoff_location'] = _normalizeAllNumbers(d);
  }

  // -------------------- PROMPTS --------------------

  String _questionForField(String field) {
    if (selectedLocale.value == 'bn_BD') {
      switch (field) {
        case 'ride_type':
          return 'আপনি কোন ধরনের রাইড চান—কারপুলিং, রাইড শেয়ার, নাকি ইন্টারসিটি?';
        case 'women_only':
          return 'আপনি কি ওমেন মোডে যেতে চান? হ্যাঁ বা না বলুন।';
        case 'pickup_location':
          return 'আপনাকে কোথা থেকে পিকআপ করতে হবে?';
        case 'dropoff_location':
          return 'আপনি কোথায় যেতে চান? নতুন গন্তব্যের নাম বলুন।';
        case 'vehicle_type':
          return 'কোন যানবাহন চান—বাইক, সিএনজি, নাকি কার?';
        case 'pool_type':
          return 'কারপুলিংটি এক দিনের জন্য, নাকি পুরো মাসের জন্য?';
        case 'schedule_time':
          return 'রাইডটি কোন সময়ে শুরু করতে চান? সময় বলুন।';
        case 'excluded_days':
          return 'পুরো মাসে সপ্তাহে কোন বার বা দিন বাদ দেবেন? না থাকলে "না" বলুন।';
      }
    }
    switch (field) {
      case 'ride_type':
        return 'Which ride do you need: carpooling, ride share, or intercity?';
      case 'women_only':
        return 'Would you like to go in Women Mode? Please say yes or no.';
      case 'pickup_location':
        return 'Where should the driver pick you up?';
      case 'dropoff_location':
        return 'Where would you like to go? Please say the new destination.';
      case 'vehicle_type':
        return 'Which vehicle do you prefer: bike, CNG, or car?';
      case 'pool_type':
        return 'Is this carpool for a single day or a full month?';
      case 'schedule_time':
        return 'What time would you like the ride to start?';
      case 'excluded_days':
        return 'Which days of the week should be excluded for the monthly pool? Say none if no day is excluded.';
      default:
        return 'Could you clarify that information?';
    }
  }

  String _confirmation() {
    final ride = bookingData['ride_type'];
    final pickup = (bookingData['pickup_verified_address'] ??
        bookingData['pickup_location'] ??
        (selectedLocale.value == 'bn_BD'
            ? 'আপনার বর্তমান অবস্থান'
            : 'your current location'))
        .toString();
    final dropoff = (bookingData['dropoff_verified_address'] ??
        bookingData['dropoff_location'] ??
        (selectedLocale.value == 'bn_BD'
            ? 'আপনার বর্তমান অবস্থান'
            : 'your current location'))
        .toString();
    final vehicle = bookingData['vehicle_type'];
    final womenOnly = bookingData['women_only'] == true;
    final pool = bookingData['pool_type'];
    final timeStr = bookingData['schedule_time']?.toString() ?? '';
    final excludedList = (bookingData['excluded_days'] is List)
        ? List<String>.from(bookingData['excluded_days'] as List)
        : const <String>[];

    if (selectedLocale.value == 'bn_BD') {
      final rideName = ride == 'carpooling'
          ? 'কারপুলিং'
          : ride == 'intercity'
          ? 'ইন্টারসিটি'
          : 'রাইড শেয়ার';
      final poolPart = ride == 'carpooling'
          ? 'ওমেন মোড: ${womenOnly ? 'হ্যাঁ' : 'না'}। '
          'কারপুল: ${pool == 'full_month' ? 'পুরো মাস' : 'এক দিন'}।'
          '${timeStr.isNotEmpty ? ' সময়: $timeStr।' : ''}'
          '${pool == 'full_month' ? ' বাদ দেওয়া বার: ${excludedList.isEmpty ? 'নেই' : excludedList.join(', ')}।' : ''}'
          : '';
      return 'আপনার রাইড: $rideName। পিকআপ: $pickup। গন্তব্য: $dropoff। '
          '${ride == 'intercity' ? '' : 'যানবাহন: $vehicle।'}'
          '$poolPart'
          ' তথ্যগুলো কি সঠিক? নিশ্চিত করতে হ্যাঁ বলুন, অথবা ভুল তথ্যটি বলুন।';
    }
    final poolEn = ride == 'carpooling'
        ? ' (women mode: ${womenOnly ? 'yes' : 'no'}, $pool${timeStr.isNotEmpty ? ', time: $timeStr' : ''}${pool == 'full_month' ? ', excluded: ${excludedList.isEmpty ? 'none' : excludedList.join(', ')}' : ''})'
        : '';
    return 'Please confirm: $ride from $pickup to $dropoff'
        '${ride == 'intercity' ? '' : ' by $vehicle'}'
        '$poolEn. '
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
    _awaitingFieldSelection = false;
    liveTranscript.value = '';
    statusText.value = 'Drag or tap to speak (BN / EN)';
    _initDefaultButtonPosition();
  }

  String prettyJson() => generatedJson.value == null
      ? ''
      : const JsonEncoder.withIndent('  ').convert(generatedJson.value);
}