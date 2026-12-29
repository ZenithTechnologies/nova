import 'dart:math' as math;

import '../models/nova_options.dart';
import 'mouth_cue.dart';
import 'number_words.dart';

// Milliseconds at normal speed.
const _vowelMs = 130;
const _consonantMs = 80;
const _closedLipsMs = 140;
const _commaMs = 200;
const _sentenceMs = 400;
const _longestMergeMs = 240;

// Her lips need about this long to reach a shape, whatever the speed. Closing
// fully from a wide shape takes longest.
const _shortestMs = 70;
const _shortestClosedLipsMs = 120;

/// Splits [text] the way [MouthCue.wordIndex] counts words.
List<String> splitWords(String text) =>
    text.split(RegExp(r'\s+')).where((word) => word.isNotEmpty).toList();

/// Turns English [text] into mouth shapes, by sound.
///
/// Cues follow each other without gaps and end on [NovaMouth.rest]. The result
/// is empty when there is nothing to say. [speed] changes only the timing: the
/// same text always gives the same sequence of shapes.
List<MouthCue> textToMouthCues(String text, {double speed = 1}) {
  final cues = <MouthCue>[];
  var clock = 0;
  void add(NovaMouth mouth, int ms, int wordIndex, {int shortest = 0}) {
    final duration = math.max((ms / speed).round(), shortest);
    cues.add(
      MouthCue(
        mouth: mouth,
        start: Duration(milliseconds: clock),
        duration: Duration(milliseconds: duration),
        wordIndex: wordIndex,
      ),
    );
    clock += duration;
  }

  final words = splitWords(text);
  for (var i = 0; i < words.length; i++) {
    final sounds = [
      for (final word in _spokenWords(words[i])) ..._codesFor(word),
    ];
    for (final shape in _shapesFor(sounds)) {
      add(
        shape.mouth,
        shape.ms,
        i,
        shortest: shape.mouth == NovaMouth.mbp
            ? _shortestClosedLipsMs
            : _shortestMs,
      );
    }
    final pause = _pauseAfter(words[i]);
    if (pause > 0 && cues.isNotEmpty && cues.last.mouth != NovaMouth.rest) {
      add(NovaMouth.rest, pause, cues.last.wordIndex);
    }
  }
  if (cues.isNotEmpty && cues.last.mouth != NovaMouth.rest) {
    add(NovaMouth.rest, _sentenceMs, cues.last.wordIndex);
  }
  return cues;
}

int _pauseAfter(String word) {
  final ending = RegExp(r'[^\p{L}\p{N}]*$', unicode: true).stringMatch(word)!;
  if (ending.contains(RegExp('[.!?…]'))) return _sentenceMs;
  if (ending.contains(RegExp('[,;:–—]')) || word == '-') return _commaMs;
  return 0;
}

// ---------------------------------------------------------------------------
// Sounds. Each is one letter, so that a word is a short string:
//
//   m  lips closed       f  teeth on lip      l  tongue up
//   s  ee, consonant     w  oo, consonant     k  no shape of its own
//   a  ah    e  ee    o  oh    u  oo          (vowels)
// ---------------------------------------------------------------------------

const _mouths = {
  'm': NovaMouth.mbp,
  'f': NovaMouth.fv,
  'l': NovaMouth.l,
  's': NovaMouth.ee,
  'w': NovaMouth.oo,
  'a': NovaMouth.ah,
  'e': NovaMouth.ee,
  'o': NovaMouth.oh,
  'u': NovaMouth.oo,
};

bool _isVowel(String code) => 'aeou'.contains(code);

class _Shape {
  _Shape(this.mouth, this.ms);
  final NovaMouth mouth;
  int ms;

  void extend(int more) => ms = math.min(ms + more, _longestMergeMs);
}

/// Merges repeats, and gives the time of shapeless sounds to a vowel nearby.
List<_Shape> _shapesFor(List<String> codes) {
  final shapes = <_Shape>[];
  var waiting = 0;
  var afterVowel = false;
  for (var i = 0; i < codes.length; i++) {
    final code = codes[i];
    if (code == 'k') {
      final vowelAhead = codes.skip(i + 1).any(_isVowel);
      if (shapes.isNotEmpty && (afterVowel || !vowelAhead)) {
        shapes.last.extend(_consonantMs);
      } else {
        waiting = _consonantMs;
      }
      continue;
    }

    final mouth = _mouths[code]!;
    afterVowel = _isVowel(code);
    var ms = afterVowel
        ? _vowelMs
        : mouth == NovaMouth.mbp
        ? _closedLipsMs
        : _consonantMs;
    if (afterVowel) {
      ms += waiting;
      waiting = 0;
    }
    if (shapes.isNotEmpty && shapes.last.mouth == mouth) {
      shapes.last.extend(ms);
    } else {
      shapes.add(_Shape(mouth, ms));
    }
  }
  return shapes;
}

// ---------------------------------------------------------------------------
// Written text to spoken words
// ---------------------------------------------------------------------------

const _symbols = {
  '%': 'percent',
  '&': 'and',
  '@': 'at',
  '+': 'plus',
  '=': 'equals',
};
const _currencies = {r'$': 'dollars', '£': 'pounds', '€': 'euros'};
const _accents = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a', //
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'í': 'i', 'ì': 'i', 'î': 'i',
  'ï': 'i', 'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o', 'ú': 'u',
  'ù': 'u', 'û': 'u', 'ü': 'u', 'ñ': 'n', 'ç': 's', '’': "'", '‘': "'",
};

final _spokenPart = RegExp(
  r"([$£€]?)(\d[\d,]*(?:\.\d+)?(?:(?:st|nd|rd|th)\b)?)|[a-z]+(?:'[a-z]+)*|[%&@+=]",
  caseSensitive: false,
);

/// One written word can be several spoken ones: `$20`, `well-known`, `TV`.
Iterable<String> _spokenWords(String written) sync* {
  final plain = written.replaceAllMapped(
    RegExp('[^\\x00-\\x7F]'),
    (match) => _accents[match[0]!.toLowerCase()] ?? match[0]!,
  );
  for (final match in _spokenPart.allMatches(plain)) {
    final part = match[0]!;
    if (match[2] case final number?) {
      // A comma at the end is punctuation, not part of the number.
      yield* numberToWords(number.replaceFirst(RegExp(r',+$'), ''));
      if (_currencies[match[1]] case final currency?) yield currency;
    } else if (_symbols[part] case final symbol?) {
      yield symbol;
    } else if (part.length > 1 &&
        part == part.toUpperCase() &&
        !part.contains(RegExp("[AEIOUY']"))) {
      yield* part.toLowerCase().split('');
    } else {
      yield part.toLowerCase();
    }
  }
}

// ---------------------------------------------------------------------------
// Spoken words to sounds
// ---------------------------------------------------------------------------

/// What an ending after an apostrophe adds: it's, we're, I'll, I've, I'd, I'm.
const _contractions = {
  's': 's',
  're': 'w',
  'll': 'l',
  've': 'f',
  'd': 'l',
  'm': 'm',
  't': 'l',
};

List<String> _codesFor(String word) {
  final buffer = StringBuffer();
  final pieces = word.split("'");
  buffer.write(_soundsOf(pieces.first));
  for (final piece in pieces.skip(1)) {
    buffer.write(_contractions[piece] ?? _soundsOf(piece));
  }
  return buffer.toString().split('').where((code) => code.isNotEmpty).toList();
}

String _soundsOf(String word) {
  final known = _overrides[word];
  if (known != null) return known;
  if (word.length == 1) return _letterNames[word] ?? '';
  if (word.length > 3 && word.endsWith('s')) {
    final singular = _overrides[word.substring(0, word.length - 1)];
    if (singular != null) return '${singular}s';
  }

  final sounds = StringBuffer();
  var i = 0;
  while (i < word.length) {
    var length = 1;
    for (final (pattern, codes) in _rules) {
      final match = pattern.matchAsPrefix(word, i);
      if (match == null) continue;
      sounds.write(codes);
      length = math.max(match.end - i, 1);
      break;
    }
    i += length;
  }
  return sounds.toString();
}

const _letterNames = {
  'b': 'me', 'c': 'se', 'd': 'le', 'e': 'e', 'f': 'ef', 'g': 'we', //
  'h': 'aw', 'j': 'wa', 'k': 'ka', 'l': 'el', 'm': 'em', 'n': 'el',
  'o': 'o', 'p': 'me', 'q': 'ku', 'r': 'aw', 's': 'es', 't': 'le',
  'u': 'su', 'v': 'fe', 'w': 'lamlsu', 'x': 'eks', 'y': 'wae', 'z': 'se',
};

/// Common words that are not spelled the way they sound. Plurals and
/// contractions of these work too.
const _overrides = {
  'a': 'a', 'above': 'amaf', 'again': 'akel', 'allow': 'alau', //
  'answer': 'alsu', 'any': 'ele', 'are': 'aw', 'beautiful': 'msulefal',
  'because': 'mekas', 'been': 'mel', 'blood': 'mlal', 'busy': 'mese',
  'by': 'mae',
  'bye': 'mae',
  'cafe': 'kafae',
  'choir': 'kwaew',
  'colonel': 'kul',
  'could': 'kul', 'country': 'kalwe', 'couple': 'kaml', 'do': 'lu',
  'does': 'las', 'doesn': 'lasl', 'done': 'lal', 'double': 'laml',
  'enough': 'elaf', 'eye': 'ae', 'flood': 'flal', 'from': 'fwam',
  'front': 'fwal', 'group': 'kwum', 'heart': 'kawl', 'hi': 'kae',
  'honest': 'alesl', 'hour': 'auw', 'i': 'ae', 'island': 'aelal',
  'into': 'elu', 'laugh': 'laf', 'listen': 'lesal', 'lose': 'lus',
  'many': 'mele', 'money': 'male', 'month': 'mal', 'my': 'mae',
  'none': 'lal', 'nova': 'lofa', 'of': 'af', 'often': 'ofal',
  'once': 'wals', 'one': 'wal', 'our': 'auw', 'own': 'ol',
  'people': 'meml', 'put': 'mul', 'rough': 'waf', 'said': 'sel',
  'says': 'ses', 'shoe': 'wu', 'should': 'wul', 'shown': 'wol', 'son': 'sal',
  'soup': 'sum', 'study': 'sale', 'sugar': 'wuku', 'sure': 'wuw',
  'the': 'la', 'though': 'lo', 'through': 'lwu', 'to': 'lu',
  'today': 'lulae', 'together': 'lukelu', 'tomorrow': 'lumowo',
  'tonight': 'lulel', 'touch': 'law', 'tough': 'laf', 'trouble': 'lwaml',
  'truth': 'lwul', 'two': 'lu', 'was': 'was', 'wednesday': 'welslae',
  'were': 'wu', 'what': 'wal', 'who': 'ku', 'whole': 'kol', 'whom': 'kum',
  'whose': 'kus', 'why': 'wae', 'woman': 'wumal', 'women': 'wemel',
  'would': 'wul', 'you': 'su', 'young': 'sak', 'your': 'sow',
};

/// Spelling rules, tried in order at each position, so letter groups come
/// before single letters. The first match wins.
final List<(RegExp, String)> _rules = [
  for (final (pattern, codes) in const [
    // Second half of a double consonant.
    (r'(?<=([bdfgklmnprstvz]))\1', ''),
    ('cc(?=[eiy])', 'ks'),

    // Silent letters.
    ('(?<=^|^un)kn|^gn', 'l'),
    ('^wr|^rh', 'w'),
    ('^ps', 's'),
    (r'mb(?=$|s$|ing$)', 'm'),
    (r'mn$', 'm'),
    (r'bt$', 'l'),
    (r'stle$', 'sl'),
    ('ought|aught', 'ol'),
    ('eigh|igh', 'e'),
    ('ough', 'o'),
    ('^gh', 'k'),
    ('gh', ''),
    ('oul(?=d)', 'u'),
    ('alk|olk', 'ok'),
    ('alf', 'af'),
    ('alm', 'am'),

    // Endings.
    ('[ts]ion|cian', 'wal'),
    ('[ct]ial', 'wal'),
    ('[ct]ious', 'was'),
    (r'ture(?=s?$|d$)', 'ww'),
    (r'sure(?=s?$|d$)', 'ww'),
    (r'ous$', 'as'),
    (r'(?<=any|every|some|no)one$', 'wal'),
    (r'(?<=[aeiouy][^aeiou]*[^aeioutd])ed$', 'l'),
    (r'(?<=[aeiouy][^aeiou]*[^aeiou])e$', ''),
    (r'(?<=[aeiouy][^aeiou]*[^aeiouscxzgh])e(?=s$)', ''),
    (r'(?<=[aeiouy][^aeiou]*[^aeiou])e(?=ly$|ment|ful|less)', ''),

    // Consonant groups.
    ('sch', 'sk'),
    ('ph', 'f'),
    ('tch|ch|sh', 'w'),
    ('dge?', 'w'),
    ('th', 'l'),
    ('wh', 'w'),
    (r'que$|ck', 'k'),
    ('qu', 'w'),
    ('nge', 'lw'),
    ('ng', 'k'),
    ('n(?=k)', 'k'),
    (r'gue$|gu(?=[eiy])', 'k'),
    (r'ge(?=$|s$|d$)', 'w'),
    ('sc(?=[eiy])|c(?=[eiy])', 's'),
    ('^x', 's'),

    // Words that share an odd vowel.
    ('^some', 'sam'),
    ('^every', 'efwe'),
    ('^buil', 'mel'),
    ('^com(?=e|ing)', 'kam'),
    ('(?<=^m|pr)ov', 'uf'),
    ('(?<=^l|^gl|^c|ab)ov', 'af'),
    ('(?<=^|^m|^br|^an)other', 'alu'),
    ('wor(?=[dklst])', 'wu'),
    ('war', 'wow'),
    ('^uni', 'sule'),
    ('^un', 'al'),

    // Vowels with r.
    (r'ear(?=[nlt]|d$)', 'u'),
    ('oor|our', 'ow'),
    ('(?:er|ir|ur)(?![aeiouy])', 'u'),

    // Vowel groups.
    ('oo|ew|eu|ue|ui', 'u'),
    ('eau|oa|oe', 'o'),
    ('oi|oy', 'oe'),
    ('(?<!kn|gr|thr|bl|sl|foll|rr|^l)ow(?=n|d|er|el|l)', 'au'),
    ('(?<=^h|^n|^c|^w|^v|^br|^ch|^pl|^anyh)ow', 'au'),
    ('ow', 'o'),
    ('ou', 'au'),
    ('au|aw', 'o'),
    ('al(?=l|t|w|so|most)', 'ol'),
    ('ai|ay', 'ae'),
    ('ee|ea|ei|ie|ey', 'e'),

    // Single letters.
    (r'u(?=[^aeiouy][aeiouy]|$)', 'u'),
    ('(?<=^[pbf])u(?=ll|sh)', 'u'),
    ('u', 'a'),
    ('a', 'a'),
    ('o', 'o'),
    ('y(?=[aeiou])', 's'),
    ('[eiy]', 'e'),
    ('[mbp]', 'm'),
    ('[fv]', 'f'),
    ('[ltdn]', 'l'),
    ('[sz]', 's'),
    ('[rwj]', 'w'),
    ('x', 'ks'),
    ('[kgchq]', 'k'),
  ])
    (RegExp(pattern), codes),
];
