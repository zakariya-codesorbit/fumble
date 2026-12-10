import 'package:fumble/utils/ai_prompt_validator.dart';
import 'package:fumble/utils/constant.dart';

/// Deterministic Wait 2 “Make Your Own” story checks.
///
/// Validates that one natural-language prompt covers:
/// 1. where (location / setting)
/// 2. who (people / subjects)
/// 3. what (activity / interaction)
///
/// Kept separate from UI widgets for unit testing. Not an AI/API call.
abstract final class Wait2StoryPromptValidator {
  Wait2StoryPromptValidator._();

  static Wait2StoryPromptResult validate(String? raw) {
    final text = raw?.trim() ?? '';
    final wordCount = _wordCount(text);

    if (text.isEmpty || wordCount == 0) {
      return const Wait2StoryPromptResult(
        whereDone: false,
        whoDone: false,
        whatDone: false,
        wordCount: 0,
        gibberish: false,
      );
    }

    final gibberish = AiPromptValidator.validate(text) == AiPromptIssue.meaningless;
    if (gibberish) {
      return Wait2StoryPromptResult(
        whereDone: false,
        whoDone: false,
        whatDone: false,
        wordCount: wordCount,
        gibberish: true,
      );
    }

    final normalized = _normalize(text);
    return Wait2StoryPromptResult(
      whereDone: _hasWhere(normalized),
      whoDone: _hasWho(normalized),
      whatDone: _hasWhat(normalized),
      wordCount: wordCount,
      gibberish: false,
    );
  }

  static int _wordCount(String value) {
    return value
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .length;
  }

  /// Lowercase, collapse spaces, strip most punctuation (keep apostrophes).
  static String _normalize(String text) {
    return text
        .toLowerCase()
        .replaceAll(RegExp(r"[^\w\s']+"), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static bool _hasWordBoundary(String haystack, String needle) {
    return RegExp('\\b${RegExp.escape(needle)}\\b').hasMatch(haystack);
  }

  static bool _hasAnyWord(String text, Iterable<String> words) {
    for (final w in words) {
      if (_hasWordBoundary(text, w)) return true;
    }
    return false;
  }

  // —— Where ————————————————————————————————————————————————————————————————

  static const _locativePreps = <String>[
    'at',
    'in',
    'inside',
    'outside',
    'on',
    'near',
    'beside',
    'by',
    'under',
    'over',
    'across',
    'through',
    'along',
    'around',
    'within',
    'from',
    'onto',
    'into',
  ];

  static const _placeNouns = <String>[
    'beach',
    'shore',
    'coast',
    'ocean',
    'sea',
    'lake',
    'river',
    'waterfall',
    'cafe',
    'coffee',
    'shop',
    'restaurant',
    'diner',
    'bar',
    'club',
    'pub',
    'city',
    'street',
    'avenue',
    'road',
    'downtown',
    'market',
    'mall',
    'garden',
    'park',
    'forest',
    'mountain',
    'hill',
    'valley',
    'desert',
    'island',
    'hotel',
    'resort',
    'home',
    'house',
    'apartment',
    'kitchen',
    'bedroom',
    'rooftop',
    'balcony',
    'office',
    'studio',
    'airport',
    'station',
    'train',
    'bus',
    'museum',
    'gallery',
    'church',
    'temple',
    'mosque',
    'stadium',
    'arena',
    'school',
    'campus',
    'library',
    'hospital',
    'wedding',
    'reception',
    'ceremony',
    'party',
    'festival',
    'concert',
    'theater',
    'theatre',
    'cinema',
    'bridge',
    'plaza',
    'square',
    'harbor',
    'harbour',
    'pier',
    'boardwalk',
    'pool',
    'gym',
    'spa',
    'farm',
    'vineyard',
    'campground',
    'cabin',
    'cottage',
    'villa',
    'patio',
    'terrace',
    'courtyard',
    'alley',
    'neighborhood',
    'neighbourhood',
    'suburb',
    'village',
    'town',
    'countryside',
    'backyard',
    'yard',
    'porch',
    'lobby',
    'hallway',
    'classroom',
    'conference',
    'room',
    'hall',
    'italy',
    'paris',
    'london',
    'rome',
    'venice',
    'tokyo',
    'new york',
    'nyc',
    'miami',
    'dubai',
    'bali',
  ];

  static bool _hasWhere(String text) {
    // "at/in/on/inside … [optional determiner/adjectives] place"
    for (final prep in _locativePreps) {
      final pattern = RegExp(
        '\\b$prep\\s+(?:(?:a|an|the|my|our|his|her|their|this|that)\\s+)?'
        r'(?:(?:\w+\s+){0,3})?'
        '(?:${_placeNouns.map(RegExp.escape).join('|')})\\b',
      );
      if (pattern.hasMatch(text)) return true;
    }

    // Place noun near a locative preposition within a short window.
    final words = text.split(' ');
    for (var i = 0; i < words.length; i++) {
      final w = words[i].replaceAll("'", '');
      final isPlace = _placeNouns.any((p) => p == w || p.split(' ').last == w);
      if (!isPlace) continue;
      for (var j = (i - 3).clamp(0, words.length); j < i; j++) {
        if (_locativePreps.contains(words[j])) return true;
      }
    }

    // Multi-word places without relying on "new" alone.
    if (text.contains('new york') ||
        text.contains('coffee shop') ||
        text.contains('wedding reception')) {
      return _hasAnyWord(text, _locativePreps) ||
          RegExp(r'\b(at|in|inside|on|near)\b').hasMatch(text);
    }

    return false;
  }

  // —— Who —————————————————————————————————————————————————————————————————

  static const _peopleNouns = <String>[
    'i',
    "i'm",
    'im',
    'me',
    'myself',
    'we',
    "we're",
    'us',
    'our',
    'ours',
    'man',
    'woman',
    'men',
    'women',
    'guy',
    'guys',
    'girl',
    'girls',
    'boy',
    'boys',
    'lady',
    'ladies',
    'person',
    'people',
    'someone',
    'everybody',
    'everyone',
    'couple',
    'pair',
    'duo',
    'friend',
    'friends',
    'partner',
    'partners',
    'family',
    'families',
    'parent',
    'parents',
    'mother',
    'father',
    'mom',
    'dad',
    'brother',
    'sister',
    'son',
    'daughter',
    'child',
    'children',
    'kid',
    'kids',
    'baby',
    'husband',
    'wife',
    'boyfriend',
    'girlfriend',
    'fiancé',
    'fiance',
    'fiancée',
    'fiancee',
    'spouse',
    'stranger',
    'strangers',
    'crowd',
    'group',
    'team',
    'colleagues',
    'coworker',
    'coworkers',
    'dog',
    'dogs',
    'cat',
    'cats',
    'pet',
    'pets',
  ];

  static final _whoPhrases = <RegExp>[
    RegExp(r'\ba\s+couple\b'),
    RegExp(r'\btwo\s+friends\b'),
    RegExp(r'\bthree\s+friends\b'),
    RegExp(r'\ba\s+group\s+of\s+\w+\b'),
    RegExp(r'\ba\s+man\s+and\s+a\s+woman\b'),
    RegExp(r'\ba\s+woman\s+and\s+a\s+man\b'),
    RegExp(r'\ba\s+girl\s+with\s+(?:her|a|the)\s+\w+\b'),
    RegExp(r'\ba\s+boy\s+with\s+(?:his|a|the)\s+\w+\b'),
    RegExp(r'\bjust\s+me\b'),
    RegExp(r'\bme\s+and\s+\w+\b'),
    RegExp(r'\b\w+\s+and\s+i\b'),
    RegExp(r'\bmy\s+(?:friend|friends|partner|family|dog|cat|wife|husband)\b'),
    RegExp(r'\bour\s+(?:friend|friends|family|dog|cat)\b'),
  ];

  static bool _hasWho(String text) {
    for (final re in _whoPhrases) {
      if (re.hasMatch(text)) return true;
    }
    // Avoid matching "i" inside other words — word boundary handles it.
    if (_hasAnyWord(text, _peopleNouns)) return true;
    // Number + people noun: "two friends", "three people"
    if (RegExp(
      r'\b(?:two|three|four|five|six|several|many|few)\s+'
      r'(?:friends|people|guys|girls|kids|children|couples|strangers)\b',
    ).hasMatch(text)) {
      return true;
    }
    return false;
  }

  // —— What ————————————————————————————————————————————————————————————————

  static const _activityStems = <String>[
    'walk',
    'walking',
    'walks',
    'walked',
    'run',
    'running',
    'runs',
    'ran',
    'dance',
    'dancing',
    'dances',
    'danced',
    'laugh',
    'laughing',
    'laughs',
    'laughed',
    'smile',
    'smiling',
    'smiles',
    'smiled',
    'hug',
    'hugging',
    'hugs',
    'hugged',
    'kiss',
    'kissing',
    'kisses',
    'kissed',
    'talk',
    'talking',
    'talks',
    'talked',
    'chat',
    'chatting',
    'chats',
    'chatted',
    'eat',
    'eating',
    'eats',
    'ate',
    'drink',
    'drinking',
    'drinks',
    'drank',
    'dine',
    'dining',
    'dines',
    'dined',
    'enjoy',
    'enjoying',
    'enjoys',
    'enjoyed',
    'explore',
    'exploring',
    'explores',
    'explored',
    'sightsee',
    'sightseeing',
    'shop',
    'shopping',
    'shops',
    'shopped',
    'swim',
    'swimming',
    'swims',
    'swam',
    'play',
    'playing',
    'plays',
    'played',
    'sing',
    'singing',
    'sings',
    'sang',
    'cook',
    'cooking',
    'cooks',
    'cooked',
    'read',
    'reading',
    'reads',
    'travel',
    'traveling',
    'travelling',
    'travels',
    'traveled',
    'travelled',
    'drive',
    'driving',
    'drives',
    'drove',
    'ride',
    'riding',
    'rides',
    'rode',
    'hike',
    'hiking',
    'hikes',
    'hiked',
    'climb',
    'climbing',
    'climbs',
    'climbed',
    'surf',
    'surfing',
    'surfs',
    'surfed',
    'ski',
    'skiing',
    'skis',
    'skied',
    'skate',
    'skating',
    'skates',
    'skated',
    'celebrate',
    'celebrating',
    'celebrates',
    'celebrated',
    'party',
    'partying',
    'meet',
    'meeting',
    'meets',
    'met',
    'visit',
    'visiting',
    'visits',
    'visited',
    'watch',
    'watching',
    'watches',
    'watched',
    'listen',
    'listening',
    'listens',
    'listened',
    'hold',
    'holding',
    'holds',
    'held',
    'sit',
    'sitting',
    'sits',
    'sat',
    'stand',
    'standing',
    'stands',
    'stood',
    'pose',
    'posing',
    'poses',
    'posed',
    'take',
    'taking',
    'takes',
    'took',
    'have',
    'having',
    'has',
    'had',
    'share',
    'sharing',
    'shares',
    'shared',
    'relax',
    'relaxing',
    'relaxes',
    'relaxed',
    'chill',
    'chilling',
    'work',
    'working',
    'works',
    'worked',
    'study',
    'studying',
    'studies',
    'studied',
    'paint',
    'painting',
    'paints',
    'painted',
    'draw',
    'drawing',
    'draws',
    'drew',
    'photograph',
    'photographing',
    'photoshoot',
    'picnic',
    'picnicking',
    'brunch',
    'brunching',
    'dinner',
    'lunch',
    'breakfast',
    'coffee',
    'selfie',
    'selfies',
    'conversation',
    'date',
    'dating',
  ];

  /// Standing/sitting alone is too weak unless paired with interaction cues.
  static const _weakActivities = <String>{
    'stand',
    'standing',
    'stands',
    'stood',
    'sit',
    'sitting',
    'sits',
    'sat',
    'pose',
    'posing',
    'poses',
    'posed',
  };

  static const _interactionBoosts = <String>[
    'together',
    'each other',
    'one another',
    'with',
    'laughing',
    'talking',
    'hugging',
    'kissing',
    'holding',
    'dancing',
    'walking',
    'sharing',
    'romantic',
  ];

  static bool _hasWhat(String text) {
    final found = <String>[];
    for (final stem in _activityStems) {
      if (_hasWordBoundary(text, stem)) found.add(stem);
    }
    if (found.isEmpty) return false;

    final onlyWeak = found.every(_weakActivities.contains);
    if (onlyWeak) {
      return _interactionBoosts.any(
        (b) => b.contains(' ')
            ? text.contains(b)
            : _hasWordBoundary(text, b),
      );
    }

    // "having coffee/dinner", "taking a selfie", "enjoys a romantic dinner"
    if (RegExp(
      r'\b(?:having|have|has|had|enjoy|enjoys|enjoyed|enjoying)\s+'
      r'(?:a\s+|an\s+|the\s+)?'
      r'(?:coffee|tea|dinner|lunch|breakfast|brunch|picnic|date|conversation|chat)\b',
    ).hasMatch(text)) {
      return true;
    }
    if (RegExp(
      r'\b(?:taking|take|takes|took)\s+(?:a\s+|an\s+|the\s+)?(?:selfie|photo|picture|pictures|photos)\b',
    ).hasMatch(text)) {
      return true;
    }

    return true;
  }
}

class Wait2StoryPromptResult {
  const Wait2StoryPromptResult({
    required this.whereDone,
    required this.whoDone,
    required this.whatDone,
    required this.wordCount,
    required this.gibberish,
  });

  final bool whereDone;
  final bool whoDone;
  final bool whatDone;
  final int wordCount;
  final bool gibberish;

  bool get withinWordLimit =>
      wordCount > 0 && wordCount <= AppConstant.wait2MaxWords;

  bool get allChecksPassed => whereDone && whoDone && whatDone && !gibberish;

  bool get canGenerate => allChecksPassed && withinWordLimit;

  List<String> get missingHints {
    final hints = <String>[];
    if (!whereDone) hints.add(AppConstant.wait2MissingWhereHint);
    if (!whoDone) hints.add(AppConstant.wait2MissingWhoHint);
    if (!whatDone) hints.add(AppConstant.wait2MissingWhatHint);
    if (gibberish) hints.add(AppConstant.aiPromptNeedMeaningful);
    if (wordCount > AppConstant.wait2MaxWords) {
      hints.add(AppConstant.wait2PromptTooLong);
    }
    return hints;
  }
}
