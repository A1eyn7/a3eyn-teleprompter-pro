import 'package:material_ui/material_ui.dart';
import 'screens/prompter_stage_screen.dart';
import 'screens/studio_home_screen.dart';
import 'services/studio_hardware_service.dart';
import 'services/wifi_director_server.dart';
import 'state/prompter_controller.dart';
import 'theme/a3eyn_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final hardware = StudioHardwareService();
  final controller = PrompterController(hardware: hardware);
  await controller.initialize();

  runApp(A3eynTeleprompterApp(controller: controller));
}

class A3eynTeleprompterApp extends StatefulWidget {
  final PrompterController controller;
  final bool enableWifiServer;

  const A3eynTeleprompterApp({
    super.key,
    required this.controller,
    this.enableWifiServer = true,
  });

  @override
  State<A3eynTeleprompterApp> createState() => _A3eynTeleprompterAppState();
}

class _A3eynTeleprompterAppState extends State<A3eynTeleprompterApp> {
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();
  late final WifiDirectorServer _wifiServer;

  @override
  void initState() {
    super.initState();
    _wifiServer = WifiDirectorServer(
      controller: widget.controller,
      onRemoteStageToggle: ({
        required bool open,
        bool autoStart = false,
        bool? splitScreenMode,
      }) async {
        final nav = _navKey.currentState;
        if (nav == null) return;
        if (open && !widget.controller.isStageOpen) {
          await widget.controller.enterPrompterStage(
            autoStart: autoStart,
            splitScreenMode: splitScreenMode,
          );
          nav.push(
            MaterialPageRoute(
              builder: (_) => PrompterStageScreen(controller: widget.controller),
            ),
          );
        } else if (!open && widget.controller.isStageOpen) {
          await widget.controller.exitPrompterStage();
          if (nav.canPop()) {
            nav.pop();
          }
        }
      },
    );
    if (widget.enableWifiServer) {
      _wifiServer.startOrRefresh();
    }
  }

  @override
  void dispose() {
    _wifiServer.dispose();
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ملقن الاستوديو الاحترافي',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navKey,
      theme: A3eynTheme.buildDarkStudioTheme(),
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: StudioHomeScreen(
        controller: widget.controller,
        onRefreshWifiServer: () => _wifiServer.startOrRefresh(),
      ),
    );
  }
}
