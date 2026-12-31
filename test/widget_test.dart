import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:a3eyn_teleprompter/main.dart';
import 'package:a3eyn_teleprompter/models/prompter_models.dart';
import 'package:a3eyn_teleprompter/services/studio_hardware_service.dart';
import 'package:a3eyn_teleprompter/state/prompter_controller.dart';

void main() {
  testWidgets('A3EYN Studio Teleprompter renders tablet 3-pane workspace & DJI calibration',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final hw = StudioHardwareService();
    final controller = PrompterController(hardware: hw);
    await controller.initialize();

    expect(controller.allScripts.length, greaterThanOrEqualTo(3));
    expect(controller.activeScript.extractMarkers().isNotEmpty, isTrue);

    // فحص التبديل بين وضع الزجاج العاكس ووضع التثبيت المباشر مع عدسة DJI
    await controller.applyRigMountMode(RigMountMode.directMount);
    expect(controller.settings.mirrorX, isFalse);
    await controller.applyRigMountMode(RigMountMode.beamSplitter);
    expect(controller.settings.mirrorX, isTrue);

    await tester.pumpWidget(A3eynTeleprompterApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.textContaining('ملقن استوديو @a3eyn'), findsOneWidget);
    expect(find.textContaining('DJI 4P'), findsWidgets);
  });
}
