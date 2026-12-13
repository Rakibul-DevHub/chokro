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

  /// Extracts booking fields from [transcript].
  ///
  /// [currentState] is what the app already knows (so Gemini does not
  /// re-ask or overwrite it), [lastQuestion] is the last thing the
  /// assistant asked and [pendingField] is the field that question was
  /// about. Together they let Gemini understand short replies such as
  /// "মিরপুর ১০" or "বাইক".
  Future<Map<String, dynamic>> callGeminiForJson({
    required String transcript,
    required String apiKey,
    required String model,
    Map<String, dynamic> currentState = const {},
    Map<String, dynamic> learnedContext = const {},
    String? lastQuestion,
    String? pendingField,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final uri = Uri.https(
      'generativelanguage.googleapis.com',
      '/v1beta/models/$model:generateContent',
      {'key': apiKey},
    );

    final now = DateTime.now();
    final userPrompt = _buildUserPrompt(
      transcript: transcript,
      repaired: repairTranscript(transcript),
      now: now,
      currentState: currentState,
      learnedContext: learnedContext,
      lastQuestion: lastQuestion,
      pendingField: pendingField,
    );

    Map<String, dynamic> buildBody({required bool withSchema}) => {
      'systemInstruction': {
        'parts': [
          {'text': _systemPrompt},
        ],
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': userPrompt},
          ],
        },
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
        'temperature': 0.0,
        if (withSchema) 'responseSchema': _responseSchema,
      },
    };

    Future<http.Response> post(Map<String, dynamic> body) => http
        .post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    )
        .timeout(timeout);

    var response = await post(buildBody(withSchema: true));
    // Some models reject responseSchema; retry once without it.
    if (response.statusCode == 400) {
      response = await post(buildBody(withSchema: false));
    }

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

    return _postProcess(
      parsed: Map<String, dynamic>.from(parsed),
      transcript: transcript,
      currentState: currentState,
      now: now,
    );
  }

  // -----------------------------------------------------------------
  // GEMINI RESULT POST-PROCESSING
  // -----------------------------------------------------------------

  Map<String, dynamic> _postProcess({
    required Map<String, dynamic> parsed,
    required String transcript,
    required Map<String, dynamic> currentState,
    required DateTime now,
  }) {
    final fallback = parseBookingCommand(transcript);
    final result = Map<String, dynamic>.from(parsed);

    String? validRide(dynamic v) =>
        (v == 'carpooling' || v == 'ride_share' || v == 'intercity')
            ? v as String
            : null;
    String? validVehicle(dynamic v) =>
        (v == 'bike' || v == 'cng' || v == 'car') ? v as String : null;
    String? validPool(dynamic v) =>
        (v == 'single_day' || v == 'full_month') ? v as String : null;

    final stateRide = validRide(currentState['ride_type']);
    final stateVehicle = validVehicle(currentState['vehicle_type']);
    final statePool = validPool(currentState['pool_type']);

    // Local parser fills gaps only where the app does not already know
    // the value, so a stray word can't overwrite confirmed data.
    final ride = validRide(result['ride_type']) ??
        (stateRide == null ? validRide(fallback['ride_type']) : null);
    result['ride_type'] = ride;
    final effectiveRide = ride ?? stateRide;

    if (effectiveRide == 'intercity') {
      result['vehicle_type'] = 'car';
      result['pool_type'] = null;
    } else {
      result['vehicle_type'] = validVehicle(result['vehicle_type']) ??
          (stateVehicle == null
              ? validVehicle(fallback['vehicle_type'])
              : null);

      if (effectiveRide == 'ride_share') {
        result['pool_type'] = null;
      } else {
        result['pool_type'] = validPool(result['pool_type']) ??
            (statePool == null ? validPool(fallback['pool_type']) : null);
      }
    }

    result['intent'] = 'book_ride';
    result['women_only'] = result['women_only'] == true;

    // Locations
    final stateHasPickup = currentState['pickup_location'] != null ||
        currentState['pickup_use_current_location'] == true;
    final stateHasDropoff = currentState['dropoff_location'] != null ||
        currentState['dropoff_use_current_location'] == true;

    result['pickup_location'] =
        cleanLocationName(result['pickup_location']?.toString()) ??
            (stateHasPickup ? null : fallback['pickup_location']);
    result['dropoff_location'] =
        cleanLocationName(result['dropoff_location']?.toString()) ??
            (stateHasDropoff ? null : fallback['dropoff_location']);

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

    // Time: PREFER Gemini (it handles "পরশু সকাল সাড়ে ৮টায়" etc.),
    // fall back to the local regex parser only when Gemini gave nothing.
    final aiIso = result['scheduled_time_iso']?.toString().trim() ?? '';
    DateTime? aiAt = aiIso.isEmpty ? null : DateTime.tryParse(aiIso);
    int? aiMinutes = _toInt(result['start_after_minutes']);
    var aiLabel = result['schedule_time']?.toString().trim();
    if (aiLabel != null && aiLabel.isEmpty) aiLabel = null;

    final aiGaveRelative = aiMinutes != null && aiAt == null;

    if (aiAt != null && aiMinutes == null) {
      final diff = aiAt.difference(now).inMinutes;
      if (diff > 0) aiMinutes = diff;
    }
    if (aiAt == null && aiMinutes != null) {
      aiAt = now.add(Duration(minutes: aiMinutes));
    }

    final hasAiTime = aiAt != null || aiMinutes != null || aiLabel != null;

    if (hasAiTime) {
      result['schedule_time'] = aiLabel ??
          (aiGaveRelative
              ? '$aiMinutes মিনিট পর'
              : (aiAt != null ? _clockLabel(aiAt) : null));
      result['scheduled_time_iso'] = aiAt?.toIso8601String();
      result['start_after_minutes'] = aiMinutes;
    } else {
      result['schedule_time'] = fallback['schedule_time'];
      result['scheduled_time_iso'] = fallback['scheduled_time_iso'];
      result['start_after_minutes'] = fallback['start_after_minutes'];
    }

    // Date: Gemini first, then the local parser. A relative time or "now"
    // always means today. A bare clock time leaves the date null so the
    // app asks for it.
    String? date = _validIsoDate(result['schedule_date']?.toString());
    date ??= _validIsoDate(fallback['schedule_date']?.toString());
    final label = result['schedule_time']?.toString().trim().toLowerCase() ?? '';
    final isNow = label == 'now' || label == 'এখন' || label == 'এখনই';
    if (date == null && (result['start_after_minutes'] != null || isNow)) {
      final at =
          DateTime.tryParse(result['scheduled_time_iso']?.toString() ?? '') ??
              now;
      date = _isoDate(at);
    }
    result['schedule_date'] = date;

    result['raw_transcript'] = transcript;
    return result;
  }

  // -----------------------------------------------------------------
  // DATE PARSING
  // -----------------------------------------------------------------

  static const Map<String, int> _monthNames = {
    'জানুয়ারি': 1, 'জানুয়ারী': 1, 'january': 1, 'jan': 1,
    'ফেব্রুয়ারি': 2, 'ফেব্রুয়ারী': 2, 'february': 2, 'feb': 2,
    'মার্চ': 3, 'march': 3, 'mar': 3,
    'এপ্রিল': 4, 'april': 4, 'apr': 4,
    'মে': 5, 'may': 5,
    'জুন': 6, 'june': 6, 'jun': 6,
    'জুলাই': 7, 'july': 7, 'jul': 7,
    'আগস্ট': 8, 'আগষ্ট': 8, 'august': 8, 'aug': 8,
    'সেপ্টেম্বর': 9, 'september': 9, 'sept': 9, 'sep': 9,
    'অক্টোবর': 10, 'october': 10, 'oct': 10,
    'নভেম্বর': 11, 'november': 11, 'nov': 11,
    'ডিসেম্বর': 12, 'december': 12, 'dec': 12,
  };

  /// Dart weekday numbers: Monday = 1 ... Sunday = 7.
  static const Map<String, int> _weekdayNames = {
    'সোমবার': 1, 'মঙ্গলবার': 2, 'বুধবার': 3, 'বৃহস্পতিবার': 4,
    'শুক্রবার': 5, 'শনিবার': 6, 'রবিবার': 7,
    'monday': 1, 'tuesday': 2, 'wednesday': 3, 'thursday': 4,
    'friday': 5, 'saturday': 6, 'sunday': 7,
  };

  String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';

  String? _validIsoDate(String? s) {
    if (s == null) return null;
    final t = s.trim();
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(t)) return null;
    final d = DateTime.tryParse(t);
    if (d == null) return null;
    return _isoDate(d) == t ? t : null;
  }

  /// Finds a day/date in free text and returns it as YYYY-MM-DD, or null.
  /// Understands: আজ/today, কাল/আগামীকাল/tomorrow, পরশু, "৩ দিন পর",
  /// weekdays (next occurrence), "১৫ ডিসেম্বর", "December 15", "15/12".
  String? parseDateFromText(String text, {DateTime? now}) {
    final d = _parseDateTime(text, now ?? DateTime.now());
    return d == null ? null : _isoDate(d);
  }

  DateTime? _parseDateTime(String text, DateTime nowRaw) {
    final today = DateTime(nowRaw.year, nowRaw.month, nowRaw.day);
    final l = _compose(normalizeBanglaNumbers(text)).toLowerCase();
    if (l.trim().isEmpty) return null;

    DateTime? build(int y, int m, int d, {required bool explicitYear}) {
      if (m < 1 || m > 12 || d < 1 || d > 31) return null;
      var dt = DateTime(y, m, d);
      if (dt.month != m || dt.day != d) return null;
      if (!explicitYear && dt.isBefore(today)) {
        dt = DateTime(y + 1, m, d);
        if (dt.month != m || dt.day != d) return null;
      }
      return dt;
    }

    final monthAlt = (_monthNames.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length)))
        .map((k) => RegExp.escape(_compose(k)))
        .join('|');
    const monthSuffix = r'(?:র|ের|ে|এ|তে)?(?![a-zA-Z\u0980-\u09FF])';
    const notTime =
        r'(?![0-9]|\s*(?:টা|টার|টায়|am|pm|a\.m|p\.m|:))';

    // "15 december", "১৫ই ডিসেম্বর", "15th of dec"
    final dayMonth = RegExp(
      r'(?<![0-9])(\d{1,2})\s*(?:ই|th|st|nd|rd|তারিখে?)?\s*(?:of\s+)?('
      '$monthAlt'
          ')$monthSuffix',
    ).firstMatch(l);
    if (dayMonth != null) {
      final d = int.parse(dayMonth.group(1)!);
      final m = _monthNames.entries
          .firstWhere((e) => _compose(e.key) == dayMonth.group(2))
          .value;
      final r = build(today.year, m, d, explicitYear: false);
      if (r != null) return r;
    }

    // "december 15"
    final monthDay = RegExp('($monthAlt)$monthSuffix\\s*(\\d{1,2})$notTime')
        .firstMatch(l);
    if (monthDay != null) {
      final m = _monthNames.entries
          .firstWhere((e) => _compose(e.key) == monthDay.group(1))
          .value;
      final d = int.parse(monthDay.group(2)!);
      final r = build(today.year, m, d, explicitYear: false);
      if (r != null) return r;
    }

    // "15/12", "15/12/2026", "15-12-2026", "15.12.2026" (day/month order)
    final slash = RegExp(
      r'(?<![0-9:])(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?(?![0-9:])',
    ).firstMatch(l);
    final dashDot = RegExp(
      r'(?<![0-9:])(\d{1,2})[\-.](\d{1,2})[\-.](\d{2,4})(?![0-9:])',
    ).firstMatch(l);
    final numeric = slash ?? dashDot;
    if (numeric != null) {
      final d = int.parse(numeric.group(1)!);
      final m = int.parse(numeric.group(2)!);
      final yRaw = numeric.group(3);
      var y = today.year;
      if (yRaw != null) {
        y = int.parse(yRaw);
        if (y < 100) y += 2000;
      }
      final r = build(y, m, d, explicitYear: yRaw != null);
      if (r != null) return r;
    }

    // "3 দিন পর", "in 3 days"
    final rel = RegExp(r'(\d{1,2})\s*দিন\s*(?:পর|পরে)').firstMatch(l) ??
        RegExp(r'\bin\s+(\d{1,2})\s+days?\b').firstMatch(l);
    if (rel != null) {
      return today.add(Duration(days: int.parse(rel.group(1)!)));
    }

    if (l.contains('পরশু') || RegExp(r'day after tomorrow').hasMatch(l)) {
      return today.add(const Duration(days: 2));
    }

    if (RegExp(
      r'(?<![\u0980-\u09FF])(?:আগামীকাল|আগামী কাল|কালকে|কাল)(?![\u0980-\u09FF])|\btomorrow\b',
    ).hasMatch(l)) {
      return today.add(const Duration(days: 1));
    }

    if (RegExp(
      r'(?<![\u0980-\u09FF])(?:আজকের|আজকে|আজ)(?![\u0980-\u09FF])|\btoday\b',
    ).hasMatch(l)) {
      return today;
    }

    // Weekday names -> next occurrence (never "today")
    for (final e in _weekdayNames.entries) {
      final key = RegExp.escape(_compose(e.key));
      final isBn = RegExp(r'[\u0980-\u09FF]').hasMatch(e.key);
      final re = isBn
          ? RegExp('(?<![\\u0980-\\u09FF])$key(?:ে|এ)?(?![\\u0980-\\u09FF])')
          : RegExp('\\b$key\\b');
      if (re.hasMatch(l)) {
        var diff = (e.value - today.weekday + 7) % 7;
        if (diff == 0) diff = 7;
        return today.add(Duration(days: diff));
      }
    }

    return null;
  }

  int? _toInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.round();
    return int.tryParse(v.toString().trim());
  }

  /// "4:30 pm" style label that downstream parsers understand.
  String _clockLabel(DateTime d) {
    final isPm = d.hour >= 12;
    var h = d.hour % 12;
    if (h == 0) h = 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m ${isPm ? 'pm' : 'am'}';
  }

  // -----------------------------------------------------------------
  // GEMINI PROMPT + SCHEMA
  // -----------------------------------------------------------------

  static const Map<String, dynamic> _responseSchema = {
    'type': 'OBJECT',
    'properties': {
      'ride_type': {
        'type': 'STRING',
        'enum': ['carpooling', 'ride_share', 'intercity'],
        'nullable': true,
      },
      'pool_type': {
        'type': 'STRING',
        'enum': ['single_day', 'full_month'],
        'nullable': true,
      },
      'vehicle_type': {
        'type': 'STRING',
        'enum': ['bike', 'cng', 'car'],
        'nullable': true,
      },
      'pickup_location': {'type': 'STRING', 'nullable': true},
      'dropoff_location': {'type': 'STRING', 'nullable': true},
      'pickup_use_current_location': {'type': 'BOOLEAN'},
      'dropoff_use_current_location': {'type': 'BOOLEAN'},
      'women_only': {'type': 'BOOLEAN'},
      'schedule_date': {'type': 'STRING', 'nullable': true},
      'schedule_time': {'type': 'STRING', 'nullable': true},
      'start_after_minutes': {'type': 'INTEGER', 'nullable': true},
      'scheduled_time_iso': {'type': 'STRING', 'nullable': true},
    },
  };

  static const String _systemPrompt = '''
You extract ride-booking data for Chokro (Bangladesh) from Bangla, English
and Banglish text produced by SPEECH-TO-TEXT. Words are often misheard:
resolve mishearings by SOUND, not spelling.
Known mishearings:
- "রাইট শেয়ার", "রাইদ শেয়ার", "রাইট স্যার", "right share", "write share" = ride share
- "কার পুল", "কার পুলিং", "car pool" = carpooling
- "ইন্টার সিটি" = intercity
- "বাইগ" = bike, "সি এন জি" = CNG, "গারি" = car

CORE RULES
- You receive the CURRENT BOOKING STATE, the LAST QUESTION asked and the
  FIELD BEING ASKED. A short reply (e.g. "বাইক", "মিরপুর ১০", "বিকাল ৪টা")
  almost always answers that field.
- Return ONLY the fields the user's reply fills or changes. Use null (or
  false for booleans) for everything else. Never repeat state values.
- Never invent or assume missing values.
- Copy place names exactly as spoken. Do not translate them.
- ride_type: carpooling | ride_share | intercity.
- vehicle_type: bike | cng | car. Intercity always means car.
- pool_type: single_day | full_month. Only for carpooling, else null.
- women_only is true ONLY when explicitly requested.

DATE RULES
- schedule_date is the day of the ride as YYYY-MM-DD.
- Set it ONLY when the user said a day or date ("today", "আজ", "tomorrow",
  "আগামীকাল", "পরশু", a weekday, "15 December", "১৫ ডিসেম্বর") or used
  "now" / a relative time (then it is today's date).
- If only a clock time was given with no day, return schedule_date null so
  the app can ask for the date. Never assume today.

TIME RULES
- Never default a time. If none was said, return null for schedule_time,
  start_after_minutes and scheduled_time_iso.
- Relative ("in 10 minutes", "১০ মিনিট পর"): set start_after_minutes,
  leave scheduled_time_iso null.
- Absolute ("4 PM", "বিকাল ৪টা", "সাড়ে ৮টা"): set scheduled_time_iso using
  the current local time given and the schedule_date (or today if no date
  was said) and leave start_after_minutes null.
- Also set schedule_time to a short phrase that includes ONLY the clock
  time, e.g. "4:00 pm" or "8:30 am" (never put the date in it).
- "now" / "এখন": schedule_date = today's date, schedule_time = "now",
  everything else null.

CURRENT LOCATION
- If the user means their own position ("আমার লোকেশন", "এখান থেকে",
  "এখানে", "my location", "right here", "ekhane", "amar location" ...),
  set pickup_use_current_location or dropoff_use_current_location to true
  and leave that location string null. The flag wins over the string.
- Never put "current location" or similar into a location string.

EXAMPLES
State: {} | Reply: "5 মিনিট পরে একটা রাইড শেয়ার দিতে হবে মিরপুর 11 থেকে মিরপুর 10 এ যাব"
→ {"ride_type":"ride_share","pickup_location":"মিরপুর 11","dropoff_location":"মিরপুর 10","start_after_minutes":5,"schedule_date":"<today's date>","schedule_time":"5 মিনিট পর"}
State: {} | Reply: "মহাখালী থেকে গুলশান বাইকে আজ বিকাল ৪টায়"
→ {"pickup_location":"মহাখালী","dropoff_location":"গুলশান","vehicle_type":"bike","schedule_time":"4:00 pm"}
State: {"ride_type":"ride_share"} | Asked: vehicle | Reply: "সি এন জি"
→ {"vehicle_type":"cng"}
State: {"ride_type":"carpooling"} | Asked: pickup | Reply: "আমার লোকেশন থেকে"
→ {"pickup_use_current_location":true}
State: {} | Reply: "ami ekhane theke uttara jabo 10 minute pore"
→ {"pickup_use_current_location":true,"dropoff_location":"uttara","start_after_minutes":10,"schedule_date":"<today's date>","schedule_time":"10 মিনিট পর"}
State: {} | Reply: "আগামীকাল সকাল ৯টায় মিরপুর থেকে গুলশান"
→ {"pickup_location":"মিরপুর","dropoff_location":"গুলশান","schedule_date":"<tomorrow's date>","schedule_time":"9:00 am"}
State: {} | Reply: "১৫ ডিসেম্বর বিকাল ৫টা"
→ {"schedule_date":"<that date>","schedule_time":"5:00 pm"}
State: {} | Reply: "বিকাল ৪টায়" (no day said)
→ {"schedule_time":"4:00 pm"}   (schedule_date stays null)
''';

  String _buildUserPrompt({
    required String transcript,
    required String repaired,
    required DateTime now,
    required Map<String, dynamic> currentState,
    Map<String, dynamic> learnedContext = const {},
    required String? lastQuestion,
    required String? pendingField,
  }) {
    final learnedLine = learnedContext.isNotEmpty
        ? 'USER LEARNED PREFERENCES: ${jsonEncode(learnedContext)}\n'
        : '';
    return '''
Current local time: "${now.toIso8601String()}"
CURRENT BOOKING STATE (already collected): ${jsonEncode(currentState)}
${learnedLine}LAST QUESTION ASKED TO THE USER: "${lastQuestion ?? 'none (first message)'}"
FIELD BEING ASKED: ${pendingField ?? 'none'}
USER REPLY (raw): "$transcript"
USER REPLY (keywords repaired, trust for ride/vehicle words): "$repaired"
Return JSON with only the fields this reply fills or changes.
''';
  }

  // -----------------------------------------------------------------
  // LOCAL PARSER
  // -----------------------------------------------------------------

  Map<String, dynamic> parseBookingCommand(String transcript) {
    final canon = _compose(normalizeBanglaNumbers(transcript));
    final lower = canon.toLowerCase();
    final analysis = _analyze(canon);

    String? rideType;
    if (analysis.has('ride:carpooling')) {
      rideType = 'carpooling';
    } else if (analysis.has('ride:ride_share')) {
      rideType = 'ride_share';
    } else if (analysis.has('ride:intercity') ||
        _mentionsIntercityCity(lower)) {
      rideType = 'intercity';
    }

    String? poolType;
    if (analysis.has('pool:full_month')) {
      poolType = 'full_month';
    } else if (analysis.has('pool:single_day')) {
      poolType = 'single_day';
    }

    String? vehicleType;
    if (analysis.has('vehicle:bike')) {
      vehicleType = 'bike';
    } else if (analysis.has('vehicle:cng')) {
      vehicleType = 'cng';
    } else if (analysis.has('vehicle:car')) {
      vehicleType = 'car';
    }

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
        r'(.+?)\s+থেকে\s+(.+?)(?=\s+(?:আজকে|আজ|আগামীকাল|কালকে|কাল|সকাল|সকালে|দুপুর|বিকাল|বিকালে|বিকেল|বিকেলে|সন্ধ্যা|রাত|রাতে|\d+|দিয়ে|নিয়ে|যাই|যাব|যাবো|যেতে|চাই|বুক|আমি|এ|তে|দিতে|হবে)(?![\u0980-\u09FF])|$)',
      ).firstMatch(locText);
      if (bnMatch != null) {
        pickup ??= cleanLocationName(bnMatch.group(1));
        dropoff ??= cleanLocationName(bnMatch.group(2));
      }
    }

    bool pickupUsesCurrent = false;
    bool dropoffUsesCurrent = false;

    const currentPhrases = <String>[
      'আমার লোকেশন', 'আমার লোকেশান', 'আমার অবস্থান', 'আমার বর্তমান',
      'আমার বর্তমান অবস্থান', 'আমার বর্তমান লোকেশন',
      'বর্তমান লোকেশন', 'বর্তমান লোকেশান', 'বর্তমান অবস্থান',
      'এখন যেখানে আছি', 'এখন যেখানে আছি সেখান', 'আমি যেখানে আছি',
      'আমি এখন যেখানে', 'আমি এখন যেখানে আছি',
      'এই জায়গা', 'এই জায়গায়', 'এই জায়গা থেকে', 'এই যায়গা',
      'এখান থেকে', 'এখানে', 'এখানেই', 'এই অবস্থানে',
      'উপরের লোকেশন', 'আমার কারেন্ট লোকেশন',
      'my location', 'my current location', 'my place', 'my position',
      'current location', 'current position',
      'where i am', 'where I am', 'i am here', 'i\'m here',
      'right here', 'this place', 'this location',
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

      if (dIdx >= 0 && phrasePos > dIdx) {
        dropoffUsesCurrent = true;
        dropoff = null;
      } else {
        pickupUsesCurrent = true;
        pickup = null;
      }
    }

    final now = DateTime.now();
    int? delayMinutes;
    DateTime? scheduledAt;
    String? scheduleTimeRaw;
    bool isRelative = false;
    final explicitDate = _parseDateTime(lower, now);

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
        scheduleTimeRaw = relativeMinMatch.group(0)?.trim();
        isRelative = true;
      }
    } else if (relativeHourMatch != null) {
      final hours = double.tryParse(relativeHourMatch.group(1)!);
      if (hours != null) {
        delayMinutes = (hours * 60).round();
        scheduledAt = now.add(Duration(minutes: delayMinutes));
        scheduleTimeRaw = relativeHourMatch.group(0)?.trim();
        isRelative = true;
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
          if (explicitDate != null) {
            targetDay = DateTime(
              explicitDate.year,
              explicitDate.month,
              explicitDate.day,
              hour,
              minute,
            );
          } else if (lower.contains('আগামীকাল') ||
              lower.contains('কালকে') ||
              lower.contains('tomorrow')) {
            targetDay = targetDay.add(const Duration(days: 1));
          } else if (targetDay.isBefore(now)) {
            targetDay = targetDay.add(const Duration(days: 1));
          }
          scheduledAt = targetDay;
          final difference = targetDay.difference(now).inMinutes;
          if (difference > 0) delayMinutes = difference;
          scheduleTimeRaw = clockMatch.group(0)?.trim();
        }
      }
    }

    if (scheduleTimeRaw == null || scheduleTimeRaw.trim().isEmpty) {
      scheduleTimeRaw = null;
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
      'schedule_date': explicitDate != null
          ? _isoDate(explicitDate)
          : (isRelative && scheduledAt != null ? _isoDate(scheduledAt) : null),
      'schedule_time': scheduleTimeRaw,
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
  // YES / NO UNDERSTANDING
  // -----------------------------------------------------------------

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

    // Strip leading/trailing relative time phrases (e.g. "5 মিনিট পরে", "in 10 mins").
    value = value
        .replaceAll(
          RegExp(
            r'^\s*(?:in\s+|after\s+)?\d+\s*(?:মিনিট|ঘণ্টা|ঘন্টা|mins?|minutes?|hrs?|hours?)\s*(?:পরে|পর|later|after)?\s*',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(
          RegExp(
            r'\s*(?:in\s+|after\s+)?\d+\s*(?:মিনিট|ঘণ্টা|ঘন্টা|mins?|minutes?|hrs?|hours?)\s*(?:পরে|পর|later|after)?\s*$',
            caseSensitive: false,
          ),
          '',
        )
        .trim();

    const stopWords = [
      'আজকে', 'আজ', 'আগামীকাল', 'কালকে', 'কাল', 'সকাল', 'সকালে',
      'দুপুর', 'দুপুরে', 'বিকাল', 'বিকালে', 'বিকেল', 'বিকেলে',
      'সন্ধ্যা', 'সন্ধ্যায়', 'রাত', 'রাতে', 'সময়', 'পরে', 'পর',
      'মিনিট', 'ঘণ্টা', 'ঘন্টা', 'দিয়ে', 'নিয়ে', 'যাই', 'যাব',
      'যাবো', 'যেতে', 'চাই', 'বুক', 'করো', 'করুন', 'দিন', 'দাও',
      'দিতে', 'হবে', 'একটা', 'একটি', 'করতে', 'নিতে', 'আমি', 'আমার',
      'এ', 'তে', 'রাইট', 'রাইড', 'শেয়ার', 'স্যার',
      'in', 'after', 'at', 'today', 'tomorrow', 'morning',
      'afternoon', 'evening', 'night', 'minutes', 'mins', 'hours',
      'book', 'ride', 'go', 'to', 'from', 'a', 'an', 'need', 'want', 'please',
    ];

    var changed = true;
    while (changed) {
      changed = false;
      for (final word in stopWords) {
        final before = value;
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
        if (value != before) changed = true;
      }
    }
    return value.isEmpty ? null : value;
  }
}