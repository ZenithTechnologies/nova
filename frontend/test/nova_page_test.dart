import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/custom/nova_caption.dart';
import 'package:frontend/models/nova_options.dart';
import 'package:frontend/pages/nova_page.dart';
import 'package:frontend/services/nova_controller.dart';
import 'package:frontend/speech/text_to_mouth.dart';

import 'fake_rig.dart';

void main() {
  late FakeRig rig;
  late NovaController nova;

  Future<void> pumpPage(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    rig = FakeRig();
    nova = NovaController(loadRig: () async => rig);
    await tester.pumpWidget(
      MaterialApp(home: NovaPage(createController: () => nova)),
    );
    await tester.pumpAndSettle();
    rig.writes.clear();
  }

  Finder button(String label) => find.bySemanticsLabel(label);
  List<String> mouths() => [
    for (final write in rig.writes)
      if (write.startsWith('mouth=')) write.substring(6),
  ];

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
  }

  /// The word drawn in the highlight colour.
  String? highlighted(WidgetTester tester) {
    String? word;
    final caption = tester.widget<Text>(
      find
          .descendant(of: find.byType(NovaCaption), matching: find.byType(Text))
          .last,
    );
    caption.textSpan!.visitChildren((span) {
      if (span is TextSpan && span.style?.color == const Color(0xFFFF8A12)) {
        word = span.text!.trim();
      }
      return true;
    });
    return word;
  }

  testWidgets('every sample is mouthed in order, with the caption in step', (
    tester,
  ) async {
    await pumpPage(tester);
    for (final sample in [
      "Hi, I'm Nova! What are we building today?",
      'Bob and Pam make maple muffins.',
      'Five very funny foxes found the river.',
      'Oh no, who moved the blue moon?',
    ]) {
      rig.writes.clear();
      final chip = button(sample).first;
      await tester.scrollUntilVisible(
        find.text(sample),
        80,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pump();

      final words = splitWords(sample);
      final cues = textToMouthCues(sample);
      var clock = 0;
      for (final cue in cues) {
        final middle = (cue.start + cue.duration ~/ 2).inMilliseconds;
        await tester.pump(Duration(milliseconds: middle - clock));
        clock = middle;
        expect(nova.mouth, cue.mouth, reason: '$sample $cue');
        expect(highlighted(tester), words[cue.wordIndex], reason: '$cue');
      }
      await tester.pumpAndSettle();
      expect(mouths().last, 'rest');
      expect(highlighted(tester), isNull);
      expect(rig.writes, isNot(contains(startsWith('mouthOpen=1'))));
    }
  });

  testWidgets('send becomes stop, then replay is offered', (tester) async {
    await pumpPage(tester);
    expect(button('Replay'), findsNothing);
    await type(tester, 'Bob moved');
    await tester.tap(button('Send'));
    await tester.pump();
    expect(mouths().last, 'mbp');
    expect(button('Send'), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );

    await tester.tap(button('Stop'));
    await tester.pumpAndSettle();
    expect(nova.mouth, NovaMouth.rest);
    expect(button('Bob moved'), findsOneWidget);

    await tester.tap(button('Replay'));
    await tester.pump();
    expect(mouths().last, 'mbp');
    await tester.pumpAndSettle();
    expect(mouths().last, 'rest');
  });

  testWidgets('the keyboard sends, even while she is talking', (tester) async {
    await pumpPage(tester);
    await type(tester, 'Oh no who moved the blue moon');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await type(tester, 'Pam');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    expect(highlighted(tester), 'Pam');
    expect(mouths().last, 'mbp');
    rig.writes.clear();
    await tester.pumpAndSettle();
    expect(mouths(), ['ah', 'mbp', 'rest']);
  });

  testWidgets('the text box keeps focus as the keyboard slides in', (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    final field = tester.state(find.byType(EditableText));
    for (final height in [1.0, 150.0, 336.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: height);
      await tester.pump();
    }
    expect(tester.state(find.byType(EditableText)), same(field));
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('empty text does nothing, and unreadable text is explained', (
    tester,
  ) async {
    await pumpPage(tester);
    await type(tester, '   ');
    await tester.tap(button('Send'));
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    expect(rig.writes, isEmpty);

    await type(tester, '🎉🎉');
    await tester.tap(button('Send'));
    await tester.pumpAndSettle();
    expect(find.textContaining('only mouth English'), findsOneWidget);
    expect(button('Replay'), findsNothing);
  });

  testWidgets('very long text is captioned a few words at a time', (
    tester,
  ) async {
    await pumpPage(tester);
    final text = 'Supercalifragilisticexpialidocious${' muffins' * 2000}';
    await type(tester, text);
    await tester.tap(button('Send'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 60));
    await tester.pump(const Duration(seconds: 1));
    expect(highlighted(tester), 'muffins');
    expect(tester.takeException(), isNull);
    await tester.tap(button('Stop'));
    await tester.pumpAndSettle();
    expect(nova.mouth, NovaMouth.rest);
  });

  testWidgets('camera starts on portrait and switches', (tester) async {
    await pumpPage(tester);
    expect(nova.camera, NovaCamera.portrait);
    await tester.tap(button('Waist'));
    await tester.tap(button('Full'));
    await tester.tap(button('Portrait'));
    await tester.pumpAndSettle();
    expect(rig.writes, ['camera=waist', 'camera=full', 'camera=portrait']);
  });

  testWidgets('settings work while she talks', (tester) async {
    await pumpPage(tester);
    await type(tester, 'Bob and Pam make maple muffins. ' * 5);
    await tester.tap(button('Send'));
    await tester.pump();
    await tester.tap(button('Settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final sliders = find.byType(Slider);
    await tester.drag(sliders.at(0), const Offset(300, 0));
    await tester.drag(sliders.at(1), const Offset(300, 0));
    await tester.drag(sliders.at(2), const Offset(-300, 0));
    await tester.pump();
    expect(rig.writes, containsAll(['mood=100.0', 'smirk=100.0']));
    expect(find.text('0.50x'), findsOneWidget);
    expect(button('Oo'), findsOneWidget);
    // Not adjustable during speech.
    expect(tester.widget<Slider>(sliders.at(3)).onChanged, isNull);
    rig.writes.clear();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    expect(mouths(), isNotEmpty);

    // Trying a shape stops her.
    await tester.tap(button('Oo'));
    await tester.pump();
    expect(nova.mouth, NovaMouth.oo);
    await tester.pump(const Duration(seconds: 1));
    expect(nova.mouth, NovaMouth.oo);

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect((nova.mood, nova.smirk, nova.mouthOpen), (0, 0, 0));
    expect(nova.mouth, NovaMouth.rest);
    expect(find.text('1.00x'), findsOneWidget);

    for (final mouth in NovaMouth.values) {
      await tester.ensureVisible(button(mouth.label));
      await tester.tap(button(mouth.label));
      expect(nova.mouth, mouth);
    }
    await tester.tap(button('Close settings').last);
    await tester.pumpAndSettle();
    expect(nova.mouth, NovaMouth.rest);
    expect(button('Settings'), findsOneWidget);
  });

  for (final (size, keyboard) in const [
    (Size(320, 568), 253.0),
    (Size(375, 667), 260.0),
    (Size(390, 844), 336.0),
    (Size(430, 932), 346.0),
  ]) {
    testWidgets('fits ${size.width}x${size.height}', (tester) async {
      await pumpPage(tester, size: size);
      for (final scale in [1.0, 3.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          tester.getRect(find.byType(TextField)).bottom,
          lessThanOrEqualTo(size.height - keyboard),
        );
        // Room for her face: at least a quarter of the page's width in height.
        final field = tester.getRect(find.byType(TextField));
        expect(field.top - 56, greaterThan(size.width * 0.4));

        // With the keyboard still up while she talks.
        await type(tester, 'maple muffins ' * 20);
        await tester.testTextInput.receiveAction(TextInputAction.send);
        await tester.pump();
        expect(tester.takeException(), isNull);
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.tap(button('Stop'));
        await tester.pumpAndSettle();

        await tester.tap(button('Settings'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(button('Close settings').last);
        await tester.pumpAndSettle();
      }
    });
  }

  testWidgets('meets tap target and label guidelines', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpPage(tester);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await tester.tap(button('Settings'));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
  });

  test('captions split long text and keep short text whole', () {
    final short = splitWords("Hi, I'm Nova! What are we building today?");
    expect(captionPages(short), [(0, short.length)]);
    final long = splitWords('One two three. ' * 30);
    final pages = captionPages(long);
    expect(pages.first.$1, 0);
    expect(pages.last.$2, long.length);
    for (var i = 1; i < pages.length; i++) {
      expect(pages[i].$1, pages[i - 1].$2);
    }
    expect(captionPages(const []), isEmpty);
  });

  testWidgets('a load failure is shown on screen', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: NovaPage(
          createController: () => NovaController(
            loadRig: () async => throw const NovaException('missing: smirk'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('missing: smirk'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('leaving while talking rests her mouth and releases her', (
    tester,
  ) async {
    await pumpPage(tester);
    await type(tester, 'Bob');
    await tester.tap(button('Send'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    expect(mouths().last, 'rest');
    expect(rig.disposed, isTrue);

    final late = Completer<NovaRig>();
    await tester.pumpWidget(
      MaterialApp(
        home: NovaPage(
          createController: () => NovaController(loadRig: () => late.future),
        ),
      ),
    );
    await tester.pumpWidget(const SizedBox());
    final lateRig = FakeRig();
    late.complete(lateRig);
    await tester.pump();
    expect(lateRig.disposed, isTrue);
  });
}
