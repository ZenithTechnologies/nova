import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/custom/nova_flow_menu.dart';
import 'package:frontend/models/nova_options.dart';
import 'package:frontend/pages/nova_page.dart';
import 'package:frontend/services/nova_controller.dart';

/// Records every write, in order, and lets a test speak for the Rive file.
class FakeRig implements NovaRig {
  final writes = <String>[];
  final listeners = <String, ValueChanged<String>>{};
  int touches = 0;
  bool disposed = false;

  @override
  void setEnum(String property, String value) => writes.add('$property=$value');
  @override
  void setBool(String property, bool value) => writes.add('$property=$value');
  @override
  void setNumber(String property, double value) =>
      writes.add('$property=$value');
  @override
  void listenEnum(String property, ValueChanged<String> onChanged) =>
      listeners[property] = onChanged;
  @override
  Widget buildView() => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (_) => touches++,
    child: const SizedBox.expand(),
  );
  @override
  void dispose() => disposed = true;
}

void main() {
  late FakeRig rig;
  late NovaController nova;

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    rig = FakeRig();
    nova = NovaController(loadRig: () async => rig);
    await tester.pumpWidget(
      MaterialApp(home: NovaPage(createController: () => nova)),
    );
    await tester.pumpAndSettle();
  }

  const expressions = Icons.mood_rounded;
  const actions = Icons.waving_hand_rounded;
  const camera = Icons.photo_camera_rounded;

  Future<void> tapIcon(WidgetTester tester, IconData icon) async {
    await tester.tap(find.byIcon(icon));
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) =>
      tapIcon(tester, Icons.close_rounded);

  Future<void> choose(WidgetTester tester, IconData menu, String label) async {
    await tapIcon(tester, menu);
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('loading replaces the values saved in the file', (tester) async {
    await pumpPage(tester);
    expect(rig.writes, [
      'expression=idle',
      'fidget=none',
      'camera=waist',
      'autoFidgets=false',
      'followPointer=false',
      'userVisible=false',
      'lookX=0.0',
      'lookY=0.0',
      'turnX=0.0',
    ]);
  });

  testWidgets('each button opens and closes its own menu', (tester) async {
    await pumpPage(tester);
    final menus = {
      expressions: 'Idle',
      actions: 'Adjust Headset',
      camera: 'Portrait',
    };
    for (final MapEntry(key: icon, value: label) in menus.entries) {
      expect(find.text(label).hitTestable(), findsNothing);
      await tapIcon(tester, icon);
      expect(find.text(label).hitTestable(), findsOneWidget);
      expect(find.byIcon(icon), findsNothing);
      await close(tester);
      expect(find.text(label).hitTestable(), findsNothing);
      expect(find.byIcon(icon), findsOneWidget);
    }
  });

  testWidgets('another button switches menus', (tester) async {
    await pumpPage(tester);
    await tapIcon(tester, expressions);
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();
    await tapIcon(tester, camera);
    expect(find.text('Determined'), findsNothing);
    expect(find.text('Portrait').hitTestable(), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
  });

  testWidgets('tapping outside closes it without touching Nova', (
    tester,
  ) async {
    await pumpPage(tester);
    await tapIcon(tester, expressions);
    await tester.tapAt(const Offset(195, 100));
    await tester.pumpAndSettle();
    expect(find.text('Idle').hitTestable(), findsNothing);
    expect(rig.touches, 0);

    await tester.tapAt(const Offset(195, 100));
    expect(rig.touches, 1);
  });

  testWidgets('a closed menu lets touches through and changes nothing', (
    tester,
  ) async {
    await pumpPage(tester);
    await tapIcon(tester, expressions);
    final row = tester.getCenter(find.text('Listening'));
    await close(tester);
    rig.writes.clear();

    await tester.tapAt(row);
    // The touch reaches Nova, who glances at it, and nothing else changes.
    expect(rig.writes, [
      'followPointer=true',
      startsWith('turnX='),
      'followPointer=false',
      'turnX=0.0',
    ]);
    expect(rig.touches, 1);
  });

  testWidgets('scrolls to the last item within 40% of the screen', (
    tester,
  ) async {
    await pumpPage(tester);
    await tapIcon(tester, expressions);
    final menu = find.byType(SingleChildScrollView);
    expect(tester.getSize(menu).height, lessThanOrEqualTo(844 * 0.4));
    expect(find.text('Determined').hitTestable(), findsNothing);

    await tester.drag(menu, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text('Determined').hitTestable(), findsOneWidget);
    expect(rig.touches, 0);
  });

  testWidgets('every option sends its value and closes the menu', (
    tester,
  ) async {
    await pumpPage(tester);
    final expected = {
      expressions: {
        'Listening': ['expression=listening'],
        'Speaking': ['expression=speaking'],
        'Delighted': ['expression=delighted'],
        'Thinking': ['expression=thinking'],
        'Curious': ['expression=curious'],
        'Surprised': ['expression=surprised'],
        'Concerned': ['expression=concerned'],
        'Skeptical': ['expression=skeptical'],
        'Determined': ['expression=determined'],
        'Idle': ['expression=idle'],
      },
      actions: {
        // Idle must come first: fidgets only play while idle.
        'Adjust Headset': ['expression=idle', 'fidget=headset'],
        'Blow Hair Strand': ['expression=idle', 'fidget=strand'],
        'Stretch': ['expression=idle', 'fidget=stretch'],
      },
      camera: {
        // Camera changes must not touch the expression.
        'Portrait': ['camera=portrait'],
        'Waist': ['camera=waist'],
        'Full Body': ['camera=full'],
      },
    };
    for (final MapEntry(key: menu, value: options) in expected.entries) {
      for (final MapEntry(key: label, value: writes) in options.entries) {
        rig.writes.clear();
        await choose(tester, menu, label);
        expect(rig.writes, writes, reason: label);
        expect(find.text(label).hitTestable(), findsNothing, reason: label);
        expect(find.byIcon(menu), findsOneWidget, reason: label);
      }
    }
    expect(rig.touches, 0);
  });

  testWidgets('toggles flip in place, with a menu open or closed', (
    tester,
  ) async {
    await pumpPage(tester);
    rig.writes.clear();
    await tester.tap(find.text('Follow My Finger'));
    await tester.tap(find.text('Auto Fidgets'));
    await tester.pumpAndSettle();
    expect(nova.followPointer, isFalse);
    expect(rig.writes, ['autoFidgets=true']);

    await tapIcon(tester, camera);
    await tester.tap(find.text('Follow My Finger'));
    await tester.pumpAndSettle();
    expect(nova.followPointer, isTrue);
    expect(find.text('Portrait').hitTestable(), findsOneWidget);
    expect(rig.touches, 0);
  });

  testWidgets('follows the finger, then faces forward when it lifts', (
    tester,
  ) async {
    await pumpPage(tester);
    rig.writes.clear();
    final finger = await tester.startGesture(const Offset(195, 300));
    await finger.moveTo(const Offset(390, 300));
    await finger.moveTo(const Offset(-50, 300));
    expect(rig.writes, [
      'followPointer=true',
      'turnX=0.0',
      'turnX=1.0',
      'turnX=-1.0',
    ]);
    rig.writes.clear();
    await finger.up();
    expect(rig.writes, ['followPointer=false', 'turnX=0.0']);

    // The system can take a touch away, for example for a notification.
    final cancelled = await tester.startGesture(const Offset(380, 300));
    rig.writes.clear();
    await cancelled.cancel();
    expect(rig.writes, ['followPointer=false', 'turnX=0.0']);
  });

  testWidgets('ignores the finger while following is off', (tester) async {
    await pumpPage(tester);
    final finger = await tester.startGesture(const Offset(380, 300));
    rig.writes.clear();
    // Switching off during a touch faces her forward at once.
    await tester.tap(find.text('Follow My Finger'));
    expect(rig.writes, ['followPointer=false', 'turnX=0.0']);
    rig.writes.clear();
    await finger.moveTo(const Offset(0, 300));
    await finger.up();
    await tester.dragFrom(const Offset(195, 300), const Offset(100, 0));
    expect(rig.writes, isEmpty);
  });

  testWidgets('the action highlight clears when the file ends the fidget', (
    tester,
  ) async {
    await pumpPage(tester);
    await choose(tester, expressions, 'Speaking');
    await choose(tester, actions, 'Stretch');
    expect(nova.expression, NovaExpression.idle);
    await tapIcon(tester, actions);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    rig.writes.clear();
    rig.listeners['fidget']!('none');
    await tester.pumpAndSettle();
    expect(nova.fidget, NovaFidget.none);
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    expect(rig.writes, isEmpty);
  });

  testWidgets('VoiceOver reads the rows only while open', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpPage(tester);
    expect(find.semantics.byLabel('Expressions'), findsOneWidget);
    expect(find.semantics.byLabel('Idle'), findsNothing);

    await tapIcon(tester, expressions);
    expect(find.semantics.byLabel('Close Expressions'), findsOneWidget);
    expect(
      find.semantics.byLabel('Idle'),
      containsSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    expect(
      find.semantics.byLabel('Idle').evaluate().single.rect.height,
      greaterThanOrEqualTo(48),
    );

    await close(tester);
    expect(find.semantics.byLabel('Idle'), findsNothing);
    semantics.dispose();
  });

  testWidgets('a load failure is shown on screen', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: NovaPage(
          createController: () => NovaController(
            loadRig: () async => throw const NovaException('missing: fidget'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('missing: fidget'), findsOneWidget);
    expect(find.byType(NovaFlowMenu), findsNothing);
  });

  testWidgets('leaving releases Nova, even while she is still loading', (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.pumpWidget(const SizedBox());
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
