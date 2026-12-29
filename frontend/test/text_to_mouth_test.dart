import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/nova_options.dart';
import 'package:frontend/speech/mouth_cue.dart';
import 'package:frontend/speech/number_words.dart';
import 'package:frontend/speech/text_to_mouth.dart';

String shapes(String text) => textToMouthCues(text)
    .where((cue) => cue.mouth != NovaMouth.rest)
    .map((cue) => cue.mouth.name)
    .join(' ');

int ms(Duration duration) => duration.inMilliseconds;

void expectShapes(Map<String, String> expected) {
  for (final MapEntry(key: text, value: value) in expected.entries) {
    expect(shapes(text), value, reason: text);
  }
}

void main() {
  test('letter groups come before single letters', () {
    expectShapes({
      'phone': 'fv oh l',
      'moon': 'mbp oo l',
      'ship': 'oo ee mbp',
      'chat': 'oo ah l',
      'queen': 'oo ee l',
      'boat': 'mbp oh l',
      'saw': 'ee oh',
      'eat': 'ee l',
      'city': 'ee l ee',
      'cat': 'ah l',
      'ring': 'oo ee',
    });
  });

  test('ow and u follow the sound', () {
    expectShapes({
      'how': 'ah oo',
      'down': 'l ah oo l',
      'show': 'oo oh',
      'grown': 'oo oh l',
      'funny': 'fv ah l ee',
      'tune': 'l oo l',
    });
  });

  test('silent and double letters make no extra shape', () {
    expectShapes({
      'make': 'mbp ah',
      'moved': 'mbp oo fv l',
      'know': 'l oh',
      'write': 'oo ee l',
      'night': 'l ee l',
      'thumb': 'l ah mbp',
      'apple': 'ah mbp l',
      'need': 'l ee l',
      'wanted': 'oo ah l ee l',
    });
  });

  test('common words that are not spelled as they sound', () {
    expectShapes({
      'the': 'l ah',
      'you': 'ee oo',
      'are': 'ah oo',
      'one': 'oo ah l',
      'two': 'l oo',
      'what': 'oo ah l',
      'was': 'oo ah ee',
      'people': 'mbp ee mbp l',
      'could': 'oo l',
      'Nova': 'l oh fv ah',
      "what's": 'oo ah l ee',
      "I'm": 'ah ee mbp',
    });
  });

  test('numbers are read as words', () {
    expect(numberToWords('0'), ['zero']);
    expect(numberToWords('21st'), ['twenty', 'first']);
    expect(numberToWords('20th'), ['twentieth']);
    expect(numberToWords('3.05'), ['three', 'point', 'zero', 'five']);
    expect(numberToWords('007'), ['zero', 'zero', 'seven']);
    expect(
      numberToWords('1,000,250').join(' '),
      'one million two hundred fifty',
    );
    expect(shapes('2'), shapes('two'));
    expect(shapes(r'$15'), shapes('fifteen-dollars'));
    expect(shapes('10,'), shapes('ten'));
    expect(shapes('9' * 40), isNotEmpty);
  });

  test('k, g and h lend their time to the vowel', () {
    expect(ms(textToMouthCues('ah').first.duration), greaterThan(130));
    expect(textToMouthCues('cat').first.mouth, NovaMouth.ah);
    expect(ms(textToMouthCues('cat').first.duration), 210);
  });

  test('cues are continuous, in order, and long enough at any speed', () {
    const text =
        "Hi, I'm Nova! Bob and Pam make 24 maple muffins; who moved them?";
    final normal = textToMouthCues(text);
    for (final speed in [0.5, 1.0, 1.5]) {
      final cues = textToMouthCues(text, speed: speed);
      expect(cues.map((c) => c.mouth), normal.map((c) => c.mouth));
      var clock = Duration.zero;
      for (final cue in cues) {
        expect(cue.start, clock);
        clock = cue.end;
        final shortest = cue.mouth == NovaMouth.mbp ? 120 : 70;
        expect(ms(cue.duration), greaterThanOrEqualTo(shortest));
      }
      expect(cues.last.mouth, NovaMouth.rest);
    }
    expect(
      textToMouthCues(text, speed: 0.5).last.end,
      greaterThan(normal.last.end),
    );
  });

  test('repeats merge within a word', () {
    for (final text in ['hidden', 'apple', 'foxes', 'number', 'being']) {
      final cues = textToMouthCues(text);
      for (var i = 1; i < cues.length; i++) {
        expect(cues[i].mouth, isNot(cues[i - 1].mouth), reason: text);
      }
    }
  });

  test('rests only at punctuation', () {
    List<MouthCue> rests(String text) => textToMouthCues(
      text,
    ).where((cue) => cue.mouth == NovaMouth.rest).toList();

    expect(rests('Bob and Pam').length, 1);
    final pauses = rests('Oh no, who? "Me."');
    expect(pauses.map((cue) => ms(cue.duration)), [200, 400, 400]);
    expect(pauses.map((cue) => cue.wordIndex), [1, 2, 3]);
  });

  test('word indexes match the words on screen', () {
    const text = '  Oh  no,\nwho moved 25 — well-known moons? ';
    final words = splitWords(text);
    expect(words, hasLength(8));
    // The dash is not spoken, so it has no cue of its own.
    expect(textToMouthCues(text).map((cue) => cue.wordIndex).toSet(), {
      0, 1, 2, 3, 4, 6, 7, //
    });
  });

  test('text with nothing to say gives no cues', () {
    for (final text in ['', '   \n', '...', '🎉', '你好']) {
      expect(textToMouthCues(text), isEmpty, reason: text);
    }
  });
}
