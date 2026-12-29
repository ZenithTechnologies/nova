import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/nova_options.dart';
import 'package:frontend/speech/mouth_cue.dart';
import 'package:frontend/speech/mouth_player.dart';

/// Cues that did not come from text.
List<MouthCue> cues({int each = 100}) => [
  for (final (i, mouth) in [
    NovaMouth.mbp,
    NovaMouth.oh,
    NovaMouth.mbp,
    NovaMouth.l,
  ].indexed)
    MouthCue(
      mouth: mouth,
      start: Duration(milliseconds: each * i),
      duration: Duration(milliseconds: each),
      wordIndex: i ~/ 2,
    ),
];

void main() {
  late List<NovaMouth> mouths;
  late MouthPlayer player;

  void create() {
    mouths = [];
    player = MouthPlayer(vsync: const TestVSync(), onMouth: mouths.add);
  }

  // The first frame after starting is time zero.
  Future<void> start(WidgetTester tester) => tester.pump();
  Future<void> wait(WidgetTester tester, int ms) =>
      tester.pump(Duration(milliseconds: ms));

  testWidgets('plays every cue in time and ends at rest', (tester) async {
    create();
    final words = <int?>[];
    player.addListener(() => words.add(player.wordIndex));
    player.play(cues());
    await start(tester);
    for (var i = 0; i < 45; i++) {
      await wait(tester, 10);
    }
    expect(mouths, [
      NovaMouth.mbp,
      NovaMouth.oh,
      NovaMouth.mbp,
      NovaMouth.l,
      NovaMouth.rest,
    ]);
    expect(words, [0, 1, null]);
    expect(player.isPlaying, isFalse);
    player.dispose();
  });

  testWidgets('a slow frame does not delay what follows', (tester) async {
    create();
    player.play(cues());
    await start(tester);
    await wait(tester, 310);
    expect(mouths.last, NovaMouth.l);
    expect(player.wordIndex, 1);
    await wait(tester, 90);
    expect(mouths.last, NovaMouth.rest);
    player.dispose();
  });

  testWidgets('stop, replay and replace', (tester) async {
    create();
    player.play(cues());
    await start(tester);
    await wait(tester, 150);
    player.stop();
    expect(mouths.last, NovaMouth.rest);
    expect(player.wordIndex, isNull);

    player.replay();
    expect(mouths.last, NovaMouth.mbp);
    await start(tester);
    await wait(tester, 150);
    expect(mouths.last, NovaMouth.oh);

    player.play(cues(each: 200));
    await start(tester);
    await wait(tester, 150);
    expect(mouths.last, NovaMouth.mbp);
    player.dispose();
  });

  testWidgets('a new speed keeps the place', (tester) async {
    create();
    player.play(cues());
    await start(tester);
    await wait(tester, 150); // Halfway through the second cue.
    player.retime(cues(each: 200));
    expect(mouths.last, NovaMouth.oh);
    await start(tester);
    await wait(tester, 90);
    expect(mouths.last, NovaMouth.oh);
    await wait(tester, 20);
    expect(mouths.last, NovaMouth.mbp);
    player.dispose();
  });

  testWidgets('empty cues and disposal leave her at rest', (tester) async {
    create();
    player.play(const []);
    expect(player.isPlaying, isFalse);
    expect(mouths, [NovaMouth.rest]);
    player.play(cues());
    player.dispose();
    expect(mouths.last, NovaMouth.rest);
  });
}
