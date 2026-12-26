/// Converts spoken number words and non-ASCII script digits from any language
/// into clean ASCII digits suitable for calculator expressions.
library;

enum _NumRole {
  digit, // 0..9
  small, // 10..19
  tens, // 20, 30, ..., 90
  exactCompound, // 21..99 single-word number (e.g., Hindi पच्चीस, German fünfundzwanzig)
  hundred, // 100 (also acts as multiplier for < 100)
  hundredExact, // 200, 300, ..., 900 (Spanish doscientos, Telugu రెండొందల, etc.)
  scale, // >= 1000 (thousand, lakh, million, crore, billion, trillion)
  mult20, // French vingt / vingts (4 * 20 = 80)
  soixante, // French 60 (can add 10..19 -> 70..79)
  repeatMult, // double (2x) / triple (3x) before a single digit word
}

class _NumLex {
  final _NumRole role;
  final int value;

  const _NumLex(this.role, this.value);
}

class _Token {
  final String raw;
  final bool isSpace;
  final bool isNumericLiteral;
  final double? literalValue;
  final bool literalIsInteger;
  final _NumLex? lex;
  final bool isAndJoiner; // Universal "and" (bridges >= 100 + < 100)
  final bool isTightJoiner; // Language-specific tens/hundred joiner (y, et, e, und, و)
  final bool isDecimalWord;

  const _Token({
    required this.raw,
    this.isSpace = false,
    this.isNumericLiteral = false,
    this.literalValue,
    this.literalIsInteger = false,
    this.lex,
    this.isAndJoiner = false,
    this.isTightJoiner = false,
    this.isDecimalWord = false,
  });
}

class VoiceNumberNormalizer {
  VoiceNumberNormalizer._();

  // Contiguous Unicode 0..9 decimal digit blocks across world scripts.
  static const List<int> _unicodeZeroCodePoints = [
    0x0660, // Arabic-Indic (٠-٩)
    0x06F0, // Extended Arabic-Indic Persian/Urdu (۰-۹)
    0x07C0, // NKo
    0x0966, // Devanagari (०-९)
    0x09E6, // Bengali (০-৯)
    0x0A66, // Gurmukhi (੦-੯)
    0x0AE6, // Gujarati (૦-૯)
    0x0B66, // Oriya (୦-૯)
    0x0BE6, // Tamil (௦-௯)
    0x0C66, // Telugu (౦-౯)
    0x0CE6, // Kannada (೦-೯)
    0x0D66, // Malayalam (൦-൯)
    0x0DE6, // Sinhala Lith
    0x0E50, // Thai (๐-๙)
    0x0ED0, // Lao (໐-໙)
    0x0F20, // Tibetan (༠-༩)
    0x1040, // Myanmar (၀-၉)
    0x1090, // Myanmar Shan
    0x17E0, // Khmer (០-៩)
    0x1810, // Mongolian (᠐-᠙)
    0x1946, // Limbu
    0xFF10, // Fullwidth (０-９)
  ];

  static const Set<String> _andJoiners = {
    'and',
    'మరియు',
    'और',
    'औऱ',
    'மற்றும்',
    'ಮತ್ತು',
    'এবং',
  };

  static const Set<String> _tightJoiners = {
    'y',
    'et',
    'e',
    'und',
    'ed',
    'en',
    'و',
    'إلا',
    'и',
  };

  static const Set<String> _decimalWords = {
    'point',
    'dot',
    'decimal',
    'పాయింట్',
    'దశాంశం',
    'पॉइंट',
    'दशमलव',
    'புள்ளி',
    'தசமம்',
    'ಪಾಯಿಂಟ್',
    'ದಶಮಾಂಶ',
    'പോയിന്റ്',
    'দশমিক',
    'પૉઇન્ટ',
    'punto',
    'coma',
    'virgule',
    'komma',
    'ponto',
    'vírgula',
    'точка',
    'فاصلة',
    'نقطة',
  };

  // Ambiguous short non-number English function words that must never be
  // replaced purely because an ASR hypothesis guesses a digit homophone.
  static const Set<String> _ambiguousHomophones = {
    'to',
    'too',
    'for',
    'ate',
    'won',
    'oh',
    'a',
    'an',
  };

  // Common English words that collide with Spanish/Italian/French numerals:
  // only treat as numbers when accompanied by unambiguous same-language context.
  static const Map<String, _NumLex> _romanceContextWords = {
    'once': _NumLex(_NumRole.small, 11),
    'due': _NumLex(_NumRole.digit, 2),
    'cent': _NumLex(_NumRole.hundred, 100),
    'cents': _NumLex(_NumRole.hundred, 100),
  };

  static const Set<String> _romanceContextMarkers = {
    'ciento',
    'cien',
    'cero',
    'uno',
    'dos',
    'tres',
    'cuatro',
    'cinco',
    'seis',
    'siete',
    'ocho',
    'nueve',
    'diez',
    'doce',
    'trece',
    'catorce',
    'quince',
    'veinte',
    'treinta',
    'cuarenta',
    'cincuenta',
    'sesenta',
    'setenta',
    'ochenta',
    'noventa',
    'doscientos',
    'trescientos',
    'mil',
    'millón',
    'millones',
    'tre',
    'quattro',
    'cinque',
    'sette',
    'otto',
    'nove',
    'dieci',
    'venti',
    'trenta',
    'quaranta',
    'cinquanta',
    'cento',
    'mille',
    'mila',
    'zéro',
    'deux',
    'trois',
    'quatre',
    'cinq',
    'sept',
    'huit',
    'neuf',
    'dix',
    'onze',
    'douze',
    'treize',
    'quatorze',
    'quinze',
    'seize',
    'vingt',
    'vingts',
    'trente',
    'quarante',
    'cinquante',
    'soixante',
    'milliard',
    'virgule',
  };

  static final RegExp _tokenRegex = RegExp(
    r'\s+|\d+(?:,\d{3})*(?:\.\d+)?|\d*\.\d+|[\p{L}\p{M}\u200C\u200D]+|[^\s]',
    unicode: true,
  );

  static final RegExp _cjkNumRegex = RegExp(
    r'[〇零一二三四五六七八九十百千万萬億亿両两]+',
    unicode: true,
  );

  /// Converts all Unicode script digits, CJK numerals, and spoken number words
  /// into ASCII numbers, preserving newlines and surrounding non-number text.
  static String normalize(String raw) {
    if (raw.trim().isEmpty) return raw;
    var text = normalizeScriptDigits(raw);
    text = _normalizeCjkNumbers(text);
    final lines = text.split('\n');
    return lines.map(_normalizeLine).join('\n');
  }

  /// Picks the best candidate from Android `SpeechRecognizer` n-best results.
  /// Handles world languages whose exact grammar isn't in the static word map
  /// when Android's ASR includes an ITN numeric alternative (e.g. `["이십오", "25"]`).
  static String selectBestCandidate(List<String> candidates) {
    final cleaned =
        candidates.map((c) => c.trim()).where((c) => c.isNotEmpty).toList();
    if (cleaned.isEmpty) return '';
    final primary = cleaned.first;
    final primaryNorm = normalize(primary);
    final hasDigit = RegExp(r'\d');
    if (hasDigit.hasMatch(primaryNorm)) {
      return primary;
    }

    // Only consider alternatives when primary wasn't a common English function word.
    final wordsLower = primary
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (wordsLower.length == 1 &&
        _ambiguousHomophones.contains(wordsLower.first)) {
      return primary;
    }

    for (final alt in cleaned.skip(1)) {
      final altNorm = normalizeScriptDigits(alt);
      if (!hasDigit.hasMatch(altNorm)) continue;
      // Accept an alternative with digits if primary contained non-ASCII script
      // or the alternative is predominantly numeric/calculator symbols.
      final hasNonAscii = RegExp(r'[^\x00-\x7F]').hasMatch(primary);
      final strippedAlt = altNorm.replaceAll(RegExp(r'[\d\s.,+\-*/()%₹$€£¥]'), '');
      if (hasNonAscii || strippedAlt.isEmpty) {
        return alt;
      }
    }
    return primary;
  }

  /// Maps non-ASCII Unicode decimal digit scripts (`౧`, `१`, `١`, etc.) to `0-9`.
  static String normalizeScriptDigits(String input) {
    var changed = false;
    final buf = StringBuffer();
    for (final rune in input.runes) {
      var mapped = rune;
      if (rune > 0x007F) {
        for (final zeroCp in _unicodeZeroCodePoints) {
          if (rune >= zeroCp && rune <= zeroCp + 9) {
            mapped = 0x30 + (rune - zeroCp);
            changed = true;
            break;
          }
        }
      }
      buf.writeCharCode(mapped);
    }
    return changed ? buf.toString() : input;
  }

  static String _normalizeCjkNumbers(String input) {
    if (!_cjkNumRegex.hasMatch(input)) return input;
    return input.replaceAllMapped(_cjkNumRegex, (m) {
      final span = m.group(0)!;
      final parsed = _parseCjkNumeral(span);
      return parsed ?? span;
    });
  }

  static String? _parseCjkNumeral(String s) {
    const digits = {
      '〇': 0,
      '零': 0,
      '一': 1,
      '二': 2,
      '両': 2,
      '两': 2,
      '三': 3,
      '四': 4,
      '五': 5,
      '六': 6,
      '七': 7,
      '八': 8,
      '九': 9,
    };
    const smallUnits = {'十': 10, '百': 100, '千': 1000};
    const bigUnits = {'万': 10000, '萬': 10000, '亿': 100000000, '億': 100000000};

    final hasUnit = s.runes.any((r) {
      final ch = String.fromCharCode(r);
      return smallUnits.containsKey(ch) || bigUnits.containsKey(ch);
    });
    if (!hasUnit) {
      final buf = StringBuffer();
      for (final r in s.runes) {
        final d = digits[String.fromCharCode(r)];
        if (d == null) return null;
        buf.write(d);
      }
      return buf.toString();
    }

    var total = 0;
    var section = 0;
    var current = 0;
    var hasCur = false;
    for (final r in s.runes) {
      final ch = String.fromCharCode(r);
      if (digits.containsKey(ch)) {
        current = digits[ch]!;
        hasCur = true;
      } else if (smallUnits.containsKey(ch)) {
        final u = smallUnits[ch]!;
        section += (hasCur ? current : 1) * u;
        current = 0;
        hasCur = false;
      } else if (bigUnits.containsKey(ch)) {
        final u = bigUnits[ch]!;
        if (hasCur) section += current;
        if (section == 0) section = 1;
        total += section * u;
        section = 0;
        current = 0;
        hasCur = false;
      } else {
        return null;
      }
    }
    return (total + section + (hasCur ? current : 0)).toString();
  }

  static const Set<String> _contextualOneWords = {
    'un',
    'une',
    'una',
    'ein',
    'eine',
    'um',
    'uma',
  };

  static String _normalizeLine(String line) {
    if (line.trim().isEmpty) return line;
    final matches = _tokenRegex.allMatches(line).toList();
    if (matches.isEmpty) return line;

    final rawWordsLower = matches.map((m) => m.group(0)!.toLowerCase()).toList();
    final hasRomanceCtx = rawWordsLower.any(_romanceContextMarkers.contains);
    final tokens = < _Token >[];
    for (var idx = 0; idx < matches.length; idx++) {
      final raw = matches[idx].group(0)!;
      final prevNonSpace = idx > 0
          ? _findPrevNonSpaceLower(rawWordsLower, idx)
          : null;
      final isPercentPhrase = (rawWordsLower[idx] == 'cent' ||
              rawWordsLower[idx] == 'cents') &&
          (prevNonSpace == 'per' ||
              prevNonSpace == 'pour' ||
              prevNonSpace == 'por');
      tokens.add(_classifyToken(
        raw,
        allowRomanceContext: hasRomanceCtx && !isPercentPhrase,
      ));
    }
    final out = StringBuffer();

    var i = 0;
    while (i < tokens.length) {
      final consumed = _tryConsumeNumberPhrase(tokens, i);
      if (consumed != null) {
        out.write(consumed.text);
        i = consumed.nextIndex;
      } else {
        out.write(tokens[i].raw);
        i++;
      }
    }
    return out.toString();
  }

  static String? _findPrevNonSpaceLower(List<String> lowerTokens, int idx) {
    for (var i = idx - 1; i >= 0; i--) {
      if (lowerTokens[i].trim().isNotEmpty) return lowerTokens[i];
    }
    return null;
  }

  static _Token _classifyToken(String raw, {bool allowRomanceContext = false}) {
    if (raw.trim().isEmpty) {
      return _Token(raw: raw, isSpace: true);
    }

    // Numeric literal check (including comma-grouped numbers like 1,500 or 2.5)
    if (RegExp(r'^\d+(?:,\d{3})*(?:\.\d+)?$').hasMatch(raw) ||
        RegExp(r'^\d*\.\d+$').hasMatch(raw)) {
      final cleanNum = raw.replaceAll(',', '');
      final val = double.tryParse(cleanNum);
      final isInt = !cleanNum.contains('.');
      return _Token(
        raw: raw,
        isNumericLiteral: true,
        literalValue: val,
        literalIsInteger: isInt,
      );
    }

    final lower = raw.toLowerCase();
    final lex = _lookupWord(lower, allowRomanceContext: allowRomanceContext);
    if (lex != null) {
      return _Token(raw: raw, lex: lex);
    }
    if (_andJoiners.contains(lower)) {
      return _Token(raw: raw, isAndJoiner: true);
    }
    if (_tightJoiners.contains(lower)) {
      return _Token(raw: raw, isTightJoiner: true);
    }
    if (_decimalWords.contains(lower)) {
      return _Token(raw: raw, isDecimalWord: true);
    }
    return _Token(raw: raw);
  }

  static _NumLex? _lookupWord(String lower, {bool allowRomanceContext = false}) {
    final direct = _numberWords[lower];
    if (direct != null) return direct;
    if (allowRomanceContext) {
      final rc = _romanceContextWords[lower];
      if (rc != null) return rc;
    }

    // Strip Arabic connecting vowel/tatweel if needed
    if (lower.contains('ـ')) {
      final noTatweel = lower.replaceAll('ـ', '');
      final t = _numberWords[noTatweel];
      if (t != null) return t;
    }

    // German fused compound numbers (e.g. einundzwanzig=21, zweihundert=200)
    final german = _tryParseGermanCompound(lower);
    if (german != null) return german;

    // Telugu / Tamil fused compound forms when ASR omits space between tens & unit
    final indic = _tryParseIndicFusedCompound(lower);
    if (indic != null) return indic;

    return null;
  }

  static _NumLex? _tryParseGermanCompound(String w) {
    if (w.endsWith('tausend') && w.length > 7) {
      final prefix = w.substring(0, w.length - 7);
      final pLex = prefix == 'ein'
          ? const _NumLex(_NumRole.digit, 1)
          : _lookupWord(prefix);
      if (pLex != null && pLex.value > 0 && pLex.value < 1000) {
        return _NumLex(_NumRole.scale, pLex.value * 1000);
      }
    }
    if (w.endsWith('hundert') && w.length > 7) {
      final prefix = w.substring(0, w.length - 7);
      final pLex = prefix == 'ein'
          ? const _NumLex(_NumRole.digit, 1)
          : _numberWords[prefix];
      if (pLex != null && pLex.role == _NumRole.digit && pLex.value > 0) {
        return _NumLex(_NumRole.hundredExact, pLex.value * 100);
      }
    }
    final undIdx = w.indexOf('und');
    if (undIdx > 1 && undIdx + 3 < w.length) {
      final unitPart = w.substring(0, undIdx);
      final tensPart = w.substring(undIdx + 3);
      final u = unitPart == 'ein'
          ? const _NumLex(_NumRole.digit, 1)
          : _numberWords[unitPart];
      final t = _numberWords[tensPart];
      if (u != null &&
          u.role == _NumRole.digit &&
          u.value >= 1 &&
          t != null &&
          t.role == _NumRole.tens) {
        return _NumLex(_NumRole.exactCompound, t.value + u.value);
      }
    }
    return null;
  }

  static _NumLex? _tryParseIndicFusedCompound(String w) {
    const fusedTensPrefixes = {
      'ఇరవై': 20,
      'ఇరవయి': 20,
      'ముప్పై': 30,
      'ముప్పయి': 30,
      'నలభై': 40,
      'నలభయి': 40,
      'యాభై': 50,
      'యాభయి': 50,
      'అరవై': 60,
      'అరవయి': 60,
      'డెబ్బై': 70,
      'డెబ్బయి': 70,
      'ఎనభై': 80,
      'ఎనభయి': 80,
      'తొంభై': 90,
      'తొంభయి': 90,
      'இருபத்தி': 20,
      'முப்பத்தி': 30,
      'நாற்பத்தி': 40,
      'ஐம்பத்தி': 50,
      'அறுபத்தி': 60,
      'எழுபத்தி': 70,
      'எண்பத்தி': 80,
      'தொண்ணூற்றி': 90,
    };
    for (final entry in fusedTensPrefixes.entries) {
      if (w.startsWith(entry.key) && w.length > entry.key.length) {
        final rest = w.substring(entry.key.length);
        final u = _numberWords[rest];
        if (u != null && u.role == _NumRole.digit && u.value >= 1) {
          return _NumLex(_NumRole.exactCompound, entry.value + u.value);
        }
      }
    }
    return null;
  }

  static ({String text, int nextIndex})? _tryConsumeNumberPhrase(
    List<_Token> tokens,
    int startIdx,
  ) {
    final first = tokens[startIdx];

    // If starting on an already-numeric token ("5"), only consume it if a spoken
    // hundred/scale word follows ("5 thousand", "2.5 lakh", "3 వేలు").
    if (first.isNumericLiteral) {
      final peek = _skipSpaces(tokens, startIdx + 1);
      if (peek >= tokens.length) return null;
      final nextLex = tokens[peek].lex;
      if (nextLex == null ||
          (nextLex.role != _NumRole.hundred && nextLex.role != _NumRole.scale)) {
        return null;
      }
      final baseVal = first.literalValue;
      if (baseVal == null) return null;

      // Handle fractional literal scaled by hundred/scale, e.g. "2.5 lakh" -> "250000"
      if (!first.literalIsInteger) {
        var scaled = baseVal * nextLex.value;
        var pos = peek + 1;
        // Allow trailing integer remainder? Wait: "2.5 lakh" is complete.
        final intCheck = scaled.roundToDouble();
        final outStr = (scaled - intCheck).abs() < 1e-6
            ? intCheck.toInt().toString()
            : scaled.toString();
        return (text: outStr, nextIndex: pos);
      }

      // Integer numeric literal followed by scale/hundred ("5 thousand 250")
      final intVal = baseVal.toInt();
      if (nextLex.role == _NumRole.hundred) {
        if (intVal >= 100) return null;
        return _consumeCompound(
          tokens,
          peek + 1,
          initialGroup: intVal * 100,
          initialLastScale: 100,
        );
      } else {
        return _consumeCompound(
          tokens,
          peek + 1,
          initialScaleTotal: intVal * nextLex.value,
          initialLastScale: nextLex.value,
        );
      }
    }

    final firstLex = first.lex;
    // Contextual article-ones ("un millón", "ein hundert", "ein tausend") only convert
    // when immediately followed by a hundred/scale word (never "un café").
    if (firstLex == null) {
      if (_contextualOneWords.contains(first.raw.toLowerCase())) {
        final peek = _skipSpaces(tokens, startIdx + 1);
        if (peek < tokens.length) {
          final nLex = tokens[peek].lex;
          if (nLex != null &&
              (nLex.role == _NumRole.hundred || nLex.role == _NumRole.scale)) {
            if (nLex.role == _NumRole.hundred) {
              return _consumeCompound(
                tokens,
                peek + 1,
                initialGroup: 100,
                initialLastScale: 100,
              );
            }
            return _consumeCompound(
              tokens,
              peek + 1,
              initialScaleTotal: nLex.value,
              initialLastScale: nLex.value,
            );
          }
        }
      }
      return null;
    }

    if (firstLex.role == _NumRole.repeatMult) {
      final nextIdx = _skipSpaces(tokens, startIdx + 1);
      if (nextIdx >= tokens.length) return null;
      final dLex = tokens[nextIdx].lex;
      if (dLex == null || dLex.role != _NumRole.digit) return null;
      final repeated = List.filled(firstLex.value, dLex.value.toString()).join();
      return _tryContinueAfterDigitsOrDecimal(tokens, nextIdx + 1, repeated);
    }

    // Standard spoken number start
    return _consumeSpokenNumber(tokens, startIdx);
  }

  static ({String text, int nextIndex})? _tryContinueAfterDigitsOrDecimal(
    List<_Token> tokens,
    int idx,
    String digitsText,
  ) {
    final buf = StringBuffer(digitsText);
    var curIdx = idx;
    while (true) {
      final nextIdx = _skipConnector(tokens, curIdx, allowTightHyphen: true);
      if (nextIdx < 0 || nextIdx >= tokens.length) break;
      final t = tokens[nextIdx];
      if (t.lex?.role == _NumRole.digit) {
        buf.write(t.lex!.value);
        curIdx = nextIdx + 1;
      } else if (t.lex?.role == _NumRole.repeatMult) {
        final dIdx = _skipSpaces(tokens, nextIdx + 1);
        if (dIdx < tokens.length && tokens[dIdx].lex?.role == _NumRole.digit) {
          buf.write(List.filled(t.lex!.value, tokens[dIdx].lex!.value).join());
          curIdx = dIdx + 1;
        } else {
          break;
        }
      } else {
        break;
      }
    }
    return _maybeAttachDecimal(tokens, curIdx, buf.toString());
  }

  static ({String text, int nextIndex})? _consumeSpokenNumber(
    List<_Token> tokens,
    int startIdx,
  ) {
    final firstLex = tokens[startIdx].lex!;

    // Track sequential single digits ("one two three" -> "123", "zero zero" -> "00"),
    // unless promoted into a scale/hundred or English price shorthand ("one fifty" -> 150).
    if (firstLex.role == _NumRole.digit) {
      final firstVal = firstLex.value;
      final nextIdx = _skipConnector(tokens, startIdx + 1, allowTightHyphen: true);
      if (nextIdx >= 0 && nextIdx < tokens.length) {
        final nextT = tokens[nextIdx];
        final nLex = nextT.lex;

        // "five hundred" / "two thousand" / "రెండు వేలు" / "पांच सौ"
        if (nLex != null && nLex.role == _NumRole.hundred && firstVal > 0) {
          return _consumeCompound(
            tokens,
            nextIdx + 1,
            initialGroup: firstVal * 100,
            initialLastScale: 100,
          );
        }
        if (nLex != null && nLex.role == _NumRole.scale && firstVal > 0) {
          return _consumeCompound(
            tokens,
            nextIdx + 1,
            initialScaleTotal: firstVal * nLex.value,
            initialLastScale: nLex.value,
          );
        }
        // French base-20 ("quatre-vingt" = 80, "quatre-vingt-cinq" = 85)
        if (nLex != null && nLex.role == _NumRole.mult20 && firstVal == 4) {
          return _consumeCompound(
            tokens,
            nextIdx + 1,
            initialGroup: 80,
            initialLastScale: 80,
          );
        }
        // Informal hundred shorthand when digit (1..9) is immediately followed by tens/small/exactCompound
        // without separator (e.g. "two fifty" -> 250, "nine ninety nine" -> 999, "one twenty" -> 120).
        if (firstVal >= 1 &&
            nLex != null &&
            (nLex.role == _NumRole.small ||
                nLex.role == _NumRole.tens ||
                nLex.role == _NumRole.exactCompound)) {
          return _consumeCompound(
            tokens,
            nextIdx,
            initialGroup: firstVal * 100,
            initialLastScale: 100,
          );
        }
        // Unit-before-tens with joiner ("خمسة و عشرون" -> 25, "fünf und zwanzig" -> 25)
        if (firstVal >= 1 && nextT.isTightJoiner) {
          final afterJoiner = _skipSpaces(tokens, nextIdx + 1);
          if (afterJoiner < tokens.length) {
            final ajLex = tokens[afterJoiner].lex;
            if (ajLex != null && ajLex.role == _NumRole.tens) {
              return _consumeCompound(
                tokens,
                afterJoiner + 1,
                initialGroup: ajLex.value + firstVal,
                initialLastScale: 10,
              );
            }
          }
        }
        // Unit + Arabic fused "و<tens>" ("خمسة وعشرون" -> 25)
        if (firstVal >= 1 &&
            nextT.raw.startsWith('و') &&
            nextT.raw.length > 1) {
          final stripped = _numberWords[nextT.raw.substring(1)];
          if (stripped != null && stripped.role == _NumRole.tens) {
            return _consumeCompound(
              tokens,
              nextIdx + 1,
              initialGroup: stripped.value + firstVal,
              initialLastScale: 10,
            );
          }
        }
        // Chain of single digits: "one two three" -> "123", "zero five" -> "05" -> keep digits
        if (nLex != null &&
            (nLex.role == _NumRole.digit || nLex.role == _NumRole.repeatMult)) {
          // Peek if there is a hundred/scale right after ONLY two digits? No: "one two" = "12".
          return _tryContinueAfterDigitsOrDecimal(
            tokens,
            startIdx + 1,
            firstVal.toString(),
          );
        }
      }

      if (firstVal == 0) {
        return _maybeAttachDecimal(tokens, startIdx + 1, '0');
      }
      return _maybeAttachDecimal(tokens, startIdx + 1, firstVal.toString());
    }

    if (firstLex.role == _NumRole.mult20) {
      return _consumeCompound(
        tokens,
        startIdx + 1,
        initialGroup: firstLex.value,
        initialLastScale: 20,
      );
    }

    if (firstLex.role == _NumRole.soixante) {
      return _consumeCompound(
        tokens,
        startIdx + 1,
        initialGroup: firstLex.value,
        initialLastScale: 60,
        frenchSixtyActive: true,
      );
    }

    if (firstLex.role == _NumRole.small ||
        firstLex.role == _NumRole.tens ||
        firstLex.role == _NumRole.exactCompound) {
      return _consumeCompound(
        tokens,
        startIdx + 1,
        initialGroup: firstLex.value,
        initialLastScale: 10,
      );
    }

    if (firstLex.role == _NumRole.hundred ||
        firstLex.role == _NumRole.hundredExact) {
      return _consumeCompound(
        tokens,
        startIdx + 1,
        initialGroup: firstLex.value,
        initialLastScale: 100,
      );
    }

    if (firstLex.role == _NumRole.scale) {
      return _consumeCompound(
        tokens,
        startIdx + 1,
        initialScaleTotal: firstLex.value,
        initialLastScale: firstLex.value,
      );
    }

    return null;
  }

  static ({String text, int nextIndex}) _consumeCompound(
    List<_Token> tokens,
    int idx, {
    int initialScaleTotal = 0,
    int initialGroup = 0,
    int initialLastScale = 0,
    bool frenchSixtyActive = false,
  }) {
    var scaleTotal = initialScaleTotal;
    var group = initialGroup;
    var lastScale = initialLastScale;
    var sixtyActive = frenchSixtyActive;
    var curIdx = idx;

    while (curIdx < tokens.length) {
      final sepIdx = _skipConnector(tokens, curIdx, allowTightHyphen: true);
      if (sepIdx < 0 || sepIdx >= tokens.length) break;

      var tok = tokens[sepIdx];

      // Bridge joiners: "one hundred AND five", "treinta Y cinco", "vingt ET un", "soixante et onze"
      if (tok.isAndJoiner || tok.isTightJoiner) {
        final afterJoiner = _skipSpaces(tokens, sepIdx + 1);
        if (afterJoiner >= tokens.length) break;
        final nt = tokens[afterJoiner];
        final isCtxOne = _contextualOneWords.contains(nt.raw.toLowerCase());
        final canJoinTight = tok.isTightJoiner &&
            ((group % 100 >= 20 &&
                    group % 10 == 0 &&
                    ((nt.lex?.role == _NumRole.digit && nt.lex!.value > 0) ||
                        isCtxOne)) ||
                (group % 100 >= 1 &&
                    group % 100 <= 9 &&
                    nt.lex?.role == _NumRole.tens) ||
                (sixtyActive && nt.lex?.role == _NumRole.small) ||
                (lastScale >= 100 && _canAttachUnderScale(nt, lastScale)));
        final canJoinAnd = tok.isAndJoiner &&
            lastScale >= 100 &&
            _canAttachUnderScale(nt, lastScale);
        if (!canJoinTight && !canJoinAnd) break;
        curIdx = afterJoiner;
        if (isCtxOne) {
          group += 1;
          sixtyActive = false;
          curIdx = afterJoiner + 1;
          continue;
        }
        if (group % 100 >= 1 &&
            group % 100 <= 9 &&
            nt.lex?.role == _NumRole.tens) {
          group += nt.lex!.value;
          sixtyActive = false;
          curIdx = afterJoiner + 1;
          continue;
        }
        tok = nt;
      }

      if (tok.lex == null &&
          tok.raw.startsWith('و') &&
          tok.raw.length > 1 &&
          group % 100 >= 1 &&
          group % 100 <= 9) {
        final stripped = _numberWords[tok.raw.substring(1)];
        if (stripped != null && stripped.role == _NumRole.tens) {
          group += stripped.value;
          sixtyActive = false;
          curIdx = sepIdx + 1;
          continue;
        }
      }

      if (tok.lex == null &&
          _contextualOneWords.contains(tok.raw.toLowerCase()) &&
          ((group % 100 >= 20 && group % 10 == 0) ||
              group == 80 ||
              (group % 100 == 0 && (group > 0 || scaleTotal > 0)))) {
        group += 1;
        sixtyActive = false;
        curIdx = sepIdx + 1;
        continue;
      }

      if (tok.isNumericLiteral) {
        if (!tok.literalIsInteger || tok.literalValue == null) break;
        final val = tok.literalValue!.toInt();
        // Numeric literal can only continue inside an active larger scale (e.g. "1 thousand 250", "2 lakh 50 thousand")
        final peekAfter = _skipSpaces(tokens, (curIdx == sepIdx ? sepIdx : curIdx) + 1);
        final afterTok = peekAfter < tokens.length ? tokens[peekAfter] : null;
        if (afterTok?.lex?.role == _NumRole.scale &&
            (lastScale == 0 || afterTok!.lex!.value < lastScale) &&
            group == 0) {
          scaleTotal += val * afterTok!.lex!.value;
          lastScale = afterTok.lex!.value;
          curIdx = peekAfter + 1;
          sixtyActive = false;
          continue;
        }
        if ((group == 0 && scaleTotal >= 1000 && val < lastScale) ||
            (group > 0 && group % 100 == 0 && val > 0 && val < 100)) {
          group += val;
          curIdx = (tok == tokens[sepIdx] ? sepIdx : curIdx) + 1;
          sixtyActive = false;
          continue;
        }
        break;
      }

      final lex = tok.lex;
      if (lex == null) break;
      final tokenPos = tok == tokens[sepIdx] ? sepIdx : curIdx;

      if (lex.role == _NumRole.scale) {
        if (group > 0) {
          // If cumulative total smaller than incoming scale ("two hundred thousand" = 200*1000, or "ten lakh crore")
          scaleTotal += group * lex.value;
          group = 0;
          lastScale = lex.value;
          curIdx = tokenPos + 1;
          sixtyActive = false;
          continue;
        } else if (scaleTotal > 0 && lex.value > lastScale) {
          scaleTotal *= lex.value;
          lastScale = lex.value;
          curIdx = tokenPos + 1;
          sixtyActive = false;
          continue;
        }
        break;
      }

      if (lex.role == _NumRole.hundred) {
        if (group > 0 && group < 100) {
          group *= 100;
          lastScale = 100;
          curIdx = tokenPos + 1;
          sixtyActive = false;
          continue;
        }
        if (group == 0 && scaleTotal >= 1000) {
          group = 100;
          lastScale = 100;
          curIdx = tokenPos + 1;
          sixtyActive = false;
          continue;
        }
        break;
      }

      if (lex.role == _NumRole.hundredExact) {
        if (group == 0 || (scaleTotal > 0 && group == 0)) {
          group += lex.value;
          lastScale = 100;
          curIdx = tokenPos + 1;
          sixtyActive = false;
          continue;
        }
        break;
      }

      if (lex.role == _NumRole.small) {
        if (sixtyActive) {
          // French 70..79: soixante-dix (60 + 10 = 70), etc.
          group += lex.value;
          sixtyActive = false;
          curIdx = tokenPos + 1;
          continue;
        }
        if (group == 80 && lex.value <= 19) {
          // French 90..99: quatre-vingt-dix (80 + 10 = 90)
          group += lex.value;
          curIdx = tokenPos + 1;
          continue;
        }
        if (group % 100 == 0 && (group > 0 || scaleTotal > 0)) {
          group += lex.value;
          curIdx = tokenPos + 1;
          continue;
        }
        break;
      }

      if (lex.role == _NumRole.tens || lex.role == _NumRole.exactCompound) {
        if (lex.role == _NumRole.tens && group == 0 && scaleTotal > 0) {
          group += lex.value;
          curIdx = tokenPos + 1;
          continue;
        }
        if (group % 100 == 0 && (group > 0 || scaleTotal > 0)) {
          group += lex.value;
          sixtyActive = lex.role == _NumRole.soixante;
          curIdx = tokenPos + 1;
          continue;
        }
        break;
      }

      if (lex.role == _NumRole.soixante) {
        if (group % 100 == 0 && (group > 0 || scaleTotal > 0)) {
          group += lex.value;
          sixtyActive = true;
          curIdx = tokenPos + 1;
          continue;
        }
        break;
      }

      if (lex.role == _NumRole.digit) {
        if (lex.value > 0 &&
            ((group % 100 >= 20 && group % 10 == 0) ||
                (group == 80) ||
                (group % 100 == 0 && (group > 0 || scaleTotal > 0)))) {
          group += lex.value;
          curIdx = tokenPos + 1;
          sixtyActive = false;
          continue;
        }
        break;
      }

      break;
    }

    final totalText = (scaleTotal + group).toString();
    return _maybeAttachDecimal(tokens, curIdx, totalText);
  }

  static bool _canAttachUnderScale(_Token tok, int lastScale) {
    if (tok.isNumericLiteral) {
      return tok.literalIsInteger &&
          tok.literalValue != null &&
          tok.literalValue! < lastScale;
    }
    final lex = tok.lex;
    if (lex == null) return false;
    return lex.value < lastScale;
  }

  static ({String text, int nextIndex}) _maybeAttachDecimal(
    List<_Token> tokens,
    int curIdx,
    String intPart,
  ) {
    final pointIdx = _skipSpaces(tokens, curIdx);
    if (pointIdx >= tokens.length || !tokens[pointIdx].isDecimalWord) {
      return (text: intPart, nextIndex: curIdx);
    }

    final afterPointIdx = _skipSpaces(tokens, pointIdx + 1);
    if (afterPointIdx >= tokens.length) {
      return (text: intPart, nextIndex: curIdx);
    }

    final afterTok = tokens[afterPointIdx];
    if (afterTok.isNumericLiteral && afterTok.literalIsInteger) {
      return (
        text: '$intPart.${afterTok.raw.replaceAll(',', '')}',
        nextIndex: afterPointIdx + 1,
      );
    }
    if (afterTok.lex == null) {
      return (text: intPart, nextIndex: curIdx);
    }

    // Collect fractional part after decimal word:
    // - Single digits: "point one four" -> ".14"
    // - Two-digit number: "point twenty five" -> ".25"
    final fracBuf = StringBuffer();
    var pos = afterPointIdx;
    final firstFrac = afterTok.lex!;
    if (firstFrac.role == _NumRole.digit) {
      while (pos < tokens.length) {
        final nextPos = fracBuf.isEmpty ? pos : _skipSpaces(tokens, pos);
        if (nextPos >= tokens.length) break;
        final t = tokens[nextPos];
        if (t.lex?.role == _NumRole.digit) {
          fracBuf.write(t.lex!.value);
          pos = nextPos + 1;
        } else {
          break;
        }
      }
    } else if (firstFrac.role == _NumRole.small ||
        firstFrac.role == _NumRole.tens ||
        firstFrac.role == _NumRole.exactCompound) {
      final res = _consumeSpokenNumber(tokens, pos);
      if (res != null) {
        fracBuf.write(res.text);
        pos = res.nextIndex;
      }
    } else {
      return (text: intPart, nextIndex: curIdx);
    }

    if (fracBuf.isEmpty) {
      return (text: intPart, nextIndex: curIdx);
    }
    return (text: '$intPart.${fracBuf.toString()}', nextIndex: pos);
  }

  static int _skipSpaces(List<_Token> tokens, int idx) {
    var i = idx;
    while (i < tokens.length && tokens[i].isSpace) {
      i++;
    }
    return i;
  }

  static int _skipConnector(
    List<_Token> tokens,
    int idx, {
    required bool allowTightHyphen,
  }) {
    if (idx < tokens.length &&
        allowTightHyphen &&
        tokens[idx].raw == '-') {
      // Only treat "-" as inside-word hyphen if directly touching both tokens
      return idx + 1;
    }
    return _skipSpaces(tokens, idx);
  }

  static const Map<String, _NumLex> _numberWords = {
    // -------------------------------------------------------------------------
    // ENGLISH
    // -------------------------------------------------------------------------
    'zero': _NumLex(_NumRole.digit, 0),
    'one': _NumLex(_NumRole.digit, 1),
    'two': _NumLex(_NumRole.digit, 2),
    'three': _NumLex(_NumRole.digit, 3),
    'four': _NumLex(_NumRole.digit, 4),
    'five': _NumLex(_NumRole.digit, 5),
    'six': _NumLex(_NumRole.digit, 6),
    'seven': _NumLex(_NumRole.digit, 7),
    'eight': _NumLex(_NumRole.digit, 8),
    'nine': _NumLex(_NumRole.digit, 9),
    'ten': _NumLex(_NumRole.small, 10),
    'eleven': _NumLex(_NumRole.small, 11),
    'twelve': _NumLex(_NumRole.small, 12),
    'thirteen': _NumLex(_NumRole.small, 13),
    'fourteen': _NumLex(_NumRole.small, 14),
    'fifteen': _NumLex(_NumRole.small, 15),
    'sixteen': _NumLex(_NumRole.small, 16),
    'seventeen': _NumLex(_NumRole.small, 17),
    'eighteen': _NumLex(_NumRole.small, 18),
    'nineteen': _NumLex(_NumRole.small, 19),
    'twenty': _NumLex(_NumRole.tens, 20),
    'thirty': _NumLex(_NumRole.tens, 30),
    'forty': _NumLex(_NumRole.tens, 40),
    'fifty': _NumLex(_NumRole.tens, 50),
    'sixty': _NumLex(_NumRole.tens, 60),
    'seventy': _NumLex(_NumRole.tens, 70),
    'eighty': _NumLex(_NumRole.tens, 80),
    'ninety': _NumLex(_NumRole.tens, 90),
    'hundred': _NumLex(_NumRole.hundred, 100),
    'hundreds': _NumLex(_NumRole.hundred, 100),
    'thousand': _NumLex(_NumRole.scale, 1000),
    'thousands': _NumLex(_NumRole.scale, 1000),
    'lakh': _NumLex(_NumRole.scale, 100000),
    'lakhs': _NumLex(_NumRole.scale, 100000),
    'lac': _NumLex(_NumRole.scale, 100000),
    'lacs': _NumLex(_NumRole.scale, 100000),
    'million': _NumLex(_NumRole.scale, 1000000),
    'millions': _NumLex(_NumRole.scale, 1000000),
    'crore': _NumLex(_NumRole.scale, 10000000),
    'crores': _NumLex(_NumRole.scale, 10000000),
    'billion': _NumLex(_NumRole.scale, 1000000000),
    'billions': _NumLex(_NumRole.scale, 1000000000),
    'trillion': _NumLex(_NumRole.scale, 1000000000000),
    'trillions': _NumLex(_NumRole.scale, 1000000000000),
    'double': _NumLex(_NumRole.repeatMult, 2),
    'triple': _NumLex(_NumRole.repeatMult, 3),

    // -------------------------------------------------------------------------
    // TELUGU (తెలుగు)
    // -------------------------------------------------------------------------
    'సున్నా': _NumLex(_NumRole.digit, 0),
    'సున్న': _NumLex(_NumRole.digit, 0),
    'ఒకటి': _NumLex(_NumRole.digit, 1),
    'ఒక్కటి': _NumLex(_NumRole.digit, 1),
    'ఒక': _NumLex(_NumRole.digit, 1),
    'ఒక్క': _NumLex(_NumRole.digit, 1),
    'రెండు': _NumLex(_NumRole.digit, 2),
    'మూడు': _NumLex(_NumRole.digit, 3),
    'నాలుగు': _NumLex(_NumRole.digit, 4),
    'అయిదు': _NumLex(_NumRole.digit, 5),
    'ఐదు': _NumLex(_NumRole.digit, 5),
    'ఆరు': _NumLex(_NumRole.digit, 6),
    'ఏడు': _NumLex(_NumRole.digit, 7),
    'ఎనిమిది': _NumLex(_NumRole.digit, 8),
    'తొమ్మిది': _NumLex(_NumRole.digit, 9),
    'పది': _NumLex(_NumRole.small, 10),
    'పదకొండు': _NumLex(_NumRole.small, 11),
    'పన్నెండు': _NumLex(_NumRole.small, 12),
    'పదమూడు': _NumLex(_NumRole.small, 13),
    'పద్నాలుగు': _NumLex(_NumRole.small, 14),
    'పదిహేను': _NumLex(_NumRole.small, 15),
    'పదహారు': _NumLex(_NumRole.small, 16),
    'పదిహేడు': _NumLex(_NumRole.small, 17),
    'పద్దెనిమిది': _NumLex(_NumRole.small, 18),
    'పందొమ్మిది': _NumLex(_NumRole.small, 19),
    'ఇరవై': _NumLex(_NumRole.tens, 20),
    'ఇరవయి': _NumLex(_NumRole.tens, 20),
    'ఇరువై': _NumLex(_NumRole.tens, 20),
    'ముప్పై': _NumLex(_NumRole.tens, 30),
    'ముప్పయి': _NumLex(_NumRole.tens, 30),
    'నలభై': _NumLex(_NumRole.tens, 40),
    'నలభయి': _NumLex(_NumRole.tens, 40),
    'నలుభై': _NumLex(_NumRole.tens, 40),
    'యాభై': _NumLex(_NumRole.tens, 50),
    'యాభయి': _NumLex(_NumRole.tens, 50),
    'ఏభై': _NumLex(_NumRole.tens, 50),
    'అరవై': _NumLex(_NumRole.tens, 60),
    'అరవయి': _NumLex(_NumRole.tens, 60),
    'డెబ్బై': _NumLex(_NumRole.tens, 70),
    'డెబ్బయి': _NumLex(_NumRole.tens, 70),
    'డెబ్భై': _NumLex(_NumRole.tens, 70),
    'ఎనభై': _NumLex(_NumRole.tens, 80),
    'ఎనభయి': _NumLex(_NumRole.tens, 80),
    'తొంభై': _NumLex(_NumRole.tens, 90),
    'తొంభయి': _NumLex(_NumRole.tens, 90),
    'వంద': _NumLex(_NumRole.hundred, 100),
    'వందలు': _NumLex(_NumRole.hundred, 100),
    'వందల': _NumLex(_NumRole.hundred, 100),
    'నూరు': _NumLex(_NumRole.hundred, 100),
    'నూట': _NumLex(_NumRole.hundred, 100),
    'రెండొందలు': _NumLex(_NumRole.hundredExact, 200),
    'రెండొందల': _NumLex(_NumRole.hundredExact, 200),
    'మూడొందలు': _NumLex(_NumRole.hundredExact, 300),
    'మూడొందల': _NumLex(_NumRole.hundredExact, 300),
    'నాలుగొందలు': _NumLex(_NumRole.hundredExact, 400),
    'నాలుగొందల': _NumLex(_NumRole.hundredExact, 400),
    'ఐదొందలు': _NumLex(_NumRole.hundredExact, 500),
    'ఐదొందల': _NumLex(_NumRole.hundredExact, 500),
    'అయిదొందలు': _NumLex(_NumRole.hundredExact, 500),
    'అయిదొందల': _NumLex(_NumRole.hundredExact, 500),
    'ఆరొందలు': _NumLex(_NumRole.hundredExact, 600),
    'ఆరొందల': _NumLex(_NumRole.hundredExact, 600),
    'ఏడొందలు': _NumLex(_NumRole.hundredExact, 700),
    'ఏడొందల': _NumLex(_NumRole.hundredExact, 700),
    'ఎనిమిదొందలు': _NumLex(_NumRole.hundredExact, 800),
    'ఎనిమిదొందల': _NumLex(_NumRole.hundredExact, 800),
    'తొమ్మిదొందలు': _NumLex(_NumRole.hundredExact, 900),
    'తొమ్మిదొందల': _NumLex(_NumRole.hundredExact, 900),
    'వెయ్యి': _NumLex(_NumRole.scale, 1000),
    'వెయ్య': _NumLex(_NumRole.scale, 1000),
    'వేయి': _NumLex(_NumRole.scale, 1000),
    'వేలు': _NumLex(_NumRole.scale, 1000),
    'వేల': _NumLex(_NumRole.scale, 1000),
    'లక్ష': _NumLex(_NumRole.scale, 100000),
    'లక్షలు': _NumLex(_NumRole.scale, 100000),
    'లక్షల': _NumLex(_NumRole.scale, 100000),
    'కోటి': _NumLex(_NumRole.scale, 10000000),
    'కోట్లు': _NumLex(_NumRole.scale, 10000000),
    'కోట్ల': _NumLex(_NumRole.scale, 10000000),

    // -------------------------------------------------------------------------
    // HINDI & MARATHI (हिन्दी / मराठी — Devanagari 0-100 + Scales)
    // -------------------------------------------------------------------------
    'शून्य': _NumLex(_NumRole.digit, 0),
    'सिफर': _NumLex(_NumRole.digit, 0),
    'ज़ीरो': _NumLex(_NumRole.digit, 0),
    'जीरो': _NumLex(_NumRole.digit, 0),
    'एक': _NumLex(_NumRole.digit, 1),
    'दो': _NumLex(_NumRole.digit, 2),
    'दोन': _NumLex(_NumRole.digit, 2),
    'तीन': _NumLex(_NumRole.digit, 3),
    'चार': _NumLex(_NumRole.digit, 4),
    'पांच': _NumLex(_NumRole.digit, 5),
    'पाँच': _NumLex(_NumRole.digit, 5),
    'छह': _NumLex(_NumRole.digit, 6),
    'छै': _NumLex(_NumRole.digit, 6),
    'छः': _NumLex(_NumRole.digit, 6),
    'सहा': _NumLex(_NumRole.digit, 6),
    'सात': _NumLex(_NumRole.digit, 7),
    'आठ': _NumLex(_NumRole.digit, 8),
    'नौ': _NumLex(_NumRole.digit, 9),
    'नऊ': _NumLex(_NumRole.digit, 9),
    'दस': _NumLex(_NumRole.small, 10),
    'दहा': _NumLex(_NumRole.small, 10),
    'ग्यारह': _NumLex(_NumRole.small, 11),
    'अकरा': _NumLex(_NumRole.small, 11),
    'बारह': _NumLex(_NumRole.small, 12),
    'बारा': _NumLex(_NumRole.small, 12),
    'तेरह': _NumLex(_NumRole.small, 13),
    'तेरा': _NumLex(_NumRole.small, 13),
    'चौदह': _NumLex(_NumRole.small, 14),
    'चौदा': _NumLex(_NumRole.small, 14),
    'पंद्रह': _NumLex(_NumRole.small, 15),
    'पंधरा': _NumLex(_NumRole.small, 15),
    'सोलह': _NumLex(_NumRole.small, 16),
    'सोळा': _NumLex(_NumRole.small, 16),
    'सत्रह': _NumLex(_NumRole.small, 17),
    'सतरा': _NumLex(_NumRole.small, 17),
    'अठारह': _NumLex(_NumRole.small, 18),
    'अठरा': _NumLex(_NumRole.small, 18),
    'उन्नीस': _NumLex(_NumRole.small, 19),
    'एकोणीस': _NumLex(_NumRole.small, 19),
    'बीस': _NumLex(_NumRole.tens, 20),
    'वीस': _NumLex(_NumRole.tens, 20),
    'इक्कीस': _NumLex(_NumRole.exactCompound, 21),
    'बाईस': _NumLex(_NumRole.exactCompound, 22),
    'तेईस': _NumLex(_NumRole.exactCompound, 23),
    'चौबीस': _NumLex(_NumRole.exactCompound, 24),
    'पच्चीस': _NumLex(_NumRole.exactCompound, 25),
    'पंचवीस': _NumLex(_NumRole.exactCompound, 25),
    'छब्बीस': _NumLex(_NumRole.exactCompound, 26),
    'सत्ताईस': _NumLex(_NumRole.exactCompound, 27),
    'अट्ठाईस': _NumLex(_NumRole.exactCompound, 28),
    'उनतीस': _NumLex(_NumRole.exactCompound, 29),
    'तीस': _NumLex(_NumRole.tens, 30),
    'इकतीस': _NumLex(_NumRole.exactCompound, 31),
    'बत्तीस': _NumLex(_NumRole.exactCompound, 32),
    'तैंतीस': _NumLex(_NumRole.exactCompound, 33),
    'चौंतीस': _NumLex(_NumRole.exactCompound, 34),
    'पैंतीस': _NumLex(_NumRole.exactCompound, 35),
    'छत्तीस': _NumLex(_NumRole.exactCompound, 36),
    'सैंतीस': _NumLex(_NumRole.exactCompound, 37),
    'अड़तीस': _NumLex(_NumRole.exactCompound, 38),
    'उनतालीस': _NumLex(_NumRole.exactCompound, 39),
    'चालीस': _NumLex(_NumRole.tens, 40),
    'चाळीस': _NumLex(_NumRole.tens, 40),
    'इकतालीस': _NumLex(_NumRole.exactCompound, 41),
    'बयालीस': _NumLex(_NumRole.exactCompound, 42),
    'तैंतालीस': _NumLex(_NumRole.exactCompound, 43),
    'चवालीस': _NumLex(_NumRole.exactCompound, 44),
    'पैंतालीस': _NumLex(_NumRole.exactCompound, 45),
    'छियालीस': _NumLex(_NumRole.exactCompound, 46),
    'सैंतालीस': _NumLex(_NumRole.exactCompound, 47),
    'अड़तालीस': _NumLex(_NumRole.exactCompound, 48),
    'उनचास': _NumLex(_NumRole.exactCompound, 49),
    'पचास': _NumLex(_NumRole.tens, 50),
    'पन्नास': _NumLex(_NumRole.tens, 50),
    'इक्यावन': _NumLex(_NumRole.exactCompound, 51),
    'बावन': _NumLex(_NumRole.exactCompound, 52),
    'तिरपन': _NumLex(_NumRole.exactCompound, 53),
    'चौवन': _NumLex(_NumRole.exactCompound, 54),
    'पचपन': _NumLex(_NumRole.exactCompound, 55),
    'छप्पन': _NumLex(_NumRole.exactCompound, 56),
    'सत्तावन': _NumLex(_NumRole.exactCompound, 57),
    'अट्ठावन': _NumLex(_NumRole.exactCompound, 58),
    'उनसठ': _NumLex(_NumRole.exactCompound, 59),
    'साठ': _NumLex(_NumRole.tens, 60),
    'इकसठ': _NumLex(_NumRole.exactCompound, 61),
    'बासठ': _NumLex(_NumRole.exactCompound, 62),
    'तिरसठ': _NumLex(_NumRole.exactCompound, 63),
    'चौंसठ': _NumLex(_NumRole.exactCompound, 64),
    'पैंसठ': _NumLex(_NumRole.exactCompound, 65),
    'छियासठ': _NumLex(_NumRole.exactCompound, 66),
    'सड़सठ': _NumLex(_NumRole.exactCompound, 67),
    'अड़सठ': _NumLex(_NumRole.exactCompound, 68),
    'उनहत्तर': _NumLex(_NumRole.exactCompound, 69),
    'सत्तर': _NumLex(_NumRole.tens, 70),
    'इकहत्तर': _NumLex(_NumRole.exactCompound, 71),
    'बहत्तर': _NumLex(_NumRole.exactCompound, 72),
    'तिहत्तर': _NumLex(_NumRole.exactCompound, 73),
    'चौहत्तर': _NumLex(_NumRole.exactCompound, 74),
    'पचहत्तर': _NumLex(_NumRole.exactCompound, 75),
    'छिहत्तर': _NumLex(_NumRole.exactCompound, 76),
    'सतहत्तर': _NumLex(_NumRole.exactCompound, 77),
    'अठहत्तर': _NumLex(_NumRole.exactCompound, 78),
    'उन्यासी': _NumLex(_NumRole.exactCompound, 79),
    'अस्सी': _NumLex(_NumRole.tens, 80),
    'ऐंशी': _NumLex(_NumRole.tens, 80),
    'इक्यासी': _NumLex(_NumRole.exactCompound, 81),
    'बयासी': _NumLex(_NumRole.exactCompound, 82),
    'तिरासी': _NumLex(_NumRole.exactCompound, 83),
    'चौरासी': _NumLex(_NumRole.exactCompound, 84),
    'पचासी': _NumLex(_NumRole.exactCompound, 85),
    'छियासी': _NumLex(_NumRole.exactCompound, 86),
    'सत्तासी': _NumLex(_NumRole.exactCompound, 87),
    'अट्ठासी': _NumLex(_NumRole.exactCompound, 88),
    'नवासी': _NumLex(_NumRole.exactCompound, 89),
    'नब्बे': _NumLex(_NumRole.tens, 90),
    'नव्वद': _NumLex(_NumRole.tens, 90),
    'इक्यानवे': _NumLex(_NumRole.exactCompound, 91),
    'बानवे': _NumLex(_NumRole.exactCompound, 92),
    'तिरानवे': _NumLex(_NumRole.exactCompound, 93),
    'चौरानवे': _NumLex(_NumRole.exactCompound, 94),
    'पचानवे': _NumLex(_NumRole.exactCompound, 95),
    'छियानवे': _NumLex(_NumRole.exactCompound, 96),
    'सत्तानवे': _NumLex(_NumRole.exactCompound, 97),
    'अट्ठानवे': _NumLex(_NumRole.exactCompound, 98),
    'निन्यानवे': _NumLex(_NumRole.exactCompound, 99),
    'सौ': _NumLex(_NumRole.hundred, 100),
    'शंभर': _NumLex(_NumRole.hundred, 100),
    'हजार': _NumLex(_NumRole.scale, 1000),
    'हज़ार': _NumLex(_NumRole.scale, 1000),
    'लाख': _NumLex(_NumRole.scale, 100000),
    'करोड़': _NumLex(_NumRole.scale, 10000000),
    'करोड': _NumLex(_NumRole.scale, 10000000),
    'कोटी': _NumLex(_NumRole.scale, 10000000),
    'अरब': _NumLex(_NumRole.scale, 1000000000),

    // -------------------------------------------------------------------------
    // TAMIL (தமிழ்)
    // -------------------------------------------------------------------------
    'பூஜ்யம்': _NumLex(_NumRole.digit, 0),
    'பூஜ்ஜியம்': _NumLex(_NumRole.digit, 0),
    'சுழி': _NumLex(_NumRole.digit, 0),
    'ஒன்று': _NumLex(_NumRole.digit, 1),
    'ஒண்ணு': _NumLex(_NumRole.digit, 1),
    'ஒரு': _NumLex(_NumRole.digit, 1),
    'இரண்டு': _NumLex(_NumRole.digit, 2),
    'ரெண்டு': _NumLex(_NumRole.digit, 2),
    'இரு': _NumLex(_NumRole.digit, 2),
    'மூன்று': _NumLex(_NumRole.digit, 3),
    'மூணு': _NumLex(_NumRole.digit, 3),
    'நான்கு': _NumLex(_NumRole.digit, 4),
    'நாலு': _NumLex(_NumRole.digit, 4),
    'ஐந்து': _NumLex(_NumRole.digit, 5),
    'அஞ்சு': _NumLex(_NumRole.digit, 5),
    'ஆறு': _NumLex(_NumRole.digit, 6),
    'ஏழு': _NumLex(_NumRole.digit, 7),
    'எட்டு': _NumLex(_NumRole.digit, 8),
    'ஒன்பது': _NumLex(_NumRole.digit, 9),
    'பத்து': _NumLex(_NumRole.small, 10),
    'பதினொன்று': _NumLex(_NumRole.small, 11),
    'பன்னிரண்டு': _NumLex(_NumRole.small, 12),
    'பதிமூன்று': _NumLex(_NumRole.small, 13),
    'பதினான்கு': _NumLex(_NumRole.small, 14),
    'பதினைந்து': _NumLex(_NumRole.small, 15),
    'பதினாறு': _NumLex(_NumRole.small, 16),
    'பதினேழு': _NumLex(_NumRole.small, 17),
    'பதினெட்டு': _NumLex(_NumRole.small, 18),
    'பத்தொன்பது': _NumLex(_NumRole.small, 19),
    'இருபது': _NumLex(_NumRole.tens, 20),
    'இருபத்தி': _NumLex(_NumRole.tens, 20),
    'இருபத்து': _NumLex(_NumRole.tens, 20),
    'முப்பது': _NumLex(_NumRole.tens, 30),
    'முப்பத்தி': _NumLex(_NumRole.tens, 30),
    'முப்பத்து': _NumLex(_NumRole.tens, 30),
    'நாற்பது': _NumLex(_NumRole.tens, 40),
    'நாற்பத்தி': _NumLex(_NumRole.tens, 40),
    'நாற்பத்து': _NumLex(_NumRole.tens, 40),
    'ஐம்பது': _NumLex(_NumRole.tens, 50),
    'ஐம்பத்தி': _NumLex(_NumRole.tens, 50),
    'ஐம்பத்து': _NumLex(_NumRole.tens, 50),
    'அறுபது': _NumLex(_NumRole.tens, 60),
    'அறுபத்தி': _NumLex(_NumRole.tens, 60),
    'அறுபத்து': _NumLex(_NumRole.tens, 60),
    'எழுபது': _NumLex(_NumRole.tens, 70),
    'எழுபத்தி': _NumLex(_NumRole.tens, 70),
    'எழுபத்து': _NumLex(_NumRole.tens, 70),
    'எண்பது': _NumLex(_NumRole.tens, 80),
    'எண்பத்தி': _NumLex(_NumRole.tens, 80),
    'எண்பத்து': _NumLex(_NumRole.tens, 80),
    'தொண்ணூறு': _NumLex(_NumRole.tens, 90),
    'தொண்ணூற்றி': _NumLex(_NumRole.tens, 90),
    'தொண்ணூற்று': _NumLex(_NumRole.tens, 90),
    'நூறு': _NumLex(_NumRole.hundred, 100),
    'நூற்று': _NumLex(_NumRole.hundred, 100),
    'நூத்தி': _NumLex(_NumRole.hundred, 100),
    'இருநூறு': _NumLex(_NumRole.hundredExact, 200),
    'இருநூற்று': _NumLex(_NumRole.hundredExact, 200),
    'முந்நூறு': _NumLex(_NumRole.hundredExact, 300),
    'முந்நூற்று': _NumLex(_NumRole.hundredExact, 300),
    'நானூறு': _NumLex(_NumRole.hundredExact, 400),
    'நானூற்று': _NumLex(_NumRole.hundredExact, 400),
    'ஐந்நூறு': _NumLex(_NumRole.hundredExact, 500),
    'ஐநூறு': _NumLex(_NumRole.hundredExact, 500),
    'ஐந்நூற்று': _NumLex(_NumRole.hundredExact, 500),
    'அறுநூறு': _NumLex(_NumRole.hundredExact, 600),
    'அறுநூற்று': _NumLex(_NumRole.hundredExact, 600),
    'எழுநூறு': _NumLex(_NumRole.hundredExact, 700),
    'எழுநூற்று': _NumLex(_NumRole.hundredExact, 700),
    'எண்ணூறு': _NumLex(_NumRole.hundredExact, 800),
    'எண்ணூற்று': _NumLex(_NumRole.hundredExact, 800),
    'தொள்ளாயிரம்': _NumLex(_NumRole.hundredExact, 900),
    'தொள்ளாயிரத்து': _NumLex(_NumRole.hundredExact, 900),
    'ஆயிரம்': _NumLex(_NumRole.scale, 1000),
    'ஆயிரத்து': _NumLex(_NumRole.scale, 1000),
    'ஆயிரத்தி': _NumLex(_NumRole.scale, 1000),
    'லட்சம்': _NumLex(_NumRole.scale, 100000),
    'இலட்சம்': _NumLex(_NumRole.scale, 100000),
    'கோடி': _NumLex(_NumRole.scale, 10000000),

    // -------------------------------------------------------------------------
    // KANNADA (ಕನ್ನಡ)
    // -------------------------------------------------------------------------
    'ಸೊನ್ನೆ': _NumLex(_NumRole.digit, 0),
    'ಒಂದು': _NumLex(_NumRole.digit, 1),
    'ಎರಡು': _NumLex(_NumRole.digit, 2),
    'ಮೂರು': _NumLex(_NumRole.digit, 3),
    'ನಾಲ್ಕು': _NumLex(_NumRole.digit, 4),
    'ಐದು': _NumLex(_NumRole.digit, 5),
    'ಆರು': _NumLex(_NumRole.digit, 6),
    'ಏಳು': _NumLex(_NumRole.digit, 7),
    'ಎಂಟು': _NumLex(_NumRole.digit, 8),
    'ಒಂಬತ್ತು': _NumLex(_NumRole.digit, 9),
    'ಹತ್ತು': _NumLex(_NumRole.small, 10),
    'ಹನ್ನೊಂದು': _NumLex(_NumRole.small, 11),
    'ಹನ್ನೆರಡು': _NumLex(_NumRole.small, 12),
    'ಹದಿಮೂರು': _NumLex(_NumRole.small, 13),
    'ಹದಿನಾಲ್ಕು': _NumLex(_NumRole.small, 14),
    'ಹದಿನೈದು': _NumLex(_NumRole.small, 15),
    'ಹದಿನಾರು': _NumLex(_NumRole.small, 16),
    'ಹದಿನೇಳು': _NumLex(_NumRole.small, 17),
    'ಹದಿನೆಂಟು': _NumLex(_NumRole.small, 18),
    'ಹತ್ತೊಂಬತ್ತು': _NumLex(_NumRole.small, 19),
    'ಇಪ್ಪತ್ತು': _NumLex(_NumRole.tens, 20),
    'ಮೂವತ್ತು': _NumLex(_NumRole.tens, 30),
    'ನಲವತ್ತು': _NumLex(_NumRole.tens, 40),
    'ಐವತ್ತು': _NumLex(_NumRole.tens, 50),
    'ಅರವತ್ತು': _NumLex(_NumRole.tens, 60),
    'ಎಪ್ಪತ್ತು': _NumLex(_NumRole.tens, 70),
    'ಎಂಬತ್ತು': _NumLex(_NumRole.tens, 80),
    'ತೊಂಬತ್ತು': _NumLex(_NumRole.tens, 90),
    'ನೂರು': _NumLex(_NumRole.hundred, 100),
    'ನೂರಾ': _NumLex(_NumRole.hundred, 100),
    'ಇನ್ನೂರು': _NumLex(_NumRole.hundredExact, 200),
    'ಇನ್ನೂರ': _NumLex(_NumRole.hundredExact, 200),
    'ಮುನ್ನೂರು': _NumLex(_NumRole.hundredExact, 300),
    'ಮುನ್ನೂರ': _NumLex(_NumRole.hundredExact, 300),
    'ನಾಲ್ಕುನೂರು': _NumLex(_NumRole.hundredExact, 400),
    'ನಾಲ್ಕನೂರ': _NumLex(_NumRole.hundredExact, 400),
    'ಐನೂರು': _NumLex(_NumRole.hundredExact, 500),
    'ಐನೂರ': _NumLex(_NumRole.hundredExact, 500),
    'ಆರುನೂರು': _NumLex(_NumRole.hundredExact, 600),
    'ಆರನೂರ': _NumLex(_NumRole.hundredExact, 600),
    'ಏಳುನೂರು': _NumLex(_NumRole.hundredExact, 700),
    'ಏಳನೂರ': _NumLex(_NumRole.hundredExact, 700),
    'ಎಂಟುನೂರು': _NumLex(_NumRole.hundredExact, 800),
    'ಎಂಟನೂರ': _NumLex(_NumRole.hundredExact, 800),
    'ಒಂಬೈನೂರು': _NumLex(_NumRole.hundredExact, 900),
    'ಒಂಬೈನೂರ': _NumLex(_NumRole.hundredExact, 900),
    'ಸಾವಿರ': _NumLex(_NumRole.scale, 1000),
    'ಸಾವಿರದ': _NumLex(_NumRole.scale, 1000),
    'ಲಕ್ಷ': _NumLex(_NumRole.scale, 100000),
    'ಕೋಟಿ': _NumLex(_NumRole.scale, 10000000),

    // -------------------------------------------------------------------------
    // MALAYALAM (മലയാളം)
    // -------------------------------------------------------------------------
    'പൂജ്യം': _NumLex(_NumRole.digit, 0),
    'ഒന്ന്': _NumLex(_NumRole.digit, 1),
    'രണ്ട്': _NumLex(_NumRole.digit, 2),
    'മൂന്ന്': _NumLex(_NumRole.digit, 3),
    'നാല്': _NumLex(_NumRole.digit, 4),
    'അഞ്ച്': _NumLex(_NumRole.digit, 5),
    'ആറ്': _NumLex(_NumRole.digit, 6),
    'ഏഴ്': _NumLex(_NumRole.digit, 7),
    'എട്ട്': _NumLex(_NumRole.digit, 8),
    'ഒൻപത്': _NumLex(_NumRole.digit, 9),
    'ഒമ്പത്': _NumLex(_NumRole.digit, 9),
    'പത്ത്': _NumLex(_NumRole.small, 10),
    'പതിനൊന്ന്': _NumLex(_NumRole.small, 11),
    'പന്ത്രണ്ട്': _NumLex(_NumRole.small, 12),
    'പതിമൂന്ന്': _NumLex(_NumRole.small, 13),
    'പതിനാല്': _NumLex(_NumRole.small, 14),
    'പതിനഞ്ച്': _NumLex(_NumRole.small, 15),
    'പതിനാറ്': _NumLex(_NumRole.small, 16),
    'പതിനേഴ്': _NumLex(_NumRole.small, 17),
    'പതിനെട്ട്': _NumLex(_NumRole.small, 18),
    'പത്തൊൻപത്': _NumLex(_NumRole.small, 19),
    'പത്തൊമ്പത്': _NumLex(_NumRole.small, 19),
    'ഇരുപത്': _NumLex(_NumRole.tens, 20),
    'മുപ്പത്': _NumLex(_NumRole.tens, 30),
    'നാല്പത്': _NumLex(_NumRole.tens, 40),
    'അമ്പത്': _NumLex(_NumRole.tens, 50),
    'അൻപത്': _NumLex(_NumRole.tens, 50),
    'അറുപത്': _NumLex(_NumRole.tens, 60),
    'എഴുപത്': _NumLex(_NumRole.tens, 70),
    'എൺപത്': _NumLex(_NumRole.tens, 80),
    'തൊണ്ണൂറ്': _NumLex(_NumRole.tens, 90),
    'നൂറ്': _NumLex(_NumRole.hundred, 100),
    'നൂറ്റി': _NumLex(_NumRole.hundred, 100),
    'ഇരുന്നൂറ്': _NumLex(_NumRole.hundredExact, 200),
    'ഇരുന്നൂറ്റി': _NumLex(_NumRole.hundredExact, 200),
    'മുന്നൂറ്': _NumLex(_NumRole.hundredExact, 300),
    'മുന്നൂറ്റി': _NumLex(_NumRole.hundredExact, 300),
    'നാനൂറ്': _NumLex(_NumRole.hundredExact, 400),
    'നാനൂറ്റി': _NumLex(_NumRole.hundredExact, 400),
    'അഞ്ഞൂറ്': _NumLex(_NumRole.hundredExact, 500),
    'അഞ്ഞൂറ്റി': _NumLex(_NumRole.hundredExact, 500),
    'അറുന്നൂറ്': _NumLex(_NumRole.hundredExact, 600),
    'അറുന്നൂറ്റി': _NumLex(_NumRole.hundredExact, 600),
    'എഴുന്നൂറ്': _NumLex(_NumRole.hundredExact, 700),
    'എഴുന്നൂറ്റി': _NumLex(_NumRole.hundredExact, 700),
    'എണ്ണൂറ്': _NumLex(_NumRole.hundredExact, 800),
    'എണ്ണൂറ്റി': _NumLex(_NumRole.hundredExact, 800),
    'തൊള്ളായിരം': _NumLex(_NumRole.hundredExact, 900),
    'തൊള്ളായിരത്തി': _NumLex(_NumRole.hundredExact, 900),
    'ആയിരം': _NumLex(_NumRole.scale, 1000),
    'ആയിരത്തി': _NumLex(_NumRole.scale, 1000),
    'ലക്ഷം': _NumLex(_NumRole.scale, 100000),
    'കോടി': _NumLex(_NumRole.scale, 10000000),

    // -------------------------------------------------------------------------
    // BENGALI (বাংলা)
    // -------------------------------------------------------------------------
    'শূন্য': _NumLex(_NumRole.digit, 0),
    'এক': _NumLex(_NumRole.digit, 1),
    'দুই': _NumLex(_NumRole.digit, 2),
    'তিন': _NumLex(_NumRole.digit, 3),
    'চার': _NumLex(_NumRole.digit, 4),
    'পাঁচ': _NumLex(_NumRole.digit, 5),
    'ছয়': _NumLex(_NumRole.digit, 6),
    'ছয়': _NumLex(_NumRole.digit, 6),
    'সাত': _NumLex(_NumRole.digit, 7),
    'আট': _NumLex(_NumRole.digit, 8),
    'নয়': _NumLex(_NumRole.digit, 9),
    'নয়': _NumLex(_NumRole.digit, 9),
    'দশ': _NumLex(_NumRole.small, 10),
    'এগারো': _NumLex(_NumRole.small, 11),
    'বারো': _NumLex(_NumRole.small, 12),
    'তেরো': _NumLex(_NumRole.small, 13),
    'চৌদ্দ': _NumLex(_NumRole.small, 14),
    'পনেরো': _NumLex(_NumRole.small, 15),
    'ষোলো': _NumLex(_NumRole.small, 16),
    'সতেরো': _NumLex(_NumRole.small, 17),
    'আঠারো': _NumLex(_NumRole.small, 18),
    'উনিশ': _NumLex(_NumRole.small, 19),
    'বিশ': _NumLex(_NumRole.tens, 20),
    'কুড়ি': _NumLex(_NumRole.tens, 20),
    'পঁচিশ': _NumLex(_NumRole.exactCompound, 25),
    'ত্রিশ': _NumLex(_NumRole.tens, 30),
    'চল্লিশ': _NumLex(_NumRole.tens, 40),
    'পঞ্চাশ': _NumLex(_NumRole.tens, 50),
    'ষাট': _NumLex(_NumRole.tens, 60),
    'সত্তর': _NumLex(_NumRole.tens, 70),
    'আশি': _NumLex(_NumRole.tens, 80),
    'নব্বই': _NumLex(_NumRole.tens, 90),
    'শো': _NumLex(_NumRole.hundred, 100),
    'একশ': _NumLex(_NumRole.hundred, 100),
    'হাজার': _NumLex(_NumRole.scale, 1000),
    'লাখ': _NumLex(_NumRole.scale, 100000),
    'লক্ষ': _NumLex(_NumRole.scale, 100000),
    'কোটি': _NumLex(_NumRole.scale, 10000000),

    // -------------------------------------------------------------------------
    // GUJARATI (ગુજરાતી)
    // -------------------------------------------------------------------------
    'શૂન્ય': _NumLex(_NumRole.digit, 0),
    'એક': _NumLex(_NumRole.digit, 1),
    'બે': _NumLex(_NumRole.digit, 2),
    'ત્રણ': _NumLex(_NumRole.digit, 3),
    'ચાર': _NumLex(_NumRole.digit, 4),
    'પાંચ': _NumLex(_NumRole.digit, 5),
    'છ': _NumLex(_NumRole.digit, 6),
    'સાત': _NumLex(_NumRole.digit, 7),
    'આઠ': _NumLex(_NumRole.digit, 8),
    'નવ': _NumLex(_NumRole.digit, 9),
    'દસ': _NumLex(_NumRole.small, 10),
    'અગિયાર': _NumLex(_NumRole.small, 11),
    'બાર': _NumLex(_NumRole.small, 12),
    'પંદર': _NumLex(_NumRole.small, 15),
    'વીસ': _NumLex(_NumRole.tens, 20),
    'પચીસ': _NumLex(_NumRole.exactCompound, 25),
    'ત્રીસ': _NumLex(_NumRole.tens, 30),
    'ચાલીસ': _NumLex(_NumRole.tens, 40),
    'પચાસ': _NumLex(_NumRole.tens, 50),
    'સાઠ': _NumLex(_NumRole.tens, 60),
    'સિત્તેર': _NumLex(_NumRole.tens, 70),
    'એંસી': _NumLex(_NumRole.tens, 80),
    'નેવું': _NumLex(_NumRole.tens, 90),
    'સો': _NumLex(_NumRole.hundred, 100),
    'હજાર': _NumLex(_NumRole.scale, 1000),
    'લાખ': _NumLex(_NumRole.scale, 100000),
    'કરોડ': _NumLex(_NumRole.scale, 10000000),

    // -------------------------------------------------------------------------
    // SPANISH / PORTUGUESE / ITALIAN
    // -------------------------------------------------------------------------
    'cero': _NumLex(_NumRole.digit, 0),
    'uno': _NumLex(_NumRole.digit, 1),
    'dos': _NumLex(_NumRole.digit, 2),
    'tres': _NumLex(_NumRole.digit, 3),
    'cuatro': _NumLex(_NumRole.digit, 4),
    'cinco': _NumLex(_NumRole.digit, 5),
    'seis': _NumLex(_NumRole.digit, 6),
    'siete': _NumLex(_NumRole.digit, 7),
    'ocho': _NumLex(_NumRole.digit, 8),
    'nueve': _NumLex(_NumRole.digit, 9),
    'diez': _NumLex(_NumRole.small, 10),
    'doce': _NumLex(_NumRole.small, 12),
    'trece': _NumLex(_NumRole.small, 13),
    'catorce': _NumLex(_NumRole.small, 14),
    'quince': _NumLex(_NumRole.small, 15),
    'dieciséis': _NumLex(_NumRole.small, 16),
    'diecisiete': _NumLex(_NumRole.small, 17),
    'dieciocho': _NumLex(_NumRole.small, 18),
    'diecinueve': _NumLex(_NumRole.small, 19),
    'veinte': _NumLex(_NumRole.tens, 20),
    'veintiuno': _NumLex(_NumRole.exactCompound, 21),
    'veintidós': _NumLex(_NumRole.exactCompound, 22),
    'veintitrés': _NumLex(_NumRole.exactCompound, 23),
    'veinticuatro': _NumLex(_NumRole.exactCompound, 24),
    'veinticinco': _NumLex(_NumRole.exactCompound, 25),
    'veintiséis': _NumLex(_NumRole.exactCompound, 26),
    'veintisiete': _NumLex(_NumRole.exactCompound, 27),
    'veintiocho': _NumLex(_NumRole.exactCompound, 28),
    'veintinueve': _NumLex(_NumRole.exactCompound, 29),
    'treinta': _NumLex(_NumRole.tens, 30),
    'cuarenta': _NumLex(_NumRole.tens, 40),
    'cincuenta': _NumLex(_NumRole.tens, 50),
    'sesenta': _NumLex(_NumRole.tens, 60),
    'setenta': _NumLex(_NumRole.tens, 70),
    'ochenta': _NumLex(_NumRole.tens, 80),
    'noventa': _NumLex(_NumRole.tens, 90),
    'cien': _NumLex(_NumRole.hundred, 100),
    'ciento': _NumLex(_NumRole.hundred, 100),
    'doscientos': _NumLex(_NumRole.hundredExact, 200),
    'trescientos': _NumLex(_NumRole.hundredExact, 300),
    'cuatrocientos': _NumLex(_NumRole.hundredExact, 400),
    'quinientos': _NumLex(_NumRole.hundredExact, 500),
    'seiscientos': _NumLex(_NumRole.hundredExact, 600),
    'setecientos': _NumLex(_NumRole.hundredExact, 700),
    'ochocientos': _NumLex(_NumRole.hundredExact, 800),
    'novecientos': _NumLex(_NumRole.hundredExact, 900),
    'mil': _NumLex(_NumRole.scale, 1000),
    'millón': _NumLex(_NumRole.scale, 1000000),
    'millones': _NumLex(_NumRole.scale, 1000000),
    'dois': _NumLex(_NumRole.digit, 2),
    'três': _NumLex(_NumRole.digit, 3),
    'quatro': _NumLex(_NumRole.digit, 4),
    'sete': _NumLex(_NumRole.digit, 7),
    'oito': _NumLex(_NumRole.digit, 8),
    'dez': _NumLex(_NumRole.small, 10),
    'vinte': _NumLex(_NumRole.tens, 20),
    'trinta': _NumLex(_NumRole.tens, 30),
    'quarenta': _NumLex(_NumRole.tens, 40),
    'cinquenta': _NumLex(_NumRole.tens, 50),
    'sessenta': _NumLex(_NumRole.tens, 60),
    'cem': _NumLex(_NumRole.hundred, 100),
    'duzentos': _NumLex(_NumRole.hundredExact, 200),
    'trezentos': _NumLex(_NumRole.hundredExact, 300),
    'quatrocentos': _NumLex(_NumRole.hundredExact, 400),
    'milhão': _NumLex(_NumRole.scale, 1000000),
    'tre': _NumLex(_NumRole.digit, 3),
    'quattro': _NumLex(_NumRole.digit, 4),
    'cinque': _NumLex(_NumRole.digit, 5),
    'sette': _NumLex(_NumRole.digit, 7),
    'otto': _NumLex(_NumRole.digit, 8),
    'nove': _NumLex(_NumRole.digit, 9),
    'dieci': _NumLex(_NumRole.small, 10),
    'venti': _NumLex(_NumRole.tens, 20),
    'trenta': _NumLex(_NumRole.tens, 30),
    'quaranta': _NumLex(_NumRole.tens, 40),
    'cinquanta': _NumLex(_NumRole.tens, 50),
    'cento': _NumLex(_NumRole.hundred, 100),
    'mille': _NumLex(_NumRole.scale, 1000),
    'mila': _NumLex(_NumRole.scale, 1000),

    // -------------------------------------------------------------------------
    // FRENCH (fr)
    // -------------------------------------------------------------------------
    'zéro': _NumLex(_NumRole.digit, 0),
    'deux': _NumLex(_NumRole.digit, 2),
    'trois': _NumLex(_NumRole.digit, 3),
    'quatre': _NumLex(_NumRole.digit, 4),
    'cinq': _NumLex(_NumRole.digit, 5),
    'sept': _NumLex(_NumRole.digit, 7),
    'huit': _NumLex(_NumRole.digit, 8),
    'neuf': _NumLex(_NumRole.digit, 9),
    'dix': _NumLex(_NumRole.small, 10),
    'onze': _NumLex(_NumRole.small, 11),
    'douze': _NumLex(_NumRole.small, 12),
    'treize': _NumLex(_NumRole.small, 13),
    'quatorze': _NumLex(_NumRole.small, 14),
    'quinze': _NumLex(_NumRole.small, 15),
    'seize': _NumLex(_NumRole.small, 16),
    'vingt': _NumLex(_NumRole.mult20, 20),
    'vingts': _NumLex(_NumRole.mult20, 20),
    'trente': _NumLex(_NumRole.tens, 30),
    'quarante': _NumLex(_NumRole.tens, 40),
    'cinquante': _NumLex(_NumRole.tens, 50),
    'soixante': _NumLex(_NumRole.soixante, 60),
    'milliard': _NumLex(_NumRole.scale, 1000000000),

    // -------------------------------------------------------------------------
    // GERMAN (de)
    // -------------------------------------------------------------------------
    'null': _NumLex(_NumRole.digit, 0),
    'eins': _NumLex(_NumRole.digit, 1),
    'zwei': _NumLex(_NumRole.digit, 2),
    'drei': _NumLex(_NumRole.digit, 3),
    'vier': _NumLex(_NumRole.digit, 4),
    'fünf': _NumLex(_NumRole.digit, 5),
    'sechs': _NumLex(_NumRole.digit, 6),
    'sieben': _NumLex(_NumRole.digit, 7),
    'acht': _NumLex(_NumRole.digit, 8),
    'neun': _NumLex(_NumRole.digit, 9),
    'zehn': _NumLex(_NumRole.small, 10),
    'elf': _NumLex(_NumRole.small, 11),
    'zwölf': _NumLex(_NumRole.small, 12),
    'dreizehn': _NumLex(_NumRole.small, 13),
    'vierzehn': _NumLex(_NumRole.small, 14),
    'fünfzehn': _NumLex(_NumRole.small, 15),
    'sechzehn': _NumLex(_NumRole.small, 16),
    'siebzehn': _NumLex(_NumRole.small, 17),
    'achtzehn': _NumLex(_NumRole.small, 18),
    'neunzehn': _NumLex(_NumRole.small, 19),
    'zwanzig': _NumLex(_NumRole.tens, 20),
    'dreißig': _NumLex(_NumRole.tens, 30),
    'dreissig': _NumLex(_NumRole.tens, 30),
    'vierzig': _NumLex(_NumRole.tens, 40),
    'fünfzig': _NumLex(_NumRole.tens, 50),
    'sechzig': _NumLex(_NumRole.tens, 60),
    'siebzig': _NumLex(_NumRole.tens, 70),
    'achtzig': _NumLex(_NumRole.tens, 80),
    'neunzig': _NumLex(_NumRole.tens, 90),
    'hundert': _NumLex(_NumRole.hundred, 100),
    'tausend': _NumLex(_NumRole.scale, 1000),
    'millionen': _NumLex(_NumRole.scale, 1000000),

    // -------------------------------------------------------------------------
    // RUSSIAN (ru)
    // -------------------------------------------------------------------------
    'ноль': _NumLex(_NumRole.digit, 0),
    'нуль': _NumLex(_NumRole.digit, 0),
    'один': _NumLex(_NumRole.digit, 1),
    'одна': _NumLex(_NumRole.digit, 1),
    'два': _NumLex(_NumRole.digit, 2),
    'две': _NumLex(_NumRole.digit, 2),
    'три': _NumLex(_NumRole.digit, 3),
    'четыре': _NumLex(_NumRole.digit, 4),
    'пять': _NumLex(_NumRole.digit, 5),
    'шесть': _NumLex(_NumRole.digit, 6),
    'семь': _NumLex(_NumRole.digit, 7),
    'восемь': _NumLex(_NumRole.digit, 8),
    'девять': _NumLex(_NumRole.digit, 9),
    'десять': _NumLex(_NumRole.small, 10),
    'одиннадцать': _NumLex(_NumRole.small, 11),
    'двенадцать': _NumLex(_NumRole.small, 12),
    'пятнадцать': _NumLex(_NumRole.small, 15),
    'двадцать': _NumLex(_NumRole.tens, 20),
    'тридцать': _NumLex(_NumRole.tens, 30),
    'сорок': _NumLex(_NumRole.tens, 40),
    'пятьдесят': _NumLex(_NumRole.tens, 50),
    'шестьдесят': _NumLex(_NumRole.tens, 60),
    'семьдесят': _NumLex(_NumRole.tens, 70),
    'восемьдесят': _NumLex(_NumRole.tens, 80),
    'девяносто': _NumLex(_NumRole.tens, 90),
    'сто': _NumLex(_NumRole.hundredExact, 100),
    'двести': _NumLex(_NumRole.hundredExact, 200),
    'триста': _NumLex(_NumRole.hundredExact, 300),
    'четыреста': _NumLex(_NumRole.hundredExact, 400),
    'пятьсот': _NumLex(_NumRole.hundredExact, 500),
    'тысяча': _NumLex(_NumRole.scale, 1000),
    'тысячи': _NumLex(_NumRole.scale, 1000),
    'тысяч': _NumLex(_NumRole.scale, 1000),
    'миллион': _NumLex(_NumRole.scale, 1000000),

    // -------------------------------------------------------------------------
    // ARABIC (ar)
    // -------------------------------------------------------------------------
    'صفر': _NumLex(_NumRole.digit, 0),
    'واحد': _NumLex(_NumRole.digit, 1),
    'واحدة': _NumLex(_NumRole.digit, 1),
    'اثنان': _NumLex(_NumRole.digit, 2),
    'اتنين': _NumLex(_NumRole.digit, 2),
    'اثنين': _NumLex(_NumRole.digit, 2),
    'ثلاثة': _NumLex(_NumRole.digit, 3),
    'تلاتة': _NumLex(_NumRole.digit, 3),
    'أربعة': _NumLex(_NumRole.digit, 4),
    'اربعة': _NumLex(_NumRole.digit, 4),
    'خمسة': _NumLex(_NumRole.digit, 5),
    'ستة': _NumLex(_NumRole.digit, 6),
    'سبعة': _NumLex(_NumRole.digit, 7),
    'ثمانية': _NumLex(_NumRole.digit, 8),
    'تمانية': _NumLex(_NumRole.digit, 8),
    'تسعة': _NumLex(_NumRole.digit, 9),
    'عشرة': _NumLex(_NumRole.small, 10),
    'عشرون': _NumLex(_NumRole.tens, 20),
    'عشرين': _NumLex(_NumRole.tens, 20),
    'ثلاثون': _NumLex(_NumRole.tens, 30),
    'ثلاثين': _NumLex(_NumRole.tens, 30),
    'أربعون': _NumLex(_NumRole.tens, 40),
    'اربعين': _NumLex(_NumRole.tens, 40),
    'خمسون': _NumLex(_NumRole.tens, 50),
    'خمسين': _NumLex(_NumRole.tens, 50),
    'ستون': _NumLex(_NumRole.tens, 60),
    'ستين': _NumLex(_NumRole.tens, 60),
    'سبعون': _NumLex(_NumRole.tens, 70),
    'سبعين': _NumLex(_NumRole.tens, 70),
    'ثمانون': _NumLex(_NumRole.tens, 80),
    'ثمانين': _NumLex(_NumRole.tens, 80),
    'تسعون': _NumLex(_NumRole.tens, 90),
    'تسعين': _NumLex(_NumRole.tens, 90),
    'مائة': _NumLex(_NumRole.hundred, 100),
    'مئة': _NumLex(_NumRole.hundred, 100),
    'مية': _NumLex(_NumRole.hundred, 100),
    'مئتان': _NumLex(_NumRole.hundredExact, 200),
    'ألف': _NumLex(_NumRole.scale, 1000),
    'الف': _NumLex(_NumRole.scale, 1000),
    'آلاف': _NumLex(_NumRole.scale, 1000),
    'مليون': _NumLex(_NumRole.scale, 1000000),
  };
}
