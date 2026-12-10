/// Shared prompt / memory checks for all AI generation entry points.
///
/// Blocks empty, too-short, and gibberish input (keyboard mash, digit soup,
/// vowel-less letter runs) before credits are spent. Mirrors the Cloud
/// Function helper in `functions/src/aiPromptValidation.ts`.
abstract final class AiPromptValidator {
  AiPromptValidator._();

  static const minChars = 8;
  static const minLetters = 5;

  static final _letter = RegExp(r'[A-Za-z]');
  static final _vowel = RegExp(r'[aeiouy]', caseSensitive: false);
  static final _digit = RegExp(r'\d');
  static final _alphaNum = RegExp(r'[A-Za-z0-9]');
  static final _wordSplit = RegExp(r'[^A-Za-z0-9]+');
  static final _repeatChar = RegExp(r'(.)\1{3,}', caseSensitive: false);
  static final _keyboardRows = <String>[
    'qwertyuiop',
    'poiuytrewq',
    'asdfghjkl',
    'lkjhgfdsa',
    'zxcvbnm',
    'mnbvcxz',
    '1234567890',
    '0987654321',
  ];

  /// Returns null when [raw] is usable for AI generation.
  static AiPromptIssue? validate(String? raw, {int minChars = minChars}) {
    final text = raw?.trim() ?? '';
    if (text.length < minChars) return AiPromptIssue.tooShort;

    final letters = _letter.allMatches(text).length;
    if (letters < minLetters) return AiPromptIssue.meaningless;

    final alphaNums = _alphaNum.allMatches(text).length;
    if (alphaNums == 0) return AiPromptIssue.meaningless;

    final digits = _digit.allMatches(text).length;
    if (digits / alphaNums >= 0.35) return AiPromptIssue.meaningless;

    if (_repeatChar.hasMatch(text)) return AiPromptIssue.meaningless;

    final compact = text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (compact.length >= 6 && _isKeyboardWalk(compact)) {
      return AiPromptIssue.meaningless;
    }

    final tokens = text
        .split(_wordSplit)
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return AiPromptIssue.meaningless;

    var mashedTokens = 0;
    var letterTokens = 0;
    for (final token in tokens) {
      final letterCount = _letter.allMatches(token).length;
      if (letterCount < 3) continue;
      letterTokens++;
      if (_isMashedToken(token)) mashedTokens++;
    }

    if (letterTokens > 0 && mashedTokens / letterTokens >= 0.6) {
      return AiPromptIssue.meaningless;
    }

    // Single mashed blob with no spaces (e.g. 8jsiqwds8128dij1i2).
    if (!text.contains(RegExp(r'\s')) &&
        (_isMashedToken(compact) || digits > 0 && compact.length >= 10)) {
      return AiPromptIssue.meaningless;
    }

    final vowels = _vowel.allMatches(text).length;
    if (letters >= 8 && vowels / letters < 0.18) {
      return AiPromptIssue.meaningless;
    }

    return null;
  }

  static bool isValid(String? raw, {int minChars = minChars}) =>
      validate(raw, minChars: minChars) == null;

  static bool _isMashedToken(String token) {
    final lower = token.toLowerCase();
    final lettersOnly = lower.replaceAll(RegExp(r'[^a-z]'), '');
    if (lettersOnly.length < 4) return false;

    if (_isKeyboardWalk(lower) || _isKeyboardWalk(lettersOnly)) return true;

    final vowels = _vowel.allMatches(lettersOnly).length;
    final vowelRatio = vowels / lettersOnly.length;
    if (vowelRatio < 0.15) return true;

    // Long consonant clusters are typical of mash, not natural words.
    if (RegExp(r'[bcdfghjklmnpqrstvwxz]{5,}', caseSensitive: false)
        .hasMatch(lettersOnly)) {
      return true;
    }

    final unique = lettersOnly.split('').toSet().length;
    if (lettersOnly.length >= 8 && unique / lettersOnly.length < 0.35) {
      return true;
    }

    return false;
  }

  static bool _isKeyboardWalk(String value) {
    if (value.length < 4) return false;
    for (final row in _keyboardRows) {
      for (var i = 0; i <= value.length - 4; i++) {
        final slice = value.substring(i, i + 4);
        if (row.contains(slice)) return true;
      }
    }
    // High adjacency ratio on QWERTY neighbors.
    var adjacent = 0;
    var pairs = 0;
    for (var i = 0; i < value.length - 1; i++) {
      final a = value[i];
      final b = value[i + 1];
      if (!_letter.hasMatch(a) || !_letter.hasMatch(b)) continue;
      pairs++;
      if (_areAdjacentKeys(a, b)) adjacent++;
    }
    return pairs >= 3 && adjacent / pairs >= 0.7;
  }

  static bool _areAdjacentKeys(String a, String b) {
    const neighbors = <String, String>{
      'q': 'wa',
      'w': 'qeas',
      'e': 'wrds',
      'r': 'etdf',
      't': 'ryfg',
      'y': 'tugh',
      'u': 'yihj',
      'i': 'uokj',
      'o': 'iplk',
      'p': 'ol',
      'a': 'qwsz',
      's': 'awedxz',
      'd': 'serfcx',
      'f': 'drtgvc',
      'g': 'ftyhbv',
      'h': 'gyujnb',
      'j': 'huiknm',
      'k': 'jiolm',
      'l': 'kop',
      'z': 'asx',
      'x': 'zsdc',
      'c': 'xdfv',
      'v': 'cfgb',
      'b': 'vghn',
      'n': 'bhjm',
      'm': 'njk',
    };
    final n = neighbors[a.toLowerCase()];
    return n != null && n.contains(b.toLowerCase());
  }
}

enum AiPromptIssue { tooShort, meaningless }
