/**
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/storage_service.dart';
import '../controller/home_controller.dart';
import '../controller/location_controller.dart';
import '../services/fare_calculator.dart';
import 'ai_ride_agent_service.dart';

typedef JsonMap = Map<String, dynamic>;

abstract class AiSheetLauncher {
  Future<void> launch(AiRideAgentController c, {String? initialMessage});
}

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
    this.geminiModel = 'gemini-2.0-flash',
  });

  final String tag;
  final String? geminiApiKey;
  final void Function(JsonMap)? onBookingJsonReady;
  final String geminiModel;

  final AiRideAgentService _service = const AiRideAgentService();
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();

  // -------------------- CACHES (speed) --------------------

  /// Caches Gemini extraction results by normalized transcript input.
  final Map<String, JsonMap> _extractionCache = {};

  /// Caches verified locations so re-entering the same place doesn't
  /// fire another OSM search.
  final Map<String, JsonMap?> _locationCache = {};

  // -------------------- OBSERVABLE STATE --------------------

  final RxList<AiChatMessage> conversation = <AiChatMessage>[].obs;
  final RxMap<String, dynamic> bookingData = <String, dynamic>{}.obs;
  final Rxn<JsonMap> generatedJson = Rxn<JsonMap>();
  final RxList<JsonMap> savedTrips = <JsonMap>[].obs;
  final Rxn<JsonMap> pendingScheduledBooking = Rxn<JsonMap>();
  final RxInt scheduledRemainingSeconds = 0.obs;
  Timer? _scheduledTimer;

  JsonMap _learnedProfile = {};
  List<JsonMap> _userSavedAddresses = const [];

  final RxBool awaitingConfirmation = false.obs;
  final RxBool bookingConfirmed = false.obs;
  final RxBool isInitialized = false.obs;
  final RxBool isInitializing = false.obs;
  final RxBool isListening = false.obs;
  final RxBool isProcessing = false.obs;
  final RxBool isSpeaking = false.obs;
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
  int _speakRequestId = 0;
  bool _ttsReady = false;

  String? _pendingField;
  bool _awaitingFieldSelection = false;

  /// Counts failed "which field to change?" attempts (loop guard).
  int _fieldSelectionRetries = 0;

  // Track whether we've already verified locations for this booking.
  bool _locationsVerified = false;

  // -------------------- STT FIX MAP (accuracy) --------------------
  static const Map<String, String> _sttFixes = {
    // Gulshan
    'গুলশন': 'গুলশান',
    'গুলশন-১': 'গুলশান ১',
    'গুলশন-২': 'গুলশান ২',
    // Mohakhali
    'মোখালি': 'মহাখালী',
    'মোখালী': 'মহাখালী',
    'মহাখালি': 'মহাখালী',
    // Mirpur
    'মিররপুর': 'মিরপুর',
    'মিরপুর১': 'মিরপুর ১',
    // Dhanmondi
    'ধানমণ্ডি': 'ধানমন্ডি',
    'ধানমন্ডী': 'ধানমন্ডি',
    // Uttara
    'উত্তরায়': 'উত্তরা',
    // Farmgate
    'ফার্মগেইট': 'ফার্মগেট',
    // Motijheel
    'মতিঝীল': 'মতিঝিল',
    // Shahbagh
    'শাহ বাগ': 'শাহবাগ',
    // Badda
    'বাডা': 'বাড্ডা',
    // Jatrabari
    'যাত্রাবাড়ি': 'যাত্রাবাড়ী',
    // Airport
    'এয়ার পোর্ট': 'এয়ারপোর্ট',
    'এ্যারোপোর্ট': 'এয়ারপোর্ট',
    // Ride type STT mishearings
    'রাইট স্যার': 'রাইড শেয়ার',
    'রাইট শেয়ার': 'রাইড শেয়ার',
    'রাইদ শেয়ার': 'রাইড শেয়ার',
  };

  // -------------------- LIFECYCLE --------------------

  @override
  void onInit() {
    super.onInit();
    _initDefaultButtonPosition();
    unawaited(_configureTts());
    unawaited(initSpeech());
    unawaited(_loadSavedTrips());
    unawaited(_loadLearnedProfile());
    unawaited(_restorePendingScheduledBooking());
  }

  Future<void> _restorePendingScheduledBooking() async {
    final saved = await StorageService.getPendingScheduledBooking(_currentUserId);
    if (saved == null) return;

    final targetIso = saved['target_post_iso']?.toString() ?? '';
    final target = DateTime.tryParse(targetIso);
    if (target == null) {
      await StorageService.clearPendingScheduledBooking(_currentUserId);
      return;
    }

    final remaining = target.difference(DateTime.now()).inSeconds;
    if (remaining <= 0) {
      pendingScheduledBooking.value = saved;
      await postScheduledNow();
    } else {
      _startScheduledCountdownTo(saved, target);
    }
  }

  Future<void> _loadLearnedProfile() async {
    final profile = await StorageService.getAiLearnedProfile(_currentUserId);
    if (profile != null) {
      _learnedProfile = Map<String, dynamic>.from(profile);
    }
    final addresses = await StorageService.getSavedAddresses(_currentUserId);
    if (addresses != null) {
      _userSavedAddresses = addresses;
    }
  }

  Future<void> _recordLearnedPreferences(JsonMap finalized) async {
    final rideCounts = Map<String, int>.from(
      (_learnedProfile['ride_type_counts'] as Map?)?.map(
            (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
          ) ??
          {},
    );
    final vehicleCounts = Map<String, int>.from(
      (_learnedProfile['vehicle_counts'] as Map?)?.map(
            (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
          ) ??
          {},
    );

    final ride = finalized['ride_type']?.toString();
    if (ride != null && ride.isNotEmpty) {
      rideCounts[ride] = (rideCounts[ride] ?? 0) + 1;
    }
    final vehicle = finalized['vehicle_type']?.toString();
    if (vehicle != null && vehicle.isNotEmpty && ride != 'intercity') {
      vehicleCounts[vehicle] = (vehicleCounts[vehicle] ?? 0) + 1;
    }

    _learnedProfile['ride_type_counts'] = rideCounts;
    _learnedProfile['vehicle_counts'] = vehicleCounts;

    final topRide = _topKeyWithMinCount(rideCounts, minCount: 2);
    if (topRide != null) _learnedProfile['preferred_ride_type'] = topRide;

    final topVehicle = _topKeyWithMinCount(vehicleCounts, minCount: 2);
    if (topVehicle != null) _learnedProfile['preferred_vehicle'] = topVehicle;

    await StorageService.saveAiLearnedProfile(_currentUserId, _learnedProfile);
  }

  String? _topKeyWithMinCount(Map<String, int> counts, {required int minCount}) {
    String? bestKey;
    int bestCount = minCount - 1;
    counts.forEach((key, count) {
      if (count > bestCount) {
        bestCount = count;
        bestKey = key;
      }
    });
    return bestKey;
  }

  Future<void> _recordLearnedPlaceAlias(
    String spokenName,
    String displayName,
    double lat,
    double lng,
  ) async {
    final key = spokenName.trim().toLowerCase();
    if (key.isEmpty) return;

    final aliases = Map<String, dynamic>.from(
      (_learnedProfile['place_aliases'] as Map?) ?? {},
    );
    aliases[key] = {
      'display_name': displayName,
      'lat': lat,
      'lng': lng,
    };
    if (aliases.length > 30) {
      aliases.remove(aliases.keys.first);
    }
    _learnedProfile['place_aliases'] = aliases;
    await StorageService.saveAiLearnedProfile(_currentUserId, _learnedProfile);
  }

  JsonMap _buildLearnedContext() {
    final out = <String, dynamic>{};
    if (_learnedProfile['preferred_ride_type'] != null) {
      out['preferred_ride_type'] = _learnedProfile['preferred_ride_type'];
    }
    if (_learnedProfile['preferred_vehicle'] != null) {
      out['preferred_vehicle'] = _learnedProfile['preferred_vehicle'];
    }
    final savedMap = <String, String>{};
    for (final item in _userSavedAddresses) {
      final label = item['label']?.toString().trim() ?? '';
      final addr = item['address']?.toString().trim() ?? '';
      if (label.isNotEmpty && addr.isNotEmpty) {
        savedMap[label] = addr;
      }
    }
    if (savedMap.isNotEmpty) {
      out['saved_addresses'] = savedMap;
    }
    return out;
  }

  String get _currentUserId {
    try {
      return Supabase.instance.client.auth.currentUser?.id ?? 'guest';
    } catch (_) {
      return 'guest';
    }
  }

  Future<void> _loadSavedTrips() async {
    final stored = await StorageService.getAiTripPresets(_currentUserId);
    if (stored != null) {
      savedTrips.value = stored;
    }
  }

  Future<void> _persistSavedTrips() async {
    await StorageService.saveAiTripPresets(_currentUserId, savedTrips.toList());
  }

  Future<void> saveTripPreset(JsonMap source, {bool announce = false}) async {
    final rideType = source['ride_type']?.toString();
    final pickup = (source['pickup_location'] ??
            source['pickup_verified_address'] ??
            '')
        .toString()
        .trim();
    final dropoff = (source['dropoff_location'] ??
            source['dropoff_verified_address'] ??
            '')
        .toString()
        .trim();
    if (rideType == null || pickup.isEmpty || dropoff.isEmpty) return;

    final preset = <String, dynamic>{
      'ride_type': rideType,
      if (source['pool_type'] != null) 'pool_type': source['pool_type'],
      if (source['vehicle_type'] != null)
        'vehicle_type': source['vehicle_type'],
      if (source['women_only'] == true) 'women_only': true,
      'pickup_location': pickup,
      'dropoff_location': dropoff,
      if (source['pickup_lat'] != null) 'pickup_lat': source['pickup_lat'],
      if (source['pickup_lng'] != null) 'pickup_lng': source['pickup_lng'],
      if (source['dropoff_lat'] != null) 'dropoff_lat': source['dropoff_lat'],
      if (source['dropoff_lng'] != null) 'dropoff_lng': source['dropoff_lng'],
      if (source['schedule_time'] != null)
        'schedule_time': source['schedule_time'],
      'saved_at': DateTime.now().toIso8601String(),
    };

    savedTrips.removeWhere(
      (e) =>
          e['ride_type'] == rideType &&
          (e['pickup_location']?.toString().toLowerCase() ?? '') ==
              pickup.toLowerCase() &&
          (e['dropoff_location']?.toString().toLowerCase() ?? '') ==
              dropoff.toLowerCase(),
    );
    savedTrips.insert(0, preset);
    if (savedTrips.length > 10) {
      savedTrips.removeRange(10, savedTrips.length);
    }
    await _persistSavedTrips();

    if (announce) {
      final msg = selectedLocale.value == 'bn_BD'
          ? 'ভবিষ্যতের জন্য ট্রিপটি সেভ করা হয়েছে: $pickup → $dropoff।'
          : 'Saved trip for future calls: $pickup → $dropoff.';
      await _emitAssistantMessage(msg);
    }
  }

  Future<void> recallSavedTrip(JsonMap preset) async {
    bookingData.clear();
    for (final key in const [
      'ride_type',
      'pool_type',
      'vehicle_type',
      'women_only',
      'pickup_location',
      'dropoff_location',
      'pickup_lat',
      'pickup_lng',
      'dropoff_lat',
      'dropoff_lng',
      'schedule_time',
    ]) {
      if (preset[key] != null) {
        bookingData[key] = preset[key];
      }
    }
    bookingData['schedule_date'] ??=
        DateTime.now().toIso8601String().split('T').first;
    _locationsVerified = preset['pickup_lat'] != null &&
        preset['pickup_lng'] != null &&
        preset['dropoff_lat'] != null &&
        preset['dropoff_lng'] != null;
    generatedJson.value = JsonMap.from(bookingData);
    awaitingConfirmation.value = true;
    _pendingField = null;
    _awaitingFieldSelection = false;
    final summary = _confirmation();
    await _emitAssistantMessage(summary);
  }

  Future<void> deleteSavedTrip(int index) async {
    if (index < 0 || index >= savedTrips.length) return;
    savedTrips.removeAt(index);
    await _persistSavedTrips();
  }

  @override
  void onClose() {
    _scheduledTimer?.cancel();
    _speech.stop();
    unawaited(stopSpeaking());
    super.onClose();
  }

  void _initDefaultButtonPosition() {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final logicalSize = view.physicalSize / view.devicePixelRatio;
    final dx = (logicalSize.width - 76)
        .clamp(16.0, (logicalSize.width - 76).clamp(16.0, double.infinity));
    final dy = (logicalSize.height - 190)
        .clamp(80.0, (logicalSize.height - 190).clamp(80.0, double.infinity));
    position.value = Offset(dx, dy);
  }

  void updateButtonPosition(
      Offset nextPos,
      Size screenSize, {
        double buttonSize = 60,
      }) {
    final maxX =
    (screenSize.width - buttonSize - 12).clamp(12.0, double.infinity);
    final maxY =
    (screenSize.height - buttonSize - 130).clamp(72.0, double.infinity);
    position.value = Offset(
      nextPos.dx.clamp(12.0, maxX),
      nextPos.dy.clamp(72.0, maxY),
    );
  }

  // -------------------- TTS --------------------

  Future<void> _configureTts() async {
    if (_ttsReady) return;
    try {
      await _tts.setSpeechRate(0.48);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(true);

      _tts.setStartHandler(() => isSpeaking.value = true);
      _tts.setCompletionHandler(() => isSpeaking.value = false);
      _tts.setCancelHandler(() => isSpeaking.value = false);
      _tts.setErrorHandler((msg) {
        debugPrint('TTS runtime error: $msg');
        isSpeaking.value = false;
      });

      _ttsReady = true;
    } catch (e) {
      debugPrint('TTS setup error: $e');
    }
  }

  String _sanitizeForSpeech(String raw) => raw
      .replaceAll('→', ' থেকে ')
      .replaceAll('৳', ' টাকা ')
      .replaceAll(RegExp(r'[*_`#]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  List<String> _splitSpeechChunks(String text) {
    final rawParts = text.split(RegExp(r'(?<=[।.?!])\s+|\n+'));
    final chunks = <String>[];
    for (final part in rawParts) {
      final trimmed = part.trim();
      if (trimmed.isNotEmpty) {
        chunks.add(trimmed);
      }
    }
    return chunks.isEmpty ? [text] : chunks;
  }

  String _bnRideName(String? ride) {
    switch (ride) {
      case 'carpooling':
        return 'কারপুলিং';
      case 'intercity':
        return 'ইন্টারসিটি';
      default:
        return 'রাইড শেয়ার';
    }
  }

  String _bnVehicleName(String? vehicle) {
    switch (vehicle) {
      case 'bike':
        return 'বাইক';
      case 'cng':
        return 'সিএনজি';
      case 'car':
        return 'কার';
      default:
        return vehicle ?? '';
    }
  }

  String _toBanglaDigits(String input) {
    const bn = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
    var out = input;
    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(i.toString(), bn[i]);
    }
    return out;
  }

  Future<bool> _isLanguageAvailable(String langTag) async {
    try {
      final res = await _tts.isLanguageAvailable(langTag);
      if (res is bool) return res;
      if (res is num) return res != 0;
      if (res is String) {
        final v = res.toLowerCase();
        return v == 'true' || v == '1' || v == 'available';
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> speak(String text) async {
    final clean = _sanitizeForSpeech(text);
    if (clean.isEmpty) return;

    if (!_ttsReady) await _configureTts();

    final reqId = ++_speakRequestId;

    try {
      await _tts.stop();
      if (reqId != _speakRequestId) return;

      final hasBanglaScript = RegExp(r'[\u0980-\u09FF]').hasMatch(clean);
      final preferredLang = hasBanglaScript
          ? 'bn-BD'
          : (selectedLocale.value == 'bn_BD' ? 'bn-BD' : 'en-US');

      final candidates = <String>[
        preferredLang,
        if (preferredLang == 'bn-BD') 'bn-IN',
        'en-US',
        'en-GB',
      ];

      String? chosenLang;
      for (final lang in candidates) {
        if (await _isLanguageAvailable(lang)) {
          chosenLang = lang;
          break;
        }
      }

      if (reqId != _speakRequestId) return;
      if (chosenLang != null) await _tts.setLanguage(chosenLang);

      isSpeaking.value = true;
      final chunks = _splitSpeechChunks(clean);
      for (final chunk in chunks) {
        if (reqId != _speakRequestId) return;
        final result = await _tts.speak(chunk);
        if (reqId != _speakRequestId) return;

        if (result != 1 && chosenLang != 'en-US') {
          await _tts.setLanguage('en-US');
          await _tts.speak(chunk);
        }
      }
    } catch (e) {
      debugPrint('TTS error: $e');
    } finally {
      if (reqId == _speakRequestId) isSpeaking.value = false;
    }
  }

  Future<void> stopSpeaking() async {
    _speakRequestId++;
    isSpeaking.value = false;
    try {
      await _tts.stop();
    } catch (e) {
      debugPrint('TTS stop error: $e');
    }
  }

  Future<void> _emitAssistantMessage(String message,
      {bool openSheet = true}) async {
    statusText.value = message;
    conversation.add(AiChatMessage(role: AiRole.assistant, text: message));
    if (openSheet) openAgentSheet();
    await speak(message);
  }

  // -------------------- LOCALE --------------------

  void toggleLocale() {
    selectedLocale.value = selectedLocale.value == 'bn_BD' ? 'en_US' : 'bn_BD';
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

    await stopSpeaking();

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

  Future<void> cancelListeningWithoutSend() async {
    _speechSessionActive = false;
    isListening.value = false;
    _stopPulse();
    liveTranscript.value = '';
    try {
      await _speech.stop();
    } catch (_) {}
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

  void _startPulse() => isPulsing.value = true;
  void _stopPulse() => isPulsing.value = false;

  // -------------------- STT CORRECTION (accuracy) --------------------

  String _applySttFixes(String input) {
    var out = input;
    _sttFixes.forEach((wrong, right) {
      out = out.replaceAll(wrong, right);
    });
    return out;
  }

  // -------------------- NUMBER NORMALIZATION --------------------

  String _normalizeAllNumbers(String input) {
    var out = _service.normalizeBanglaNumbers(input);

    const numberWords = <String, String>{
      'শূন্য': '0', 'জিরো': '0', 'এক': '1', 'একা': '1', 'দুই': '2',
      'দু': '2', 'তিন': '3', 'চার': '4', 'পাঁচ': '5', 'পাচ': '5',
      'ছয়': '6', 'সাত': '7', 'আট': '8', 'নয়': '9', 'দশ': '10',
      'এগারো': '11', 'এগার': '11', 'বারো': '12', 'বার': '12',
      'তেরো': '13', 'তের': '13', 'চৌদ্দ': '14', 'পনেরো': '15',
      'পনের': '15', 'ষোল': '16', 'ষোলো': '16', 'সতেরো': '17',
      'সতের': '17', 'আঠারো': '18', 'আঠার': '18', 'উনিশ': '19',
      'বিশ': '20', 'ইকুশ': '21', 'একুশ': '21', 'বাইশ': '22',
      'তেইশ': '23', 'চব্বিশ': '24', 'পঁচিশ': '25', 'পচিশ': '25',
      'ছাব্বিশ': '26', 'সাতাশ': '27', 'আঠাশ': '28', 'ঊনত্রিশ': '29',
      'উনত্রিশ': '29', 'ত্রিশ': '30', 'চল্লিশ': '40', 'পঞ্চাশ': '50',
      'ষাট': '60',
    };

    final entries = numberWords.entries.toList()
      ..sort((a, b) => b.key.length.compareTo(a.key.length));

    // Whole-word replacement only (Dart's \b doesn't work for Bangla), so
    // "শনিবার", "নয়াবাজার", "বিশ্ববিদ্যালয়" or "একটি" are never corrupted.
    // Ambiguous words (এক, একা, দু, বার) are already handled by the service
    // with unit checks (মিনিট / ঘণ্টা / টায়...), so they are skipped here.
    const ambiguous = {'এক', 'একা', 'দু', 'বার'};
    for (final e in entries) {
      if (ambiguous.contains(e.key)) continue;
      out = out.replaceAllMapped(
        RegExp(
          '(?<![\\u0980-\\u09FF])${RegExp.escape(e.key)}'
              '(?=(?:টা|টায়|টার)|[^\\u0980-\\u09FF]|\$)',
        ),
            (_) => ' ${e.value} ',
      );
    }

    return out.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  // -------------------- CONFIRMATION HELPERS (loop fix) --------------------

  /// True when the user says "everything is fine / nothing to change".
  bool _isKeepAsIs(String input) {
    final l = input.toLowerCase().trim();
    if (l.isEmpty) return false;

    // Explicit negatives first: these are NOT confirmations.
    const negatives = <String>[
      'ঠিক নেই', 'ঠিক না', 'ঠিক হয়নি', 'ঠিক হয় নি', 'সঠিক না',
      'সঠিক নয়', 'সঠিক নেই', 'ভুল',
      'not correct', 'not right', 'wrong', 'incorrect',
    ];
    if (negatives.any(l.contains)) return false;

    const keepPhrases = <String>[
      'সব ঠিক', 'সবকিছু ঠিক', 'সবই ঠিক', 'ঠিক আছে', 'ঠিকই আছে',
      'ঠিক হয়েছে', 'সঠিক', 'পরিবর্তন করতে চাই না', 'পরিবর্তন লাগবে না',
      'পরিবর্তন করব না', 'পরিবর্তন করবো না', 'পরিবর্তন করতে চাই',
      'কিছু লাগবে না', 'কিছু বদলাতে', 'বদলাতে চাই না', 'বদলাতে হবে না',
      'নিশ্চিত', 'কনফার্ম', 'বুক করুন', 'এগিয়ে যান',
      'all good', 'looks good', 'all correct', 'everything is fine',
      'everything is correct', 'nothing to change', 'no change',
      'no changes', 'that is right', "that's right", 'confirm', 'okay',
    ];

    // "পরিবর্তন করতে চাই" alone would mean the opposite, so only accept
    // it when it is followed by a negation.
    final wantsChange = l.contains('পরিবর্তন করতে চাই') &&
        !l.contains('পরিবর্তন করতে চাই না');
    if (wantsChange) return false;

    return keepPhrases.any(l.contains);
  }

  /// Confirms the booking (or continues the pipeline if coords are missing).
  Future<void> _confirmYes() async {
    awaitingConfirmation.value = false;
    _awaitingFieldSelection = false;
    _pendingField = null;
    _fieldSelectionRetries = 0;

    final hasVerifiedCoords = bookingData['pickup_lat'] != null &&
        bookingData['pickup_lng'] != null &&
        bookingData['dropoff_lat'] != null &&
        bookingData['dropoff_lng'] != null;

    if (!hasVerifiedCoords) {
      await _advanceAfterExtraction();
      return;
    }

    await _finalizeBooking();
  }

  // -------------------- BOOKING PIPELINE --------------------

  Future<void> buildBookingJsonFromText(String transcript) async {
    final rawInput = transcript.trim();
    if (isProcessing.value || rawInput.isEmpty) return;

    await stopSpeaking();

    // STEP 1: STT error correction
    final sttFixed = _applySttFixes(rawInput);

    // STEP 2: Number normalization
    final input = _normalizeAllNumbers(sttFixed);

    isProcessing.value = true;
    statusText.value = selectedLocale.value == 'bn_BD'
        ? 'আপনার উত্তর বোঝা হচ্ছে...'
        : 'Understanding your answer...';
    conversation.add(AiChatMessage(role: AiRole.user, text: input));

    liveTranscript.value = '';

    try {
      // ═══════════════════════════════════════════════════════════════
      // CANCEL RIDE / SCHEDULED POST COMMAND (works anytime)
      // ═══════════════════════════════════════════════════════════════
      if (_isCancelRideCommand(input, isAwaitingConfirm: awaitingConfirmation.value)) {
        awaitingConfirmation.value = false;
        _awaitingFieldSelection = false;
        _pendingField = null;
        _fieldSelectionRetries = 0;

        if (pendingScheduledBooking.value != null) {
          await cancelScheduledBooking();
          return;
        }

        final canceledActive = await _tryCancelActiveRideViaHome();
        if (canceledActive != null) {
          final msg = canceledActive
              ? (selectedLocale.value == 'bn_BD'
                  ? 'আপনার সক্রিয় রাইডটি বাতিল করা হয়েছে।'
                  : 'Your active ride request has been canceled.')
              : (selectedLocale.value == 'bn_BD'
                  ? 'দুঃখিত, রাইডটি বাতিল করা যায়নি। আবার চেষ্টা করুন।'
                  : 'Could not cancel the ride request. Please try again.');
          await _emitAssistantMessage(msg);
          return;
        }

        if (bookingData.isNotEmpty) {
          bookingData.clear();
          generatedJson.value = null;
          awaitingConfirmation.value = false;
          _pendingField = null;
          _awaitingFieldSelection = false;
          final msg = selectedLocale.value == 'bn_BD'
              ? 'ঠিক আছে, বর্তমান রাইড তথ্য মুছে ফেলা হয়েছে।'
              : 'Okay, I cleared your current ride request draft.';
          await _emitAssistantMessage(msg);
          return;
        }

        final msg = selectedLocale.value == 'bn_BD'
            ? 'বাতিল করার মতো কোনো সক্রিয় রাইড নেই।'
            : 'There is no active ride request to cancel right now.';
        await _emitAssistantMessage(msg);
        return;
      }

      // ═══════════════════════════════════════════════════════════════
      // SAVED TRIP RECALL / SAVE COMMANDS (future call support)
      // ═══════════════════════════════════════════════════════════════
      if (!awaitingConfirmation.value && _isSaveTripCommand(input)) {
        if (bookingData.isNotEmpty) {
          await saveTripPreset(JsonMap.from(bookingData), announce: true);
        } else {
          final msg = selectedLocale.value == 'bn_BD'
              ? 'সেভ করার মতো কোনো রাইড তথ্য এখনো নেই। আগে পিকআপ ও গন্তব্য বলুন।'
              : 'No trip details to save yet. Tell me your pickup and dropoff first.';
          await _emitAssistantMessage(msg);
        }
        return;
      }

      if (!awaitingConfirmation.value &&
          bookingData.isEmpty &&
          _isRecallTripCommand(input)) {
        final match = _findMatchingSavedTrip(input);
        if (match != null) {
          await recallSavedTrip(match);
        } else {
          final msg = selectedLocale.value == 'bn_BD'
              ? 'কোনো সেভ করা ট্রিপ পাওয়া যায়নি। নতুন ট্রিপের পিকআপ ও গন্তব্য বলুন।'
              : 'No saved trips found yet. Tell me where you want to go.';
          await _emitAssistantMessage(msg);
        }
        return;
      }

      // ═══════════════════════════════════════════════════════════════
      // CONFIRMATION STAGE (no Gemini call)
      // ═══════════════════════════════════════════════════════════════
      if (awaitingConfirmation.value) {
        // "Everything is fine" => confirm, unless a field was also named.
        if (_isKeepAsIs(input) && _detectTargetField(input) == null) {
          await _confirmYes();
          return;
        }

        final intent = _service.interpretConfirmation(input);

        if (intent == ConfirmIntent.yes) {
          await _confirmYes();
          return;
        }

        awaitingConfirmation.value = false;

        if (intent == ConfirmIntent.no) {
          final targetField = _detectTargetField(input);
          if (targetField != null) {
            _pendingField = targetField;
            _awaitingFieldSelection = false;
            _resetLocationVerificationIfNeeded(targetField);
            await _askForField(targetField);
          } else {
            _pendingField = null;
            _awaitingFieldSelection = true;
            _fieldSelectionRetries = 0;
            await _askWhichFieldToChange();
          }
          return;
        }

        final targetField = _detectTargetField(input);
        if (targetField != null && _isOnlyFieldKeyword(input, targetField)) {
          _pendingField = targetField;
          _awaitingFieldSelection = false;
          _resetLocationVerificationIfNeeded(targetField);
          await _askForField(targetField);
          return;
        }

        if (targetField != null) {
          _awaitingFieldSelection = false;
          await _applyDirectCorrection(input, targetField);
          return;
        }

        _pendingField = null;
        _awaitingFieldSelection = true;
        _fieldSelectionRetries = 0;
        await _askWhichFieldToChange();
        return;
      }

      // ═══════════════════════════════════════════════════════════════
      // FIELD SELECTION STAGE ("which field do you want to change?")
      // ═══════════════════════════════════════════════════════════════
      if (_awaitingFieldSelection) {
        final targetField = _detectTargetField(input);

        if (targetField != null) {
          _fieldSelectionRetries = 0;
          _awaitingFieldSelection = false;
          if (_isOnlyFieldKeyword(input, targetField)) {
            _pendingField = targetField;
            _resetLocationVerificationIfNeeded(targetField);
            await _askForField(targetField);
            return;
          }
          await _applyDirectCorrection(input, targetField);
          return;
        }

        // User changed their mind: nothing to change -> confirm & finish.
        if (_isKeepAsIs(input)) {
          await _confirmYes();
          return;
        }

        // Loop guard: after 2 failed attempts go back to the summary.
        _fieldSelectionRetries++;
        if (_fieldSelectionRetries >= 2) {
          _fieldSelectionRetries = 0;
          _awaitingFieldSelection = false;
          awaitingConfirmation.value = true;
          await _emitAssistantMessage(_confirmation());
          return;
        }

        await _askWhichFieldToChange();
        return;
      }

      // Direct answer to a specific-field question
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
      await _emitAssistantMessage(reply);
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
        'vehicle', 'যানবাহন', 'গাড়ি', 'বাইক', 'সিএনজি', 'কার', 'bike', 'cng',
        'car',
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
      'schedule_date': {
        'date', 'তারিখ', 'দিন', 'তারিখে',
      },
      'schedule_time': {
        'time', 'সময়', 'কয়টায়',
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

  // -------------------- DATE / TIME HELPERS --------------------

  static const List<String> _bnMonths = [
    'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
    'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
  ];

  static const List<String> _enMonths = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';

  String _todayIso() => _isoDate(DateTime.now());

  /// "আজ", "আগামীকাল", "পরশু", a weekday, "১৫ ডিসেম্বর", "15/12" ...
  /// Returns YYYY-MM-DD or null.
  String? _parseDateInput(String input) =>
      _service.parseDateFromText(_normalizeAllNumbers(input));

  bool _looksLikeNow(String input) => RegExp(
    r'(?<![\u0980-\u09FF])(?:এখনই|এখন)(?![\u0980-\u09FF])|\b(?:now|immediately|asap)\b',
    caseSensitive: false,
  ).hasMatch(input);

  bool _looksRelativeTime(String input) => RegExp(
    r'\d+(?:\.\d+)?\s*(?:মিনিট|ঘণ্টা|ঘন্টা|minutes?|mins?|hours?|hrs?)',
    caseSensitive: false,
  ).hasMatch(_normalizeAllNumbers(input).toLowerCase());

  bool _isRelativeOrNowLabel(String t) =>
      t.trim().toLowerCase() == 'now' || _looksRelativeTime(t);

  String _clockLabel(int h24, int minute) {
    final isPm = h24 >= 12;
    var h = h24 % 12;
    if (h == 0) h = 12;
    return '$h:${minute.toString().padLeft(2, '0')} ${isPm ? 'pm' : 'am'}';
  }

  /// Turns what the user said into ONE clean time label:
  ///   "বিকাল ৪টায়"  -> "4:00 pm"      "সাড়ে ৮টা সকাল" -> "8:30 am"
  ///   "১০ মিনিট পর"  -> "10 মিনিট"      "এখন"           -> "now"
  /// Dates are NOT included, so "১৫ ডিসেম্বর বিকাল ৪টা" gives "4:00 pm".
  String? _timeLabel(String input) {
    final n = _normalizeAllNumbers(input).toLowerCase().trim();
    if (n.isEmpty) return null;

    // Relative time
    final rel = RegExp(
      r'(\d+(?:\.\d+)?)\s*(মিনিট|ঘণ্টা|ঘন্টা|minutes?|mins?|hours?|hrs?)',
    ).firstMatch(n);
    if (rel != null) return rel.group(0)!.trim();

    // Clock time (needs a colon or a টা/am/pm marker so dates don't match)
    final clockRe = RegExp(
      r'(সাড়ে|সোয়া|পৌনে)?\s*(\d{1,2})(?::(\d{2}))?\s*'
      r'(?:(টা|টার|টায়)|(am|pm|a\.m\.|p\.m\.)(?![a-z]))?',
    );
    for (final m in clockRe.allMatches(n)) {
      final hasColon = m.group(3) != null;
      final bnSuffix = m.group(4);
      final latin = m.group(5);
      if (!hasColon && bnSuffix == null && latin == null) continue;

      final rawHour = int.tryParse(m.group(2)!) ?? -1;
      var h = rawHour;
      var minute = int.tryParse(m.group(3) ?? '0') ?? 0;

      final pre = m.group(1);
      if (pre == 'সাড়ে') {
        minute = 30;
      } else if (pre == 'সোয়া') {
        minute = 15;
      } else if (pre == 'পৌনে') {
        h -= 1;
        minute = 45;
      }

      final isNight = n.contains('রাত') || n.contains('night');
      final pmWord = RegExp(r'বিকাল|বিকেল|সন্ধ্যা|রাত|দুপুর|afternoon|evening|night')
          .hasMatch(n);
      final amWord = RegExp(r'সকাল|ভোর|morning').hasMatch(n);
      final isPm = latin == 'pm' || latin == 'p.m.' || (latin == null && pmWord);
      final isAm = latin == 'am' || latin == 'a.m.' || (latin == null && amWord);

      var hh = h;
      if (isNight && latin == null && rawHour >= 1 && rawHour <= 4) {
        hh = h; // "রাত ২টা" = 2 AM
      } else if (isNight && latin == null && rawHour == 12) {
        hh = 0; // "রাত ১২টা" = midnight
      } else if (isPm && !isAm) {
        if (hh < 12) hh += 12; // "দুপুর ১২টা" stays 12
      } else if (isAm && hh == 12) {
        hh = 0;
      }

      if (hh < 0 || hh > 23 || minute < 0 || minute > 59) continue;
      return _clockLabel(hh, minute);
    }

    if (_looksLikeNow(n)) return 'now';
    return null;
  }

  String? _parseTimeInput(String input) => _timeLabel(input);

  /// Minutes since midnight for an absolute label like "4:30 pm",
  /// or null for relative / "now" / unknown labels.
  int? _absoluteClockMinutes(String label) {
    final l = _timeLabel(label);
    if (l == null) return null;
    final m = RegExp(r'^(\d{1,2}):(\d{2})\s*(am|pm)$').firstMatch(l);
    if (m == null) return null;
    var h = int.parse(m.group(1)!) % 12;
    if (m.group(3) == 'pm') h += 12;
    return h * 60 + int.parse(m.group(2)!);
  }

  /// Returns the field to re-ask (and why) when the chosen date is in the
  /// past, or when today's chosen clock time has already passed.
  ({String field, String message})? _scheduleProblem() {
    final dateStr = bookingData['schedule_date']?.toString().trim() ?? '';
    if (dateStr.isEmpty) return null;
    final isBn = selectedLocale.value == 'bn_BD';

    final date = DateTime.tryParse(dateStr);
    if (date == null) {
      return (
      field: 'schedule_date',
      message: isBn
          ? 'তারিখটি বোঝা যায়নি। আবার তারিখ বলুন, যেমন "আজ" বা "১৫ ডিসেম্বর"।'
          : 'I could not understand that date. Please say it again, e.g. "today" or "15 December".',
      );
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);

    if (day.isBefore(today)) {
      return (
      field: 'schedule_date',
      message: isBn
          ? 'এই তারিখটি আগেই পার হয়ে গেছে। আজ বা ভবিষ্যতের একটি তারিখ বলুন।'
          : 'That date has already passed. Please say today or a future date.',
      );
    }

    if (day == today) {
      final timeStr = bookingData['schedule_time']?.toString() ?? '';
      final mins = _absoluteClockMinutes(timeStr);
      if (mins != null && mins < now.hour * 60 + now.minute) {
        return (
        field: 'schedule_time',
        message: isBn
            ? 'আজকের এই সময়টি পার হয়ে গেছে। ভবিষ্যতের একটি সময় বলুন।'
            : 'That time has already passed today. Please say a later time.',
        );
      }
    }
    return null;
  }

  String _dateLabel(String iso, bool bn) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    if (day == today) return bn ? 'আজ' : 'today';
    if (day == DateTime(today.year, today.month, today.day + 1)) {
      return bn ? 'আগামীকাল' : 'tomorrow';
    }
    final months = bn ? _bnMonths : _enMonths;
    final year = day.year == today.year ? '' : ' ${day.year}';
    return '${day.day} ${months[day.month - 1]}$year';
  }

  /// "4:00 pm" -> "বিকাল 4 টা" so Bangla speech reads it naturally.
  String _timeForSpeech(String label, bool bn) {
    final t = label.trim();
    if (!bn) return t;
    if (t.toLowerCase() == 'now') return 'এখনই';
    final m = RegExp(r'^(\d{1,2}):(\d{2})\s*(am|pm)$').firstMatch(t.toLowerCase());
    if (m == null) return t;
    var h24 = int.parse(m.group(1)!) % 12;
    if (m.group(3) == 'pm') h24 += 12;
    final minute = int.parse(m.group(2)!);
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;

    final String period;
    if (h24 < 4) {
      period = 'রাত';
    } else if (h24 < 6) {
      period = 'ভোর';
    } else if (h24 < 12) {
      period = 'সকাল';
    } else if (h24 < 15) {
      period = 'দুপুর';
    } else if (h24 < 18) {
      period = 'বিকাল';
    } else if (h24 < 20) {
      period = 'সন্ধ্যা';
    } else {
      period = 'রাত';
    }
    return '$period $h12 টা${minute == 0 ? '' : ' $minute মিনিট'}';
  }

  // -------------------- INSTANT MAP CHECK --------------------

  LocationController _locationController() =>
      Get.isRegistered<LocationController>()
          ? Get.find<LocationController>()
          : Get.put(LocationController());

  /// Tells the user right away that a place isn't on the map, and asks
  /// for it again.
  Future<void> _handleLocationNotFound(bool isPickup) async {
    final nameKey = isPickup ? 'pickup_location' : 'dropoff_location';
    final bad = bookingData[nameKey]?.toString() ?? '';

    bookingData[nameKey] = null;
    bookingData[isPickup ? 'pickup_lat' : 'dropoff_lat'] = null;
    bookingData[isPickup ? 'pickup_lng' : 'dropoff_lng'] = null;
    bookingData[isPickup ? 'pickup_verified_address' : 'dropoff_verified_address'] =
    null;
    _pendingField = nameKey;
    _awaitingFieldSelection = false;

    final isBn = selectedLocale.value == 'bn_BD';
    final String msg;
    if (isPickup) {
      msg = isBn
          ? (bad.isNotEmpty
          ? '"$bad" — এই পিকআপ লোকেশনটি ম্যাপে পাওয়া যায়নি। সঠিক বা কাছের কোনো জায়গার নাম বলুন।'
          : 'পিকআপ লোকেশনটি ম্যাপে পাওয়া যায়নি। সঠিক বা কাছের কোনো জায়গার নাম বলুন।')
          : (bad.isNotEmpty
          ? 'Could not find "$bad" on the map. Please say a valid pickup place or nearby landmark.'
          : 'Could not verify your pickup location on the map. Please say a valid place.');
    } else {
      msg = isBn
          ? (bad.isNotEmpty
          ? '"$bad" — এই গন্তব্যটি ম্যাপে পাওয়া যায়নি। সঠিক গন্তব্যের নাম বলুন।'
          : 'গন্তব্যটি ম্যাপে পাওয়া যায়নি। সঠিক গন্তব্যের নাম বলুন।')
          : (bad.isNotEmpty
          ? 'Could not find "$bad" on the map. Please say a valid destination.'
          : 'Could not verify your destination on the map. Please say a valid place.');
    }
    await _emitAssistantMessage(msg);
  }

  /// Verifies typed pickup/dropoff places on the map as soon as they are
  /// known (not only at the end). Returns false after telling the user
  /// that a place was not found. Current-location (GPS) is resolved later.
  Future<bool> _verifyTypedLocationsEarly() async {
    for (final isPickup in const [true, false]) {
      final nameKey = isPickup ? 'pickup_location' : 'dropoff_location';
      final useCurrentKey = isPickup
          ? 'pickup_use_current_location'
          : 'dropoff_use_current_location';
      final latKey = isPickup ? 'pickup_lat' : 'dropoff_lat';
      final lngKey = isPickup ? 'pickup_lng' : 'dropoff_lng';

      if (bookingData[useCurrentKey] == true) continue;
      final name = bookingData[nameKey]?.toString().trim() ?? '';
      if (name.isEmpty) continue;
      if (bookingData[latKey] != null && bookingData[lngKey] != null) continue;

      statusText.value = selectedLocale.value == 'bn_BD'
          ? 'ম্যাপে লোকেশন যাচাই করা হচ্ছে...'
          : 'Checking location on map...';

      final ok = await _verifySingleLocation(
        locCtrl: _locationController(),
        isPickup: isPickup,
      );
      if (!ok) {
        await _handleLocationNotFound(isPickup);
        return false;
      }
    }
    return true;
  }

  List<String> _parseExcludedDays(String input) {
    final l = _normalizeAllNumbers(input).toLowerCase().trim();

    const noExcludePhrases = <String>[
      'না', 'কোনো বার না', 'কোন বার না', 'কোনো দিন না', 'কোন দিন না',
      'কোনো বার বাদ না', 'কোন বার বাদ না', 'কোনো দিন বাদ না',
      'কোন দিন বাদ না', 'বাদ দেব না', 'বাদ দিব না', 'কিছু না',
      'সব দিন', 'সব বার', 'সবদিন', 'সববার', 'সব দিনই',
      'সব দিন চলবে', 'সব দিন যাব', 'no', 'none', 'nothing',
      'no day', 'no days', 'all days',
    ];

    if (noExcludePhrases.any((phrase) => l == phrase || l.contains(phrase))) {
      return const <String>[];
    }

    final found = <String>[];
    void addDay(String bnName, List<String> keys) {
      if (keys.any(l.contains) && !found.contains(bnName)) found.add(bnName);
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
      bookingData.remove('pickup_osm_display');
    } else if (field == 'dropoff_location') {
      bookingData['dropoff_lat'] = null;
      bookingData['dropoff_lng'] = null;
      bookingData['dropoff_verified_address'] = null;
      bookingData.remove('dropoff_location_query');
      bookingData.remove('dropoff_osm_display');
    }
    _locationsVerified = false;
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

  // ─────────────────────────────────────────────────────────────────
  // CACHED GEMINI CALL
  // ─────────────────────────────────────────────────────────────────

  /// The part of the booking Gemini should know about. Internal keys
  /// (lat/lng, OSM display strings, etc.) are left out.
  JsonMap _stateForPrompt() {
    const keys = <String>[
      'ride_type', 'pool_type', 'vehicle_type',
      'pickup_location', 'dropoff_location',
      'pickup_use_current_location', 'dropoff_use_current_location',
      'women_only', 'schedule_date', 'schedule_time', 'excluded_days',
    ];
    return {
      for (final k in keys)
        if (bookingData[k] != null) k: bookingData[k],
    };
  }

  String? _lastAssistantQuestion() {
    for (final m in conversation.reversed) {
      if (m.role == AiRole.assistant) return m.text;
    }
    return null;
  }

  bool get _hasGeminiKey => (geminiApiKey?.trim() ?? '').isNotEmpty;

  /// Calls Gemini with the booking state + last question as context.
  /// The cache key includes that context (same words can mean different
  /// things), and only SUCCESSFUL Gemini results are cached.
  Future<JsonMap> _cachedGeminiExtract(String input, {String? field}) async {
    final state = _stateForPrompt();
    final pending = field ?? _pendingField;
    final cacheKey =
        '${pending ?? ''}|${jsonEncode(state)}|${input.toLowerCase().trim()}';

    final cached = _extractionCache[cacheKey];
    if (cached != null) {
      debugPrint('⚡ Cache hit for extraction: "$cacheKey"');
      return JsonMap.from(cached);
    }

    if (!_hasGeminiKey) return _service.parseBookingCommand(input);

    try {
      final extracted = await _service.callGeminiForJson(
        transcript: input,
        apiKey: geminiApiKey!.trim(),
        model: geminiModel,
        currentState: state,
        learnedContext: _buildLearnedContext(),
        lastQuestion: _lastAssistantQuestion(),
        pendingField: pending,
      );

      _extractionCache[cacheKey] = JsonMap.from(extracted);
      // Cap cache size so it doesn't grow unbounded over a long session.
      if (_extractionCache.length > 50) {
        _extractionCache.remove(_extractionCache.keys.first);
      }
      return extracted;
    } catch (e) {
      debugPrint('AI parsing error; using local parser: $e');
      // Failures are NOT cached.
      return _service.parseBookingCommand(input);
    }
  }

  /// Asks Gemini for help ONLY when the local parser could not
  /// understand a direct answer. Returns null if no API key is set.
  Future<JsonMap?> _aiAssist(String input, String field) async {
    if (!_hasGeminiKey) return null;
    try {
      return await _cachedGeminiExtract(input, field: field);
    } catch (_) {
      return null;
    }
  }

  // -------------------- EXTRACTION --------------------

  Future<void> _runExtraction(String input) async {
    // Gemini now receives the booking state and the last question, so it
    // only needs the latest reply, not a replay of the whole history.
    final extracted = await _cachedGeminiExtract(input);
    _merge(extracted);
    await _advanceAfterExtraction();
  }

  // -------------------- DIRECT CORRECTION --------------------

  Future<void> _applyDirectCorrection(String input, String field) async {
    final normalized = _normalizeAllNumbers(input);
    final cleaned = _service.cleanLocationName(normalized);
    final rejectIntent = _service.interpretConfirmation(normalized);

    switch (field) {
      case 'pickup_location':
        if (rejectIntent == ConfirmIntent.no) {
          _pendingField = field;
          _resetLocationVerificationIfNeeded(field);
          await _askForField(field);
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
          await _askForField(field);
          return;
        }
        break;

      case 'dropoff_location':
        if (rejectIntent == ConfirmIntent.no) {
          _pendingField = field;
          _resetLocationVerificationIfNeeded(field);
          await _askForField(field);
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
          await _askForField(field);
          return;
        }
        break;

      case 'vehicle_type':
      // Local parser first (free + instant); Gemini only if it fails.
        dynamic v = _service.parseBookingCommand(normalized)['vehicle_type'];
        v ??= (await _aiAssist(normalized, field))?['vehicle_type'];
        if (v != null) {
          bookingData['vehicle_type'] = v;
          if (v == 'bike') bookingData.remove('women_only');
        } else {
          _pendingField = field;
          await _askForField(field);
          return;
        }
        break;

      case 'women_only':
        final w = _parseWomenModeDirect(normalized);
        if (w != null) {
          bookingData['women_only'] = w;
        } else {
          _pendingField = field;
          await _askForField(field);
          return;
        }
        break;

      case 'pool_type':
        String? p = _parsePoolTypeDirect(normalized);
        p ??= (await _aiAssist(normalized, field))?['pool_type']?.toString();
        if (p != null) {
          bookingData['pool_type'] = p;
          if (p != 'full_month') bookingData.remove('excluded_days');
        } else {
          _pendingField = field;
          await _askForField(field);
          return;
        }
        break;

      case 'schedule_date':
        String? dIso = _parseDateInput(normalized);
        if (dIso == null &&
            (_looksLikeNow(normalized) || _looksRelativeTime(normalized))) {
          dIso = _todayIso();
        }
        if (dIso != null) {
          bookingData['schedule_date'] = dIso;
          // The user may have given the time too ("আগামীকাল বিকাল ৪টা").
          final alreadyHasTime =
              (bookingData['schedule_time']?.toString().trim() ?? '')
                  .isNotEmpty;
          if (!alreadyHasTime) {
            final tLabel = _timeLabel(normalized);
            if (tLabel != null) bookingData['schedule_time'] = tLabel;
          }
        } else {
          _pendingField = field;
          await _askForField(field);
          return;
        }
        break;

      case 'schedule_time':
        String? t = _parseTimeInput(normalized);
        if (t == null) {
          final ai = await _aiAssist(normalized, field);
          final label = ai?['schedule_time']?.toString();
          if (label != null && label.trim().isNotEmpty) {
            t = _parseTimeInput(label) ?? label.trim();
          }
        }
        if (t != null) {
          bookingData['schedule_time'] = t;
          // "আগামীকাল বিকাল ৪টা" / "১৫ ডিসেম্বর ৫টা": take the date too.
          final dFromInput = _parseDateInput(normalized);
          if (_isRelativeOrNowLabel(t)) {
            bookingData['schedule_date'] = _todayIso(); // relative = from now
          } else if (dFromInput != null) {
            bookingData['schedule_date'] = dFromInput;
          }
        } else {
          _pendingField = field;
          await _askForField(field);
          return;
        }
        break;

      case 'excluded_days':
        bookingData['excluded_days'] = _parseExcludedDays(normalized);
        break;

      case 'ride_type':
        dynamic r = _service.parseBookingCommand(normalized)['ride_type'];
        r ??= (await _aiAssist(normalized, field))?['ride_type'];
        if (r != null) {
          bookingData['ride_type'] = r;
          if (r == 'intercity') {
            bookingData['vehicle_type'] = 'car';
            bookingData['pool_type'] = null;
            bookingData.remove('excluded_days');
            bookingData.remove('start_after_minutes');
            bookingData.remove('scheduled_time_iso');
          } else if (r == 'ride_share') {
            bookingData['pool_type'] = null;
            bookingData.remove('excluded_days');
            bookingData.remove('start_after_minutes');
            bookingData.remove('scheduled_time_iso');
          }
        } else {
          _pendingField = field;
          await _askForField(field);
          return;
        }
        break;
    }

    _pendingField = null;
    await _advanceAfterExtraction();
  }

  // -------------------- ADVANCE PIPELINE --------------------

  Future<void> _advanceAfterExtraction() async {
    // 1) Tell the user INSTANTLY if a typed place isn't on the map.
    if (!await _verifyTypedLocationsEarly()) return;

    // 2) Past date / already-passed time today -> say so and ask again.
    final problem = _scheduleProblem();
    if (problem != null) {
      if (problem.field == 'schedule_date') {
        bookingData.remove('schedule_date');
      } else {
        bookingData.remove('schedule_time');
      }
      _pendingField = problem.field;
      _awaitingFieldSelection = false;
      await _emitAssistantMessage(problem.message);
      return;
    }

    final missing = _orderedMissingFields();
    generatedJson.value = JsonMap.from(bookingData);

    if (missing.isNotEmpty) {
      // Typed places were already verified above; GPS places are resolved
      // once at the end, when every field is filled.
      final next = missing.first;
      _pendingField = next;
      _awaitingFieldSelection = false;
      await _askForField(next);
      return;
    }

    // All fields complete — verify locations (only once per booking).
    if (!_locationsVerified) {
      final verified = await _verifyLocationsOnMap();
      if (!verified) return;
      _locationsVerified = true;
    }

    _pendingField = null;
    _awaitingFieldSelection = false;
    _fieldSelectionRetries = 0;
    generatedJson.value = JsonMap.from(bookingData);
    awaitingConfirmation.value = true;
    final summary = _confirmation();
    await _emitAssistantMessage(summary);
  }

  // -------------------- LOCATION VERIFICATION --------------------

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
      await _emitAssistantMessage(msg);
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
      await _emitAssistantMessage(msg);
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

    var rawName = _normalizeAllNumbers(
      bookingData[nameKey]?.toString().trim() ?? '',
    );
    if (rawName.isEmpty) return false;

    // LEARNED ALIASES & SAVED ADDRESSES: resolve "home"/"বাসা"/"office"/"অফিস"
    // or previously verified spoken place names instantly.
    final lowerName = rawName.toLowerCase();
    for (final saved in _userSavedAddresses) {
      final label = saved['label']?.toString().trim().toLowerCase() ?? '';
      final addr = saved['address']?.toString().trim() ?? '';
      if (addr.isEmpty) continue;
      final isHomeMatch =
          label == 'home' && (lowerName == 'home' || rawName == 'বাসা' || rawName == 'বাড়ি');
      final isOfficeMatch =
          label == 'office' && (lowerName == 'office' || rawName == 'অফিস');
      if (lowerName == label || isHomeMatch || isOfficeMatch) {
        rawName = addr;
        bookingData[nameKey] = addr;
        break;
      }
    }

    final aliases = _learnedProfile['place_aliases'];
    if (aliases is Map && aliases[rawName.toLowerCase()] is Map) {
      final alias = Map<String, dynamic>.from(aliases[rawName.toLowerCase()] as Map);
      final lat = (alias['lat'] as num?)?.toDouble();
      final lng = (alias['lng'] as num?)?.toDouble();
      final display = alias['display_name']?.toString();
      if (lat != null && lng != null) {
        bookingData[verifiedAddrKey] = rawName;
        bookingData['${nameKey}_osm_display'] = display ?? rawName;
        bookingData[latKey] = lat;
        bookingData[lngKey] = lng;
        bookingData['${nameKey}_query'] = rawName;
        return true;
      }
    }

    // CACHE HIT: skip network call if we've seen this exact place.
    final cacheKey = '$nameKey::$rawName';
    if (_locationCache.containsKey(cacheKey)) {
      final cached = _locationCache[cacheKey];
      if (cached != null) {
        bookingData[verifiedAddrKey] = rawName;
        bookingData['${nameKey}_osm_display'] =
            cached['display_name']?.toString();
        bookingData[latKey] = double.tryParse(cached['lat']?.toString() ?? '');
        bookingData[lngKey] = double.tryParse(cached['lon']?.toString() ?? '');
        bookingData['${nameKey}_query'] = rawName;
        return true;
      }
      return false;
    }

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

    if (matches.isEmpty) {
      _locationCache[cacheKey] = null; // negative cache
      return false;
    }

    final bestMatch = _pickBestPlaceMatch(rawName, matches) ?? matches.first;
    final lat = double.tryParse(bestMatch['lat']?.toString() ?? '');
    final lng = double.tryParse(bestMatch['lon']?.toString() ?? '');
    if (lat == null || lng == null) {
      _locationCache[cacheKey] = null;
      return false;
    }

    final displayName = bestMatch['display_name']?.toString().trim();

    bookingData['${nameKey}_query'] = rawName;
    bookingData[verifiedAddrKey] = rawName;
    bookingData['${nameKey}_osm_display'] = displayName;
    bookingData[latKey] = lat;
    bookingData[lngKey] = lng;

    _locationCache[cacheKey] = bestMatch;
    unawaited(
      _recordLearnedPlaceAlias(rawName, displayName ?? rawName, lat, lng),
    );
    return true;
  }

  List<String> _buildSearchQueries(String rawName) {
    final out = <String>[];
    void addQuery(String? q) {
      if (q == null) return;
      final trimmed =
      _normalizeAllNumbers(q).trim().replaceAll(RegExp(r'\s+'), ' ');
      if (trimmed.isNotEmpty && !out.contains(trimmed)) out.add(trimmed);
    }

    addQuery(rawName);

    final withoutFiller = rawName
        .replaceAll(
      RegExp(r'\b(নাম্বার|নম্বর|এলাকা|গোল চত্বর|মোড়|সেক্টর|ব্লক)\b'),
      ' ',
    )
        .trim();
    addQuery(withoutFiller);
    addQuery(_banglaToEnglishPlaceQuery(rawName));
    addQuery(_banglaToEnglishPlaceQuery(withoutFiller));
    return out;
  }

  String _banglaToEnglishPlaceQuery(String input) {
    var text = _normalizeAllNumbers(input).trim();
    const placeMap = <String, String>{
      'মিরপুর': 'Mirpur', 'উত্তরা': 'Uttara', 'ধানমন্ডি': 'Dhanmondi',
      'গুলশান': 'Gulshan', 'বনানী': 'Banani', 'মহাখালী': 'Mohakhali',
      'ফার্মগেট': 'Farmgate', 'মোহাম্মদপুর': 'Mohammadpur', 'বাড্ডা': 'Badda',
      'রামপুরা': 'Rampura', 'যাত্রাবাড়ী': 'Jatrabari', 'মতিঝিল': 'Motijheel',
      'শাহবাগ': 'Shahbagh', 'নিউমার্কেট': 'New Market',
      'নিউ মার্কেট': 'New Market', 'আজিমপুর': 'Azimpur',
      'লালবাগ': 'Lalbagh', 'সদরঘাট': 'Sadarghat', 'খিলগাঁও': 'Khilgaon',
      'মালিবাগ': 'Malibagh', 'শান্তিনগর': 'Shantinagar',
      'কাকরাইল': 'Kakrail', 'তেজগাঁও': 'Tejgaon',
      'ক্যান্টনমেন্ট': 'Cantonment', 'এয়ারপোর্ট': 'Airport',
      'সাভার': 'Savar', 'গাজীপুর': 'Gazipur', 'নারায়ণগঞ্জ': 'Narayanganj',
      'নয়াবাজার': 'Nayabazar', 'কলাবাগান': 'Kalabagan',
      'শ্যামলী': 'Shyamoli', 'কল্যাণপুর': 'Kallyanpur',
      'গাবতলী': 'Gabtoli', 'আগারগাঁও': 'Agargaon',
      'কাজিপাড়া': 'Kazipara', 'শেওড়াপাড়া': 'Shewrapara',
      'পল্লবী': 'Pallabi', 'রূপনগর': 'Rupnagar',
      'দক্ষিণখান': 'Dakshin Khan', 'উত্তরখান': 'Uttar Khan',
      'খিলক্ষেত': 'Khilkhet', 'বসুন্ধরা': 'Bashundhara', 'কুড়িল': 'Kuril',
      'সেক্টর': 'Sector', 'ব্লক': 'Block', 'রোড': 'Road',
      'ঢাকা': 'Dhaka', 'চট্টগ্রাম': 'Chattogram', 'সিলেট': 'Sylhet',
      'রাজশাহী': 'Rajshahi', 'খুলনা': 'Khulna', 'রংপুর': 'Rangpur',
      'বরিশাল': 'Barishal', 'ময়মনসিংহ': 'Mymensingh', 'কুমিল্লা': 'Cumilla',
      'কক্সবাজার': 'Coxs Bazar', 'জামালপুর': 'Jamalpur',
      'সরিষাবাড়ী': 'Sarishabari',
    };
    placeMap.forEach((bn, en) => text = text.replaceAll(bn, ' $en '));
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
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
        if (hay.contains(token)) score += 12;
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

    // Women Mode exists for CNG and car (intercity is always car), for
    // every ride type, same as the booking screen. Bike has no women mode.
    final effectiveVehicle = bookingData['ride_type'] == 'intercity'
        ? 'car'
        : bookingData['vehicle_type'];
    if ((effectiveVehicle == 'cng' || effectiveVehicle == 'car') &&
        !bookingData.containsKey('women_only')) {
      m.add('women_only');
    }

    if (bookingData['ride_type'] == 'carpooling' &&
        bookingData['pool_type'] == null) {
      m.add('pool_type');
    }

    final dateStr = bookingData['schedule_date']?.toString().trim() ?? '';
    if (dateStr.isEmpty) m.add('schedule_date');

    final timeStr = bookingData['schedule_time']?.toString().trim() ?? '';
    if (timeStr.isEmpty) m.add('schedule_time');

    if (bookingData['ride_type'] == 'carpooling' &&
        bookingData['pool_type'] == 'full_month' &&
        !bookingData.containsKey('excluded_days')) {
      m.add('excluded_days');
    }

    return m;
  }

  Future<void> _askForField(String field) async {
    final q = _questionForField(field);
    await _emitAssistantMessage(q);
  }

  Future<void> _askWhichFieldToChange() async {
    final reply = selectedLocale.value == 'bn_BD'
        ? 'কোন তথ্যটি পরিবর্তন করতে চান? পিকআপ, গন্তব্য, যানবাহন, ওমেন মোড, তারিখ, সময়, বার, নাকি রাইডের ধরন? কিছু পরিবর্তন করতে না চাইলে "সব ঠিক আছে" বলুন।'
        : 'Which field would you like to change: pickup, dropoff, vehicle, women mode, date, time, days, or ride type? If nothing needs changing, say "all good".';
    await _emitAssistantMessage(reply);
  }

  String? _detectTargetField(String input) {
    final l = input.toLowerCase();
    bool has(List<String> words) => words.any(l.contains);

    if (has(const ['pickup', 'pick up', 'pick-up', 'পিকআপ', 'উঠা', 'তোলা'])) {
      return 'pickup_location';
    }
    if (has(const [
      'dropoff', 'drop off', 'drop-off', 'drop', 'destination',
      'গন্তব্য', 'নামা', 'নামব',
    ])) {
      return 'dropoff_location';
    }
    if (has(const [
      'women mode', 'women', 'woman', 'female', 'ladies',
      'ওমেন', 'মহিলা', 'নারী', 'লেডিস',
    ])) {
      return 'women_only';
    }
    if (has(const ['schedule_date', 'তারিখ']) ||
        RegExp(r'\bdate\b').hasMatch(l)) {
      return 'schedule_date';
    }
    if (has(const ['schedule_time', 'time', 'সময়', 'কয়টায়'])) {
      return 'schedule_time';
    }
    if (has(const ['excluded_days', 'days', 'বার', 'দিন', 'ছুটি', 'বাদ'])) {
      return 'excluded_days';
    }
    if (has(const [
      'vehicle', 'যানবাহন', 'গাড়ি', 'বাইক', 'সিএনজি', 'কার',
      'bike', 'cng', 'car',
    ])) {
      return 'vehicle_type';
    }
    if (has(const [
      'ride type', 'carpool', 'intercity', 'share',
      'রাইডের ধরন', 'কারপুল', 'ইন্টারসিটি',
    ])) {
      return 'ride_type';
    }
    if (has(const ['pool', 'single day', 'full month', 'দৈনিক', 'মাসিক'])) {
      return 'pool_type';
    }
    return null;
  }

  Future<void> _finalizeBooking() async {
    awaitingConfirmation.value = false;
    _pendingField = null;
    _awaitingFieldSelection = false;
    _fieldSelectionRetries = 0;
    bookingConfirmed.value = true;
    final result = JsonMap.from(bookingData);
    result['intent'] = 'book_ride';
    result['auto_submit'] = true;

    if (result['ride_type'] != 'carpooling') {
      result.remove('pool_type');
      result.remove('excluded_days');
      result.remove('end_date');
      result.remove('evening_pickup');
      result.remove('morning_pickup');
    }

    final finalVehicle =
    result['ride_type'] == 'intercity' ? 'car' : result['vehicle_type'];
    if (finalVehicle != 'cng' && finalVehicle != 'car') {
      result.remove('women_only');
    }

    result['raw_transcript'] = conversation
        .where((m) => m.role == AiRole.user)
        .map((m) => m.text)
        .join(' | ');
    generatedJson.value = result;
    await saveTripPreset(result);
    unawaited(_recordLearnedPreferences(result));

    final targetTime = _resolveTargetPostTime(result);
    if (targetTime != null) {
      result['target_post_iso'] = targetTime.toIso8601String();
      _startScheduledCountdownTo(result, targetTime);
      unawaited(
        StorageService.savePendingScheduledBooking(_currentUserId, result),
      );
      final remainingMins =
          (targetTime.difference(DateTime.now()).inSeconds / 60).ceil();
      statusText.value = 'Scheduled';
      final pickup = (result['pickup_location'] ?? '').toString();
      final dropoff = (result['dropoff_location'] ?? '').toString();
      final reply = selectedLocale.value == 'bn_BD'
          ? 'নিশ্চিত! নির্ধারিত সময়ে (${_toBanglaDigits(remainingMins.toString())} মিনিট পর) আপনার ট্রিপ ($pickup থেকে $dropoff) স্বয়ংক্রিয়ভাবে পোস্ট হবে। চাইলে এখনই পোস্ট বা বাতিল করতে পারেন।'
          : 'Confirmed! Your trip ($pickup → $dropoff) is saved and will post automatically at the scheduled time. You can Post Instantly or Cancel anytime.';
      conversation.add(AiChatMessage(role: AiRole.assistant, text: reply));
      _clearActiveDraftAfterFinalize();
      await speak(reply);
      openAgentSheet();
      return;
    }

    statusText.value = 'Booking details confirmed';
    final fare = _estimateBookingFare();
    final rideLabel = selectedLocale.value == 'bn_BD'
        ? _bnRideName(result['ride_type']?.toString())
        : (result['ride_type'] ?? 'ride_share')
            .toString()
            .replaceAll('_', ' ');
    final pickup = (result['pickup_location'] ?? '').toString();
    final dropoff = (result['dropoff_location'] ?? '').toString();
    final fareText = fare != null
        ? (selectedLocale.value == 'bn_BD'
            ? ' (${_toBanglaDigits(fare.finalFare.toString())} টাকা)'
            : ' (৳${fare.finalFare})')
        : '';
    final reply = selectedLocale.value == 'bn_BD'
        ? 'ধন্যবাদ! আপনার $rideLabel ট্রিপ ($pickup থেকে $dropoff$fareText) পাঠানো হয়েছে এবং ভবিষ্যতের জন্য সেভ করা হয়েছে।'
        : 'Booked your $rideLabel trip ($pickup → $dropoff$fareText) and saved it for future calls.';
    conversation.add(AiChatMessage(role: AiRole.assistant, text: reply));
    onBookingJsonReady?.call(result);
    _clearActiveDraftAfterFinalize();
    await speak(reply);
    openAgentSheet();
  }

  void _clearActiveDraftAfterFinalize() {
    bookingData.clear();
    _locationsVerified = false;
    _pendingField = null;
    _awaitingFieldSelection = false;
    _fieldSelectionRetries = 0;
  }

  Future<void> clearAllSavedTrips() async {
    savedTrips.clear();
    await _persistSavedTrips();
  }

  DateTime? _resolveTargetPostTime(JsonMap data) {
    final now = DateTime.now();

    final directMin = (data['start_after_minutes'] as num?)?.toInt() ?? 0;
    if (directMin > 0) {
      return now.add(Duration(minutes: directMin));
    }

    final rawTime = data['schedule_time']?.toString().toLowerCase() ?? '';
    final minMatch = RegExp(r'(\d+)\s*(?:min|mins|minute|minutes|মিনিট)')
        .firstMatch(rawTime);
    if (minMatch != null) {
      final m = int.tryParse(minMatch.group(1) ?? '') ?? 0;
      if (m > 0) return now.add(Duration(minutes: m));
    }
    final hrMatch = RegExp(r'(\d+)\s*(?:hr|hrs|hour|hours|ঘণ্টা|ঘন্টা)')
        .firstMatch(rawTime);
    if (hrMatch != null) {
      final h = int.tryParse(hrMatch.group(1) ?? '') ?? 0;
      if (h > 0) return now.add(Duration(hours: h));
    }

    final isoRaw = data['scheduled_time_iso']?.toString() ?? '';
    if (isoRaw.isNotEmpty) {
      final parsedIso = DateTime.tryParse(isoRaw);
      if (parsedIso != null &&
          parsedIso.difference(now).inSeconds >= 60) {
        return parsedIso;
      }
    }

    final dateRaw = data['schedule_date']?.toString() ?? '';
    if (dateRaw.isNotEmpty) {
      final parsedDate = DateTime.tryParse(dateRaw);
      if (parsedDate != null) {
        final parsedTime = _parseClockTime(rawTime);
        final target = DateTime(
          parsedDate.year,
          parsedDate.month,
          parsedDate.day,
          parsedTime?.hour ?? 9,
          parsedTime?.minute ?? 0,
        );
        if (target.difference(now).inSeconds >= 60) {
          return target;
        }
      }
    }

    return null;
  }

  ({int hour, int minute})? _parseClockTime(String raw) {
    if (raw.isEmpty || raw.contains('now') || raw.contains('এখন')) {
      return null;
    }
    final normalized = _normalizeAllNumbers(raw.toLowerCase());
    final match = RegExp(r'(\d{1,2})(?::(\d{2}))?').firstMatch(normalized);
    if (match == null) return null;

    var hour = int.tryParse(match.group(1) ?? '') ?? 0;
    final minute = int.tryParse(match.group(2) ?? '0') ?? 0;
    final isPm = normalized.contains('pm') ||
        normalized.contains('বিকাল') ||
        normalized.contains('বিকেল') ||
        normalized.contains('সন্ধ্যা') ||
        normalized.contains('দুপুর') ||
        normalized.contains('রাত');

    if (isPm && hour < 12) hour += 12;
    if (!isPm && hour == 12) hour = 0;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return (hour: hour, minute: minute);
  }

  void _startScheduledCountdownTo(JsonMap booking, DateTime targetTime) {
    _scheduledTimer?.cancel();
    pendingScheduledBooking.value = JsonMap.from(booking);

    void updateRemaining() {
      final secs = targetTime.difference(DateTime.now()).inSeconds;
      if (secs <= 0) {
        _scheduledTimer?.cancel();
        _scheduledTimer = null;
        unawaited(postScheduledNow());
      } else {
        scheduledRemainingSeconds.value = secs;
      }
    }

    updateRemaining();
    _scheduledTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => updateRemaining(),
    );
  }

  Future<void> postScheduledNow() async {
    final pending = pendingScheduledBooking.value;
    if (pending == null) return;

    _scheduledTimer?.cancel();
    _scheduledTimer = null;
    pendingScheduledBooking.value = null;
    scheduledRemainingSeconds.value = 0;
    await StorageService.clearPendingScheduledBooking(_currentUserId);

    final result = JsonMap.from(pending);
    result.remove('target_post_iso');
    result['auto_submit'] = true;
    statusText.value = 'Posting ride now...';

    final msg = selectedLocale.value == 'bn_BD'
        ? 'আপনার নির্ধারিত রাইডটি এখন পোস্ট করা হচ্ছে!'
        : 'Posting your scheduled ride now!';
    conversation.add(AiChatMessage(role: AiRole.assistant, text: msg));
    onBookingJsonReady?.call(result);
    await speak(msg);
  }

  Future<void> cancelScheduledBooking() async {
    if (pendingScheduledBooking.value == null) return;

    _scheduledTimer?.cancel();
    _scheduledTimer = null;
    pendingScheduledBooking.value = null;
    scheduledRemainingSeconds.value = 0;
    await StorageService.clearPendingScheduledBooking(_currentUserId);
    statusText.value = 'Scheduled ride canceled';

    final msg = selectedLocale.value == 'bn_BD'
        ? 'নির্ধারিত রাইড পোস্টটি বাতিল করা হয়েছে।'
        : 'Scheduled ride post canceled.';
    await _emitAssistantMessage(msg);
  }

  FareBreakdown? _estimateBookingFare() {
    final pLat = (bookingData['pickup_lat'] as num?)?.toDouble();
    final pLng = (bookingData['pickup_lng'] as num?)?.toDouble();
    final dLat = (bookingData['dropoff_lat'] as num?)?.toDouble();
    final dLng = (bookingData['dropoff_lng'] as num?)?.toDouble();
    if (pLat == null || pLng == null || dLat == null || dLng == null) {
      return null;
    }

    final rideType = bookingData['ride_type']?.toString() ?? 'ride_share';
    final vehicleType = bookingData['vehicle_type']?.toString() ?? 'car';
    return FareCalculator.calculateFromPoints(
      pickup: LatLng(pLat, pLng),
      dropoff: LatLng(dLat, dLng),
      rideType: rideType,
      vehicleType: vehicleType,
    );
  }

  bool _isCancelRideCommand(String text, {required bool isAwaitingConfirm}) {
    final lower = text.toLowerCase().trim();
    if (lower.contains("don't cancel") ||
        lower.contains('do not cancel') ||
        text.contains('বাতিল না') ||
        text.contains('ক্যানসেল না')) {
      return false;
    }

    return lower.contains('cancel') ||
        lower.contains('stop ride') ||
        text.contains('বাতিল') ||
        text.contains('ক্যানসেল') ||
        text.contains('ক্যান্সেল');
  }

  Future<bool?> _tryCancelActiveRideViaHome() async {
    if (!Get.isRegistered<HomeController>()) return null;
    final home = Get.find<HomeController>();
    await home.refreshActiveRequest(silent: true);
    if (home.activeRequest.value == null) return null;
    return home.cancelActiveRequest();
  }

  bool _isSaveTripCommand(String text) {
    final lower = text.toLowerCase();
    return lower.contains('save this') ||
        lower.contains('save trip') ||
        lower.contains('save ride') ||
        lower.contains('for future') ||
        text.contains('সেভ') ||
        text.contains('ভবিষ্যতের');
  }

  bool _isRecallTripCommand(String text) {
    final lower = text.toLowerCase();
    return lower.contains('repeat') ||
        lower.contains('last ride') ||
        lower.contains('last trip') ||
        lower.contains('saved trip') ||
        lower.contains('saved ride') ||
        text.contains('আগের') ||
        text.contains('সেভ করা');
  }

  JsonMap? _findMatchingSavedTrip(String text) {
    if (savedTrips.isEmpty) return null;
    final lower = text.toLowerCase();
    String? wantedType;
    if (lower.contains('carpool') || text.contains('কারপুল')) {
      wantedType = 'carpooling';
    } else if (lower.contains('intercity') || text.contains('ইন্টারসিটি')) {
      wantedType = 'intercity';
    } else if (lower.contains('ride share') || text.contains('রাইড')) {
      wantedType = 'ride_share';
    }
    if (wantedType != null) {
      for (final item in savedTrips) {
        if (item['ride_type'] == wantedType) return item;
      }
    }
    return savedTrips.first;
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
      'ride_type', 'pool_type', 'vehicle_type',
      'pickup_location', 'dropoff_location',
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

    final rawSchedule = values['schedule_time'];
    if (rawSchedule != null && rawSchedule.toString().trim().isNotEmpty) {
      bookingData['schedule_time'] = rawSchedule.toString().trim();
    }

    final rawDate = values['schedule_date']?.toString().trim();
    if (rawDate != null && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(rawDate)) {
      bookingData['schedule_date'] = rawDate;
    }

    if (values.containsKey('excluded_days') && values['excluded_days'] != null) {
      bookingData['excluded_days'] = values['excluded_days'];
    }

    if (_pendingField == 'women_only' || values['women_only'] == true) {
      bookingData['women_only'] = values['women_only'] == true;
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
      bookingData.remove('excluded_days');
      bookingData.remove('start_after_minutes');
      bookingData.remove('scheduled_time_iso');
    } else if (bookingData['ride_type'] == 'ride_share') {
      bookingData['pool_type'] = null;
      bookingData.remove('excluded_days');
      bookingData.remove('start_after_minutes');
      bookingData.remove('scheduled_time_iso');
    } else if (bookingData['ride_type'] == 'carpooling' &&
        bookingData['pool_type'] != 'full_month') {
      bookingData.remove('excluded_days');
    }

    if (bookingData['vehicle_type'] == 'bike') {
      bookingData.remove('women_only');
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
          return 'আপনি কোথায় যেতে চান? গন্তব্যের নাম বলুন।';
        case 'vehicle_type':
          return 'কোন যানবাহন চান—বাইক, সিএনজি, নাকি কার?';
        case 'pool_type':
          return 'কারপুলিংটি এক দিনের জন্য, নাকি পুরো মাসের জন্য?';
        case 'schedule_date':
          return 'কোন তারিখে রাইডটি করতে চান? যেমন: "আজ", "আগামীকাল" বা "১৫ ডিসেম্বর"।';
        case 'schedule_time':
          return 'কোন সময়ে রাইডটি শুরু করতে চান? যেমন: "বিকাল ৪টা" বা "সকাল ৯টা"। এখনই চাইলে "এখন" বলুন।';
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
      case 'schedule_date':
        return 'Which date is the ride for? Example: "today", "tomorrow" or "15 December".';
      case 'schedule_time':
        return 'What time should the ride start? Example: "4 PM" or "9 AM". Say "now" for an immediate ride.';
      case 'excluded_days':
        return 'Which days of the week should be excluded for the monthly pool? Say none if no day is excluded.';
      default:
        return 'Could you clarify that information?';
    }
  }

  String _confirmation() {
    final ride = bookingData['ride_type'];
    final pickup = (bookingData['pickup_location'] ??
        bookingData['pickup_verified_address'] ??
        (selectedLocale.value == 'bn_BD'
            ? 'আপনার বর্তমান অবস্থান'
            : 'your current location'))
        .toString();
    final dropoff = (bookingData['dropoff_location'] ??
        bookingData['dropoff_verified_address'] ??
        (selectedLocale.value == 'bn_BD'
            ? 'আপনার বর্তমান অবস্থান'
            : 'your current location'))
        .toString();
    final vehicle = bookingData['vehicle_type'];
    final womenOnly = bookingData['women_only'] == true;
    final pool = bookingData['pool_type'];
    final timeStr = bookingData['schedule_time']?.toString() ?? '';
    final dateIso = bookingData['schedule_date']?.toString() ?? '';
    final excludedList = (bookingData['excluded_days'] is List)
        ? List<String>.from(bookingData['excluded_days'] as List)
        : const <String>[];

    if (selectedLocale.value == 'bn_BD') {
      final rideName = ride == 'carpooling'
          ? 'কারপুলিং'
          : ride == 'intercity'
          ? 'ইন্টারসিটি'
          : 'রাইড শেয়ার';
      final effVehicle = ride == 'intercity' ? 'car' : vehicle;
      final womenPart = (effVehicle == 'cng' || effVehicle == 'car')
          ? 'ওমেন মোড: ${womenOnly ? 'হ্যাঁ' : 'না'}। '
          : '';
      final poolPart = ride == 'carpooling'
          ? 'কারপুল: ${pool == 'full_month' ? 'পুরো মাস' : 'এক দিন'}।'
          '${pool == 'full_month' ? ' বাদ দেওয়া বার: ${excludedList.isEmpty ? 'নেই' : excludedList.join(', ')}।' : ''}'
          : '';
      return 'আপনার রাইড: $rideName। পিকআপ: $pickup। গন্তব্য: $dropoff। '
          '${ride == 'intercity' ? '' : 'যানবাহন: $vehicle।'}'
          '$womenPart'
          '$poolPart'
          '${dateIso.isNotEmpty ? ' তারিখ: ${_dateLabel(dateIso, true)}।' : ''}'
          '${timeStr.isNotEmpty ? ' সময়: ${_timeForSpeech(timeStr, true)}।' : ''}'
          ' তথ্যগুলো কি সঠিক? নিশ্চিত করতে হ্যাঁ বলুন, অথবা ভুল তথ্যটি বলুন।';
    }
    final effVehicleEn = ride == 'intercity' ? 'car' : vehicle;
    final womenEn = (effVehicleEn == 'cng' || effVehicleEn == 'car')
        ? ', women mode: ${womenOnly ? 'yes' : 'no'}'
        : '';
    final poolEn = ride == 'carpooling'
        ? ' ($pool${pool == 'full_month' ? ', excluded: ${excludedList.isEmpty ? 'none' : excludedList.join(', ')}' : ''})'
        : '';
    return 'Please confirm: $ride from $pickup to $dropoff'
        '${ride == 'intercity' ? '' : ' by $vehicle'}'
        '$womenEn'
        '$poolEn'
        '${dateIso.isNotEmpty ? ', date: ${_dateLabel(dateIso, false)}' : ''}'
        '${timeStr.isNotEmpty ? ', time: ${_timeForSpeech(timeStr, false)}' : ''}. '
        'Is this correct? Say yes to confirm, or tell me what to change.';
  }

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
    _fieldSelectionRetries = 0;
    liveTranscript.value = '';
    statusText.value = 'Drag or tap to speak (BN / EN)';
    _locationsVerified = false;
    _extractionCache.clear();
    _locationCache.clear();
    _initDefaultButtonPosition();
  }

  String prettyJson() => generatedJson.value == null
      ? ''
      : const JsonEncoder.withIndent('  ').convert(generatedJson.value);
}*/






import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/storage_service.dart';
import '../controller/home_controller.dart';
import '../controller/location_controller.dart';
import '../services/fare_calculator.dart';
import 'ai_ride_agent_service.dart';

typedef JsonMap = Map<String, dynamic>;

abstract class AiSheetLauncher {
  Future<void> launch(AiRideAgentController c, {String? initialMessage});
}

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
    this.geminiModel = 'gemini-2.0-flash',
  });

  final String tag;
  final String? geminiApiKey;
  final void Function(JsonMap)? onBookingJsonReady;
  final String geminiModel;

  final AiRideAgentService _service = const AiRideAgentService();
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();

  // -------------------- CACHES (speed) --------------------

  /// Caches Gemini extraction results by normalized transcript input.
  final Map<String, JsonMap> _extractionCache = {};

  /// Caches verified locations so re-entering the same place doesn't
  /// fire another OSM search.
  final Map<String, JsonMap?> _locationCache = {};

  // -------------------- OBSERVABLE STATE --------------------

  final RxList<AiChatMessage> conversation = <AiChatMessage>[].obs;
  final RxMap<String, dynamic> bookingData = <String, dynamic>{}.obs;
  final Rxn<JsonMap> generatedJson = Rxn<JsonMap>();
  final RxList<JsonMap> savedTrips = <JsonMap>[].obs;
  final Rxn<JsonMap> pendingScheduledBooking = Rxn<JsonMap>();
  final RxInt scheduledRemainingSeconds = 0.obs;
  Timer? _scheduledTimer;

  JsonMap _learnedProfile = {};
  List<JsonMap> _userSavedAddresses = const [];

  final RxBool awaitingConfirmation = false.obs;
  final RxBool bookingConfirmed = false.obs;
  final RxBool isInitialized = false.obs;
  final RxBool isInitializing = false.obs;
  final RxBool isListening = false.obs;
  final RxBool isProcessing = false.obs;
  final RxBool isSpeaking = false.obs;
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
  int _speakRequestId = 0;
  bool _ttsReady = false;

  String? _pendingField;
  bool _awaitingFieldSelection = false;

  /// Counts failed "which field to change?" attempts (loop guard).
  int _fieldSelectionRetries = 0;

  // Track whether we've already verified locations for this booking.
  bool _locationsVerified = false;

  // -------------------- STT FIX MAP (accuracy) --------------------
  static const Map<String, String> _sttFixes = {
    // Gulshan
    'গুলশন': 'গুলশান',
    'গুলশন-১': 'গুলশান ১',
    'গুলশন-২': 'গুলশান ২',
    // Mohakhali
    'মোখালি': 'মহাখালী',
    'মোখালী': 'মহাখালী',
    'মহাখালি': 'মহাখালী',
    // Mirpur
    'মিররপুর': 'মিরপুর',
    'মিরপুর১': 'মিরপুর ১',
    // Dhanmondi
    'ধানমণ্ডি': 'ধানমন্ডি',
    'ধানমন্ডী': 'ধানমন্ডি',
    // Uttara
    'উত্তরায়': 'উত্তরা',
    // Farmgate
    'ফার্মগেইট': 'ফার্মগেট',
    // Motijheel
    'মতিঝীল': 'মতিঝিল',
    // Shahbagh
    'শাহ বাগ': 'শাহবাগ',
    // Badda
    'বাডা': 'বাড্ডা',
    // Jatrabari
    'যাত্রাবাড়ি': 'যাত্রাবাড়ী',
    // Airport
    'এয়ার পোর্ট': 'এয়ারপোর্ট',
    'এ্যারোপোর্ট': 'এয়ারপোর্ট',
    // Ride type STT mishearings
    'রাইট স্যার': 'রাইড শেয়ার',
    'রাইট শেয়ার': 'রাইড শেয়ার',
    'রাইদ শেয়ার': 'রাইড শেয়ার',
  };

  // -------------------- LIFECYCLE --------------------

  @override
  void onInit() {
    super.onInit();
    _initDefaultButtonPosition();
    unawaited(_configureTts());
    unawaited(initSpeech());
    unawaited(_loadSavedTrips());
    unawaited(_loadLearnedProfile());
    unawaited(_restorePendingScheduledBooking());
  }

  Future<void> _restorePendingScheduledBooking() async {
    final saved = await StorageService.getPendingScheduledBooking(_currentUserId);
    if (saved == null) return;

    final targetIso = saved['target_post_iso']?.toString() ?? '';
    final target = DateTime.tryParse(targetIso);
    if (target == null) {
      await StorageService.clearPendingScheduledBooking(_currentUserId);
      return;
    }

    final remaining = target.difference(DateTime.now()).inSeconds;
    if (remaining <= 0) {
      pendingScheduledBooking.value = saved;
      await postScheduledNow();
    } else {
      _startScheduledCountdownTo(saved, target);
    }
  }

  Future<void> _loadLearnedProfile() async {
    final profile = await StorageService.getAiLearnedProfile(_currentUserId);
    if (profile != null) {
      _learnedProfile = Map<String, dynamic>.from(profile);
    }
    final addresses = await StorageService.getSavedAddresses(_currentUserId);
    if (addresses != null) {
      _userSavedAddresses = addresses;
    }
  }

  Future<void> _recordLearnedPreferences(JsonMap finalized) async {
    final rideCounts = Map<String, int>.from(
      (_learnedProfile['ride_type_counts'] as Map?)?.map(
            (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
          ) ??
          {},
    );
    final vehicleCounts = Map<String, int>.from(
      (_learnedProfile['vehicle_counts'] as Map?)?.map(
            (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
          ) ??
          {},
    );

    final ride = finalized['ride_type']?.toString();
    if (ride != null && ride.isNotEmpty) {
      rideCounts[ride] = (rideCounts[ride] ?? 0) + 1;
    }
    final vehicle = finalized['vehicle_type']?.toString();
    if (vehicle != null && vehicle.isNotEmpty && ride != 'intercity') {
      vehicleCounts[vehicle] = (vehicleCounts[vehicle] ?? 0) + 1;
    }

    _learnedProfile['ride_type_counts'] = rideCounts;
    _learnedProfile['vehicle_counts'] = vehicleCounts;

    final topRide = _topKeyWithMinCount(rideCounts, minCount: 2);
    if (topRide != null) _learnedProfile['preferred_ride_type'] = topRide;

    final topVehicle = _topKeyWithMinCount(vehicleCounts, minCount: 2);
    if (topVehicle != null) _learnedProfile['preferred_vehicle'] = topVehicle;

    await StorageService.saveAiLearnedProfile(_currentUserId, _learnedProfile);
  }

  String? _topKeyWithMinCount(Map<String, int> counts, {required int minCount}) {
    String? bestKey;
    int bestCount = minCount - 1;
    counts.forEach((key, count) {
      if (count > bestCount) {
        bestCount = count;
        bestKey = key;
      }
    });
    return bestKey;
  }

  Future<void> _recordLearnedPlaceAlias(
    String spokenName,
    String displayName,
    double lat,
    double lng,
  ) async {
    final key = spokenName.trim().toLowerCase();
    if (key.isEmpty) return;

    final aliases = Map<String, dynamic>.from(
      (_learnedProfile['place_aliases'] as Map?) ?? {},
    );
    aliases[key] = {
      'display_name': displayName,
      'lat': lat,
      'lng': lng,
    };
    if (aliases.length > 30) {
      aliases.remove(aliases.keys.first);
    }
    _learnedProfile['place_aliases'] = aliases;
    await StorageService.saveAiLearnedProfile(_currentUserId, _learnedProfile);
  }

  JsonMap _buildLearnedContext() {
    final out = <String, dynamic>{};
    if (_learnedProfile['preferred_ride_type'] != null) {
      out['preferred_ride_type'] = _learnedProfile['preferred_ride_type'];
    }
    if (_learnedProfile['preferred_vehicle'] != null) {
      out['preferred_vehicle'] = _learnedProfile['preferred_vehicle'];
    }
    final savedMap = <String, String>{};
    for (final item in _userSavedAddresses) {
      final label = item['label']?.toString().trim() ?? '';
      final addr = item['address']?.toString().trim() ?? '';
      if (label.isNotEmpty && addr.isNotEmpty) {
        savedMap[label] = addr;
      }
    }
    if (savedMap.isNotEmpty) {
      out['saved_addresses'] = savedMap;
    }
    return out;
  }

  String get _currentUserId {
    try {
      return Supabase.instance.client.auth.currentUser?.id ?? 'guest';
    } catch (_) {
      return 'guest';
    }
  }

  Future<void> _loadSavedTrips() async {
    final stored = await StorageService.getAiTripPresets(_currentUserId);
    if (stored != null) {
      savedTrips.value = stored;
    }
  }

  Future<void> _persistSavedTrips() async {
    await StorageService.saveAiTripPresets(_currentUserId, savedTrips.toList());
  }

  Future<void> saveTripPreset(JsonMap source, {bool announce = false}) async {
    final rideType = source['ride_type']?.toString();
    final pickup = (source['pickup_location'] ??
            source['pickup_verified_address'] ??
            '')
        .toString()
        .trim();
    final dropoff = (source['dropoff_location'] ??
            source['dropoff_verified_address'] ??
            '')
        .toString()
        .trim();
    if (rideType == null || pickup.isEmpty || dropoff.isEmpty) return;

    final preset = <String, dynamic>{
      'ride_type': rideType,
      if (source['pool_type'] != null) 'pool_type': source['pool_type'],
      if (source['vehicle_type'] != null)
        'vehicle_type': source['vehicle_type'],
      if (source['women_only'] == true) 'women_only': true,
      'pickup_location': pickup,
      'dropoff_location': dropoff,
      if (source['pickup_lat'] != null) 'pickup_lat': source['pickup_lat'],
      if (source['pickup_lng'] != null) 'pickup_lng': source['pickup_lng'],
      if (source['dropoff_lat'] != null) 'dropoff_lat': source['dropoff_lat'],
      if (source['dropoff_lng'] != null) 'dropoff_lng': source['dropoff_lng'],
      if (source['schedule_time'] != null)
        'schedule_time': source['schedule_time'],
      'saved_at': DateTime.now().toIso8601String(),
    };

    savedTrips.removeWhere(
      (e) =>
          e['ride_type'] == rideType &&
          (e['pickup_location']?.toString().toLowerCase() ?? '') ==
              pickup.toLowerCase() &&
          (e['dropoff_location']?.toString().toLowerCase() ?? '') ==
              dropoff.toLowerCase(),
    );
    savedTrips.insert(0, preset);
    if (savedTrips.length > 10) {
      savedTrips.removeRange(10, savedTrips.length);
    }
    await _persistSavedTrips();

    if (announce) {
      final msg = selectedLocale.value == 'bn_BD'
          ? 'ভবিষ্যতের জন্য ট্রিপটি সেভ করা হয়েছে: $pickup → $dropoff।'
          : 'Saved trip for future calls: $pickup → $dropoff.';
      await _emitAssistantMessage(msg);
    }
  }

  Future<void> recallSavedTrip(JsonMap preset) async {
    bookingData.clear();
    for (final key in const [
      'ride_type',
      'pool_type',
      'vehicle_type',
      'women_only',
      'pickup_location',
      'dropoff_location',
      'pickup_lat',
      'pickup_lng',
      'dropoff_lat',
      'dropoff_lng',
      'schedule_time',
    ]) {
      if (preset[key] != null) {
        bookingData[key] = preset[key];
      }
    }
    bookingData['schedule_date'] ??=
        DateTime.now().toIso8601String().split('T').first;
    _locationsVerified = preset['pickup_lat'] != null &&
        preset['pickup_lng'] != null &&
        preset['dropoff_lat'] != null &&
        preset['dropoff_lng'] != null;
    generatedJson.value = JsonMap.from(bookingData);
    awaitingConfirmation.value = true;
    _pendingField = null;
    _awaitingFieldSelection = false;
    final summary = _confirmation();
    await _emitAssistantMessage(summary);
  }

  Future<void> deleteSavedTrip(int index) async {
    if (index < 0 || index >= savedTrips.length) return;
    savedTrips.removeAt(index);
    await _persistSavedTrips();
  }

  @override
  void onClose() {
    _scheduledTimer?.cancel();
    _speech.stop();
    unawaited(stopSpeaking());
    super.onClose();
  }

  void _initDefaultButtonPosition() {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final logicalSize = view.physicalSize / view.devicePixelRatio;
    final dx = (logicalSize.width - 76)
        .clamp(16.0, (logicalSize.width - 76).clamp(16.0, double.infinity));
    final dy = (logicalSize.height - 190)
        .clamp(80.0, (logicalSize.height - 190).clamp(80.0, double.infinity));
    position.value = Offset(dx, dy);
  }

  void updateButtonPosition(
      Offset nextPos,
      Size screenSize, {
        double buttonSize = 60,
      }) {
    final maxX =
    (screenSize.width - buttonSize - 12).clamp(12.0, double.infinity);
    final maxY =
    (screenSize.height - buttonSize - 130).clamp(72.0, double.infinity);
    position.value = Offset(
      nextPos.dx.clamp(12.0, maxX),
      nextPos.dy.clamp(72.0, maxY),
    );
  }

  // -------------------- TTS --------------------

  Future<void> _configureTts() async {
    if (_ttsReady) return;
    try {
      await _tts.setSpeechRate(0.48);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(true);

      _tts.setStartHandler(() => isSpeaking.value = true);
      _tts.setCompletionHandler(() => isSpeaking.value = false);
      _tts.setCancelHandler(() => isSpeaking.value = false);
      _tts.setErrorHandler((msg) {
        debugPrint('TTS runtime error: $msg');
        isSpeaking.value = false;
      });

      _ttsReady = true;
    } catch (e) {
      debugPrint('TTS setup error: $e');
    }
  }

  String _sanitizeForSpeech(String raw) => raw
      .replaceAll('→', ' থেকে ')
      .replaceAll('৳', ' টাকা ')
      .replaceAll(RegExp(r'[*_`#]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  List<String> _splitSpeechChunks(String text) {
    final rawParts = text.split(RegExp(r'(?<=[।.?!])\s+|\n+'));
    final chunks = <String>[];
    for (final part in rawParts) {
      final trimmed = part.trim();
      if (trimmed.isNotEmpty) {
        chunks.add(trimmed);
      }
    }
    return chunks.isEmpty ? [text] : chunks;
  }

  String _bnRideName(String? ride) {
    switch (ride) {
      case 'carpooling':
        return 'কারপুলিং';
      case 'intercity':
        return 'ইন্টারসিটি';
      default:
        return 'রাইড শেয়ার';
    }
  }

  String _bnVehicleName(String? vehicle) {
    switch (vehicle) {
      case 'bike':
        return 'বাইক';
      case 'cng':
        return 'সিএনজি';
      case 'car':
        return 'কার';
      default:
        return vehicle ?? '';
    }
  }

  String _toBanglaDigits(String input) {
    const bn = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
    var out = input;
    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(i.toString(), bn[i]);
    }
    return out;
  }

  Future<bool> _isLanguageAvailable(String langTag) async {
    try {
      final res = await _tts.isLanguageAvailable(langTag);
      if (res is bool) return res;
      if (res is num) return res != 0;
      if (res is String) {
        final v = res.toLowerCase();
        return v == 'true' || v == '1' || v == 'available';
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> speak(String text) async {
    final clean = _sanitizeForSpeech(text);
    if (clean.isEmpty) return;

    if (!_ttsReady) await _configureTts();

    final reqId = ++_speakRequestId;

    try {
      await _tts.stop();
      if (reqId != _speakRequestId) return;

      final hasBanglaScript = RegExp(r'[\u0980-\u09FF]').hasMatch(clean);
      final preferredLang = hasBanglaScript
          ? 'bn-BD'
          : (selectedLocale.value == 'bn_BD' ? 'bn-BD' : 'en-US');

      final candidates = <String>[
        preferredLang,
        if (preferredLang == 'bn-BD') 'bn-IN',
        'en-US',
        'en-GB',
      ];

      String? chosenLang;
      for (final lang in candidates) {
        if (await _isLanguageAvailable(lang)) {
          chosenLang = lang;
          break;
        }
      }

      if (reqId != _speakRequestId) return;
      if (chosenLang != null) await _tts.setLanguage(chosenLang);

      isSpeaking.value = true;
      final chunks = _splitSpeechChunks(clean);
      for (final chunk in chunks) {
        if (reqId != _speakRequestId) return;
        final result = await _tts.speak(chunk);
        if (reqId != _speakRequestId) return;

        if (result != 1 && chosenLang != 'en-US') {
          await _tts.setLanguage('en-US');
          await _tts.speak(chunk);
        }
      }
    } catch (e) {
      debugPrint('TTS error: $e');
    } finally {
      if (reqId == _speakRequestId) isSpeaking.value = false;
    }
  }

  Future<void> stopSpeaking() async {
    _speakRequestId++;
    isSpeaking.value = false;
    try {
      await _tts.stop();
    } catch (e) {
      debugPrint('TTS stop error: $e');
    }
  }

  Future<void> _emitAssistantMessage(String message,
      {bool openSheet = true}) async {
    statusText.value = message;
    conversation.add(AiChatMessage(role: AiRole.assistant, text: message));
    if (openSheet) openAgentSheet();
    await speak(message);
  }

  // -------------------- LOCALE --------------------

  void toggleLocale() {
    selectedLocale.value = selectedLocale.value == 'bn_BD' ? 'en_US' : 'bn_BD';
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

    await stopSpeaking();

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

  Future<void> cancelListeningWithoutSend() async {
    _speechSessionActive = false;
    isListening.value = false;
    _stopPulse();
    liveTranscript.value = '';
    try {
      await _speech.stop();
    } catch (_) {}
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

  void _startPulse() => isPulsing.value = true;
  void _stopPulse() => isPulsing.value = false;

  // -------------------- STT CORRECTION (accuracy) --------------------

  String _applySttFixes(String input) {
    var out = input;
    _sttFixes.forEach((wrong, right) {
      out = out.replaceAll(wrong, right);
    });
    return out;
  }

  // -------------------- NUMBER NORMALIZATION --------------------

  String _normalizeAllNumbers(String input) {
    var out = _service.normalizeBanglaNumbers(input);

    const numberWords = <String, String>{
      'শূন্য': '0', 'জিরো': '0', 'এক': '1', 'একা': '1', 'দুই': '2',
      'দু': '2', 'তিন': '3', 'চার': '4', 'পাঁচ': '5', 'পাচ': '5',
      'ছয়': '6', 'সাত': '7', 'আট': '8', 'নয়': '9', 'দশ': '10',
      'এগারো': '11', 'এগার': '11', 'বারো': '12', 'বার': '12',
      'তেরো': '13', 'তের': '13', 'চৌদ্দ': '14', 'পনেরো': '15',
      'পনের': '15', 'ষোল': '16', 'ষোলো': '16', 'সতেরো': '17',
      'সতের': '17', 'আঠারো': '18', 'আঠার': '18', 'উনিশ': '19',
      'বিশ': '20', 'ইকুশ': '21', 'একুশ': '21', 'বাইশ': '22',
      'তেইশ': '23', 'চব্বিশ': '24', 'পঁচিশ': '25', 'পচিশ': '25',
      'ছাব্বিশ': '26', 'সাতাশ': '27', 'আঠাশ': '28', 'ঊনত্রিশ': '29',
      'উনত্রিশ': '29', 'ত্রিশ': '30', 'চল্লিশ': '40', 'পঞ্চাশ': '50',
      'ষাট': '60',
    };

    final entries = numberWords.entries.toList()
      ..sort((a, b) => b.key.length.compareTo(a.key.length));

    // Whole-word replacement only (Dart's \b doesn't work for Bangla), so
    // "শনিবার", "নয়াবাজার", "বিশ্ববিদ্যালয়" or "একটি" are never corrupted.
    // Ambiguous words (এক, একা, দু, বার) are already handled by the service
    // with unit checks (মিনিট / ঘণ্টা / টায়...), so they are skipped here.
    const ambiguous = {'এক', 'একা', 'দু', 'বার'};
    for (final e in entries) {
      if (ambiguous.contains(e.key)) continue;
      out = out.replaceAllMapped(
        RegExp(
          '(?<![\\u0980-\\u09FF])${RegExp.escape(e.key)}'
              '(?=(?:টা|টায়|টার)|[^\\u0980-\\u09FF]|\$)',
        ),
            (_) => ' ${e.value} ',
      );
    }

    return out.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  // -------------------- CONFIRMATION HELPERS (loop fix) --------------------

  /// True when the user says "everything is fine / nothing to change".
  bool _isKeepAsIs(String input) {
    final l = input.toLowerCase().trim();
    if (l.isEmpty) return false;

    // Explicit negatives first: these are NOT confirmations.
    const negatives = <String>[
      'ঠিক নেই', 'ঠিক না', 'ঠিক হয়নি', 'ঠিক হয় নি', 'সঠিক না',
      'সঠিক নয়', 'সঠিক নেই', 'ভুল',
      'not correct', 'not right', 'wrong', 'incorrect',
    ];
    if (negatives.any(l.contains)) return false;

    const keepPhrases = <String>[
      'সব ঠিক', 'সবকিছু ঠিক', 'সবই ঠিক', 'ঠিক আছে', 'ঠিকই আছে',
      'ঠিক হয়েছে', 'সঠিক', 'পরিবর্তন করতে চাই না', 'পরিবর্তন লাগবে না',
      'পরিবর্তন করব না', 'পরিবর্তন করবো না', 'পরিবর্তন করতে চাই',
      'কিছু লাগবে না', 'কিছু বদলাতে', 'বদলাতে চাই না', 'বদলাতে হবে না',
      'নিশ্চিত', 'কনফার্ম', 'বুক করুন', 'এগিয়ে যান',
      'all good', 'looks good', 'all correct', 'everything is fine',
      'everything is correct', 'nothing to change', 'no change',
      'no changes', 'that is right', "that's right", 'confirm', 'okay',
    ];

    // "পরিবর্তন করতে চাই" alone would mean the opposite, so only accept
    // it when it is followed by a negation.
    final wantsChange = l.contains('পরিবর্তন করতে চাই') &&
        !l.contains('পরিবর্তন করতে চাই না');
    if (wantsChange) return false;

    return keepPhrases.any(l.contains);
  }

  /// Confirms the booking (or continues the pipeline if coords are missing).
  Future<void> _confirmYes() async {
    awaitingConfirmation.value = false;
    _awaitingFieldSelection = false;
    _pendingField = null;
    _fieldSelectionRetries = 0;

    final hasVerifiedCoords = bookingData['pickup_lat'] != null &&
        bookingData['pickup_lng'] != null &&
        bookingData['dropoff_lat'] != null &&
        bookingData['dropoff_lng'] != null;

    if (!hasVerifiedCoords) {
      await _advanceAfterExtraction();
      return;
    }

    await _finalizeBooking();
  }

  // -------------------- BOOKING PIPELINE --------------------

  Future<void> buildBookingJsonFromText(String transcript) async {
    final rawInput = transcript.trim();
    if (isProcessing.value || rawInput.isEmpty) return;

    await stopSpeaking();

    // STEP 1: STT error correction
    final sttFixed = _applySttFixes(rawInput);

    // STEP 2: Number normalization
    final input = _normalizeAllNumbers(sttFixed);

    isProcessing.value = true;
    statusText.value = selectedLocale.value == 'bn_BD'
        ? 'আপনার উত্তর বোঝা হচ্ছে...'
        : 'Understanding your answer...';
    conversation.add(AiChatMessage(role: AiRole.user, text: input));

    liveTranscript.value = '';

    try {
      // ═══════════════════════════════════════════════════════════════
      // CANCEL RIDE / SCHEDULED POST COMMAND (works anytime)
      // ═══════════════════════════════════════════════════════════════
      if (_isCancelRideCommand(input, isAwaitingConfirm: awaitingConfirmation.value)) {
        awaitingConfirmation.value = false;
        _awaitingFieldSelection = false;
        _pendingField = null;
        _fieldSelectionRetries = 0;

        if (pendingScheduledBooking.value != null) {
          await cancelScheduledBooking();
          return;
        }

        final canceledActive = await _tryCancelActiveRideViaHome();
        if (canceledActive != null) {
          final msg = canceledActive
              ? (selectedLocale.value == 'bn_BD'
                  ? 'আপনার সক্রিয় রাইডটি বাতিল করা হয়েছে।'
                  : 'Your active ride request has been canceled.')
              : (selectedLocale.value == 'bn_BD'
                  ? 'দুঃখিত, রাইডটি বাতিল করা যায়নি। আবার চেষ্টা করুন।'
                  : 'Could not cancel the ride request. Please try again.');
          await _emitAssistantMessage(msg);
          return;
        }

        if (bookingData.isNotEmpty) {
          bookingData.clear();
          generatedJson.value = null;
          awaitingConfirmation.value = false;
          _pendingField = null;
          _awaitingFieldSelection = false;
          final msg = selectedLocale.value == 'bn_BD'
              ? 'ঠিক আছে, বর্তমান রাইড তথ্য মুছে ফেলা হয়েছে।'
              : 'Okay, I cleared your current ride request draft.';
          await _emitAssistantMessage(msg);
          return;
        }

        final msg = selectedLocale.value == 'bn_BD'
            ? 'বাতিল করার মতো কোনো সক্রিয় রাইড নেই।'
            : 'There is no active ride request to cancel right now.';
        await _emitAssistantMessage(msg);
        return;
      }

      // ═══════════════════════════════════════════════════════════════
      // SAVED TRIP RECALL / SAVE COMMANDS (future call support)
      // ═══════════════════════════════════════════════════════════════
      if (!awaitingConfirmation.value && _isSaveTripCommand(input)) {
        if (bookingData.isNotEmpty) {
          await saveTripPreset(JsonMap.from(bookingData), announce: true);
        } else {
          final msg = selectedLocale.value == 'bn_BD'
              ? 'সেভ করার মতো কোনো রাইড তথ্য এখনো নেই। আগে পিকআপ ও গন্তব্য বলুন।'
              : 'No trip details to save yet. Tell me your pickup and dropoff first.';
          await _emitAssistantMessage(msg);
        }
        return;
      }

      if (!awaitingConfirmation.value &&
          bookingData.isEmpty &&
          _isRecallTripCommand(input)) {
        final match = _findMatchingSavedTrip(input);
        if (match != null) {
          await recallSavedTrip(match);
        } else {
          final msg = selectedLocale.value == 'bn_BD'
              ? 'কোনো সেভ করা ট্রিপ পাওয়া যায়নি। নতুন ট্রিপের পিকআপ ও গন্তব্য বলুন।'
              : 'No saved trips found yet. Tell me where you want to go.';
          await _emitAssistantMessage(msg);
        }
        return;
      }

      // ═══════════════════════════════════════════════════════════════
      // CONFIRMATION STAGE (no Gemini call)
      // ═══════════════════════════════════════════════════════════════
      if (awaitingConfirmation.value) {
        // "Everything is fine" => confirm, unless a field was also named.
        if (_isKeepAsIs(input) && _detectTargetField(input) == null) {
          await _confirmYes();
          return;
        }

        final intent = _service.interpretConfirmation(input);

        if (intent == ConfirmIntent.yes) {
          await _confirmYes();
          return;
        }

        awaitingConfirmation.value = false;

        if (intent == ConfirmIntent.no) {
          final targetField = _detectTargetField(input);
          if (targetField != null) {
            _pendingField = targetField;
            _awaitingFieldSelection = false;
            _resetLocationVerificationIfNeeded(targetField);
            await _askForField(targetField);
          } else {
            _pendingField = null;
            _awaitingFieldSelection = true;
            _fieldSelectionRetries = 0;
            await _askWhichFieldToChange();
          }
          return;
        }

        final targetField = _detectTargetField(input);
        if (targetField != null && _isOnlyFieldKeyword(input, targetField)) {
          _pendingField = targetField;
          _awaitingFieldSelection = false;
          _resetLocationVerificationIfNeeded(targetField);
          await _askForField(targetField);
          return;
        }

        if (targetField != null) {
          _awaitingFieldSelection = false;
          await _applyDirectCorrection(input, targetField);
          return;
        }

        _pendingField = null;
        _awaitingFieldSelection = true;
        _fieldSelectionRetries = 0;
        await _askWhichFieldToChange();
        return;
      }

      // ═══════════════════════════════════════════════════════════════
      // FIELD SELECTION STAGE ("which field do you want to change?")
      // ═══════════════════════════════════════════════════════════════
      if (_awaitingFieldSelection) {
        final targetField = _detectTargetField(input);

        if (targetField != null) {
          _fieldSelectionRetries = 0;
          _awaitingFieldSelection = false;
          if (_isOnlyFieldKeyword(input, targetField)) {
            _pendingField = targetField;
            _resetLocationVerificationIfNeeded(targetField);
            await _askForField(targetField);
            return;
          }
          await _applyDirectCorrection(input, targetField);
          return;
        }

        // User changed their mind: nothing to change -> confirm & finish.
        if (_isKeepAsIs(input)) {
          await _confirmYes();
          return;
        }

        // Loop guard: after 2 failed attempts go back to the summary.
        _fieldSelectionRetries++;
        if (_fieldSelectionRetries >= 2) {
          _fieldSelectionRetries = 0;
          _awaitingFieldSelection = false;
          awaitingConfirmation.value = true;
          await _emitAssistantMessage(_confirmation());
          return;
        }

        await _askWhichFieldToChange();
        return;
      }

      // Direct answer to a specific-field question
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
      await _emitAssistantMessage(reply);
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
        'vehicle', 'যানবাহন', 'গাড়ি', 'বাইক', 'সিএনজি', 'কার', 'bike', 'cng',
        'car',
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
      'schedule_date': {
        'date', 'তারিখ', 'দিন', 'তারিখে',
      },
      'schedule_time': {
        'time', 'সময়', 'কয়টায়',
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

  // -------------------- DATE / TIME HELPERS --------------------

  static const List<String> _bnMonths = [
    'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
    'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
  ];

  static const List<String> _enMonths = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';

  String _todayIso() => _isoDate(DateTime.now());

  /// "আজ", "আগামীকাল", "পরশু", a weekday, "১৫ ডিসেম্বর", "15/12" ...
  /// Returns YYYY-MM-DD or null.
  String? _parseDateInput(String input) =>
      _service.parseDateFromText(_normalizeAllNumbers(input));

  bool _looksLikeNow(String input) => RegExp(
    r'(?<![\u0980-\u09FF])(?:এখনই|এখন)(?![\u0980-\u09FF])|\b(?:now|immediately|asap)\b',
    caseSensitive: false,
  ).hasMatch(input);

  bool _looksRelativeTime(String input) => RegExp(
    r'\d+(?:\.\d+)?\s*(?:মিনিট|ঘণ্টা|ঘন্টা|minutes?|mins?|hours?|hrs?)',
    caseSensitive: false,
  ).hasMatch(_normalizeAllNumbers(input).toLowerCase());

  bool _isRelativeOrNowLabel(String t) =>
      t.trim().toLowerCase() == 'now' || _looksRelativeTime(t);

  String _clockLabel(int h24, int minute) {
    final isPm = h24 >= 12;
    var h = h24 % 12;
    if (h == 0) h = 12;
    return '$h:${minute.toString().padLeft(2, '0')} ${isPm ? 'pm' : 'am'}';
  }

  /// Turns what the user said into ONE clean time label:
  ///   "বিকাল ৪টায়"  -> "4:00 pm"      "সাড়ে ৮টা সকাল" -> "8:30 am"
  ///   "১০ মিনিট পর"  -> "10 মিনিট"      "এখন"           -> "now"
  /// Dates are NOT included, so "১৫ ডিসেম্বর বিকাল ৪টা" gives "4:00 pm".
  String? _timeLabel(String input) {
    final n = _normalizeAllNumbers(input).toLowerCase().trim();
    if (n.isEmpty) return null;

    // Relative time
    final rel = RegExp(
      r'(\d+(?:\.\d+)?)\s*(মিনিট|ঘণ্টা|ঘন্টা|minutes?|mins?|hours?|hrs?)',
    ).firstMatch(n);
    if (rel != null) return rel.group(0)!.trim();

    // Clock time (needs a colon or a টা/am/pm marker so dates don't match)
    final clockRe = RegExp(
      r'(সাড়ে|সোয়া|পৌনে)?\s*(\d{1,2})(?::(\d{2}))?\s*'
      r'(?:(টা|টার|টায়)|(am|pm|a\.m\.|p\.m\.)(?![a-z]))?',
    );
    for (final m in clockRe.allMatches(n)) {
      final hasColon = m.group(3) != null;
      final bnSuffix = m.group(4);
      final latin = m.group(5);
      if (!hasColon && bnSuffix == null && latin == null) continue;

      final rawHour = int.tryParse(m.group(2)!) ?? -1;
      var h = rawHour;
      var minute = int.tryParse(m.group(3) ?? '0') ?? 0;

      final pre = m.group(1);
      if (pre == 'সাড়ে') {
        minute = 30;
      } else if (pre == 'সোয়া') {
        minute = 15;
      } else if (pre == 'পৌনে') {
        h -= 1;
        minute = 45;
      }

      final isNight = n.contains('রাত') || n.contains('night');
      final pmWord = RegExp(r'বিকাল|বিকেল|সন্ধ্যা|রাত|দুপুর|afternoon|evening|night')
          .hasMatch(n);
      final amWord = RegExp(r'সকাল|ভোর|morning').hasMatch(n);
      final isPm = latin == 'pm' || latin == 'p.m.' || (latin == null && pmWord);
      final isAm = latin == 'am' || latin == 'a.m.' || (latin == null && amWord);

      var hh = h;
      if (isNight && latin == null && rawHour >= 1 && rawHour <= 4) {
        hh = h; // "রাত ২টা" = 2 AM
      } else if (isNight && latin == null && rawHour == 12) {
        hh = 0; // "রাত ১২টা" = midnight
      } else if (isPm && !isAm) {
        if (hh < 12) hh += 12; // "দুপুর ১২টা" stays 12
      } else if (isAm && hh == 12) {
        hh = 0;
      }

      if (hh < 0 || hh > 23 || minute < 0 || minute > 59) continue;
      return _clockLabel(hh, minute);
    }

    if (_looksLikeNow(n)) return 'now';
    return null;
  }

  String? _parseTimeInput(String input) => _timeLabel(input);

  /// Minutes since midnight for an absolute label like "4:30 pm",
  /// or null for relative / "now" / unknown labels.
  int? _absoluteClockMinutes(String label) {
    final l = _timeLabel(label);
    if (l == null) return null;
    final m = RegExp(r'^(\d{1,2}):(\d{2})\s*(am|pm)$').firstMatch(l);
    if (m == null) return null;
    var h = int.parse(m.group(1)!) % 12;
    if (m.group(3) == 'pm') h += 12;
    return h * 60 + int.parse(m.group(2)!);
  }

  /// Returns the field to re-ask (and why) when the chosen date is in the
  /// past, or when today's chosen clock time has already passed.
  ({String field, String message})? _scheduleProblem() {
    final dateStr = bookingData['schedule_date']?.toString().trim() ?? '';
    if (dateStr.isEmpty) return null;
    final isBn = selectedLocale.value == 'bn_BD';

    final date = DateTime.tryParse(dateStr);
    if (date == null) {
      return (
      field: 'schedule_date',
      message: isBn
          ? 'তারিখটি বোঝা যায়নি। আবার তারিখ বলুন, যেমন "আজ" বা "১৫ ডিসেম্বর"।'
          : 'I could not understand that date. Please say it again, e.g. "today" or "15 December".',
      );
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);

    if (day.isBefore(today)) {
      return (
      field: 'schedule_date',
      message: isBn
          ? 'এই তারিখটি আগেই পার হয়ে গেছে। আজ বা ভবিষ্যতের একটি তারিখ বলুন।'
          : 'That date has already passed. Please say today or a future date.',
      );
    }

    if (day == today) {
      final timeStr = bookingData['schedule_time']?.toString() ?? '';
      final mins = _absoluteClockMinutes(timeStr);
      if (mins != null && mins < now.hour * 60 + now.minute) {
        return (
        field: 'schedule_time',
        message: isBn
            ? 'আজকের এই সময়টি পার হয়ে গেছে। ভবিষ্যতের একটি সময় বলুন।'
            : 'That time has already passed today. Please say a later time.',
        );
      }
    }
    return null;
  }

  String _dateLabel(String iso, bool bn) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    if (day == today) return bn ? 'আজ' : 'today';
    if (day == DateTime(today.year, today.month, today.day + 1)) {
      return bn ? 'আগামীকাল' : 'tomorrow';
    }
    final months = bn ? _bnMonths : _enMonths;
    final year = day.year == today.year ? '' : ' ${day.year}';
    return '${day.day} ${months[day.month - 1]}$year';
  }

  /// "4:00 pm" -> "বিকাল 4 টা" so Bangla speech reads it naturally.
  String _timeForSpeech(String label, bool bn) {
    final t = label.trim();
    if (!bn) return t;
    if (t.toLowerCase() == 'now') return 'এখনই';
    final m = RegExp(r'^(\d{1,2}):(\d{2})\s*(am|pm)$').firstMatch(t.toLowerCase());
    if (m == null) return t;
    var h24 = int.parse(m.group(1)!) % 12;
    if (m.group(3) == 'pm') h24 += 12;
    final minute = int.parse(m.group(2)!);
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;

    final String period;
    if (h24 < 4) {
      period = 'রাত';
    } else if (h24 < 6) {
      period = 'ভোর';
    } else if (h24 < 12) {
      period = 'সকাল';
    } else if (h24 < 15) {
      period = 'দুপুর';
    } else if (h24 < 18) {
      period = 'বিকাল';
    } else if (h24 < 20) {
      period = 'সন্ধ্যা';
    } else {
      period = 'রাত';
    }
    return '$period $h12 টা${minute == 0 ? '' : ' $minute মিনিট'}';
  }

  // -------------------- INSTANT MAP CHECK --------------------

  LocationController _locationController() =>
      Get.isRegistered<LocationController>()
          ? Get.find<LocationController>()
          : Get.put(LocationController());

  /// Tells the user right away that a place isn't on the map, and asks
  /// for it again.
  Future<void> _handleLocationNotFound(bool isPickup) async {
    final nameKey = isPickup ? 'pickup_location' : 'dropoff_location';
    final bad = bookingData[nameKey]?.toString() ?? '';

    bookingData[nameKey] = null;
    bookingData[isPickup ? 'pickup_lat' : 'dropoff_lat'] = null;
    bookingData[isPickup ? 'pickup_lng' : 'dropoff_lng'] = null;
    bookingData[isPickup ? 'pickup_verified_address' : 'dropoff_verified_address'] =
    null;
    _pendingField = nameKey;
    _awaitingFieldSelection = false;

    final isBn = selectedLocale.value == 'bn_BD';
    final String msg;
    if (isPickup) {
      msg = isBn
          ? (bad.isNotEmpty
          ? '"$bad" — এই পিকআপ লোকেশনটি ম্যাপে পাওয়া যায়নি। সঠিক বা কাছের কোনো জায়গার নাম বলুন।'
          : 'পিকআপ লোকেশনটি ম্যাপে পাওয়া যায়নি। সঠিক বা কাছের কোনো জায়গার নাম বলুন।')
          : (bad.isNotEmpty
          ? 'Could not find "$bad" on the map. Please say a valid pickup place or nearby landmark.'
          : 'Could not verify your pickup location on the map. Please say a valid place.');
    } else {
      msg = isBn
          ? (bad.isNotEmpty
          ? '"$bad" — এই গন্তব্যটি ম্যাপে পাওয়া যায়নি। সঠিক গন্তব্যের নাম বলুন।'
          : 'গন্তব্যটি ম্যাপে পাওয়া যায়নি। সঠিক গন্তব্যের নাম বলুন।')
          : (bad.isNotEmpty
          ? 'Could not find "$bad" on the map. Please say a valid destination.'
          : 'Could not verify your destination on the map. Please say a valid place.');
    }
    await _emitAssistantMessage(msg);
  }

  /// Verifies typed pickup/dropoff places on the map as soon as they are
  /// known (not only at the end). Returns false after telling the user
  /// that a place was not found. Current-location (GPS) is resolved later.
  Future<bool> _verifyTypedLocationsEarly() async {
    for (final isPickup in const [true, false]) {
      final nameKey = isPickup ? 'pickup_location' : 'dropoff_location';
      final useCurrentKey = isPickup
          ? 'pickup_use_current_location'
          : 'dropoff_use_current_location';
      final latKey = isPickup ? 'pickup_lat' : 'dropoff_lat';
      final lngKey = isPickup ? 'pickup_lng' : 'dropoff_lng';

      if (bookingData[useCurrentKey] == true) continue;
      final name = bookingData[nameKey]?.toString().trim() ?? '';
      if (name.isEmpty) continue;
      if (bookingData[latKey] != null && bookingData[lngKey] != null) continue;

      statusText.value = selectedLocale.value == 'bn_BD'
          ? 'ম্যাপে লোকেশন যাচাই করা হচ্ছে...'
          : 'Checking location on map...';

      final ok = await _verifySingleLocation(
        locCtrl: _locationController(),
        isPickup: isPickup,
      );
      if (!ok) {
        await _handleLocationNotFound(isPickup);
        return false;
      }
    }
    return true;
  }

  List<String> _parseExcludedDays(String input) {
    final l = _normalizeAllNumbers(input).toLowerCase().trim();

    const noExcludePhrases = <String>[
      'না', 'কোনো বার না', 'কোন বার না', 'কোনো দিন না', 'কোন দিন না',
      'কোনো বার বাদ না', 'কোন বার বাদ না', 'কোনো দিন বাদ না',
      'কোন দিন বাদ না', 'বাদ দেব না', 'বাদ দিব না', 'কিছু না',
      'সব দিন', 'সব বার', 'সবদিন', 'সববার', 'সব দিনই',
      'সব দিন চলবে', 'সব দিন যাব', 'no', 'none', 'nothing',
      'no day', 'no days', 'all days',
    ];

    if (noExcludePhrases.any((phrase) => l == phrase || l.contains(phrase))) {
      return const <String>[];
    }

    final found = <String>[];
    void addDay(String bnName, List<String> keys) {
      if (keys.any(l.contains) && !found.contains(bnName)) found.add(bnName);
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
      bookingData.remove('pickup_osm_display');
    } else if (field == 'dropoff_location') {
      bookingData['dropoff_lat'] = null;
      bookingData['dropoff_lng'] = null;
      bookingData['dropoff_verified_address'] = null;
      bookingData.remove('dropoff_location_query');
      bookingData.remove('dropoff_osm_display');
    }
    _locationsVerified = false;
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

  // ─────────────────────────────────────────────────────────────────
  // CACHED GEMINI CALL
  // ─────────────────────────────────────────────────────────────────

  /// The part of the booking Gemini should know about. Internal keys
  /// (lat/lng, OSM display strings, etc.) are left out.
  JsonMap _stateForPrompt() {
    const keys = <String>[
      'ride_type', 'pool_type', 'vehicle_type',
      'pickup_location', 'dropoff_location',
      'pickup_use_current_location', 'dropoff_use_current_location',
      'women_only', 'schedule_date', 'schedule_time', 'excluded_days',
    ];
    return {
      for (final k in keys)
        if (bookingData[k] != null) k: bookingData[k],
    };
  }

  String? _lastAssistantQuestion() {
    for (final m in conversation.reversed) {
      if (m.role == AiRole.assistant) return m.text;
    }
    return null;
  }

  bool get _hasGeminiKey => (geminiApiKey?.trim() ?? '').isNotEmpty;

  /// Calls Gemini with the booking state + last question as context.
  /// The cache key includes that context (same words can mean different
  /// things), and only SUCCESSFUL Gemini results are cached.
  Future<JsonMap> _cachedGeminiExtract(String input, {String? field}) async {
    final state = _stateForPrompt();
    final pending = field ?? _pendingField;
    final cacheKey =
        '${pending ?? ''}|${jsonEncode(state)}|${input.toLowerCase().trim()}';

    final cached = _extractionCache[cacheKey];
    if (cached != null) {
      debugPrint('⚡ Cache hit for extraction: "$cacheKey"');
      return JsonMap.from(cached);
    }

    if (!_hasGeminiKey) return _service.parseBookingCommand(input);

    try {
      final extracted = await _service.callGeminiForJson(
        transcript: input,
        apiKey: geminiApiKey!.trim(),
        model: geminiModel,
        currentState: state,
        learnedContext: _buildLearnedContext(),
        lastQuestion: _lastAssistantQuestion(),
        pendingField: pending,
      );

      _extractionCache[cacheKey] = JsonMap.from(extracted);
      // Cap cache size so it doesn't grow unbounded over a long session.
      if (_extractionCache.length > 50) {
        _extractionCache.remove(_extractionCache.keys.first);
      }
      return extracted;
    } catch (e) {
      debugPrint('AI parsing error; using local parser: $e');
      // Failures are NOT cached.
      return _service.parseBookingCommand(input);
    }
  }

  /// Asks Gemini for help ONLY when the local parser could not
  /// understand a direct answer. Returns null if no API key is set.
  Future<JsonMap?> _aiAssist(String input, String field) async {
    if (!_hasGeminiKey) return null;
    try {
      return await _cachedGeminiExtract(input, field: field);
    } catch (_) {
      return null;
    }
  }

  // -------------------- EXTRACTION --------------------

  Future<void> _runExtraction(String input) async {
    // Gemini now receives the booking state and the last question, so it
    // only needs the latest reply, not a replay of the whole history.
    final extracted = await _cachedGeminiExtract(input);
    _merge(extracted);
    await _advanceAfterExtraction();
  }

  // -------------------- DIRECT CORRECTION --------------------

  Future<void> _applyDirectCorrection(String input, String field) async {
    final normalized = _normalizeAllNumbers(input);
    final cleaned = _service.cleanLocationName(normalized);
    final rejectIntent = _service.interpretConfirmation(normalized);

    switch (field) {
      case 'pickup_location':
        if (rejectIntent == ConfirmIntent.no) {
          _pendingField = field;
          _resetLocationVerificationIfNeeded(field);
          await _askForField(field);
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
          await _askForField(field);
          return;
        }
        break;

      case 'dropoff_location':
        if (rejectIntent == ConfirmIntent.no) {
          _pendingField = field;
          _resetLocationVerificationIfNeeded(field);
          await _askForField(field);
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
          await _askForField(field);
          return;
        }
        break;

      case 'vehicle_type':
      // Local parser first (free + instant); Gemini only if it fails.
        dynamic v = _service.parseBookingCommand(normalized)['vehicle_type'];
        v ??= (await _aiAssist(normalized, field))?['vehicle_type'];
        if (v != null) {
          bookingData['vehicle_type'] = v;
          // Women Mode only exists for intercity; clear it otherwise.
          if (bookingData['ride_type'] != 'intercity') {
            bookingData.remove('women_only');
          }
        } else {
          _pendingField = field;
          await _askForField(field);
          return;
        }
        break;

      case 'women_only':
        final w = _parseWomenModeDirect(normalized);
        if (w != null) {
          // Women Mode is only valid for intercity. If the user hasn't
          // chosen the ride type yet, store the answer anyway; the
          // intercity gate below will keep it consistent once the ride
          // type is known.
          if (bookingData['ride_type'] != null &&
              bookingData['ride_type'] != 'intercity') {
            bookingData.remove('women_only');
          } else {
            bookingData['women_only'] = w;
          }
        } else {
          _pendingField = field;
          await _askForField(field);
          return;
        }
        break;

      case 'pool_type':
        String? p = _parsePoolTypeDirect(normalized);
        p ??= (await _aiAssist(normalized, field))?['pool_type']?.toString();
        if (p != null) {
          bookingData['pool_type'] = p;
          if (p != 'full_month') bookingData.remove('excluded_days');
        } else {
          _pendingField = field;
          await _askForField(field);
          return;
        }
        break;

      case 'schedule_date':
        String? dIso = _parseDateInput(normalized);
        if (dIso == null &&
            (_looksLikeNow(normalized) || _looksRelativeTime(normalized))) {
          dIso = _todayIso();
        }
        if (dIso != null) {
          bookingData['schedule_date'] = dIso;
          // The user may have given the time too ("আগামীকাল বিকাল ৪টা").
          final alreadyHasTime =
              (bookingData['schedule_time']?.toString().trim() ?? '')
                  .isNotEmpty;
          if (!alreadyHasTime) {
            final tLabel = _timeLabel(normalized);
            if (tLabel != null) bookingData['schedule_time'] = tLabel;
          }
        } else {
          _pendingField = field;
          await _askForField(field);
          return;
        }
        break;

      case 'schedule_time':
        String? t = _parseTimeInput(normalized);
        if (t == null) {
          final ai = await _aiAssist(normalized, field);
          final label = ai?['schedule_time']?.toString();
          if (label != null && label.trim().isNotEmpty) {
            t = _parseTimeInput(label) ?? label.trim();
          }
        }
        if (t != null) {
          bookingData['schedule_time'] = t;
          // "আগামীকাল বিকাল ৪টা" / "১৫ ডিসেম্বর ৫টা": take the date too.
          final dFromInput = _parseDateInput(normalized);
          if (_isRelativeOrNowLabel(t)) {
            bookingData['schedule_date'] = _todayIso(); // relative = from now
          } else if (dFromInput != null) {
            bookingData['schedule_date'] = dFromInput;
          }
        } else {
          _pendingField = field;
          await _askForField(field);
          return;
        }
        break;

      case 'excluded_days':
        bookingData['excluded_days'] = _parseExcludedDays(normalized);
        break;

      case 'ride_type':
        dynamic r = _service.parseBookingCommand(normalized)['ride_type'];
        r ??= (await _aiAssist(normalized, field))?['ride_type'];
        if (r != null) {
          bookingData['ride_type'] = r;
          if (r == 'intercity') {
            bookingData['vehicle_type'] = 'car';
            bookingData['pool_type'] = null;
            bookingData.remove('excluded_days');
            bookingData.remove('start_after_minutes');
            bookingData.remove('scheduled_time_iso');
            // Women Mode is only valid for intercity — keep any answer.
          } else if (r == 'ride_share') {
            bookingData['pool_type'] = null;
            bookingData.remove('excluded_days');
            bookingData.remove('start_after_minutes');
            bookingData.remove('scheduled_time_iso');
            // Women Mode is not available outside intercity.
            bookingData.remove('women_only');
          } else if (r == 'carpooling') {
            // Women Mode is not available outside intercity.
            bookingData.remove('women_only');
          }
        } else {
          _pendingField = field;
          await _askForField(field);
          return;
        }
        break;
    }

    _pendingField = null;
    await _advanceAfterExtraction();
  }

  // -------------------- ADVANCE PIPELINE --------------------

  Future<void> _advanceAfterExtraction() async {
    // 1) Tell the user INSTANTLY if a typed place isn't on the map.
    if (!await _verifyTypedLocationsEarly()) return;

    // 2) Past date / already-passed time today -> say so and ask again.
    final problem = _scheduleProblem();
    if (problem != null) {
      if (problem.field == 'schedule_date') {
        bookingData.remove('schedule_date');
      } else {
        bookingData.remove('schedule_time');
      }
      _pendingField = problem.field;
      _awaitingFieldSelection = false;
      await _emitAssistantMessage(problem.message);
      return;
    }

    final missing = _orderedMissingFields();
    generatedJson.value = JsonMap.from(bookingData);

    if (missing.isNotEmpty) {
      // Typed places were already verified above; GPS places are resolved
      // once at the end, when every field is filled.
      final next = missing.first;
      _pendingField = next;
      _awaitingFieldSelection = false;
      await _askForField(next);
      return;
    }

    // All fields complete — verify locations (only once per booking).
    if (!_locationsVerified) {
      final verified = await _verifyLocationsOnMap();
      if (!verified) return;
      _locationsVerified = true;
    }

    _pendingField = null;
    _awaitingFieldSelection = false;
    _fieldSelectionRetries = 0;
    generatedJson.value = JsonMap.from(bookingData);
    awaitingConfirmation.value = true;
    final summary = _confirmation();
    await _emitAssistantMessage(summary);
  }

  // -------------------- LOCATION VERIFICATION --------------------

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
      await _emitAssistantMessage(msg);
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
      await _emitAssistantMessage(msg);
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

    var rawName = _normalizeAllNumbers(
      bookingData[nameKey]?.toString().trim() ?? '',
    );
    if (rawName.isEmpty) return false;

    // LEARNED ALIASES & SAVED ADDRESSES: resolve "home"/"বাসা"/"office"/"অফিস"
    // or previously verified spoken place names instantly.
    final lowerName = rawName.toLowerCase();
    for (final saved in _userSavedAddresses) {
      final label = saved['label']?.toString().trim().toLowerCase() ?? '';
      final addr = saved['address']?.toString().trim() ?? '';
      if (addr.isEmpty) continue;
      final isHomeMatch =
          label == 'home' && (lowerName == 'home' || rawName == 'বাসা' || rawName == 'বাড়ি');
      final isOfficeMatch =
          label == 'office' && (lowerName == 'office' || rawName == 'অফিস');
      if (lowerName == label || isHomeMatch || isOfficeMatch) {
        rawName = addr;
        bookingData[nameKey] = addr;
        break;
      }
    }

    final aliases = _learnedProfile['place_aliases'];
    if (aliases is Map && aliases[rawName.toLowerCase()] is Map) {
      final alias = Map<String, dynamic>.from(aliases[rawName.toLowerCase()] as Map);
      final lat = (alias['lat'] as num?)?.toDouble();
      final lng = (alias['lng'] as num?)?.toDouble();
      final display = alias['display_name']?.toString();
      if (lat != null && lng != null) {
        bookingData[verifiedAddrKey] = rawName;
        bookingData['${nameKey}_osm_display'] = display ?? rawName;
        bookingData[latKey] = lat;
        bookingData[lngKey] = lng;
        bookingData['${nameKey}_query'] = rawName;
        return true;
      }
    }

    // CACHE HIT: skip network call if we've seen this exact place.
    final cacheKey = '$nameKey::$rawName';
    if (_locationCache.containsKey(cacheKey)) {
      final cached = _locationCache[cacheKey];
      if (cached != null) {
        bookingData[verifiedAddrKey] = rawName;
        bookingData['${nameKey}_osm_display'] =
            cached['display_name']?.toString();
        bookingData[latKey] = double.tryParse(cached['lat']?.toString() ?? '');
        bookingData[lngKey] = double.tryParse(cached['lon']?.toString() ?? '');
        bookingData['${nameKey}_query'] = rawName;
        return true;
      }
      return false;
    }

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

    if (matches.isEmpty) {
      _locationCache[cacheKey] = null; // negative cache
      return false;
    }

    final bestMatch = _pickBestPlaceMatch(rawName, matches) ?? matches.first;
    final lat = double.tryParse(bestMatch['lat']?.toString() ?? '');
    final lng = double.tryParse(bestMatch['lon']?.toString() ?? '');
    if (lat == null || lng == null) {
      _locationCache[cacheKey] = null;
      return false;
    }

    final displayName = bestMatch['display_name']?.toString().trim();

    bookingData['${nameKey}_query'] = rawName;
    bookingData[verifiedAddrKey] = rawName;
    bookingData['${nameKey}_osm_display'] = displayName;
    bookingData[latKey] = lat;
    bookingData[lngKey] = lng;

    _locationCache[cacheKey] = bestMatch;
    unawaited(
      _recordLearnedPlaceAlias(rawName, displayName ?? rawName, lat, lng),
    );
    return true;
  }

  List<String> _buildSearchQueries(String rawName) {
    final out = <String>[];
    void addQuery(String? q) {
      if (q == null) return;
      final trimmed =
      _normalizeAllNumbers(q).trim().replaceAll(RegExp(r'\s+'), ' ');
      if (trimmed.isNotEmpty && !out.contains(trimmed)) out.add(trimmed);
    }

    addQuery(rawName);

    final withoutFiller = rawName
        .replaceAll(
      RegExp(r'\b(নাম্বার|নম্বর|এলাকা|গোল চত্বর|মোড়|সেক্টর|ব্লক)\b'),
      ' ',
    )
        .trim();
    addQuery(withoutFiller);
    addQuery(_banglaToEnglishPlaceQuery(rawName));
    addQuery(_banglaToEnglishPlaceQuery(withoutFiller));
    return out;
  }

  String _banglaToEnglishPlaceQuery(String input) {
    var text = _normalizeAllNumbers(input).trim();
    const placeMap = <String, String>{
      'মিরপুর': 'Mirpur', 'উত্তরা': 'Uttara', 'ধানমন্ডি': 'Dhanmondi',
      'গুলশান': 'Gulshan', 'বনানী': 'Banani', 'মহাখালী': 'Mohakhali',
      'ফার্মগেট': 'Farmgate', 'মোহাম্মদপুর': 'Mohammadpur', 'বাড্ডা': 'Badda',
      'রামপুরা': 'Rampura', 'যাত্রাবাড়ী': 'Jatrabari', 'মতিঝিল': 'Motijheel',
      'শাহবাগ': 'Shahbagh', 'নিউমার্কেট': 'New Market',
      'নিউ মার্কেট': 'New Market', 'আজিমপুর': 'Azimpur',
      'লালবাগ': 'Lalbagh', 'সদরঘাট': 'Sadarghat', 'খিলগাঁও': 'Khilgaon',
      'মালিবাগ': 'Malibagh', 'শান্তিনগর': 'Shantinagar',
      'কাকরাইল': 'Kakrail', 'তেজগাঁও': 'Tejgaon',
      'ক্যান্টনমেন্ট': 'Cantonment', 'এয়ারপোর্ট': 'Airport',
      'সাভার': 'Savar', 'গাজীপুর': 'Gazipur', 'নারায়ণগঞ্জ': 'Narayanganj',
      'নয়াবাজার': 'Nayabazar', 'কলাবাগান': 'Kalabagan',
      'শ্যামলী': 'Shyamoli', 'কল্যাণপুর': 'Kallyanpur',
      'গাবতলী': 'Gabtoli', 'আগারগাঁও': 'Agargaon',
      'কাজিপাড়া': 'Kazipara', 'শেওড়াপাড়া': 'Shewrapara',
      'পল্লবী': 'Pallabi', 'রূপনগর': 'Rupnagar',
      'দক্ষিণখান': 'Dakshin Khan', 'উত্তরখান': 'Uttar Khan',
      'খিলক্ষেত': 'Khilkhet', 'বসুন্ধরা': 'Bashundhara', 'কুড়িল': 'Kuril',
      'সেক্টর': 'Sector', 'ব্লক': 'Block', 'রোড': 'Road',
      'ঢাকা': 'Dhaka', 'চট্টগ্রাম': 'Chattogram', 'সিলেট': 'Sylhet',
      'রাজশাহী': 'Rajshahi', 'খুলনা': 'Khulna', 'রংপুর': 'Rangpur',
      'বরিশাল': 'Barishal', 'ময়মনসিংহ': 'Mymensingh', 'কুমিল্লা': 'Cumilla',
      'কক্সবাজার': 'Coxs Bazar', 'জামালপুর': 'Jamalpur',
      'সরিষাবাড়ী': 'Sarishabari',
    };
    placeMap.forEach((bn, en) => text = text.replaceAll(bn, ' $en '));
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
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
        if (hay.contains(token)) score += 12;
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

    // Women Mode exists ONLY for intercity (which is always a car).
    if (bookingData['ride_type'] == 'intercity' &&
        !bookingData.containsKey('women_only')) {
      m.add('women_only');
    }

    if (bookingData['ride_type'] == 'carpooling' &&
        bookingData['pool_type'] == null) {
      m.add('pool_type');
    }

    final dateStr = bookingData['schedule_date']?.toString().trim() ?? '';
    if (dateStr.isEmpty) m.add('schedule_date');

    final timeStr = bookingData['schedule_time']?.toString().trim() ?? '';
    if (timeStr.isEmpty) m.add('schedule_time');

    if (bookingData['ride_type'] == 'carpooling' &&
        bookingData['pool_type'] == 'full_month' &&
        !bookingData.containsKey('excluded_days')) {
      m.add('excluded_days');
    }

    return m;
  }

  Future<void> _askForField(String field) async {
    final q = _questionForField(field);
    await _emitAssistantMessage(q);
  }

  Future<void> _askWhichFieldToChange() async {
    final reply = selectedLocale.value == 'bn_BD'
        ? 'কোন তথ্যটি পরিবর্তন করতে চান? পিকআপ, গন্তব্য, যানবাহন, ওমেন মোড, তারিখ, সময়, বার, নাকি রাইডের ধরন? কিছু পরিবর্তন করতে না চাইলে "সব ঠিক আছে" বলুন।'
        : 'Which field would you like to change: pickup, dropoff, vehicle, women mode, date, time, days, or ride type? If nothing needs changing, say "all good".';
    await _emitAssistantMessage(reply);
  }

  String? _detectTargetField(String input) {
    final l = input.toLowerCase();
    bool has(List<String> words) => words.any(l.contains);

    if (has(const ['pickup', 'pick up', 'pick-up', 'পিকআপ', 'উঠা', 'তোলা'])) {
      return 'pickup_location';
    }
    if (has(const [
      'dropoff', 'drop off', 'drop-off', 'drop', 'destination',
      'গন্তব্য', 'নামা', 'নামব',
    ])) {
      return 'dropoff_location';
    }
    if (has(const [
      'women mode', 'women', 'woman', 'female', 'ladies',
      'ওমেন', 'মহিলা', 'নারী', 'লেডিস',
    ])) {
      return 'women_only';
    }
    if (has(const ['schedule_date', 'তারিখ']) ||
        RegExp(r'\bdate\b').hasMatch(l)) {
      return 'schedule_date';
    }
    if (has(const ['schedule_time', 'time', 'সময়', 'কয়টায়'])) {
      return 'schedule_time';
    }
    if (has(const ['excluded_days', 'days', 'বার', 'দিন', 'ছুটি', 'বাদ'])) {
      return 'excluded_days';
    }
    if (has(const [
      'vehicle', 'যানবাহন', 'গাড়ি', 'বাইক', 'সিএনজি', 'কার',
      'bike', 'cng', 'car',
    ])) {
      return 'vehicle_type';
    }
    if (has(const [
      'ride type', 'carpool', 'intercity', 'share',
      'রাইডের ধরন', 'কারপুল', 'ইন্টারসিটি',
    ])) {
      return 'ride_type';
    }
    if (has(const ['pool', 'single day', 'full month', 'দৈনিক', 'মাসিক'])) {
      return 'pool_type';
    }
    return null;
  }

  Future<void> _finalizeBooking() async {
    awaitingConfirmation.value = false;
    _pendingField = null;
    _awaitingFieldSelection = false;
    _fieldSelectionRetries = 0;
    bookingConfirmed.value = true;
    final result = JsonMap.from(bookingData);
    result['intent'] = 'book_ride';
    result['auto_submit'] = true;

    if (result['ride_type'] != 'carpooling') {
      result.remove('pool_type');
      result.remove('excluded_days');
      result.remove('end_date');
      result.remove('evening_pickup');
      result.remove('morning_pickup');
    }

    // Women Mode is Intercity-only.
    if (result['ride_type'] != 'intercity') {
      result.remove('women_only');
    }

    result['raw_transcript'] = conversation
        .where((m) => m.role == AiRole.user)
        .map((m) => m.text)
        .join(' | ');
    generatedJson.value = result;
    await saveTripPreset(result);
    unawaited(_recordLearnedPreferences(result));

    final targetTime = _resolveTargetPostTime(result);
    if (targetTime != null) {
      result['target_post_iso'] = targetTime.toIso8601String();
      _startScheduledCountdownTo(result, targetTime);
      unawaited(
        StorageService.savePendingScheduledBooking(_currentUserId, result),
      );
      final remainingMins =
          (targetTime.difference(DateTime.now()).inSeconds / 60).ceil();
      statusText.value = 'Scheduled';
      final pickup = (result['pickup_location'] ?? '').toString();
      final dropoff = (result['dropoff_location'] ?? '').toString();
      final reply = selectedLocale.value == 'bn_BD'
          ? 'নিশ্চিত! নির্ধারিত সময়ে (${_toBanglaDigits(remainingMins.toString())} মিনিট পর) আপনার ট্রিপ ($pickup থেকে $dropoff) স্বয়ংক্রিয়ভাবে পোস্ট হবে। চাইলে এখনই পোস্ট বা বাতিল করতে পারেন।'
          : 'Confirmed! Your trip ($pickup → $dropoff) is saved and will post automatically at the scheduled time. You can Post Instantly or Cancel anytime.';
      conversation.add(AiChatMessage(role: AiRole.assistant, text: reply));
      _clearActiveDraftAfterFinalize();
      await speak(reply);
      openAgentSheet();
      return;
    }

    statusText.value = 'Booking details confirmed';
    final fare = _estimateBookingFare();
    final rideLabel = selectedLocale.value == 'bn_BD'
        ? _bnRideName(result['ride_type']?.toString())
        : (result['ride_type'] ?? 'ride_share')
            .toString()
            .replaceAll('_', ' ');
    final pickup = (result['pickup_location'] ?? '').toString();
    final dropoff = (result['dropoff_location'] ?? '').toString();
    final fareText = fare != null
        ? (selectedLocale.value == 'bn_BD'
            ? ' (${_toBanglaDigits(fare.finalFare.toString())} টাকা)'
            : ' (৳${fare.finalFare})')
        : '';
    final reply = selectedLocale.value == 'bn_BD'
        ? 'ধন্যবাদ! আপনার $rideLabel ট্রিপ ($pickup থেকে $dropoff$fareText) পাঠানো হয়েছে এবং ভবিষ্যতের জন্য সেভ করা হয়েছে।'
        : 'Booked your $rideLabel trip ($pickup → $dropoff$fareText) and saved it for future calls.';
    conversation.add(AiChatMessage(role: AiRole.assistant, text: reply));
    onBookingJsonReady?.call(result);
    _clearActiveDraftAfterFinalize();
    await speak(reply);
    openAgentSheet();
  }

  void _clearActiveDraftAfterFinalize() {
    bookingData.clear();
    _locationsVerified = false;
    _pendingField = null;
    _awaitingFieldSelection = false;
    _fieldSelectionRetries = 0;
  }

  Future<void> clearAllSavedTrips() async {
    savedTrips.clear();
    await _persistSavedTrips();
  }

  DateTime? _resolveTargetPostTime(JsonMap data) {
    final now = DateTime.now();

    final directMin = (data['start_after_minutes'] as num?)?.toInt() ?? 0;
    if (directMin > 0) {
      return now.add(Duration(minutes: directMin));
    }

    final rawTime = data['schedule_time']?.toString().toLowerCase() ?? '';
    final minMatch = RegExp(r'(\d+)\s*(?:min|mins|minute|minutes|মিনিট)')
        .firstMatch(rawTime);
    if (minMatch != null) {
      final m = int.tryParse(minMatch.group(1) ?? '') ?? 0;
      if (m > 0) return now.add(Duration(minutes: m));
    }
    final hrMatch = RegExp(r'(\d+)\s*(?:hr|hrs|hour|hours|ঘণ্টা|ঘন্টা)')
        .firstMatch(rawTime);
    if (hrMatch != null) {
      final h = int.tryParse(hrMatch.group(1) ?? '') ?? 0;
      if (h > 0) return now.add(Duration(hours: h));
    }

    final isoRaw = data['scheduled_time_iso']?.toString() ?? '';
    if (isoRaw.isNotEmpty) {
      final parsedIso = DateTime.tryParse(isoRaw);
      if (parsedIso != null &&
          parsedIso.difference(now).inSeconds >= 60) {
        return parsedIso;
      }
    }

    final dateRaw = data['schedule_date']?.toString() ?? '';
    if (dateRaw.isNotEmpty) {
      final parsedDate = DateTime.tryParse(dateRaw);
      if (parsedDate != null) {
        final parsedTime = _parseClockTime(rawTime);
        final target = DateTime(
          parsedDate.year,
          parsedDate.month,
          parsedDate.day,
          parsedTime?.hour ?? 9,
          parsedTime?.minute ?? 0,
        );
        if (target.difference(now).inSeconds >= 60) {
          return target;
        }
      }
    }

    return null;
  }

  ({int hour, int minute})? _parseClockTime(String raw) {
    if (raw.isEmpty || raw.contains('now') || raw.contains('এখন')) {
      return null;
    }
    final normalized = _normalizeAllNumbers(raw.toLowerCase());
    final match = RegExp(r'(\d{1,2})(?::(\d{2}))?').firstMatch(normalized);
    if (match == null) return null;

    var hour = int.tryParse(match.group(1) ?? '') ?? 0;
    final minute = int.tryParse(match.group(2) ?? '0') ?? 0;
    final isPm = normalized.contains('pm') ||
        normalized.contains('বিকাল') ||
        normalized.contains('বিকেল') ||
        normalized.contains('সন্ধ্যা') ||
        normalized.contains('দুপুর') ||
        normalized.contains('রাত');

    if (isPm && hour < 12) hour += 12;
    if (!isPm && hour == 12) hour = 0;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return (hour: hour, minute: minute);
  }

  void _startScheduledCountdownTo(JsonMap booking, DateTime targetTime) {
    _scheduledTimer?.cancel();
    pendingScheduledBooking.value = JsonMap.from(booking);

    void updateRemaining() {
      final secs = targetTime.difference(DateTime.now()).inSeconds;
      if (secs <= 0) {
        _scheduledTimer?.cancel();
        _scheduledTimer = null;
        unawaited(postScheduledNow());
      } else {
        scheduledRemainingSeconds.value = secs;
      }
    }

    updateRemaining();
    _scheduledTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => updateRemaining(),
    );
  }

  Future<void> postScheduledNow() async {
    final pending = pendingScheduledBooking.value;
    if (pending == null) return;

    _scheduledTimer?.cancel();
    _scheduledTimer = null;
    pendingScheduledBooking.value = null;
    scheduledRemainingSeconds.value = 0;
    await StorageService.clearPendingScheduledBooking(_currentUserId);

    final result = JsonMap.from(pending);
    result.remove('target_post_iso');
    result['auto_submit'] = true;
    statusText.value = 'Posting ride now...';

    final msg = selectedLocale.value == 'bn_BD'
        ? 'আপনার নির্ধারিত রাইডটি এখন পোস্ট করা হচ্ছে!'
        : 'Posting your scheduled ride now!';
    conversation.add(AiChatMessage(role: AiRole.assistant, text: msg));
    onBookingJsonReady?.call(result);
    await speak(msg);
  }

  Future<void> cancelScheduledBooking() async {
    if (pendingScheduledBooking.value == null) return;

    _scheduledTimer?.cancel();
    _scheduledTimer = null;
    pendingScheduledBooking.value = null;
    scheduledRemainingSeconds.value = 0;
    await StorageService.clearPendingScheduledBooking(_currentUserId);
    statusText.value = 'Scheduled ride canceled';

    final msg = selectedLocale.value == 'bn_BD'
        ? 'নির্ধারিত রাইড পোস্টটি বাতিল করা হয়েছে।'
        : 'Scheduled ride post canceled.';
    await _emitAssistantMessage(msg);
  }

  FareBreakdown? _estimateBookingFare() {
    final pLat = (bookingData['pickup_lat'] as num?)?.toDouble();
    final pLng = (bookingData['pickup_lng'] as num?)?.toDouble();
    final dLat = (bookingData['dropoff_lat'] as num?)?.toDouble();
    final dLng = (bookingData['dropoff_lng'] as num?)?.toDouble();
    if (pLat == null || pLng == null || dLat == null || dLng == null) {
      return null;
    }

    final rideType = bookingData['ride_type']?.toString() ?? 'ride_share';
    final vehicleType = bookingData['vehicle_type']?.toString() ?? 'car';
    return FareCalculator.calculateFromPoints(
      pickup: LatLng(pLat, pLng),
      dropoff: LatLng(dLat, dLng),
      rideType: rideType,
      vehicleType: vehicleType,
    );
  }

  bool _isCancelRideCommand(String text, {required bool isAwaitingConfirm}) {
    final lower = text.toLowerCase().trim();
    if (lower.contains("don't cancel") ||
        lower.contains('do not cancel') ||
        text.contains('বাতিল না') ||
        text.contains('ক্যানসেল না')) {
      return false;
    }

    return lower.contains('cancel') ||
        lower.contains('stop ride') ||
        text.contains('বাতিল') ||
        text.contains('ক্যানসেল') ||
        text.contains('ক্যান্সেল');
  }

  Future<bool?> _tryCancelActiveRideViaHome() async {
    if (!Get.isRegistered<HomeController>()) return null;
    final home = Get.find<HomeController>();
    await home.refreshActiveRequest(silent: true);
    if (home.activeRequest.value == null) return null;
    return home.cancelActiveRequest();
  }

  bool _isSaveTripCommand(String text) {
    final lower = text.toLowerCase();
    return lower.contains('save this') ||
        lower.contains('save trip') ||
        lower.contains('save ride') ||
        lower.contains('for future') ||
        text.contains('সেভ') ||
        text.contains('ভবিষ্যতের');
  }

  bool _isRecallTripCommand(String text) {
    final lower = text.toLowerCase();
    return lower.contains('repeat') ||
        lower.contains('last ride') ||
        lower.contains('last trip') ||
        lower.contains('saved trip') ||
        lower.contains('saved ride') ||
        text.contains('আগের') ||
        text.contains('সেভ করা');
  }

  JsonMap? _findMatchingSavedTrip(String text) {
    if (savedTrips.isEmpty) return null;
    final lower = text.toLowerCase();
    String? wantedType;
    if (lower.contains('carpool') || text.contains('কারপুল')) {
      wantedType = 'carpooling';
    } else if (lower.contains('intercity') || text.contains('ইন্টারসিটি')) {
      wantedType = 'intercity';
    } else if (lower.contains('ride share') || text.contains('রাইড')) {
      wantedType = 'ride_share';
    }
    if (wantedType != null) {
      for (final item in savedTrips) {
        if (item['ride_type'] == wantedType) return item;
      }
    }
    return savedTrips.first;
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
      'ride_type', 'pool_type', 'vehicle_type',
      'pickup_location', 'dropoff_location',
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

    final rawSchedule = values['schedule_time'];
    if (rawSchedule != null && rawSchedule.toString().trim().isNotEmpty) {
      bookingData['schedule_time'] = rawSchedule.toString().trim();
    }

    final rawDate = values['schedule_date']?.toString().trim();
    if (rawDate != null && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(rawDate)) {
      bookingData['schedule_date'] = rawDate;
    }

    if (values.containsKey('excluded_days') && values['excluded_days'] != null) {
      bookingData['excluded_days'] = values['excluded_days'];
    }

    // Women Mode is Intercity-only.
    if (_pendingField == 'women_only' || values['women_only'] == true) {
      if (bookingData['ride_type'] == 'intercity') {
        bookingData['women_only'] = values['women_only'] == true;
      } else {
        bookingData.remove('women_only');
      }
    }

    if (values['pickup_use_current_location'] == true) {
      bookingData['pickup_use_current_location'] = true;
      bookingData['pickup_location'] = null;
    }
    if (values['dropoff_use_current_location'] == true) {
      bookingData['dropoff_use_current_location'] = true;
      bookingData['dropoff_location'] = null;
    }

    if (values['start_after_minutes'] is num &&
        (values['start_after_minutes'] as num) > 0) {
      bookingData['start_after_minutes'] =
          (values['start_after_minutes'] as num).toInt();
    }
    if (values['scheduled_time_iso'] != null &&
        values['scheduled_time_iso'].toString().trim().isNotEmpty) {
      bookingData['scheduled_time_iso'] =
          values['scheduled_time_iso'].toString().trim();
    }

    if (bookingData['ride_type'] == 'intercity') {
      bookingData['vehicle_type'] = 'car';
      bookingData['pool_type'] = null;
      bookingData.remove('excluded_days');
    } else if (bookingData['ride_type'] == 'ride_share') {
      bookingData['pool_type'] = null;
      bookingData.remove('excluded_days');
      // Women Mode is Intercity-only.
      bookingData.remove('women_only');
    } else if (bookingData['ride_type'] == 'carpooling') {
      if (bookingData['pool_type'] != 'full_month') {
        bookingData.remove('excluded_days');
      }
      // Women Mode is Intercity-only.
      bookingData.remove('women_only');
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
          return 'আপনি কোথায় যেতে চান? গন্তব্যের নাম বলুন।';
        case 'vehicle_type':
          return 'কোন যানবাহন চান—বাইক, সিএনজি, নাকি কার?';
        case 'pool_type':
          return 'কারপুলিংটি এক দিনের জন্য, নাকি পুরো মাসের জন্য?';
        case 'schedule_date':
          return 'কোন তারিখে রাইডটি করতে চান? যেমন: "আজ", "আগামীকাল" বা "১৫ ডিসেম্বর"।';
        case 'schedule_time':
          return 'কোন সময়ে রাইডটি শুরু করতে চান? যেমন: "বিকাল ৪টা" বা "সকাল ৯টা"। এখনই চাইলে "এখন" বলুন।';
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
      case 'schedule_date':
        return 'Which date is the ride for? Example: "today", "tomorrow" or "15 December".';
      case 'schedule_time':
        return 'What time should the ride start? Example: "4 PM" or "9 AM". Say "now" for an immediate ride.';
      case 'excluded_days':
        return 'Which days of the week should be excluded for the monthly pool? Say none if no day is excluded.';
      default:
        return 'Could you clarify that information?';
    }
  }

  String _confirmation() {
    final ride = bookingData['ride_type'];
    final pickup = (bookingData['pickup_location'] ??
        bookingData['pickup_verified_address'] ??
        (selectedLocale.value == 'bn_BD'
            ? 'আপনার বর্তমান অবস্থান'
            : 'your current location'))
        .toString();
    final dropoff = (bookingData['dropoff_location'] ??
        bookingData['dropoff_verified_address'] ??
        (selectedLocale.value == 'bn_BD'
            ? 'আপনার বর্তমান অবস্থান'
            : 'your current location'))
        .toString();
    final vehicle = bookingData['vehicle_type'];
    final womenOnly = bookingData['women_only'] == true;
    final pool = bookingData['pool_type'];
    final timeStr = bookingData['schedule_time']?.toString() ?? '';
    final dateIso = bookingData['schedule_date']?.toString() ?? '';
    final excludedList = (bookingData['excluded_days'] is List)
        ? List<String>.from(bookingData['excluded_days'] as List)
        : const <String>[];

    if (selectedLocale.value == 'bn_BD') {
      final rideName = _bnRideName(ride?.toString());
      final vehicleBn = _bnVehicleName(vehicle?.toString());
      // Women Mode is Intercity-only.
      final womenPart = ride == 'intercity'
          ? 'ওমেন মোড: ${womenOnly ? 'হ্যাঁ' : 'না'}। '
          : '';
      final poolPart = ride == 'carpooling'
          ? 'কারপুল: ${pool == 'full_month' ? 'পুরো মাস' : 'এক দিন'}।'
          '${pool == 'full_month' ? ' বাদ দেওয়া বার: ${excludedList.isEmpty ? 'নেই' : excludedList.join(', ')}।' : ''}'
          : '';
      final fare = _estimateBookingFare();
      final farePartBn = fare != null
          ? ' আনুমানিক ভাড়া: ${_toBanglaDigits(fare.finalFare.toString())} টাকা${fare.isCarpooling ? ' (২০% ছাড়ে)' : ''}।'
          : '';
      final timeBn =
          timeStr.isNotEmpty ? _toBanglaDigits(_timeForSpeech(timeStr, true)) : '';
      return 'আপনার রাইড: $rideName। পিকআপ: $pickup। গন্তব্য: $dropoff। '
          '${ride == 'intercity' ? '' : 'যানবাহন: $vehicleBn। '}'
          '$womenPart'
          '$poolPart'
          '${dateIso.isNotEmpty ? ' তারিখ: ${_dateLabel(dateIso, true)}।' : ''}'
          '${timeBn.isNotEmpty ? ' সময়: $timeBn।' : ''}'
          '$farePartBn'
          ' তথ্যগুলো কি সঠিক? নিশ্চিত করতে হ্যাঁ বলুন, অথবা ভুল তথ্যটি বলুন।';
    }
    final fareEn = _estimateBookingFare();
    final farePartEn = fareEn != null
        ? ', estimated fare: ৳${fareEn.finalFare}${fareEn.isCarpooling ? ' (Save 20% carpool)' : ''}'
        : '';
    final womenEn = ride == 'intercity'
        ? ', women mode: ${womenOnly ? 'yes' : 'no'}'
        : '';
    final poolEn = ride == 'carpooling'
        ? ' ($pool${pool == 'full_month' ? ', excluded: ${excludedList.isEmpty ? 'none' : excludedList.join(', ')}' : ''})'
        : '';
    return 'Please confirm: $ride from $pickup to $dropoff'
        '${ride == 'intercity' ? '' : ' by $vehicle'}'
        '$womenEn'
        '$poolEn'
        '${dateIso.isNotEmpty ? ', date: ${_dateLabel(dateIso, false)}' : ''}'
        '${timeStr.isNotEmpty ? ', time: ${_timeForSpeech(timeStr, false)}' : ''}'
        '$farePartEn. '
        'Is this correct? Say yes to confirm, or tell me what to change.';
  }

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
    _fieldSelectionRetries = 0;
    liveTranscript.value = '';
    statusText.value = 'Drag or tap to speak (BN / EN)';
    _locationsVerified = false;
    _extractionCache.clear();
    _locationCache.clear();
    _initDefaultButtonPosition();
  }

  String prettyJson() => generatedJson.value == null
      ? ''
      : const JsonEncoder.withIndent('  ').convert(generatedJson.value);
}