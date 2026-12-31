import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../models/prompter_models.dart';
import '../state/prompter_controller.dart';
import '../theme/a3eyn_theme.dart';
import '../widgets/qr_code_box.dart';
import '../widgets/script_rich_renderer.dart';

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
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  final FocusNode _keyboardFocusNode = FocusNode();

  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  StreamSubscription<RemoteScrollEvent>? _remoteScrollSub;

  bool _hudVisible = true;
  bool _userTouchingScroll = false;
  double _pinchBaseFontSize = 52.0;

  PrompterController get ctrl => widget.controller;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    ctrl.addListener(_onControllerChanged);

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
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
        break;
      case RemoteScrollAction.nudgeDown:
        final target = (_scrollController.offset + event.value).clamp(0.0, maxExtent);
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
        );
        if (maxExtent > 0) ctrl.reportScrollProgress(target / maxExtent);
        break;
      case RemoteScrollAction.nudgeUp:
        final target = (_scrollController.offset - event.value).clamp(0.0, maxExtent);
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
        );
        if (maxExtent > 0) ctrl.reportScrollProgress(target / maxExtent);
        break;
      case RemoteScrollAction.jumpToRatio:
        final target = (event.value * maxExtent).clamp(0.0, maxExtent);
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 260),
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
    if (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.pageDown) {
      if (ctrl.isPlaying) {
        ctrl.adjustSpeed(-6.0);
      } else {
        ctrl.nudgeScroll(140.0);
      }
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
    _scrollController.dispose();
    _keyboardFocusNode.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Alignment _columnAlignmentForLens(LensEdgePosition pos) {
    switch (pos) {
      case LensEdgePosition.right:
        return Alignment.centerRight;
      case LensEdgePosition.left:
        return Alignment.centerLeft;
      default:
        return Alignment.center;
    }
  }

  double _effectiveEyeLineY(PrompterSettings s) {
    if (s.rigMode == RigMountMode.directMount) {
      if (s.lensEdgePosition == LensEdgePosition.top) {
        return 0.22;
      }
      if (s.lensEdgePosition == LensEdgePosition.bottom) {
        return 0.72;
      }
    }
    return s.eyeLineVerticalPos;
  }

  @override
  Widget build(BuildContext context) {
    final settings = ctrl.settings;
    final palette = PrompterThemePalette.of(settings.colorTheme);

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
              final screenW = constraints.maxWidth;
              final screenH = constraints.maxHeight;
              final eyeLineY = _effectiveEyeLineY(settings) * screenH;
              final bandHeight = (settings.fontSize * settings.lineHeight * 1.65)
                  .clamp(68.0, screenH * 0.34);
              final columnWidth =
                  (screenW * settings.eyeZoneWidthFactor).clamp(260.0, screenW);

              final mirrorMatrix = Matrix4.diagonal3Values(
                settings.mirrorX ? -1.0 : 1.0,
                settings.mirrorY ? -1.0 : 1.0,
                1.0,
              );

              return Stack(
                children: [
                  // ١. مسرح النص مع عكس المرآة ومعايرة عرض نظر عدسة DJI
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
                              (_pinchBaseFontSize * details.scale).clamp(26.0, 110.0);
                          ctrl.updateSettings(settings.copyWith(fontSize: nextSize));
                        }
                      },
                      child: Align(
                        alignment: _columnAlignmentForLens(settings.lensEdgePosition),
                        child: SizedBox(
                          width: columnWidth,
                          height: screenH,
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
                                  bottom: (screenH - eyeLineY).clamp(140.0, screenH),
                                  left: 24,
                                  right: 24,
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

                  // ٢. قناع التعتيم خارج منطقة النظر (Focus Dimming Vignette)
                  if (settings.focusDimming) ...[
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: (eyeLineY - bandHeight * 0.45).clamp(0.0, screenH),
                      child: IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                palette.background.withValues(alpha: 0.90),
                                palette.background.withValues(alpha: 0.62),
                                palette.background.withValues(alpha: 0.0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: (eyeLineY + bandHeight * 0.65).clamp(0.0, screenH),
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
                                palette.background.withValues(alpha: 0.92),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],

                  // ٣. مؤشر خط عدسة DJI البؤري (Laser Eye-Line Focus Guide)
                  Positioned(
                    top: (eyeLineY - bandHeight * 0.35).clamp(12.0, screenH - 80),
                    left: 0,
                    right: 0,
                    height: bandHeight,
                    child: IgnorePointer(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.symmetric(
                                horizontal: BorderSide(
                                  color: palette.focusBandColor.withValues(alpha: 0.36),
                                  width: 1.5,
                                ),
                              ),
                              color: palette.focusBandColor.withValues(alpha: 0.04),
                            ),
                          ),
                          Positioned(
                            right: 8,
                            child: Icon(
                              Icons.play_arrow_rounded,
                              color: palette.focusBandColor,
                              size: 34,
                            ),
                          ),
                          Positioned(
                            left: 8,
                            child: Transform.flip(
                              flipX: true,
                              child: Icon(
                                Icons.play_arrow_rounded,
                                color: palette.focusBandColor,
                                size: 34,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ٤. مقبض سحب سريع لضبط ارتفاع خط النظر باللمس على التابلت
                  if (_hudVisible && settings.showHudOverlay)
                    Positioned(
                      top: (eyeLineY - 22).clamp(16.0, screenH - 120),
                      left: 12,
                      child: GestureDetector(
                        onVerticalDragUpdate: (details) {
                          final nextRatio =
                              ((eyeLineY + details.delta.dy) / screenH)
                                  .clamp(0.16, 0.80);
                          ctrl.updateSettings(
                            settings.copyWith(
                              eyeLineVerticalPos: nextRatio,
                              lensEdgePosition: LensEdgePosition.center,
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: A3eynColors.primaryNavy.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: A3eynColors.gold, width: 1.2),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.drag_indicator_rounded,
                                  size: 16, color: A3eynColors.gold),
                              SizedBox(width: 4),
                              Text(
                                'مستوى العدسة',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  // ٥. شاشة العد التنازلي السينمائي (تنعكس أيضاً مع المرآة ليقرأها المذيع في الزجاج العاكس!)
                  if (ctrl.isCountingDown)
                    Positioned.fill(
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.72),
                        child: Transform(
                          alignment: Alignment.center,
                          transform: mirrorMatrix,
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 170,
                                  height: 170,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: A3eynColors.primaryNavy,
                                    border: Border.all(
                                      color: A3eynColors.accentOrange,
                                      width: 6,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: A3eynColors.accentOrange
                                            .withValues(alpha: 0.45),
                                        blurRadius: 36,
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    '${ctrl.countdownRemaining}',
                                    style: const TextStyle(
                                      fontFamily: 'Cairo',
                                      fontSize: 82,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                const Text(
                                  'ثبّت نظرك في عدسة DJI 4P',
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                    color: A3eynColors.gold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                  // ٦. فلاش كلاكيت المزامنة البصري والصوتي لكاميرا DJI
                  if (ctrl.showClapperFlash)
                    Positioned.fill(
                      child: Container(
                        color: Colors.white,
                        alignment: Alignment.center,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 36,
                            vertical: 20,
                          ),
                          decoration: BoxDecoration(
                            color: A3eynColors.accentOrange,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'DJI SYNC SLATE • @a3eyn',
                            style: TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),

                  // ٧. شريط معلومات علوي مصغّر (HUD) — غير معكوس لسهولة تحكم المشغّل
                  if (_hudVisible && settings.showHudOverlay)
                    Positioned(
                      top: 12,
                      left: 16,
                      right: 16,
                      child: SafeArea(
                        bottom: false,
                        child: _buildTopStatusHud(settings),
                      ),
                    ),

                  // ٨. لوحة التحكم السفلية العائمة للتابلت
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

                  // زر صغير لإظهار الـ HUD إذا تم إخفاؤه بنقرتين
                  if (!_hudVisible)
                    Positioned(
                      bottom: 16,
                      left: 16,
                      child: Opacity(
                        opacity: 0.45,
                        child: IconButton.filled(
                          style: IconButton.styleFrom(
                            backgroundColor: A3eynColors.primaryNavy,
                          ),
                          onPressed: () => setState(() => _hudVisible = true),
                          icon: const Icon(Icons.visibility_rounded,
                              color: Colors.white),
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

  Widget _buildTopStatusHud(PrompterSettings settings) {
    final estTotal =
        ctrl.activeScript.estimatedDurationSeconds(wpm: settings.estimatedWpm);
    final progressPct = (ctrl.scrollProgress * 100).round();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: A3eynColors.primaryNavy.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: A3eynColors.borderSubtle),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 6,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: _closeStage,
                icon: const Icon(Icons.arrow_forward_rounded, color: Colors.white),
                tooltip: 'رجوع للاستوديو',
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: settings.rigMode == RigMountMode.beamSplitter
                      ? A3eynColors.accentOrange.withValues(alpha: 0.2)
                      : A3eynColors.gold.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: settings.rigMode == RigMountMode.beamSplitter
                        ? A3eynColors.accentOrange
                        : A3eynColors.gold,
                  ),
                ),
                child: Text(
                  settings.rigMode == RigMountMode.beamSplitter
                      ? 'زجاج عاكس DJI (Mirror)'
                      : 'تثبيت مباشر قرب العدسة',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (settings.voiceScrollEnabled)
                Container(
                  margin: const EdgeInsets.only(left: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: ctrl.isVoiceActivelySpeaking
                        ? A3eynColors.emerald.withValues(alpha: 0.22)
                        : Colors.white10,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: ctrl.isVoiceActivelySpeaking
                          ? A3eynColors.emerald
                          : Colors.white24,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.graphic_eq_rounded,
                        size: 15,
                        color: ctrl.isVoiceActivelySpeaking
                            ? A3eynColors.emerald
                            : A3eynColors.secondarySilver,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        ctrl.isVoiceActivelySpeaking ? 'يسمع صوتك' : 'بانتظار صوتك',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              _hudMetricChip(
                Icons.timer_outlined,
                '${_formatTime(ctrl.elapsedSeconds)} / ${_formatTime(estTotal)}',
              ),
              const SizedBox(width: 8),
              _hudMetricChip(Icons.speed_rounded, '${settings.estimatedWpm} ك/د'),
              const SizedBox(width: 8),
              _hudMetricChip(Icons.percent_rounded, '$progressPct%'),
              if (ctrl.wifiServerRunning) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => _showQuickQrSheet(context),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: A3eynColors.emerald.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: A3eynColors.emerald),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.qr_code_2_rounded,
                            size: 16, color: A3eynColors.emerald),
                        const SizedBox(width: 4),
                        Text(
                          'ريموت متصل (${ctrl.connectedRemoteClients})',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _hudMetricChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black38,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: A3eynColors.gold),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomControlDock(BuildContext context, PrompterSettings settings) {
    final markers = ctrl.activeScript.extractMarkers();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: A3eynColors.primaryNavy.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: A3eynColors.borderSubtle),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 18, offset: Offset(0, 6)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // أزرار القفز السريع لأقسام السكريبت (هوك / قيمة / CTA)
          if (markers.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    const Text(
                      'قفز سريع:',
                      style: TextStyle(
                        fontSize: 12,
                        color: A3eynColors.secondarySilver,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    for (final m in markers)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ActionChip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: A3eynColors.deepStudioBg,
                          side: const BorderSide(color: A3eynColors.gold),
                          label: Text(
                            m.label,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          onPressed: () => ctrl.jumpToRatio(m.progressRatio),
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
            runSpacing: 8,
            children: [
              // زر التشغيل / الإيقاف الرئيسي
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: ctrl.isPlaying
                      ? A3eynColors.burgundy
                      : A3eynColors.accentOrange,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                ),
                onPressed: () => ctrl.togglePlay(),
                icon: Icon(
                  ctrl.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 26,
                ),
                label: Text(ctrl.isPlaying ? 'إيقاف مؤقت' : 'تشغيل التلقين'),
              ),

              // إعادة للبداية
              IconButton.filledTonal(
                onPressed: () => ctrl.restart(),
                tooltip: 'إعادة للبداية',
                icon: const Icon(Icons.replay_rounded),
              ),

              // عكس المرآة 4 اتجاهات
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(
                    color: settings.mirrorMode != MirrorMode.none
                        ? A3eynColors.accentOrange
                        : A3eynColors.borderSubtle,
                  ),
                ),
                onPressed: () => ctrl.cycleMirrorMode(),
                icon: const Icon(Icons.flip_rounded, size: 18),
                label: Text(_mirrorLabel(settings.mirrorMode)),
              ),

              // تبديل وضع الزجاج العاكس / التثبيت المباشر
              OutlinedButton.icon(
                onPressed: () {
                  final next = settings.rigMode == RigMountMode.beamSplitter
                      ? RigMountMode.directMount
                      : RigMountMode.beamSplitter;
                  ctrl.applyRigMountMode(next);
                },
                icon: const Icon(Icons.videocam_rounded,
                    size: 18, color: A3eynColors.gold),
                label: Text(
                  settings.rigMode == RigMountMode.beamSplitter
                      ? 'وضع الزجاج'
                      : 'وضع مباشر',
                ),
              ),

              // التحكم بالسرعة
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(
                  color: A3eynColors.deepStudioBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: A3eynColors.borderSubtle),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => ctrl.adjustSpeed(-8.0),
                      icon: const Icon(Icons.remove_rounded, size: 18),
                    ),
                    Text(
                      'السرعة ${settings.scrollSpeed.round()}',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => ctrl.adjustSpeed(8.0),
                      icon: const Icon(Icons.add_rounded, size: 18),
                    ),
                  ],
                ),
              ),

              // التحكم بحجم الخط
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: A3eynColors.deepStudioBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: A3eynColors.borderSubtle),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => ctrl.adjustFontSize(-4.0),
                      icon: const Icon(Icons.text_decrease_rounded, size: 18),
                    ),
                    Text(
                      '${settings.fontSize.round()}pt',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => ctrl.adjustFontSize(4.0),
                      icon: const Icon(Icons.text_increase_rounded, size: 18),
                    ),
                  ],
                ),
              ),

              // التمرير الصوتي الذكي
              IconButton.filledTonal(
                style: IconButton.styleFrom(
                  backgroundColor: settings.voiceScrollEnabled
                      ? A3eynColors.emerald
                      : A3eynColors.cardNavy,
                ),
                onPressed: () async {
                  final ok = await ctrl.toggleVoiceScroll();
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('يرجى السماح بصلاحية المايكروفون لتفعيل التمرير الصوتي'),
                      ),
                    );
                  }
                },
                tooltip: 'التمرير الصوتي الذكي',
                icon: const Icon(Icons.mic_rounded),
              ),

              // كود QR للتحكم من الموبايل
              IconButton.filledTonal(
                style: IconButton.styleFrom(
                  backgroundColor: A3eynColors.cardNavy,
                ),
                onPressed: () => _showQuickQrSheet(context),
                tooltip: 'ريموت الموبايل عبر Wi-Fi QR',
                icon: const Icon(Icons.qr_code_scanner_rounded,
                    color: A3eynColors.gold),
              ),

              // إخفاء شريط الأدوات للتصوير الصافي
              IconButton(
                onPressed: () => setState(() => _hudVisible = false),
                tooltip: 'إخفاء الأزرار (نقر مزدوج للإظهار)',
                icon: const Icon(Icons.visibility_off_outlined,
                    color: A3eynColors.secondarySilver),
              ),
            ],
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
                'ريموت المخرج اللاسلكي عبر Wi-Fi (بدون إنترنت)',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'امسح الكود بكاميرا موبايلك المتصل بنفس شبكة الـ Wi-Fi أو نقطة اتصال التابلت للتحكم الكامل وتعديل النص عن بُعد',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: A3eynColors.secondarySilver,
                ),
              ),
              const SizedBox(height: 18),
              QrCodeBox(data: url, size: 190),
              const SizedBox(height: 14),
              SelectableText(
                url.isEmpty ? 'جاري تشغيل الخادم المحلي...' : url,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: A3eynColors.gold,
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  String _mirrorLabel(MirrorMode mode) {
    switch (mode) {
      case MirrorMode.none:
        return 'عادي';
      case MirrorMode.horizontal:
        return 'مرآة أفقية';
      case MirrorMode.vertical:
        return 'مرآة عمودية';
      case MirrorMode.both:
        return 'دوران 180°';
    }
  }

  String _formatTime(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }
}
