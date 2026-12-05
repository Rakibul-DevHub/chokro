import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:speech_to_text/speech_to_text.dart' as stt;

class AiRideAgentWidget extends StatefulWidget {
  final String? geminiApiKey;
  final void Function(Map<String, dynamic> bookingJson)?
  onBookingJsonReady;

  const AiRideAgentWidget({
    super.key,
    this.geminiApiKey,
    this.onBookingJsonReady,
  });

  @override
  State<AiRideAgentWidget> createState() => _AiRideAgentWidgetState();
}

class _AiRideAgentWidgetState extends State<AiRideAgentWidget>
    with SingleTickerProviderStateMixin {
  final stt.SpeechToText _speech = stt.SpeechToText();

  Offset _position = const Offset(280, 560);

  bool _isInitialized = false;
  bool _isInitializing = false;
  bool _isListening = false;
  bool _isProcessing = false;

  String _selectedLocale = 'bn_BD';

  List<stt.LocaleName> _availableLocales = [];

  String _liveTranscript = '';
  String _statusText = 'Drag or tap to speak (BN / EN)';

  String? _lastSpeechError;

  Map<String, dynamic>? _generatedJson;

  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    _initSpeech();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _speech.stop();
    super.dispose();
  }

  // --------------------------------------------------
  // SPEECH LOCALE
  // --------------------------------------------------

  String _resolveLocaleId() {
    if (_availableLocales.isEmpty) {
      return _selectedLocale;
    }

    final normalizedTarget =
    _selectedLocale.replaceAll('-', '_').toLowerCase();

    for (final locale in _availableLocales) {
      if (locale.localeId.replaceAll('-', '_').toLowerCase() ==
          normalizedTarget) {
        return locale.localeId;
      }
    }

    final langPrefix = normalizedTarget.split('_').first;

    for (final locale in _availableLocales) {
      final id =
      locale.localeId.replaceAll('-', '_').toLowerCase();

      if (id.startsWith('${langPrefix}_') || id == langPrefix) {
        return locale.localeId;
      }
    }

    return _selectedLocale;
  }

  // --------------------------------------------------
  // INITIALIZE SPEECH
  // --------------------------------------------------

  Future<void> _initSpeech() async {
    if (_isInitializing || _isInitialized) return;

    _isInitializing = true;

    try {
      final available = await _speech.initialize(
        debugLogging: true,
        onStatus: (status) {
          if (!mounted) return;

          if (status == 'done' || status == 'notListening') {
            final transcript = _liveTranscript.trim();

            setState(() {
              _isListening = false;
              _pulseController.stop();
              _pulseController.reset();
            });

            if (transcript.isNotEmpty && !_isProcessing) {
              _buildBookingJsonFromText(transcript);
            }
          }
        },
        onError: (error) {
          if (!mounted) return;

          setState(() {
            _isListening = false;
            _pulseController.stop();
            _pulseController.reset();

            _lastSpeechError = error.errorMsg;
            _statusText = 'Mic error: ${error.errorMsg}';
          });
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

      if (!mounted) return;

      setState(() {
        _isInitialized = available;
        _availableLocales = locales;

        if (available) {
          _lastSpeechError = null;
          _statusText = 'Drag or tap to speak (BN / EN)';
        } else {
          _lastSpeechError = 'Speech recognition unavailable';
        }
      });
    } catch (e) {
      debugPrint('Speech initialization error: $e');

      if (mounted) {
        setState(() {
          _isInitialized = false;
          _lastSpeechError = e.toString();
        });
      }
    } finally {
      _isInitializing = false;
    }
  }

  // --------------------------------------------------
  // START / STOP LISTENING
  // --------------------------------------------------

  Future<void> _toggleListening() async {
    if (_isProcessing || _isInitializing) return;

    if (_isListening) {
      await _speech.stop();

      if (!mounted) return;

      setState(() {
        _isListening = false;
        _pulseController.stop();
        _pulseController.reset();
      });

      return;
    }

    if (!_isInitialized) {
      await _initSpeech();
    }

    if (!_isInitialized) {
      if (mounted) {
        final detail = _lastSpeechError != null
            ? 'Speech service unavailable ($_lastSpeechError). Type your command or tap Retry.'
            : 'Speech service unavailable. Type your command below.';

        _openAgentSheet(initialMessage: detail);
      }

      return;
    }

    final localeToUse = _resolveLocaleId();

    setState(() {
      _liveTranscript = '';
      _generatedJson = null;
      _lastSpeechError = null;
      _isListening = true;

      _statusText = _selectedLocale == 'bn_BD'
          ? 'বাংলায় বলুন...'
          : 'Listening in English...';
    });

    _pulseController.repeat(reverse: true);

    try {
      await _speech.listen(
        localeId: localeToUse,
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.dictation,
          partialResults: true,
        ),
        onResult: (result) {
          if (!mounted) return;

          setState(() {
            _liveTranscript = result.recognizedWords;
          });
        },
      );
    } catch (e) {
      debugPrint('Microphone error: $e');

      if (!mounted) return;

      setState(() {
        _isListening = false;
        _pulseController.stop();
        _pulseController.reset();
        _statusText = 'Could not start microphone: $e';
      });
    }
  }

  // --------------------------------------------------
  // GENERATE BOOKING JSON
  // --------------------------------------------------

  Future<void> _buildBookingJsonFromText(
      String transcript,
      ) async {
    if (!mounted || _isProcessing || transcript.trim().isEmpty) {
      return;
    }

    setState(() {
      _isProcessing = true;
      _statusText = 'Generating booking JSON...';
    });

    Map<String, dynamic> resultJson;

    final apiKey = widget.geminiApiKey?.trim() ?? '';

    if (apiKey.isNotEmpty) {
      try {
        resultJson = await _callGeminiForJson(
          transcript,
          apiKey,
        );
      } catch (e) {
        debugPrint('Gemini API error: $e');

        resultJson = _parseBookingCommand(transcript);
      }
    } else {
      resultJson = _parseBookingCommand(transcript);
    }

    if (!mounted) return;

    setState(() {
      _generatedJson = resultJson;
      _isProcessing = false;
      _statusText = 'JSON ready';
    });

    widget.onBookingJsonReady?.call(resultJson);

    _openAgentSheet();
  }

  // --------------------------------------------------
  // GEMINI API
  // --------------------------------------------------

  Future<Map<String, dynamic>> _callGeminiForJson(
      String transcript,
      String apiKey,
      ) async {
    final uri = Uri.https(
      'generativelanguage.googleapis.com',
      '/v1beta/models/gemini-3.5-flash-lite:generateContent',
      {'key': apiKey},
    );

    final now = DateTime.now();

    final prompt = '''
You are a ride-booking parser for a Bangladesh ride-hailing and carpooling app called Chokro.

Extract booking information from Bangla or English speech.

Rules:
1. Extract only clean pickup and dropoff place names.
2. Never include time words or action verbs in location names.
3. Detect ride type correctly.
4. Intercity rides must always use car.
5. Detect vehicle type.
6. Detect women-only requests.
7. Convert relative times into scheduled_time_iso.
8. Use null when information is unavailable.
9. Return valid JSON only.

Transcript: "$transcript"

Current local time: "${now.toIso8601String()}"

Return JSON matching this schema:

{
  "intent": "book_ride",
  "ride_type": "carpooling",
  "pool_type": "single_day",
  "vehicle_type": "car",
  "pickup_location": null,
  "dropoff_location": null,
  "start_after_minutes": null,
  "scheduled_time_iso": null,
  "women_only": false,
  "raw_transcript": "$transcript"
}
''';

    final response = await http
        .post(
      uri,
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': prompt},
            ],
          },
        ],
        'generationConfig': {
          'responseMimeType': 'application/json',
          'temperature': 0.1,
        },
      }),
    )
        .timeout(const Duration(seconds: 25));

    if (response.statusCode != 200) {
      throw Exception(
        'Gemini HTTP ${response.statusCode}: ${response.body}',
      );
    }

    final decoded =
    jsonDecode(response.body) as Map<String, dynamic>;

    final candidates =
        decoded['candidates'] as List<dynamic>? ?? [];

    if (candidates.isEmpty) {
      throw Exception('No Gemini candidates returned');
    }

    final content =
    candidates.first['content'] as Map<String, dynamic>?;

    final parts =
        content?['parts'] as List<dynamic>? ?? [];

    final responseText = parts.isNotEmpty
        ? parts.first['text']?.toString() ?? ''
        : '';

    final cleaned = responseText
        .replaceAll('```json', '')
        .replaceAll('```', '')
        .trim();

    final parsed = jsonDecode(cleaned);

    if (parsed is! Map) {
      throw Exception('Invalid Gemini JSON response');
    }

    final fallback = _parseBookingCommand(transcript);

    final result = Map<String, dynamic>.from(parsed);

    final rideType = result['ride_type'];

    if (rideType != 'carpooling' &&
        rideType != 'ride_share' &&
        rideType != 'intercity') {
      result['ride_type'] = fallback['ride_type'];
    }

    if (result['ride_type'] == 'intercity') {
      result['vehicle_type'] = 'car';
      result['pool_type'] = null;
    } else {
      final vehicle = result['vehicle_type'];

      if (!['bike', 'cng', 'car'].contains(vehicle)) {
        result['vehicle_type'] = fallback['vehicle_type'];
      }

      if (result['ride_type'] == 'carpooling') {
        if (!['single_day', 'full_month']
            .contains(result['pool_type'])) {
          result['pool_type'] = fallback['pool_type'];
        }
      } else {
        result['pool_type'] = null;
      }
    }

    result['intent'] = 'book_ride';

    result['women_only'] = result['women_only'] == true;

    result['pickup_location'] =
        _cleanLocationName(result['pickup_location']?.toString()) ??
            fallback['pickup_location'];

    result['dropoff_location'] =
        _cleanLocationName(result['dropoff_location']?.toString()) ??
            fallback['dropoff_location'];

    result['scheduled_time_iso'] ??=
    fallback['scheduled_time_iso'];

    result['start_after_minutes'] ??=
    fallback['start_after_minutes'];

    result['raw_transcript'] = transcript;

    return result;
  }

  // --------------------------------------------------
  // BANGLA NUMBER NORMALIZATION
  // --------------------------------------------------

  String _normalizeBanglaNumbers(String input) {
    const bnDigits = {
      '০': '0',
      '১': '1',
      '২': '2',
      '৩': '3',
      '৪': '4',
      '৫': '5',
      '৬': '6',
      '৭': '7',
      '৮': '8',
      '৯': '9',
    };

    var output = input;

    bnDigits.forEach((bn, en) {
      output = output.replaceAll(bn, en);
    });

    const wordMap = <String, String>{
      'পঁয়তাল্লিশ': '45',
      'পয়তাল্লিশ': '45',
      'চল্লিশ': '40',
      'পঁয়ত্রিশ': '35',
      'পয়ত্রিশ': '35',
      'ত্রিশ': '30',
      'পঁচিশ': '25',
      'কুড়ি': '20',
      'কুড়ি': '20',
      'পনেরো': '15',
      'পনের': '15',
      'বারো': '12',
      'বার': '12',
      'এগারো': '11',
      'এগার': '11',
      'দশ': '10',
      'নয়': '9',
      'নয়': '9',
      'আট': '8',
      'সাত': '7',
      'ছয়': '6',
      'ছয়': '6',
      'পাঁচ': '5',
      'চার': '4',
      'তিন': '3',
      'দুই': '2',
      'দু': '2',
      'এক': '1',
      'আধা': '0.5',
      'দেড়': '1.5',
      'দেড়': '1.5',
      'আড়াই': '2.5',
      'আড়াই': '2.5',
    };

    wordMap.forEach((bnWord, number) {
      output = output.replaceAll(bnWord, ' $number ');
    });

    return output;
  }

  // --------------------------------------------------
  // CLEAN LOCATION NAME
  // --------------------------------------------------

  String? _cleanLocationName(String? raw) {
    if (raw == null) return null;

    var value = raw.trim();

    if (value.isEmpty) return null;

    const stopWords = [
      'আজকে',
      'আজ',
      'আগামীকাল',
      'কালকে',
      'কাল',
      'সকাল',
      'সকালে',
      'দুপুর',
      'দুপুরে',
      'বিকাল',
      'বিকালে',
      'বিকেল',
      'বিকেলে',
      'সন্ধ্যা',
      'সন্ধ্যায়',
      'সন্ধ্যায়',
      'রাত',
      'রাতে',
      'সময়',
      'সময়',
      'পরে',
      'পর',
      'মিনিট',
      'ঘণ্টা',
      'ঘন্টা',
      'দিয়ে',
      'দিয়ে',
      'নিয়ে',
      'নিয়ে',
      'যাই',
      'যাব',
      'যাবো',
      'যেতে',
      'চাই',
      'বুক',
      'করো',
      'করুন',
      'দিন',
      'দাও',
      'আমি',
      'in',
      'after',
      'at',
      'today',
      'tomorrow',
      'morning',
      'afternoon',
      'evening',
      'night',
      'minutes',
      'mins',
      'hours',
      'book',
      'ride',
      'go',
      'to',
      'from',
    ];

    for (final word in stopWords) {
      value = value.replaceAll(
        RegExp(
          r'(\s+' + RegExp.escape(word) + r')+$',
          caseSensitive: false,
        ),
        '',
      ).trim();

      value = value.replaceAll(
        RegExp(
          r'^(' + RegExp.escape(word) + r'\s+)+',
          caseSensitive: false,
        ),
        '',
      ).trim();
    }

    return value.isEmpty ? null : value;
  }

  // --------------------------------------------------
  // LOCAL BOOKING PARSER
  // --------------------------------------------------

  Map<String, dynamic> _parseBookingCommand(
      String transcript,
      ) {
    final normalized = _normalizeBanglaNumbers(transcript);
    final lower = normalized.toLowerCase();

    // Vehicle type

    String vehicleType = 'car';

    if (lower.contains('bike') ||
        lower.contains('বাইক') ||
        lower.contains('মোটরসাইকেল')) {
      vehicleType = 'bike';
    } else if (lower.contains('cng') ||
        lower.contains('সিএনজি') ||
        lower.contains('অটো')) {
      vehicleType = 'cng';
    }

    // Ride type

    String rideType = 'ride_share';
    String? poolType;

    if (lower.contains('carpool') ||
        lower.contains('pool') ||
        lower.contains('কারপুল') ||
        lower.contains('পুল')) {
      rideType = 'carpooling';

      poolType = (lower.contains('month') ||
          lower.contains('মাস') ||
          lower.contains('মাসিক'))
          ? 'full_month'
          : 'single_day';
    } else if (lower.contains('intercity') ||
        lower.contains('ইন্টারসিটি') ||
        lower.contains('চট্টগ্রাম') ||
        lower.contains('সিলেট') ||
        lower.contains('খুলনা') ||
        lower.contains('রাজশাহী')) {
      rideType = 'intercity';
    }

    // Pickup and dropoff

    String? pickup;
    String? dropoff;

    final enMatch = RegExp(
      r'\bfrom\s+(.+?)\s+\bto\s+(.+?)(?=\s+(?:in|after|at|today|tomorrow|morning|evening|night|with|by|book)\b|$)',
      caseSensitive: false,
    ).firstMatch(normalized);

    if (enMatch != null) {
      pickup = _cleanLocationName(enMatch.group(1));
      dropoff = _cleanLocationName(enMatch.group(2));
    }

    if (pickup == null || dropoff == null) {
      final bnMatch = RegExp(
        r'([^\s]+(?:\s+[^\s]+)?)\s+থেকে\s+(.+?)(?=\s+(?:আজকে|আজ|আগামীকাল|কালকে|কাল|সকাল|সকালে|দুপুর|বিকাল|বিকালে|বিকেল|বিকেলে|সন্ধ্যা|রাত|রাতে|\d+|বাইক|সিএনজি|কার|গাড়ি|গাঢ়ি|দিয়ে|দিয়ে|যাই|যাব|যেতে|চাই|বুক)\b|$)',
      ).firstMatch(normalized);

      if (bnMatch != null) {
        pickup ??= _cleanLocationName(bnMatch.group(1));
        dropoff ??= _cleanLocationName(bnMatch.group(2));
      }
    }

    // Schedule time

    final now = DateTime.now();

    int? delayMinutes;
    DateTime? scheduledAt;

    final relativeMinMatch = RegExp(
      r'(\d+(?:\.\d+)?)\s*(?:মিনিট|minute|minutes|min|mins)\s*(?:পর|পরে|in|after)?',
      caseSensitive: false,
    ).firstMatch(lower);

    final relativeHourMatch = RegExp(
      r'(\d+(?:\.\d+)?)\s*(?:ঘণ্টা|ঘন্টা|hour|hours|hr|hrs)\s*(?:পর|পরে|in|after)',
      caseSensitive: false,
    ).firstMatch(lower);

    if (relativeMinMatch != null) {
      final minutes =
      double.tryParse(relativeMinMatch.group(1)!);

      if (minutes != null) {
        delayMinutes = minutes.round();

        scheduledAt = now.add(
          Duration(minutes: delayMinutes),
        );
      }
    } else if (relativeHourMatch != null) {
      final hours =
      double.tryParse(relativeHourMatch.group(1)!);

      if (hours != null) {
        delayMinutes = (hours * 60).round();

        scheduledAt = now.add(
          Duration(minutes: delayMinutes),
        );
      }
    } else {
      final clockMatch = RegExp(
        r'(?:(\d{1,2})(?::(\d{2}))?\s*(?:টা|টার|টায়|am|pm|a\.m\.|p\.m\.))',
        caseSensitive: false,
      ).firstMatch(lower);

      if (clockMatch != null) {
        var hour =
            int.tryParse(clockMatch.group(1) ?? '') ?? 0;

        final minute =
            int.tryParse(clockMatch.group(2) ?? '0') ?? 0;

        final isAfternoon = lower.contains('বিকাল') ||
            lower.contains('বিকালে') ||
            lower.contains('বিকেল') ||
            lower.contains('বিকেলে') ||
            lower.contains('দুপুর') ||
            lower.contains('afternoon') ||
            lower.contains('pm');

        final isEvening = lower.contains('সন্ধ্যা') ||
            lower.contains('রাত') ||
            lower.contains('রাতে') ||
            lower.contains('evening') ||
            lower.contains('night');

        if ((isAfternoon || isEvening) && hour < 12) {
          hour += 12;
        } else if (lower.contains('সকাল') ||
            lower.contains('morning')) {
          if (hour == 12) hour = 0;
        }

        if (hour >= 0 &&
            hour <= 23 &&
            minute >= 0 &&
            minute <= 59) {
          var targetDay = DateTime(
            now.year,
            now.month,
            now.day,
            hour,
            minute,
          );

          if (lower.contains('আগামীকাল') ||
              lower.contains('কালকে') ||
              lower.contains('tomorrow')) {
            targetDay = targetDay.add(
              const Duration(days: 1),
            );
          } else if (targetDay.isBefore(now)) {
            targetDay = targetDay.add(
              const Duration(days: 1),
            );
          }

          scheduledAt = targetDay;

          final difference =
              targetDay.difference(now).inMinutes;

          if (difference > 0) {
            delayMinutes = difference;
          }
        }
      }
    }

    return {
      'intent': 'book_ride',
      'ride_type': rideType,
      'pool_type':
      rideType == 'carpooling' ? poolType : null,
      'vehicle_type':
      rideType == 'intercity' ? 'car' : vehicleType,
      'pickup_location': pickup,
      'dropoff_location': dropoff,
      'start_after_minutes': delayMinutes,
      'scheduled_time_iso': scheduledAt?.toIso8601String(),
      'women_only': lower.contains('women') ||
          lower.contains('female') ||
          lower.contains('মহিলা') ||
          lower.contains('নারী'),
      'raw_transcript': transcript,
    };
  }

  // --------------------------------------------------
  // OPEN AI ASSISTANT BOTTOM SHEET
  // --------------------------------------------------

  void _openAgentSheet({String? initialMessage}) {
    if (!mounted) return;

    if (_isListening) {
      _speech.stop();

      setState(() {
        _isListening = false;
        _pulseController.stop();
        _pulseController.reset();
      });
    }

    final textController = TextEditingController(
      text: _liveTranscript,
    );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(20),
        ),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final prettyJson = _generatedJson != null
                ? const JsonEncoder.withIndent('  ')
                .convert(_generatedJson)
                : null;

            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom:
                MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // HEADER

                    Row(
                      mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.auto_awesome,
                              color: Color(0xFF22C55E),
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Chokro Voice AI Agent',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),

                        // LANGUAGE SELECTOR

                        SizedBox(
                          height: 34,
                          child: ToggleButtons(
                            borderRadius:
                            BorderRadius.circular(10),
                            constraints: const BoxConstraints(
                              minWidth: 46,
                              minHeight: 32,
                            ),
                            isSelected: [
                              _selectedLocale == 'bn_BD',
                              _selectedLocale == 'en_US',
                            ],
                            onPressed: (index) {
                              setState(() {
                                _selectedLocale =
                                index == 0 ? 'bn_BD' : 'en_US';
                              });

                              setSheetState(() {});
                            },
                            children: const [
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: Text(
                                  'বাংলা',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: Text(
                                  'EN',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    // SPEECH ERROR MESSAGE

                    if (initialMessage != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              initialMessage,
                              style: const TextStyle(
                                color: Colors.orange,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () async {
                              await _initSpeech();

                              if (!context.mounted) return;

                              setSheetState(() {});
                            },
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 12),

                    // COMMAND INPUT

                    TextField(
                      controller: textController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'Voice / Command Text',
                        hintText:
                        'e.g. মহাখালী থেকে গুলশান আজকে বিকাল চারটার সময় বাইক',
                        border: OutlineInputBorder(
                          borderRadius:
                          BorderRadius.circular(12),
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    // ACTION BUTTONS

                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isProcessing
                                ? null
                                : () async {
                              Navigator.of(sheetContext)
                                  .pop();

                              await _toggleListening();
                            },
                            icon: const Icon(Icons.mic),
                            label: Text(
                              _selectedLocale == 'bn_BD'
                                  ? 'ভয়েস চালু করুন'
                                  : 'Speak Now',
                            ),
                          ),
                        ),

                        const SizedBox(width: 10),

                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                              const Color(0xFF22C55E),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: _isProcessing
                                ? null
                                : () async {
                              final input =
                              textController.text.trim();

                              if (input.isEmpty) return;

                              Navigator.of(sheetContext)
                                  .pop();

                              setState(() {
                                _liveTranscript = input;
                              });

                              await _buildBookingJsonFromText(
                                input,
                              );
                            },
                            icon: const Icon(Icons.code),
                            label: const Text('Make JSON'),
                          ),
                        ),
                      ],
                    ),

                    // PROCESSING INDICATOR

                    if (_isProcessing) ...[
                      const SizedBox(height: 14),
                      const Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF22C55E),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Center(
                        child: Text(
                          'Generating booking JSON...',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],

                    // GENERATED JSON

                    if (prettyJson != null) ...[
                      const SizedBox(height: 14),

                      const Text(
                        'Generated Booking JSON',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),

                      const SizedBox(height: 6),

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A1F36),
                          borderRadius:
                          BorderRadius.circular(12),
                        ),
                        child: SelectableText(
                          prettyJson,
                          style: const TextStyle(
                            color: Color(0xFF86EFAC),
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                        ),
                      ),

                      const SizedBox(height: 10),

                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            setSheetState(() {
                              textController.text =
                                  _liveTranscript;
                            });
                          },
                          icon: const Icon(Icons.refresh),
                          label: const Text('Edit Command'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      textController.dispose();
    });
  }

  // --------------------------------------------------
  // FLOATING AI BUTTON UI
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.maybeOf(context);

    if (mq == null) {
      return const SizedBox.shrink();
    }

    final screenSize = mq.size;
    final topInset = mq.padding.top;

    const buttonSize = 62.0;

    final clampedX = _position.dx.clamp(
      12.0,
      screenSize.width - buttonSize - 12.0,
    );

    final clampedY = _position.dy.clamp(
      topInset + 12.0,
      screenSize.height - buttonSize - 24.0,
    );

    return Positioned(
      left: clampedX,
      top: clampedY,
      child: GestureDetector(
        onPanUpdate: (details) {
          setState(() {
            _position = Offset(
              (_position.dx + details.delta.dx).clamp(
                12.0,
                screenSize.width - buttonSize - 12.0,
              ),
              (_position.dy + details.delta.dy).clamp(
                topInset + 12.0,
                screenSize.height - buttonSize - 24.0,
              ),
            );
          });
        },
        onLongPress: () => _openAgentSheet(),
        onTap: _toggleListening,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // LIVE TRANSCRIPT

            if (_isListening || _isProcessing)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1F36),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _isProcessing
                      ? 'Parsing...'
                      : (_liveTranscript.isEmpty
                      ? _statusText
                      : _liveTranscript),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                  ),
                ),
              ),

            // ANIMATED FLOATING BUTTON

            ScaleTransition(
              scale: Tween<double>(
                begin: 1.0,
                end: 1.12,
              ).animate(
                CurvedAnimation(
                  parent: _pulseController,
                  curve: Curves.easeInOut,
                ),
              ),
              child: Container(
                width: buttonSize,
                height: buttonSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: _isListening
                        ? [
                      const Color(0xFFEF4444),
                      const Color(0xFFF97316),
                    ]
                        : [
                      const Color(0xFF16A34A),
                      const Color(0xFF22C55E),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF22C55E)
                          .withOpacity(0.4),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                  border: Border.all(
                    color: Colors.white,
                    width: 2,
                  ),
                ),
                child: _isProcessing
                    ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2.5,
                  ),
                )
                    : Icon(
                  _isListening
                      ? Icons.mic
                      : Icons.auto_awesome,
                  color: Colors.white,
                  size: 28,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
