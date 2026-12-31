import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:a3eyn_teleprompter/main.dart';
import 'package:a3eyn_teleprompter/screens/prompter_stage_screen.dart';
import 'package:a3eyn_teleprompter/services/studio_hardware_service.dart';
import 'package:a3eyn_teleprompter/state/prompter_controller.dart';
import 'package:a3eyn_teleprompter/theme/a3eyn_theme.dart';

Future<void> _loadRealArabicFonts() async {
  final fontMap = <String, List<String>>{
    'IBMPlexSansArabic': [
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
      'assets/fonts/IBMPlexSansArabic-Medium.ttf',
      'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
      'assets/fonts/IBMPlexSansArabic-Bold.ttf',
    ],
    'Tajawal': [
      'assets/fonts/Tajawal-Regular.ttf',
      'assets/fonts/Tajawal-Bold.ttf',
      'assets/fonts/Tajawal-ExtraBold.ttf',
    ],
  };

  for (final entry in fontMap.entries) {
    final loader = FontLoader(entry.key);
    for (final path in entry.value) {
      final bytes = await File(path).readAsBytes();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}

void main() {
  testWidgets(
      'Visual & functional verification of centered Arabic buttons and Two-Halves Split-Screen Camera Mode',
      (WidgetTester tester) async {
    await tester.runAsync(() async {
      await _loadRealArabicFonts();
    });

    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final hw = StudioHardwareService();
    final controller = PrompterController(hardware: hw);
    await controller.initialize();

    expect(controller.allScripts.length, greaterThanOrEqualTo(3));
    expect(controller.activeScript.extractMarkers().isNotEmpty, isTrue);

    await tester.pumpWidget(
      A3eynTeleprompterApp(
        controller: controller,
        enableWifiServer: false,
      ),
    );
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('ملقن الاستوديو الاحترافي'), findsOneWidget);
    expect(find.text('تقسيم الشاشة للكاميرا'), findsOneWidget);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/studio_dashboard.png'),
    );

    // اختبار وضع تقسيم الشاشة لنصفين لوضع الكاميرا أمام التابلت
    await controller.toggleSplitScreenCameraMode(forceValue: true);
    expect(controller.settings.splitScreenCameraMode, isTrue);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: A3eynTheme.buildDarkStudioTheme(),
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child!,
        ),
        home: PrompterStageScreen(controller: controller),
      ),
    );
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('منطقة وضع الكاميرا أمام التابلت'), findsOneWidget);
    expect(find.text('بدء التصوير الآن'), findsOneWidget);
    expect(find.text('تبديل موضعي النصفين'), findsOneWidget);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/split_screen_camera.png'),
    );
  });
}
