import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

/// Result of interpreting the user's reply to "is this correct?".
enum ConfirmIntent { yes, no, unknown }

class _Entry {
  final String group; // ride / vehicle / pool
  final String label; // canonical value
  final String phrase;
  final String canonicalWord; // used when repairing transcript for Gemini
  const _Entry(this.group, this.label, this.phrase, this.canonicalWord);
}

class _Analysis {
  final List<String> tokens;
  final List<String?> labels; // "group:label" per token, null = unclaimed
  _Analysis(this.tokens, this.labels);

  bool has(String tag) => labels.contains(tag);
  List<String> get unclaimed => [
    for (var i = 0; i < tokens.length; i++)
      if (labels[i] == null) tokens[i]
  ];
}

/// Pure, stateless helpers: no Flutter, no GetX.
/// Unit-testable in isolation.
class AiRideAgentService {
  const AiRideAgentService();

  // -----------------------------------------------------------------
  // GEMINI
  // -----------------------------------------------------------------

  Future<Map<String, dynamic>> callGeminiForJson({
    required String transcript,
    required String apiKey,
    required String model,
    Duration timeout = const Duration(seconds: 25),
  }) async {
    final uri = Uri.https(
      'generativelanguage.googleapis.com',
      '/v1beta/models/$model:generateContent',
      {'key': apiKey},
    );

    final now = DateTime.now();
    final prompt = _buildPrompt(transcript, repairTranscript(transcript), now);

    final response = await http
        .post(
      uri,
      headers: {'Content-Type': 'application/json'},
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
        .timeout(timeout);

    if (response.statusCode != 200) {
      throw Exception('Gemini HTTP ${response.statusCode}: ${response.body}');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = decoded['candidates'] as List<dynamic>? ?? [];
    if (candidates.isEmpty) {
      throw Exception('No Gemini candidates returned');
    }

    final content = candidates.first['content'] as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>? ?? [];
    final responseText =
    parts.isNotEmpty ? parts.first['text']?.toString() ?? '' : '';

    final cleaned =
    responseText.replaceAll('```json', '').replaceAll('```', '').trim();
    final parsed = jsonDecode(cleaned);
    if (parsed is! Map) {
      throw Exception('Invalid Gemini JSON response');
    }

    final fallback = parseBookingCommand(transcript);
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
        if (!['single_day', 'full_month'].contains(result['pool_type'])) {
          result['pool_type'] = fallback['pool_type'];
        }
      } else {
        result['pool_type'] = null;
      }
    }

    result['intent'] = 'book_ride';
    result['women_only'] = result['women_only'] == true;
    result['pickup_location'] =
        cleanLocationName(result['pickup_location']?.toString()) ??
            fallback['pickup_location'];
    result['dropoff_location'] =
        cleanLocationName(result['dropoff_location']?.toString()) ??
            fallback['dropoff_location'];

    // Current-location hints (see prompt).
    result['pickup_use_current_location'] =
        result['pickup_use_current_location'] == true;
    result['dropoff_use_current_location'] =
        result['dropoff_use_current_location'] == true;
    if (result['pickup_use_current_location'] == true) {
      result['pickup_location'] = null;
    }
    if (result['dropoff_use_current_location'] == true) {
      result['dropoff_location'] = null;
    }

    result['scheduled_time_iso'] ??= fallback['scheduled_time_iso'];
    result['start_after_minutes'] ??= fallback['start_after_minutes'];
    result['raw_transcript'] = transcript;

    return result;
  }

  String _buildPrompt(String transcript, String repaired, DateTime now) => '''
You are Chokro's Bangla, English and Banglish ride booking data extractor.
The text comes from SPEECH-TO-TEXT, so words are often misheard. Resolve
mishearings by SOUND, not by spelling. Known examples:
- "রাইট শেয়ার", "রাইদ শেয়ার", "right share", "write share" = ride share
- "কার পুল", "কার পুলিং", "car pool" = carpooling
- "ইন্টার সিটি" = intercity
- "বাইগ" = bike, "সি এন জি" = CNG, "গারি" = car
Read the FULL conversation and merge all answers and corrections.
Never invent or assume missing values. Return null for unknown values.
Do not change place names; copy them as spoken.
Allowed ride_type: carpooling, ride_share, intercity.
Allowed vehicle_type: bike, cng, car.
Allowed pool_type: single_day, full_month.
Intercity always uses car and pool_type null.
For carpooling, pool_type is required if not stated.
For ride_share, pool_type is null.
women_only is true only when explicitly requested.

CURRENT LOCATION:
- The user can refer to their current position in many ways. If ANY of these
  phrases appear (or anything meaning the same), set the matching flag true
  and leave the corresponding location string null:
    Bangla: "আমার লোকেশন", "আমার অবস্থান", "আমার বর্তমান লোকেশন",
            "বর্তমান লোকেশন", "বর্তমান অবস্থান", "এখন যেখানে আছি",
            "আমি যেখানে আছি", "আমি এখন যেখানে", "এই জায়গা", "এই জায়গা থেকে",
            "এখান থেকে", "এখানে", "এই অবস্থানে"
    English: "my location", "my current location", "current location",
             "where I am", "right here", "this place", "this location"
    Banglish: "amar location", "amar lokation", "amar obosthan",
              "bortoman location", "ekhane", "ekhan theke",
              "ei jayga", "ami je khane", "ami ekhon je khane"
- Pickup case → "pickup_use_current_location": true, pickup_location: null.
- Dropoff case → "dropoff_use_current_location": true, dropoff_location: null.
- If the user gives a real place name, set the string and leave the flag false.
- If both a string and the flag could apply, the flag wins and the string is
  null. Never put "current location" / "আমার লোকেশন" (or similar) into the
  pickup_location / dropoff_location strings.

Current local time: "${now.toIso8601String()}"
Raw conversation:
"$transcript"
Conversation with keyword mishearings already repaired (trust this for ride/vehicle words):
"$repaired"
Return valid JSON only:
{
 "intent":"book_ride",
 "ride_type":null,
 "pool_type":null,
 "vehicle_type":null,
 "pickup_location":null,
 "dropoff_location":null,
 "pickup_use_current_location":false,
 "dropoff_use_current_location":false,
 "start_after_minutes":null,
 "scheduled_time_iso":null,
 "women_only":false,
 "raw_transcript":null
}
''';

  // -----------------------------------------------------------------
  // LOCAL PARSER
  // -----------------------------------------------------------------

  Map<String, dynamic> parseBookingCommand(String transcript) {
    final canon = _compose(normalizeBanglaNumbers(transcript));
    final lower = canon.toLowerCase();
    final analysis = _analyze(canon);

    // ---- ride type (explicit words win over city-name guessing) ----
    String? rideType;
    if (analysis.has('ride:carpooling')) {
      rideType = 'carpooling';
    } else if (analysis.has('ride:ride_share')) {
      rideType = 'ride_share';
    } else if (analysis.has('ride:intercity') ||
        _mentionsIntercityCity(lower)) {
      rideType = 'intercity';
    }

    // ---- pool type ----
    String? poolType;
    if (analysis.has('pool:full_month')) {
      poolType = 'full_month';
    } else if (analysis.has('pool:single_day')) {
      poolType = 'single_day';
    }

    // ---- vehicle (carpool words are already claimed, so "কারপুল"
    //      no longer counts as the vehicle "car") ----
    String? vehicleType;
    if (analysis.has('vehicle:bike')) {
      vehicleType = 'bike';
    } else if (analysis.has('vehicle:cng')) {
      vehicleType = 'cng';
    } else if (analysis.has('vehicle:car')) {
      vehicleType = 'car';
    }

    // ---- locations: use only words NOT claimed as ride/vehicle keywords ----
    final locText = analysis.unclaimed.join(' ');
    String? pickup;
    String? dropoff;

    final enMatch = RegExp(
      r'\bfrom\s+(.+?)\s+\bto\s+(.+?)(?=\s+(?:in|after|at|today|tomorrow|morning|evening|night|with|by|book)\b|$)',
      caseSensitive: false,
    ).firstMatch(locText);

    if (enMatch != null) {
      pickup = cleanLocationName(enMatch.group(1));
      dropoff = cleanLocationName(enMatch.group(2));
    }

    if (pickup == null || dropoff == null) {
      final bnMatch = RegExp(
        r'(.+?)\s+থেকে\s+(.+?)(?=\s+(?:আজকে|আজ|আগামীকাল|কালকে|কাল|সকাল|সকালে|দুপুর|বিকাল|বিকালে|বিকেল|বিকেলে|সন্ধ্যা|রাত|রাতে|\d+|দিয়ে|যাই|যাব|যেতে|চাই|বুক)(?![\u0980-\u09FF])|$)',
      ).firstMatch(locText);
      if (bnMatch != null) {
        pickup ??= cleanLocationName(bnMatch.group(1));
        dropoff ??= cleanLocationName(bnMatch.group(2));
      }
    }

    // ---- current-location detection (works offline) ----
    bool pickupUsesCurrent = false;
    bool dropoffUsesCurrent = false;

    const currentPhrases = <String>[
      // Bangla — "my location", "here", "where I am", "present location"
      'আমার লোকেশন', 'আমার লোকেশান', 'আমার অবস্থান', 'আমার বর্তমান',
      'আমার বর্তমান অবস্থান', 'আমার বর্তমান লোকেশন',
      'বর্তমান লোকেশন', 'বর্তমান লোকেশান', 'বর্তমান অবস্থান',
      'এখন যেখানে আছি', 'এখন যেখানে আছি সেখান', 'আমি যেখানে আছি',
      'আমি এখন যেখানে', 'আমি এখন যেখানে আছি',
      'এই জায়গা', 'এই জায়গায়', 'এই জায়গা থেকে', 'এই যায়গা',
      'এখান থেকে', 'এখানে', 'এখানেই', 'এই অবস্থানে',
      'উপরের লোকেশন', 'আমার কারেন্ট লোকেশন',
      // English
      'my location', 'my current location', 'my place', 'my position',
      'current location', 'current position',
      'where i am', 'where I am', 'i am here', 'i\'m here',
      'right here', 'this place', 'this location',
      // Banglish / phonetic
      'amar location', 'amar lokation', 'amar lokashon',
      'amar obosthan', 'amar bortoman', 'bortoman location',
      'ekhane', 'ekhan theke', 'ekhanei',
      'ei jayga', 'ei jaygay', 'ei jayga theke',
      'ami je khane', 'ami ekhon je khane', 'ami ekhon je khane achi',
      'ami ekhane', 'i am ekhane', 'current lokation',
    ];

    bool hasPhrase(String text, List<String> phrases) =>
        phrases.any((p) => text.contains(p));

    if (hasPhrase(lower, currentPhrases)) {
      final dIdx = lower.indexOf(' to ');
      final phrasePos = currentPhrases
          .map((p) => lower.indexOf(p))
          .where((i) => i >= 0)
          .fold<int>(1 << 30, (a, b) => a < b ? a : b);

      // If "to <phrase>" appears, it's dropoff; otherwise pickup.
      if (dIdx >= 0 && phrasePos > dIdx) {
        dropoffUsesCurrent = true;
        dropoff = null;
      } else {
        pickupUsesCurrent = true;
        pickup = null;
      }
    }

    // ---- time ----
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
      final minutes = double.tryParse(relativeMinMatch.group(1)!);
      if (minutes != null) {
        delayMinutes = minutes.round();
        scheduledAt = now.add(Duration(minutes: delayMinutes));
      }
    } else if (relativeHourMatch != null) {
      final hours = double.tryParse(relativeHourMatch.group(1)!);
      if (hours != null) {
        delayMinutes = (hours * 60).round();
        scheduledAt = now.add(Duration(minutes: delayMinutes));
      }
    } else {
      final clockMatch = RegExp(
        r'(?:(\d{1,2})(?::(\d{2}))?\s*(?:টা|টার|টায়|am|pm|a\.m\.|p\.m\.))',
        caseSensitive: false,
      ).firstMatch(lower);

      if (clockMatch != null) {
        var hour = int.tryParse(clockMatch.group(1) ?? '') ?? 0;
        final minute = int.tryParse(clockMatch.group(2) ?? '0') ?? 0;

        final isAfternoon = lower.contains('বিকাল') ||
            lower.contains('বিকেল') ||
            lower.contains('দুপুর') ||
            lower.contains('afternoon') ||
            lower.contains('pm');
        final isEvening = lower.contains('সন্ধ্যা') ||
            lower.contains('রাত') ||
            lower.contains('evening') ||
            lower.contains('night');

        if ((isAfternoon || isEvening) && hour < 12) {
          hour += 12;
        } else if (lower.contains('সকাল') || lower.contains('morning')) {
          if (hour == 12) hour = 0;
        }

        if (hour >= 0 && hour <= 23 && minute >= 0 && minute <= 59) {
          var targetDay = DateTime(now.year, now.month, now.day, hour, minute);
          if (lower.contains('আগামীকাল') ||
              lower.contains('কালকে') ||
              lower.contains('tomorrow')) {
            targetDay = targetDay.add(const Duration(days: 1));
          } else if (targetDay.isBefore(now)) {
            targetDay = targetDay.add(const Duration(days: 1));
          }
          scheduledAt = targetDay;
          final difference = targetDay.difference(now).inMinutes;
          if (difference > 0) delayMinutes = difference;
        }
      }
    }

    return {
      'intent': 'book_ride',
      'ride_type': rideType,
      'pool_type': rideType == 'carpooling' ? poolType : null,
      'vehicle_type': rideType == 'intercity' ? 'car' : vehicleType,
      'pickup_location': pickup,
      'dropoff_location': dropoff,
      'pickup_use_current_location': pickupUsesCurrent,
      'dropoff_use_current_location': dropoffUsesCurrent,
      'start_after_minutes': delayMinutes,
      'scheduled_time_iso': scheduledAt?.toIso8601String(),
      'women_only': lower.contains('women') ||
          lower.contains('female') ||
          lower.contains('মহিলা') ||
          lower.contains('নারী'),
      'raw_transcript': transcript,
    };
  }

  bool _mentionsIntercityCity(String lower) {
    const cities = [
      'চট্টগ্রাম', 'সিলেট', 'খুলনা', 'রাজশাহী', 'বরিশাল', 'রংপুর',
      'কক্সবাজার', 'chittagong', 'chattogram', 'sylhet', 'khulna',
      'rajshahi', 'barisal', 'rangpur', "cox's bazar",
    ];
    return cities.any(lower.contains);
  }

  // -----------------------------------------------------------------
  // YES / NO UNDERSTANDING (Bangla, English and Banglish)
  // -----------------------------------------------------------------

  /// "হ্যাঁ সব ঠিক আছে", "Ha sob thik ase", "ji thik ache", "okay" -> yes
  /// "না ভুল আছে", "thik na", "change koro" -> no
  ConfirmIntent interpretConfirmation(String text) {
    final canon = _compose(text.toLowerCase());
    final tokens = _tokenize(canon);
    if (tokens.isEmpty) return ConfirmIntent.unknown;
    final keys = tokens.map(_phoneticKey).toList();

    bool any(List<String> phrases) {
      for (final p in phrases) {
        if (_findSpans(keys, p).isNotEmpty) return true;
      }
      return false;
    }

    // "no problem" / "ভুল নেই" mean YES even though they contain a negative.
    if (any(_yesOverrides)) return ConfirmIntent.yes;
    if (any(_noPhrases)) return ConfirmIntent.no;
    if (any(_yesPhrases)) return ConfirmIntent.yes;
    return ConfirmIntent.unknown;
  }

  static const _yesOverrides = <String>[
    'ভুল নেই', 'ভুল নাই', 'সমস্যা নেই', 'সমস্যা নাই', 'কোনো সমস্যা নেই',
    'bhul nei', 'bhul nai', 'vul nei', 'vul nai', 'no problem', 'no issue',
    'somossa nai', 'problem nai', 'problem nei',
  ];

  static const _noPhrases = <String>[
    'no', 'nope', 'nah', 'not', 'wrong', 'incorrect', 'change', 'cancel',
    'na', 'naa', 'nai', 'nei', 'noy',
    'না', 'নাহ', 'নাই', 'নেই', 'নয়', 'ভুল', 'পরিবর্তন', 'বদল', 'বদলাও',
    'বদলান', 'পাল্টাও', 'বাতিল', 'bhul', 'vul', 'bodlao', 'poriborton',
  ];

  static const _yesPhrases = <String>[
    'হ্যাঁ', 'হ্যা', 'হা', 'হাঁ', 'জি', 'জ্বি', 'ঠিক', 'ঠিক আছে',
    'ঠিকাছে', 'সঠিক', 'সব ঠিক', 'ওকে', 'অকে', 'কনফার্ম', 'নিশ্চিত', 'আচ্ছা',
    'হুম', 'হয়', 'এগিয়ে যান', 'বুক করুন', 'বুক করো', 'বুক করে দিন',
    'বুক করে দাও', 'ঠিকই আছে',
    'yes', 'yeah', 'yep', 'yup', 'ok', 'okay', 'okey', 'sure', 'confirm',
    'confirmed', 'correct', 'right', 'done', 'proceed', 'go ahead', 'book it',
    'ha', 'haa', 'han', 'haan', 'hya', 'hyan', 'hae', 'hum', 'hmm', 'ji',
    'jii', 'accha', 'acha', 'hoy', 'thik', 'theek', 'thek', 'thik ase',
    'thik ache', 'thik achhe', 'thikase', 'thikache', 'sob thik', 'shob thik',
    'sab thik', 'thik ase sob',
  ];

  // -----------------------------------------------------------------
  // KEYWORD LEXICON (sound-based matching)
  // -----------------------------------------------------------------

  static const _lexicon = <_Entry>[
    // ride types
    _Entry('ride', 'carpooling', 'car pool', 'carpool'),
    _Entry('ride', 'carpooling', 'carpool', 'carpool'),
    _Entry('ride', 'carpooling', 'carpooling', 'carpool'),
    _Entry('ride', 'carpooling', 'car pooling', 'carpool'),
    _Entry('ride', 'carpooling', 'কার পুল', 'carpool'),
    _Entry('ride', 'carpooling', 'কারপুল', 'carpool'),
    _Entry('ride', 'carpooling', 'কার পুলিং', 'carpool'),
    _Entry('ride', 'carpooling', 'কারপুলিং', 'carpool'),
    _Entry('ride', 'carpooling', 'পুল', 'carpool'),
    _Entry('ride', 'carpooling', 'পুলিং', 'carpool'),
    _Entry('ride', 'carpooling', 'pool', 'carpool'),
    _Entry('ride', 'ride_share', 'ride share', 'ride share'),
    _Entry('ride', 'ride_share', 'rideshare', 'ride share'),
    _Entry('ride', 'ride_share', 'ride sharing', 'ride share'),
    _Entry('ride', 'ride_share', 'right share', 'ride share'),
    _Entry('ride', 'ride_share', 'write share', 'ride share'),
    _Entry('ride', 'ride_share', 'রাইড শেয়ার', 'ride share'),
    _Entry('ride', 'ride_share', 'রাইড শেয়ারিং', 'ride share'),
    _Entry('ride', 'ride_share', 'শেয়ার', 'ride share'),
    _Entry('ride', 'ride_share', 'শেয়ারিং', 'ride share'),
    _Entry('ride', 'ride_share', 'share', 'ride share'),
    _Entry('ride', 'ride_share', 'sharing', 'ride share'),
    _Entry('ride', 'intercity', 'intercity', 'intercity'),
    _Entry('ride', 'intercity', 'inter city', 'intercity'),
    _Entry('ride', 'intercity', 'ইন্টারসিটি', 'intercity'),
    _Entry('ride', 'intercity', 'ইন্টার সিটি', 'intercity'),
    _Entry('ride', 'intercity', 'আন্তঃজেলা', 'intercity'),
    // pool type
    _Entry('pool', 'full_month', 'full month', 'full month'),
    _Entry('pool', 'full_month', 'month', 'month'),
    _Entry('pool', 'full_month', 'monthly', 'month'),
    _Entry('pool', 'full_month', 'পুরো মাস', 'full month'),
    _Entry('pool', 'full_month', 'মাস', 'month'),
    _Entry('pool', 'full_month', 'মাসিক', 'month'),
    _Entry('pool', 'full_month', 'মাসব্যাপী', 'month'),
    _Entry('pool', 'single_day', 'single day', 'single day'),
    _Entry('pool', 'single_day', 'one day', 'single day'),
    _Entry('pool', 'single_day', '1 day', 'single day'),
    _Entry('pool', 'single_day', 'daily', 'single day'),
    _Entry('pool', 'single_day', 'এক দিন', 'single day'),
    _Entry('pool', 'single_day', 'একদিন', 'single day'),
    _Entry('pool', 'single_day', '1 দিন', 'single day'),
    _Entry('pool', 'single_day', 'দৈনিক', 'single day'),
    // vehicles
    _Entry('vehicle', 'bike', 'bike', 'bike'),
    _Entry('vehicle', 'bike', 'motorcycle', 'bike'),
    _Entry('vehicle', 'bike', 'motor cycle', 'bike'),
    _Entry('vehicle', 'bike', 'বাইক', 'bike'),
    _Entry('vehicle', 'bike', 'মোটরসাইকেল', 'bike'),
    _Entry('vehicle', 'bike', 'মোটর সাইকেল', 'bike'),
    _Entry('vehicle', 'cng', 'cng', 'CNG'),
    _Entry('vehicle', 'cng', 'সিএনজি', 'CNG'),
    _Entry('vehicle', 'cng', 'সি এন জি', 'CNG'),
    _Entry('vehicle', 'cng', 'অটো', 'CNG'),
    _Entry('vehicle', 'cng', 'auto', 'CNG'),
    _Entry('vehicle', 'cng', 'অটোরিকশা', 'CNG'),
    _Entry('vehicle', 'car', 'car', 'car'),
    _Entry('vehicle', 'car', 'গাড়ি', 'car'),
    _Entry('vehicle', 'car', 'গাড়ী', 'car'),
    _Entry('vehicle', 'car', 'কার', 'car'),
  ];

  /// Marks every ride / pool / vehicle keyword in [text], matching by SOUND.
  /// Longest phrases claim their words first, so "কার পুল" is one carpool
  /// keyword and never also the vehicle "car".
  _Analysis _analyze(String text) {
    final tokens = _tokenize(_compose(text.toLowerCase()));
    final keys = tokens.map(_phoneticKey).toList();
    final labels = List<String?>.filled(tokens.length, null);

    final entries = [..._lexicon]..sort((a, b) {
      final byWords =
          b.phrase.split(' ').length - a.phrase.split(' ').length;
      return byWords != 0 ? byWords : b.phrase.length - a.phrase.length;
    });

    for (final e in entries) {
      for (final span in _findSpans(keys, e.phrase)) {
        final (start, end) = span;
        var free = true;
        for (var i = start; i < end; i++) {
          if (labels[i] != null) free = false;
        }
        if (!free) continue;
        for (var i = start; i < end; i++) {
          labels[i] = '${e.group}:${e.label}';
        }
      }
    }
    return _Analysis(tokens, labels);
  }

  /// Rewrites misheard keywords with clean words for Gemini.
  String repairTranscript(String transcript) {
    final canon = _compose(normalizeBanglaNumbers(transcript));
    final lines = canon.split('\n');
    return lines.map((line) {
      final tokens = _tokenize(line.toLowerCase());
      final keys = tokens.map(_phoneticKey).toList();
      final labels = List<String?>.filled(tokens.length, null);
      final replace = List<String?>.filled(tokens.length, null);

      final entries = [..._lexicon]..sort((a, b) {
        final byWords =
            b.phrase.split(' ').length - a.phrase.split(' ').length;
        return byWords != 0 ? byWords : b.phrase.length - a.phrase.length;
      });
      for (final e in entries) {
        for (final (start, end) in _findSpans(keys, e.phrase)) {
          var free = true;
          for (var i = start; i < end; i++) {
            if (labels[i] != null) free = false;
          }
          if (!free) continue;
          for (var i = start; i < end; i++) {
            labels[i] = e.label;
            replace[i] = i == start ? e.canonicalWord : '';
          }
        }
      }
      final out = <String>[];
      for (var i = 0; i < tokens.length; i++) {
        final r = replace[i];
        if (r == null) {
          out.add(tokens[i]);
        } else if (r.isNotEmpty) {
          out.add(r);
        }
      }
      return out.join(' ');
    }).join('\n');
  }

  // -----------------------------------------------------------------
  // PHONETIC ENGINE
  // -----------------------------------------------------------------

  static final _splitter = RegExp(r'[\s,।.?!;:"]+');

  List<String> _tokenize(String s) =>
      s.split(_splitter).where((t) => t.isNotEmpty).toList();

  /// Joins decomposed Bangla letters into standard single code points
  /// (ড + ় -> ড়, য + ় -> য়, ে + া -> ো) and strips ZWJ/ZWNJ.
  String _compose(String s) => s
      .replaceAll('\u09AF\u09BC', '\u09DF')
      .replaceAll('\u09A1\u09BC', '\u09DC')
      .replaceAll('\u09A2\u09BC', '\u09DD')
      .replaceAll('\u09C7\u09BE', '\u09CB')
      .replaceAll('\u09C7\u09D7', '\u09CC')
      .replaceAll('\u200C', '')
      .replaceAll('\u200D', '');

  static const Map<int, String> _phon = {
    0x09A1: 'T', 0x09A2: 'T', 0x099F: 'T', 0x09A0: 'T', 0x09A4: 'T',
    0x09A5: 'T', 0x09A6: 'T', 0x09A7: 'T', 0x09CE: 'T',
    0x09B0: 'r', 0x09DC: 'r', 0x09DD: 'r',
    0x09B6: 's', 0x09B7: 's', 0x09B8: 's',
    0x09A8: 'n', 0x09A3: 'n', 0x0999: 'n', 0x0982: 'n',
    0x099C: 'j', 0x09AF: 'j', 0x09DF: 'y',
    0x09AC: 'b', 0x09AD: 'b',
    0x0995: 'k', 0x0996: 'k', 0x0997: 'g', 0x0998: 'g',
    0x099A: 'c', 0x099B: 'c', 0x09AA: 'p', 0x09AB: 'p',
    0x0987: 'i', 0x0988: 'i', 0x09BF: 'i', 0x09C0: 'i',
    0x0989: 'u', 0x098A: 'u', 0x09C1: 'u', 0x09C2: 'u',
    0x0986: 'a', 0x09BE: 'a',
    0x0985: 'o', 0x0993: 'o', 0x09CB: 'o', 0x09CC: 'o',
    0x098F: 'e', 0x09C7: 'e',
    0x09B2: 'l', 0x09AE: 'm', 0x09B9: 'h',
  };

  static const Set<int> _ignored = {0x09CD, 0x0981, 0x09BC, 0x0983};

  String _phoneticKey(String s) {
    final b = StringBuffer();
    for (final r in _compose(s.toLowerCase()).runes) {
      if (_ignored.contains(r)) continue;
      b.write(_phon[r] ?? String.fromCharCode(r));
    }
    return b.toString();
  }

  static const _suffixes = {
    '', 'e', 'Te', 'ke', 'er', 'Ter', 'ye', 'y', 'r', 'Ta', 'Ti', 'Tai',
    'ie', 'ing', 's', 'Tay', 'ar',
  };

  bool _keyMatches(String joined, String pk) {
    if (joined == pk) return true;
    if (pk.length >= 3 &&
        joined.startsWith(pk) &&
        _suffixes.contains(joined.substring(pk.length))) {
      return true;
    }
    if (pk.length >= 5) {
      final allowed = pk.length >= 10 ? 2 : 1;
      if ((joined.length - pk.length).abs() <= allowed &&
          _levenshtein(joined, pk) <= allowed) {
        return true;
      }
    }
    return false;
  }

  List<(int, int)> _findSpans(List<String> keys, String phrase) {
    final pk = _phoneticKey(phrase.replaceAll(' ', ''));
    if (pk.isEmpty) return const [];
    final n = phrase.split(' ').where((w) => w.isNotEmpty).length;
    final spans = <(int, int)>[];
    final lens = <int>{n, if (n > 1) n - 1, n + 1}.where((l) => l >= 1);
    for (var i = 0; i < keys.length; i++) {
      for (final len in lens) {
        if (i + len > keys.length) continue;
        final joined = keys.sublist(i, i + len).join();
        if (_keyMatches(joined, pk)) {
          spans.add((i, i + len));
          break;
        }
      }
    }
    return spans;
  }

  int _levenshtein(String s1, String s2) {
    if (s1.length < s2.length) return _levenshtein(s2, s1);
    if (s2.isEmpty) return s1.length;
    var previousRow = List<int>.generate(s2.length + 1, (i) => i);
    for (var i = 0; i < s1.length; i++) {
      final currentRow = <int>[i + 1];
      for (var j = 0; j < s2.length; j++) {
        final insertions = previousRow[j + 1] + 1;
        final deletions = currentRow[j] + 1;
        final substitutions = previousRow[j] + (s1[i] == s2[j] ? 0 : 1);
        currentRow.add(min(min(insertions, deletions), substitutions));
      }
      previousRow = currentRow;
    }
    return previousRow[s2.length];
  }

  // -----------------------------------------------------------------
  // NORMALIZATION / CLEANUP
  // -----------------------------------------------------------------

  String normalizeBanglaNumbers(String input) {
    const bnDigits = {
      '০': '0', '১': '1', '২': '2', '৩': '3', '৪': '4',
      '৫': '5', '৬': '6', '৭': '7', '৮': '8', '৯': '9',
    };
    var output = _compose(input);
    bnDigits.forEach((bn, en) => output = output.replaceAll(bn, en));

    const wordMap = <String, String>{
      'পঁয়তাল্লিশ': '45', 'পয়তাল্লিশ': '45', 'চল্লিশ': '40',
      'পঁয়ত্রিশ': '35', 'পয়ত্রিশ': '35', 'ত্রিশ': '30', 'পঁচিশ': '25',
      'কুড়ি': '20', 'পনেরো': '15', 'পনের': '15', 'বারো': '12', 'বার': '12',
      'এগারো': '11', 'এগার': '11', 'দশ': '10', 'নয়': '9', 'আট': '8',
      'সাত': '7', 'ছয়': '6', 'পাঁচ': '5', 'চার': '4', 'তিন': '3',
      'দুই': '2', 'দু': '2', 'এক': '1', 'আধা': '0.5', 'দেড়': '1.5',
      'আড়াই': '2.5',
    };
    const unitAll = r'(?=\s*(?:মিনিট|ঘণ্টা|ঘন্টা|টায়|টার|টা|সেকেন্ড))';
    const unitNoBareTa = r'(?=\s*(?:মিনিট|ঘণ্টা|ঘন্টা|টায়|টার))';
    final keys = wordMap.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final k in keys) {
      final key = _compose(k);
      final unit = key == 'এক' ? unitNoBareTa : unitAll;
      output = output.replaceAllMapped(
        RegExp('(?<![\\u0980-\\u09FF])${RegExp.escape(key)}$unit'),
            (_) => ' ${wordMap[k]} ',
      );
    }
    return output;
  }

  String? cleanLocationName(String? raw) {
    if (raw == null) return null;
    var value = raw.trim();
    if (value.isEmpty) return null;

    const stopWords = [
      'আজকে', 'আজ', 'আগামীকাল', 'কালকে', 'কাল', 'সকাল', 'সকালে',
      'দুপুর', 'দুপুরে', 'বিকাল', 'বিকালে', 'বিকেল', 'বিকেলে',
      'সন্ধ্যা', 'সন্ধ্যায়', 'রাত', 'রাতে', 'সময়', 'পরে', 'পর',
      'মিনিট', 'ঘণ্টা', 'ঘন্টা', 'দিয়ে', 'নিয়ে', 'যাই', 'যাব',
      'যাবো', 'যেতে', 'চাই', 'বুক', 'করো', 'করুন', 'দিন', 'দাও',
      'আমি', 'in', 'after', 'at', 'today', 'tomorrow', 'morning',
      'afternoon', 'evening', 'night', 'minutes', 'mins', 'hours',
      'book', 'ride', 'go', 'to', 'from',
    ];

    for (final word in stopWords) {
      value = value
          .replaceAll(
        RegExp(r'(\s+' + RegExp.escape(word) + r')+$',
            caseSensitive: false),
        '',
      )
          .trim();
      value = value
          .replaceAll(
        RegExp(r'^(' + RegExp.escape(word) + r'\s+)+',
            caseSensitive: false),
        '',
      )
          .trim();
    }
    return value.isEmpty ? null : value;
  }
}