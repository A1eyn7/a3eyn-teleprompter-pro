import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/prompter_models.dart';
import '../state/prompter_controller.dart';
import '../theme/a3eyn_theme.dart';
import '../widgets/qr_code_box.dart';
import '../widgets/script_rich_renderer.dart';
import '../widgets/studio_ui.dart';

class PrompterStageScreen extends StatefulWidget {
  final PrompterController controller;

  const PrompterStageScreen({
    super.key,
    required this.controller,
  });

  @override
  State<PrompterStageScreen> createState() => _PrompterStageScreenState();
}

class _PrompterStageScreenState extends State<PrompterStageScreen>
    with TickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  final FocusNode _keyboardFocusNode = FocusNode();

  late final Ticker _ticker;
  late final AnimationController _ambientPulseCtrl;
  Duration _lastTick = Duration.zero;
  StreamSubscription<RemoteScrollEvent>? _remoteScrollSub;

  bool _hudVisible = true;
  bool _userTouchingScroll = false;
  double _pinchBaseFontSize = 48.0;

  PrompterController get ctrl => widget.controller;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    ctrl.addListener(_onControllerChanged);

    _ambientPulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _ticker = createTicker(_onTick)..start();
    _remoteScrollSub = ctrl.scrollEvents.listen(_handleRemoteScrollEvent);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _keyboardFocusNode.requestFocus();
      if (ctrl.scrollProgress > 0.01 && _scrollController.hasClients) {
        final target =
            ctrl.scrollProgress * _scrollController.position.maxScrollExtent;
        _scrollController.jumpTo(target);
      }
    });
  }

  void _onControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _onTick(Duration elapsed) {
    final dtSeconds = _lastTick == Duration.zero
        ? 0.0
        : (elapsed - _lastTick).inMicroseconds / 1000000.0;
    _lastTick = elapsed;

    if (dtSeconds <= 0 || dtSeconds > 0.25) return;
    if (!_scrollController.hasClients) return;
    if (_userTouchingScroll) return;
    if (!ctrl.shouldAdvanceScroll) return;

    final maxExtent = _scrollController.position.maxScrollExtent;
    if (maxExtent <= 0) return;

    final settings = ctrl.settings;
    double pxPerSec = settings.scrollSpeed;
    if (settings.targetDurationSeconds > 0) {
      pxPerSec = (maxExtent / settings.targetDurationSeconds).clamp(12.0, 420.0);
    }

    // تسارع ناعم في بداية التشغيل لمنع الحركة الفجائية
    pxPerSec *= ctrl.smoothVelocityMultiplier;

    final nextOffset = _scrollController.offset + (pxPerSec * dtSeconds);
    if (nextOffset >= maxExtent) {
      _scrollController.jumpTo(maxExtent);
      ctrl.reportScrollProgress(1.0);
      ctrl.onReachedEndOfScript();
    } else {
      _scrollController.jumpTo(nextOffset);
      ctrl.reportScrollProgress(nextOffset / maxExtent);
    }
  }

  void _handleRemoteScrollEvent(RemoteScrollEvent event) {
    if (!_scrollController.hasClients) return;
    final maxExtent = _scrollController.position.maxScrollExtent;
    switch (event.action) {
      case RemoteScrollAction.restart:
        _scrollController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
        break;
      case RemoteScrollAction.nudgeDown:
        final target =
            (_scrollController.offset + event.value).clamp(0.0, maxExtent);
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 170),
          curve: Curves.easeOut,
        );
        if (maxExtent > 0) ctrl.reportScrollProgress(target / maxExtent);
        break;
      case RemoteScrollAction.nudgeUp:
        final target =
            (_scrollController.offset - event.value).clamp(0.0, maxExtent);
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 170),
          curve: Curves.easeOut,
        );
        if (maxExtent > 0) ctrl.reportScrollProgress(target / maxExtent);
        break;
      case RemoteScrollAction.jumpToRatio:
        final target = (event.value * maxExtent).clamp(0.0, maxExtent);
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeInOutCubic,
        );
        break;
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.mediaPlayPause) {
      ctrl.togglePlay(useCountdownIfAtStart: false);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.pageUp) {
      if (ctrl.isPlaying) {
        ctrl.adjustSpeed(6.0);
      } else {
        ctrl.nudgeScroll(-140.0);
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.pageDown) {
      if (ctrl.isPlaying) {
        ctrl.adjustSpeed(-6.0);
      } else {
        ctrl.nudgeScroll(140.0);
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyS) {
      ctrl.toggleSplitScreenCameraMode();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyM) {
      ctrl.cycleMirrorMode();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyR || key == LogicalKeyboardKey.home) {
      ctrl.restart();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyV) {
      ctrl.toggleVoiceScroll();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyH) {
      setState(() => _hudVisible = !_hudVisible);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      _closeStage();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _closeStage() async {
    await ctrl.exitPrompterStage();
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    ctrl.removeListener(_onControllerChanged);
    _remoteScrollSub?.cancel();
    _ticker.dispose();
    _ambientPulseCtrl.dispose();
    _scrollController.dispose();
    _keyboardFocusNode.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ctrl.settings;
    final palette = PrompterThemePalette.of(settings.colorTheme);
    final mirrorMatrix = Matrix4.diagonal3Values(
      settings.mirrorX ? -1.0 : 1.0,
      settings.mirrorY ? -1.0 : 1.0,
      1.0,
    );

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          ctrl.exitPrompterStage();
          SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
        }
      },
      child: Focus(
        focusNode: _keyboardFocusNode,
        autofocus: true,
        onKeyEvent: _handleKeyEvent,
        child: Scaffold(
          backgroundColor: palette.background,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final totalW = constraints.maxWidth;
              final totalH = constraints.maxHeight;

              return Stack(
                children: [
                  // ١. المحتوى الرئيسي: إما وضع تقسيم الشاشة لنصفين للكاميرا أو الشاشة الكاملة
                  Positioned.fill(
                    child: settings.splitScreenCameraMode
                        ? _buildSplitScreenCameraStage(
                            totalW: totalW,
                            totalH: totalH,
                            settings: settings,
                            palette: palette,
                            mirrorMatrix: mirrorMatrix,
                          )
                        : _buildSingleFullStage(
                            stageW: totalW,
                            stageH: totalH,
                            settings: settings,
                            palette: palette,
                            mirrorMatrix: mirrorMatrix,
                          ),
                  ),

                  // ٢. إطار زوايا الكاميرا السينمائي عند تفعيل المؤثرات
                  if (settings.cinemaEffects && _hudVisible)
                    const Positioned.fill(
                      child: StudioViewfinderCorners(),
                    ),

                  // ٣. حلقة العد التنازلي السينمائية المتحركة
                  if (ctrl.isCountingDown)
                    Positioned.fill(
                      child: _buildCinemaCountdownOverlay(
                        settings: settings,
                        mirrorMatrix: mirrorMatrix,
                      ),
                    ),

                  // ٤. وميض كلاكيت المزامنة البصري والصوتي
                  if (ctrl.showClapperFlash)
                    Positioned.fill(
                      child: Container(
                        color: Colors.white,
                        alignment: Alignment.center,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 36,
                            vertical: 22,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                A3eynColors.accentOrange,
                                A3eynColors.accentOrangeDeep,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(22),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 24,
                              ),
                            ],
                          ),
                          child: const Text(
                            'إشارة مزامنة التصوير • ابدأ الإلقاء',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: A3eynTheme.uiFont,
                              fontSize: 30,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),

                  // ٥. الشريط العلوي لمعلومات البث والحالة
                  if (_hudVisible && settings.showHudOverlay)
                    Positioned(
                      top: 12,
                      left: 16,
                      right: 16,
                      child: SafeArea(
                        bottom: false,
                        child: _buildTopBroadcastHud(settings),
                      ),
                    ),

                  // ٦. منصة التحكم السفلية المتمركزة بالكامل
                  if (_hudVisible)
                    Positioned(
                      bottom: 14,
                      left: 16,
                      right: 16,
                      child: SafeArea(
                        top: false,
                        child: _buildBottomControlDock(context, settings),
                      ),
                    ),

                  // زر إظهار الأدوات عند إخفائها
                  if (!_hudVisible)
                    Positioned(
                      bottom: 18,
                      left: 18,
                      child: Opacity(
                        opacity: 0.55,
                        child: StudioIconButton(
                          icon: Icons.visibility_rounded,
                          tooltip: 'إظهار شريط التحكم',
                          onPressed: () => setState(() => _hudVisible = true),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // ==================== وضع تقسيم الشاشة لنصفين لوضع الكاميرا أمام التابلت ====================
  Widget _buildSplitScreenCameraStage({
    required double totalW,
    required double totalH,
    required PrompterSettings settings,
    required PrompterThemePalette palette,
    required Matrix4 mirrorMatrix,
  }) {
    final isSideBySide = settings.splitAxis == SplitAxisMode.sideBySide;
    final ratio = settings.splitRatio.clamp(0.35, 0.65);

    if (isSideBySide) {
      final firstW = (totalW * ratio).clamp(220.0, totalW - 220.0);
      final secondW = (totalW - firstW).clamp(220.0, totalW);

      final cameraPane = _buildCameraPlacementHalf(
        paneW: settings.cameraOnFirstHalf ? firstW : secondW,
        paneH: totalH,
        settings: settings,
        isSideBySide: true,
      );

      final scriptPane = _buildScriptReadingRegion(
        regionW: settings.cameraOnFirstHalf ? secondW : firstW,
        regionH: totalH,
        settings: settings,
        palette: palette,
        mirrorMatrix: mirrorMatrix,
        hugCameraSide: true,
        cameraIsOnRightInRtl: settings.cameraOnFirstHalf,
      );

      // في الاتجاه العربي RTL: العنصر الأول في Row يظهر على اليمين والثاني على اليسار
      return Stack(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: firstW,
                height: totalH,
                child: settings.cameraOnFirstHalf ? cameraPane : scriptPane,
              ),
              SizedBox(
                width: secondW,
                height: totalH,
                child: settings.cameraOnFirstHalf ? scriptPane : cameraPane,
              ),
            ],
          ),
          // الخط الفاصل التفاعلي مع هدف محاذاة عدسة الكاميرا
          Positioned(
            right: firstW - 16,
            top: 0,
            bottom: 0,
            width: 32,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragUpdate: (details) {
                // في RTL تحريك الإصبع لليسار يزيد عرض النصف الأيمن
                final nextRatio =
                    ((firstW - details.delta.dx) / totalW).clamp(0.35, 0.65);
                ctrl.updateSettings(settings.copyWith(splitRatio: nextRatio));
              },
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 2,
                    color: ctrl.isPlaying && settings.pureBlackBehindCamera
                        ? A3eynColors.accentOrange.withValues(alpha: 0.28)
                        : A3eynColors.gold.withValues(alpha: 0.65),
                  ),
                  // نقطة ارتكاز النظر بمحاذاة العدسة تماماً
                  Positioned(
                    top: (settings.eyeLineVerticalPos * totalH) - 18,
                    child: _buildDividerLensBeacon(),
                  ),
                  if (_hudVisible && !ctrl.isPlaying)
                    Container(
                      width: 26,
                      height: 52,
                      decoration: BoxDecoration(
                        color: A3eynColors.primaryNavy,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: A3eynColors.gold, width: 1.3),
                      ),
                      child: const Icon(
                        Icons.drag_indicator_rounded,
                        size: 16,
                        color: A3eynColors.gold,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      );
    } else {
      // تقسيم طولي: نصف علوي ونصف سفلي
      final firstH = (totalH * ratio).clamp(180.0, totalH - 180.0);
      final secondH = (totalH - firstH).clamp(180.0, totalH);

      final cameraPane = _buildCameraPlacementHalf(
        paneW: totalW,
        paneH: settings.cameraOnFirstHalf ? firstH : secondH,
        settings: settings,
        isSideBySide: false,
      );

      final scriptPane = _buildScriptReadingRegion(
        regionW: totalW,
        regionH: settings.cameraOnFirstHalf ? secondH : firstH,
        settings: settings,
        palette: palette,
        mirrorMatrix: mirrorMatrix,
        hugCameraSide: false,
        cameraIsOnRightInRtl: false,
      );

      return Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: totalW,
                height: firstH,
                child: settings.cameraOnFirstHalf ? cameraPane : scriptPane,
              ),
              SizedBox(
                width: totalW,
                height: secondH,
                child: settings.cameraOnFirstHalf ? scriptPane : cameraPane,
              ),
            ],
          ),
          Positioned(
            top: firstH - 16,
            left: 0,
            right: 0,
            height: 32,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onVerticalDragUpdate: (details) {
                final nextRatio =
                    ((firstH + details.delta.dy) / totalH).clamp(0.35, 0.65);
                ctrl.updateSettings(settings.copyWith(splitRatio: nextRatio));
              },
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    height: 2,
                    color: ctrl.isPlaying && settings.pureBlackBehindCamera
                        ? A3eynColors.accentOrange.withValues(alpha: 0.28)
                        : A3eynColors.gold.withValues(alpha: 0.65),
                  ),
                  _buildDividerLensBeacon(),
                ],
              ),
            ),
          ),
        ],
      );
    }
  }

  Widget _buildDividerLensBeacon() {
    return AnimatedBuilder(
      animation: _ambientPulseCtrl,
      builder: (context, _) {
        final glow = 0.35 + (_ambientPulseCtrl.value * 0.45);
        return Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: A3eynColors.oledBlack,
            border: Border.all(color: A3eynColors.accentOrange, width: 2.2),
            boxShadow: [
              BoxShadow(
                color: A3eynColors.accentOrange.withValues(alpha: glow),
                blurRadius: 14,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Center(
            child: Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: A3eynColors.gold,
              ),
            ),
          ),
        );
      },
    );
  }

  /// النصف المخصص لوضع الكاميرا أمام الآيباد أو التابلت
  Widget _buildCameraPlacementHalf({
    required double paneW,
    required double paneH,
    required PrompterSettings settings,
    required bool isSideBySide,
  }) {
    final activeFilming = ctrl.isPlaying || ctrl.isCountingDown;

    // أثناء التصوير الفعلي: يتحول النصف الموجود خلف الكاميرا إلى اللون الأسود النقي لمنع أي انعكاس ضوئي على العدسة
    if (activeFilming && settings.pureBlackBehindCamera) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => ctrl.togglePlay(useCountdownIfAtStart: false),
        child: Container(
          color: A3eynColors.oledBlack,
          padding: const EdgeInsets.all(20),
          alignment: Alignment.center,
          child: Opacity(
            opacity: 0.26,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.videocam_rounded,
                  color: A3eynColors.secondarySilver,
                  size: 28,
                ),
                const SizedBox(height: 6),
                const Text(
                  'منطقة الكاميرا معتمة لمنع انعكاس الإضاءة',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: A3eynTheme.uiFont,
                    fontSize: 12,
                    color: A3eynColors.secondarySilver,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _formatTime(ctrl.elapsedSeconds),
                  style: const TextStyle(
                    fontFamily: A3eynTheme.uiFont,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: A3eynColors.gold,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // وضع المعايرة قبل بدء التصوير: هدف بصري واضح لتموضع الكاميرا أمام التابلت + زر بدء التصوير الفوري
    return Container(
      decoration: BoxDecoration(
        color: A3eynColors.oledBlack,
        gradient: RadialGradient(
          center: Alignment.center,
          radius: 0.85,
          colors: [
            A3eynColors.primaryNavy.withValues(alpha: 0.50),
            A3eynColors.oledBlack,
          ],
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 82),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // دوائر هدف تموضع عدسة الكاميرا المتحركة
              AnimatedBuilder(
                animation: _ambientPulseCtrl,
                builder: (context, _) {
                  final scale = 0.96 + (_ambientPulseCtrl.value * 0.08);
                  return Transform.scale(
                    scale: scale,
                    child: Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: A3eynColors.primaryNavy.withValues(alpha: 0.72),
                        border: Border.all(
                          color: A3eynColors.gold,
                          width: 2.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: A3eynColors.accentOrange.withValues(alpha: 0.25),
                            blurRadius: 24,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: A3eynColors.accentOrange.withValues(alpha: 0.7),
                                width: 1.5,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.camera_alt_rounded,
                            size: 36,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              const Text(
                'منطقة وضع الكاميرا أمام التابلت',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: A3eynTheme.uiFont,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: const Text(
                  'ضع الكاميرا أمام هذا النصف من الشاشة وحاذِ العدسة قرب المؤشر المضيء في المنتصف، وعند بدء التصوير سينطفئ هذا النصف تلقائياً لمنع أي وهج ضوئي.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: A3eynTheme.uiFont,
                    fontSize: 12.5,
                    height: 1.55,
                    color: A3eynColors.secondarySilver,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  StudioButton(
                    label: 'بدء التصوير الآن',
                    icon: Icons.videocam_rounded,
                    glowing: true,
                    onPressed: () => ctrl.startWithCountdown(),
                  ),
                  StudioButton(
                    label: 'تبديل موضعي النصفين',
                    icon: Icons.swap_horiz_rounded,
                    variant: StudioButtonVariant.gold,
                    onPressed: () => ctrl.swapSplitHalves(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  StudioChip(
                    label: 'تقسيم جانبي (يمين ويسار)',
                    icon: Icons.vertical_split_rounded,
                    selected: isSideBySide,
                    onTap: () => ctrl.updateSettings(
                      settings.copyWith(splitAxis: SplitAxisMode.sideBySide),
                    ),
                  ),
                  StudioChip(
                    label: 'تقسيم طولي (أعلى وأسفل)',
                    icon: Icons.horizontal_split_rounded,
                    selected: !isSideBySide,
                    onTap: () => ctrl.updateSettings(
                      settings.copyWith(splitAxis: SplitAxisMode.topBottom),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==================== وضع الشاشة الكاملة ====================
  Widget _buildSingleFullStage({
    required double stageW,
    required double stageH,
    required PrompterSettings settings,
    required PrompterThemePalette palette,
    required Matrix4 mirrorMatrix,
  }) {
    return _buildScriptReadingRegion(
      regionW: stageW,
      regionH: stageH,
      settings: settings,
      palette: palette,
      mirrorMatrix: mirrorMatrix,
      hugCameraSide: false,
      cameraIsOnRightInRtl: false,
    );
  }

  // ==================== مسرح القراءة النشط مع المؤثرات البؤرية ====================
  Widget _buildScriptReadingRegion({
    required double regionW,
    required double regionH,
    required PrompterSettings settings,
    required PrompterThemePalette palette,
    required Matrix4 mirrorMatrix,
    required bool hugCameraSide,
    required bool cameraIsOnRightInRtl,
  }) {
    final eyeRatio = (!settings.splitScreenCameraMode &&
            settings.rigMode == RigMountMode.directMount &&
            settings.lensEdgePosition == LensEdgePosition.top)
        ? 0.24
        : (!settings.splitScreenCameraMode &&
                settings.rigMode == RigMountMode.directMount &&
                settings.lensEdgePosition == LensEdgePosition.bottom)
            ? 0.72
            : settings.eyeLineVerticalPos;

    final eyeLineY = eyeRatio * regionH;
    final bandHeight = (settings.fontSize * settings.lineHeight * 1.65)
        .clamp(70.0, regionH * 0.36);

    final widthFactor = settings.splitScreenCameraMode
        ? settings.eyeZoneWidthFactor.clamp(0.72, 0.96)
        : settings.eyeZoneWidthFactor;
    final columnWidth = (regionW * widthFactor).clamp(220.0, regionW);

    Alignment columnAlign = Alignment.center;
    if (hugCameraSide) {
      // تقريب عمود النص نحو الخط الفاصل حيث تقف عدسة الكاميرا لتثبيت نظرة العين
      columnAlign =
          cameraIsOnRightInRtl ? Alignment.centerRight : Alignment.centerLeft;
    } else if (!settings.splitScreenCameraMode) {
      if (settings.lensEdgePosition == LensEdgePosition.right) {
        columnAlign = Alignment.centerRight;
      } else if (settings.lensEdgePosition == LensEdgePosition.left) {
        columnAlign = Alignment.centerLeft;
      }
    }

    return Stack(
      children: [
        // ١. النص المتدفق مع عكس المرآة ودعم اللمس والتكبير
        Transform(
          alignment: Alignment.center,
          transform: mirrorMatrix,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => ctrl.togglePlay(useCountdownIfAtStart: false),
            onDoubleTap: () => setState(() => _hudVisible = !_hudVisible),
            onScaleStart: (_) {
              _pinchBaseFontSize = settings.fontSize;
            },
            onScaleUpdate: (details) {
              if ((details.scale - 1.0).abs() > 0.04) {
                final nextSize =
                    (_pinchBaseFontSize * details.scale).clamp(24.0, 110.0);
                ctrl.updateSettings(settings.copyWith(fontSize: nextSize));
              }
            },
            child: Align(
              alignment: columnAlign,
              child: SizedBox(
                width: columnWidth,
                height: regionH,
                child: Listener(
                  onPointerDown: (_) => _userTouchingScroll = true,
                  onPointerUp: (_) => _userTouchingScroll = false,
                  onPointerCancel: (_) => _userTouchingScroll = false,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (notif) {
                      if (_userTouchingScroll &&
                          _scrollController.hasClients &&
                          _scrollController.position.maxScrollExtent > 0) {
                        ctrl.reportScrollProgress(
                          _scrollController.offset /
                              _scrollController.position.maxScrollExtent,
                        );
                      }
                      return false;
                    },
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.only(
                        top: eyeLineY,
                        bottom: (regionH - eyeLineY).clamp(140.0, regionH),
                        left: 22,
                        right: 22,
                      ),
                      child: ScriptRichRenderer(
                        content: ctrl.activeScript.content,
                        settings: settings,
                        palette: palette,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),

        // ٢. تدرج التعتيم العلوي والسفلي لتركيز النظر في منطقة العدسة
        if (settings.focusDimming) ...[
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: (eyeLineY - bandHeight * 0.42).clamp(0.0, regionH),
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      palette.background.withValues(alpha: 0.92),
                      palette.background.withValues(alpha: 0.60),
                      palette.background.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: (eyeLineY + bandHeight * 0.68).clamp(0.0, regionH),
            left: 0,
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      palette.background.withValues(alpha: 0.0),
                      palette.background.withValues(alpha: 0.65),
                      palette.background.withValues(alpha: 0.93),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],

        // ٣. شريط التركيز البؤري المتوهج (Laser Reading Focus Zone)
        Positioned(
          top: (eyeLineY - bandHeight * 0.34).clamp(10.0, regionH - 80),
          left: 0,
          right: 0,
          height: bandHeight,
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _ambientPulseCtrl,
              builder: (context, _) {
                final glowAlpha = settings.cinemaEffects
                    ? (0.04 + _ambientPulseCtrl.value * 0.04)
                    : 0.03;
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 24),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.symmetric(
                          horizontal: BorderSide(
                            color: palette.focusBandColor.withValues(alpha: 0.45),
                            width: 1.6,
                          ),
                        ),
                        color: palette.focusBandColor.withValues(alpha: glowAlpha),
                        boxShadow: settings.cinemaEffects
                            ? [
                                BoxShadow(
                                  color: palette.focusBandColor
                                      .withValues(alpha: 0.12),
                                  blurRadius: 18,
                                ),
                              ]
                            : null,
                      ),
                    ),
                    Positioned(
                      right: 18,
                      child: Icon(
                        Icons.play_arrow_rounded,
                        color: palette.focusBandColor,
                        size: 28,
                      ),
                    ),
                    Positioned(
                      left: 18,
                      child: Transform.flip(
                        flipX: true,
                        child: Icon(
                          Icons.play_arrow_rounded,
                          color: palette.focusBandColor,
                          size: 28,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),

        // ٤. مقبض تحريك مستوى خط العدسة عمودياً باللمس (أعلى حافة الشريط بدون تداخل)
        if (_hudVisible && settings.showHudOverlay)
          Positioned(
            top: (eyeLineY - bandHeight * 0.34 - 40).clamp(72.0, regionH - 120),
            left: 24,
            child: GestureDetector(
              onVerticalDragUpdate: (details) {
                final nextRatio =
                    ((eyeLineY + details.delta.dy) / regionH).clamp(0.18, 0.78);
                ctrl.updateSettings(
                  settings.copyWith(
                    eyeLineVerticalPos: nextRatio,
                    lensEdgePosition: LensEdgePosition.center,
                  ),
                );
              },
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: A3eynColors.primaryNavy.withValues(alpha: 0.90),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: A3eynColors.gold, width: 1.2),
                ),
                child: const Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.swap_vert_rounded,
                        size: 16,
                        color: A3eynColors.gold,
                      ),
                      SizedBox(width: 5),
                      Text(
                        'مستوى العدسة',
                        textHeightBehavior: TextHeightBehavior(
                          applyHeightToFirstAscent: false,
                          applyHeightToLastDescent: false,
                        ),
                        style: TextStyle(
                          fontFamily: A3eynTheme.uiFont,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          height: 1.15,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCinemaCountdownOverlay({
    required PrompterSettings settings,
    required Matrix4 mirrorMatrix,
  }) {
    final total = settings.countdownSeconds <= 0 ? 3 : settings.countdownSeconds;
    final progress = (ctrl.countdownRemaining / total).clamp(0.0, 1.0);

    return Container(
      color: Colors.black.withValues(alpha: 0.76),
      child: Transform(
        alignment: Alignment.center,
        transform: mirrorMatrix,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 184,
                height: 184,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 184,
                      height: 184,
                      child: CustomPaint(
                        painter: _CountdownRingPainter(progress: progress),
                      ),
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      transitionBuilder: (child, anim) => ScaleTransition(
                        scale: anim,
                        child: FadeTransition(opacity: anim, child: child),
                      ),
                      child: Text(
                        '${ctrl.countdownRemaining}',
                        key: ValueKey<int>(ctrl.countdownRemaining),
                        style: const TextStyle(
                          fontFamily: A3eynTheme.uiFont,
                          fontSize: 78,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'استعد وثبّت نظرك باتجاه عدسة الكاميرا',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: A3eynTheme.uiFont,
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: A3eynColors.gold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBroadcastHud(PrompterSettings settings) {
    final estTotal =
        ctrl.activeScript.estimatedDurationSeconds(wpm: settings.estimatedWpm);
    final progressPct = (ctrl.scrollProgress * 100).round();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: A3eynColors.primaryNavy.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: A3eynColors.borderSubtle),
        boxShadow: const [
          BoxShadow(color: Colors.black45, blurRadius: 14, offset: Offset(0, 4)),
        ],
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              StudioButton(
                label: 'العودة للاستوديو',
                icon: Icons.arrow_forward_rounded,
                variant: StudioButtonVariant.secondary,
                height: 36,
                fontSize: 12.5,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                onPressed: _closeStage,
              ),
              const SizedBox(width: 10),
              StudioRecPulseBadge(isRecording: ctrl.isPlaying),
              const SizedBox(width: 10),
              StudioWaveformVisualizer(
                active: ctrl.isPlaying,
                level: settings.voiceScrollEnabled ? ctrl.micLevel : 0.45,
                height: 24,
                barCount: 11,
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (settings.splitScreenCameraMode)
                _hudMetricChip(
                  Icons.vertical_split_rounded,
                  'تقسيم الشاشة للكاميرا',
                  accent: A3eynColors.accentOrange,
                ),
              _hudMetricChip(
                Icons.timer_outlined,
                '${_formatTime(ctrl.elapsedSeconds)} من ${_formatTime(estTotal)}',
              ),
              _hudMetricChip(
                Icons.speed_rounded,
                '${settings.estimatedWpm} كلمة/دقيقة',
              ),
              _hudMetricChip(
                Icons.donut_large_rounded,
                'الإنجاز $progressPct٪',
              ),
              if (ctrl.wifiServerRunning)
                StudioChip(
                  label: 'التحكم اللاسلكي (${ctrl.connectedRemoteClients})',
                  icon: Icons.qr_code_2_rounded,
                  selected: ctrl.connectedRemoteClients > 0,
                  accentColor: A3eynColors.emerald,
                  height: 34,
                  onTap: () => _showQuickQrSheet(context),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _hudMetricChip(IconData icon, String label, {Color? accent}) {
    final c = accent ?? A3eynColors.gold;
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: A3eynColors.deepStudioBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.withValues(alpha: 0.40)),
      ),
      child: Center(
        widthFactor: 1.0,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: c),
            const SizedBox(width: 6),
            Text(
              label,
              textHeightBehavior: const TextHeightBehavior(
                applyHeightToFirstAscent: false,
                applyHeightToLastDescent: false,
              ),
              style: const TextStyle(
                fontFamily: A3eynTheme.uiFont,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1.15,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomControlDock(
      BuildContext context, PrompterSettings settings) {
    final markers = ctrl.activeScript.extractMarkers();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: A3eynColors.primaryNavy.withValues(alpha: 0.93),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: A3eynColors.borderSubtle),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 20, offset: Offset(0, 8)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // شريط الانتقال السريع بين مشاهد النص
          if (markers.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    const Text(
                      'الانتقال السريع:',
                      style: TextStyle(
                        fontFamily: A3eynTheme.uiFont,
                        fontSize: 12,
                        color: A3eynColors.secondarySilver,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    for (final m in markers)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: StudioChip(
                          label: m.label,
                          height: 32,
                          accentColor: A3eynColors.gold,
                          onTap: () => ctrl.jumpToRatio(m.progressRatio),
                        ),
                      ),
                  ],
                ),
              ),
            ),

          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              // ١. زر بدء التصوير / الإيقاف المؤقت
              StudioButton(
                label: ctrl.isPlaying ? 'إيقاف مؤقت' : 'بدء التصوير',
                icon: ctrl.isPlaying
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                variant: ctrl.isPlaying
                    ? StudioButtonVariant.danger
                    : StudioButtonVariant.primary,
                glowing: true,
                height: 46,
                onPressed: () => ctrl.togglePlay(),
              ),

              // ٢. إعادة من البداية
              StudioIconButton(
                icon: Icons.replay_rounded,
                tooltip: 'إعادة النص من البداية',
                size: 46,
                onPressed: () => ctrl.restart(),
              ),

              // ٣. تفعيل / إيقاف تقسيم الشاشة لنصفين للكاميرا
              StudioButton(
                label: settings.splitScreenCameraMode
                    ? 'إلغاء تقسيم الشاشة'
                    : 'تقسيم الشاشة للكاميرا',
                icon: Icons.vertical_split_rounded,
                variant: settings.splitScreenCameraMode
                    ? StudioButtonVariant.gold
                    : StudioButtonVariant.secondary,
                height: 46,
                fontSize: 13.5,
                onPressed: () => ctrl.toggleSplitScreenCameraMode(),
              ),

              // ٤. تبديل موضعي النصفين عند تفعيل التقسيم
              if (settings.splitScreenCameraMode)
                StudioButton(
                  label: 'تبديل النصفين',
                  icon: Icons.swap_horiz_rounded,
                  variant: StudioButtonVariant.secondary,
                  height: 46,
                  fontSize: 13.5,
                  onPressed: () => ctrl.swapSplitHalves(),
                ),

              // ٥. عكس المرآة للزجاج العاكس
              StudioButton(
                label: _mirrorLabel(settings.mirrorMode),
                icon: Icons.flip_rounded,
                variant: settings.mirrorMode != MirrorMode.none
                    ? StudioButtonVariant.gold
                    : StudioButtonVariant.secondary,
                height: 46,
                fontSize: 13.5,
                onPressed: () => ctrl.cycleMirrorMode(),
              ),

              // ٦. التحكم المتمركز بالسرعة
              _buildStepperControl(
                title: 'السرعة ${settings.scrollSpeed.round()}',
                onDecrease: () => ctrl.adjustSpeed(-8.0),
                onIncrease: () => ctrl.adjustSpeed(8.0),
              ),

              // ٧. التحكم المتمركز بحجم الخط
              _buildStepperControl(
                title: 'الخط ${settings.fontSize.round()}',
                onDecrease: () => ctrl.adjustFontSize(-4.0),
                onIncrease: () => ctrl.adjustFontSize(4.0),
              ),

              // ٨. التتبع الصوتي الذكي
              StudioIconButton(
                icon: Icons.mic_rounded,
                tooltip: 'التتبع الصوتي الذكي',
                size: 46,
                isActive: settings.voiceScrollEnabled,
                activeColor: A3eynColors.emerald,
                onPressed: () async {
                  final ok = await ctrl.toggleVoiceScroll();
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'يرجى منح صلاحية المايكروفون لتفعيل التتبع الصوتي الذكي',
                        ),
                      ),
                    );
                  }
                },
              ),

              // ٩. رمز التحكم من الهاتف
              StudioIconButton(
                icon: Icons.qr_code_scanner_rounded,
                tooltip: 'التحكم اللاسلكي عبر الهاتف',
                size: 46,
                isActive: ctrl.connectedRemoteClients > 0,
                activeColor: A3eynColors.gold,
                onPressed: () => _showQuickQrSheet(context),
              ),

              // ١٠. إخفاء الأزرار للتصوير الصافي
              StudioIconButton(
                icon: Icons.visibility_off_outlined,
                tooltip: 'إخفاء شريط التحكم (انقر مرتين للإظهار)',
                size: 46,
                onPressed: () => setState(() => _hudVisible = false),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepperControl({
    required String title,
    required VoidCallback onDecrease,
    required VoidCallback onIncrease,
  }) {
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: A3eynColors.deepStudioBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: A3eynColors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          StudioIconButton(
            icon: Icons.remove_rounded,
            size: 34,
            onPressed: onDecrease,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Center(
              child: Text(
                title,
                textAlign: TextAlign.center,
                textHeightBehavior: const TextHeightBehavior(
                  applyHeightToFirstAscent: false,
                  applyHeightToLastDescent: false,
                ),
                style: const TextStyle(
                  fontFamily: A3eynTheme.uiFont,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          StudioIconButton(
            icon: Icons.add_rounded,
            size: 34,
            onPressed: onIncrease,
          ),
        ],
      ),
    );
  }

  void _showQuickQrSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: A3eynColors.primaryNavy,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final url = ctrl.wifiServerUrl;
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'التحكم اللاسلكي الكامل من الهاتف (بدون إنترنت)',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: A3eynTheme.uiFont,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'امسح الرمز بكاميرا هاتفك المتصل بنفس الشبكة المحلية للتحكم في السرعة وتقسيم الشاشة وتعديل النص عن بُعد',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: A3eynTheme.uiFont,
                  fontSize: 13,
                  color: A3eynColors.secondarySilver,
                ),
              ),
              const SizedBox(height: 18),
              QrCodeBox(data: url, size: 190),
              const SizedBox(height: 14),
              SelectableText(
                url.isEmpty ? 'جاري تهيئة عنوان الشبكة المحلية...' : url,
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontFamily: A3eynTheme.uiFont,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: A3eynColors.gold,
                ),
              ),
              const SizedBox(height: 14),
            ],
          ),
        );
      },
    );
  }

  String _mirrorLabel(MirrorMode mode) {
    switch (mode) {
      case MirrorMode.none:
        return 'قراءة طبيعية';
      case MirrorMode.horizontal:
        return 'عكس للزجاج';
      case MirrorMode.vertical:
        return 'عكس عمودي';
      case MirrorMode.both:
        return 'تدوير ١٨٠°';
    }
  }

  String _formatTime(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }
}

class _CountdownRingPainter extends CustomPainter {
  final double progress;

  _CountdownRingPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 8;

    final bgPaint = Paint()
      ..color = A3eynColors.borderSubtle.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8;
    canvas.drawCircle(center, radius, bgPaint);

    final glowPaint = Paint()
      ..color = A3eynColors.accentOrange.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);

    final fgPaint = Paint()
      ..shader = const SweepGradient(
        colors: [A3eynColors.gold, A3eynColors.accentOrange, A3eynColors.gold],
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;

    final sweep = 2 * math.pi * progress;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweep,
      false,
      glowPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweep,
      false,
      fgPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CountdownRingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
