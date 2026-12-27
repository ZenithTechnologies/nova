import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/services/nova_controller.dart';
import 'package:rive/rive.dart' show RiveNative, RiveNativeInitFailed;

/// Loads the bundled .riv for real, to catch renamed artboards or properties.
/// Needs Rive's desktop library: dart run rive_native:setup --platform macos
void main() {
  testWidgets('the bundled Rive file has everything Nova needs', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final init = await RiveNative.init();
      if (init is RiveNativeInitFailed) {
        markTestSkipped('Rive desktop library not installed.');
        return;
      }
      final nova = NovaController();
      await nova.load();
      expect(nova.errorMessage, isNull);
      expect(nova.status, NovaStatus.ready);
      nova.dispose();
    });
  });
}
