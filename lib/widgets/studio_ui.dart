import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../theme/a3eyn_theme.dart';

enum StudioButtonVariant {
  primary,   // برتقالي @a3eyn متدرج مع توهج
  gold,      // ذهبي احترافي بإطار مضيء
  danger,    // أحمر استوديو للإيقاف والتسجيل
  emerald,   // أخضر زمردي للميزات المتصلة
  secondary, // كحلي مرتفع بإطار أنيق
  ghost,     // شفاف خفيف
}

/// زر استوديو عربي متمركز هندسياً 100% أفقياً وعمودياً مع مؤثرات ضغط وتوهج ولمس
class StudioButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final StudioButtonVariant variant;
  final double height;
  final double fontSize;
  final EdgeInsetsGeometry padding;
  final bool expand;
  final bool glowing;

  const StudioButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.variant = StudioButtonVariant.primary,
    this.height = 48,
    this.fontSize = 14.5,
    this.padding = const EdgeInsets.symmetric(horizontal: 18),
    this.expand = false,
    this.glowing = false,
  });

  @override
  State<StudioButton> createState() => _StudioButtonState();
}

class _StudioButtonState extends State<StudioButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final style = _resolveVisuals(widget.variant, enabled);

    Widget buttonBody = AnimatedScale(
      scale: _pressed && enabled ? 0.965 : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        height: widget.height,
        padding: widget.padding,
        decoration: BoxDecoration(
          gradient: style.gradient,
          color: style.gradient == null ? style.backgroundColor : null,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _pressed ? Colors.white54 : style.borderColor,
            width: style.borderWidth,
          ),
          boxShadow: (widget.glowing || widget.variant == StudioButtonVariant.primary) && enabled
              ? [
                  BoxShadow(
                    color: style.glowColor.withValues(alpha: _pressed ? 0.42 : 0.26),
                    blurRadius: _pressed ? 18 : 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Center(
          widthFactor: widget.expand ? null : 1.0,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (widget.icon != null) ...[
                Icon(
                  widget.icon,
                  size: widget.fontSize + 4.5,
                  color: style.foregroundColor,
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  textHeightBehavior: const TextHeightBehavior(
                    applyHeightToFirstAscent: false,
                    applyHeightToLastDescent: false,
                  ),
                  style: TextStyle(
                    fontFamily: A3eynTheme.uiFont,
                    fontSize: widget.fontSize,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                    color: style.foregroundColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (widget.expand) {
      buttonBody = SizedBox(width: double.infinity, child: buttonBody);
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: enabled
            ? () {
                HapticFeedback.lightImpact();
                widget.onPressed?.call();
              }
            : null,
        child: buttonBody,
      ),
    );
  }

  _ButtonVisualStyle _resolveVisuals(StudioButtonVariant v, bool enabled) {
    if (!enabled) {
      return const _ButtonVisualStyle(
        backgroundColor: Color(0xFF162338),
        foregroundColor: Colors.white38,
        borderColor: Colors.white12,
        borderWidth: 1.0,
        glowColor: Colors.transparent,
      );
    }
    switch (v) {
      case StudioButtonVariant.primary:
        return const _ButtonVisualStyle(
          gradient: LinearGradient(
            colors: [Color(0xFFFF8133), A3eynColors.accentOrangeDeep],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          backgroundColor: A3eynColors.accentOrange,
          foregroundColor: Colors.white,
          borderColor: Color(0xFFFF9E64),
          borderWidth: 1.1,
          glowColor: A3eynColors.accentOrange,
        );
      case StudioButtonVariant.gold:
        return _ButtonVisualStyle(
          gradient: LinearGradient(
            colors: [
              A3eynColors.gold.withValues(alpha: 0.24),
              A3eynColors.cardNavy,
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          backgroundColor: A3eynColors.cardNavy,
          foregroundColor: const Color(0xFFFFE082),
          borderColor: A3eynColors.gold,
          borderWidth: 1.3,
          glowColor: A3eynColors.gold,
        );
      case StudioButtonVariant.danger:
        return const _ButtonVisualStyle(
          gradient: LinearGradient(
            colors: [Color(0xFFDC2626), Color(0xFF991B1B)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          backgroundColor: A3eynColors.crimsonRec,
          foregroundColor: Colors.white,
          borderColor: Color(0xFFF87171),
          borderWidth: 1.1,
          glowColor: A3eynColors.crimsonRec,
        );
      case StudioButtonVariant.emerald:
        return _ButtonVisualStyle(
          backgroundColor: A3eynColors.emerald.withValues(alpha: 0.20),
          foregroundColor: const Color(0xFF6EE7B7),
          borderColor: A3eynColors.emerald,
          borderWidth: 1.2,
          glowColor: A3eynColors.emerald,
        );
      case StudioButtonVariant.secondary:
        return const _ButtonVisualStyle(
          backgroundColor: A3eynColors.cardNavy,
          foregroundColor: Colors.white,
          borderColor: A3eynColors.borderSubtle,
          borderWidth: 1.1,
          glowColor: A3eynColors.primaryNavy,
        );
      case StudioButtonVariant.ghost:
        return _ButtonVisualStyle(
          backgroundColor: Colors.white.withValues(alpha: 0.05),
          foregroundColor: A3eynColors.secondarySilver,
          borderColor: Colors.white12,
          borderWidth: 1.0,
          glowColor: Colors.transparent,
        );
    }
  }
}

class _ButtonVisualStyle {
  final Gradient? gradient;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color borderColor;
  final double borderWidth;
  final Color glowColor;

  const _ButtonVisualStyle({
    this.gradient,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.borderColor,
    required this.borderWidth,
    required this.glowColor,
  });
}

/// زر أيقونة دائري/مربع متمركز بدقة مع مؤثر ضغط ناعم
class StudioIconButton extends StatefulWidget {
  final IconData icon;
  final String? tooltip;
  final VoidCallback? onPressed;
  final Color? activeColor;
  final bool isActive;
  final double size;

  const StudioIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.activeColor,
    this.isActive = false,
    this.size = 42,
  });

  @override
  State<StudioIconButton> createState() => _StudioIconButtonState();
}

class _StudioIconButtonState extends State<StudioIconButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final accent = widget.activeColor ?? A3eynColors.accentOrange;
    Widget box = AnimatedScale(
      scale: _pressed ? 0.92 : 1.0,
      duration: const Duration(milliseconds: 100),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        width: widget.size,
        height: widget.size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: widget.isActive
              ? accent.withValues(alpha: 0.22)
              : A3eynColors.cardNavy,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: widget.isActive ? accent : A3eynColors.borderSubtle,
            width: widget.isActive ? 1.4 : 1.0,
          ),
        ),
        child: Icon(
          widget.icon,
          size: widget.size * 0.48,
          color: widget.isActive ? accent : Colors.white,
        ),
      ),
    );

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      box = Tooltip(message: widget.tooltip!, child: box);
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onPressed?.call();
      },
      child: box,
    );
  }
}

/// شريحة اختيار عربية متمركزة تماماً في المنتصف (بديل احترافي لـ ChoiceChip و ActionChip)
class StudioChip extends StatefulWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;
  final double height;

  const StudioChip({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.selected = false,
    this.accentColor = A3eynColors.accentOrange,
    this.height = 38,
  });

  @override
  State<StudioChip> createState() => _StudioChipState();
}

class _StudioChipState extends State<StudioChip> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.selected
        ? widget.accentColor
        : A3eynColors.deepStudioBg;
    final fg = widget.selected ? Colors.white : A3eynColors.secondarySilver;
    final border = widget.selected
        ? widget.accentColor
        : A3eynColors.borderSubtle;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 100),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: widget.height,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: border, width: widget.selected ? 1.4 : 1.0),
            boxShadow: widget.selected
                ? [
                    BoxShadow(
                      color: widget.accentColor.withValues(alpha: 0.28),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Center(
            widthFactor: 1.0,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, size: 15.5, color: fg),
                  const SizedBox(width: 6),
                ],
                Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  textHeightBehavior: const TextHeightBehavior(
                    applyHeightToFirstAscent: false,
                    applyHeightToLastDescent: false,
                  ),
                  style: TextStyle(
                    fontFamily: A3eynTheme.uiFont,
                    fontSize: 12.5,
                    fontWeight: widget.selected ? FontWeight.w700 : FontWeight.w600,
                    height: 1.15,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class StudioSegmentItem<T> {
  final T value;
  final String label;
  final IconData? icon;

  const StudioSegmentItem({
    required this.value,
    required this.label,
    this.icon,
  });
}

/// شريط تبديل مقسم متمركز هندسياً (بديل احترافي عن SegmentedButton)
class StudioSegmentedBar<T> extends StatelessWidget {
  final List<StudioSegmentItem<T>> items;
  final T selectedValue;
  final ValueChanged<T> onChanged;
  final double height;

  const StudioSegmentedBar({
    super.key,
    required this.items,
    required this.selectedValue,
    required this.onChanged,
    this.height = 42,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: A3eynColors.deepStudioBg,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: A3eynColors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in items)
            _buildSegment(item, item.value == selectedValue),
        ],
      ),
    );
  }

  Widget _buildSegment(StudioSegmentItem<T> item, bool active) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onChanged(item.value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: active ? A3eynColors.accentOrange : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (item.icon != null) ...[
                Icon(
                  item.icon,
                  size: 16,
                  color: active ? Colors.white : A3eynColors.secondarySilver,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                item.label,
                textAlign: TextAlign.center,
                textHeightBehavior: const TextHeightBehavior(
                  applyHeightToFirstAscent: false,
                  applyHeightToLastDescent: false,
                ),
                style: TextStyle(
                  fontFamily: A3eynTheme.uiFont,
                  fontSize: 12.5,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                  height: 1.15,
                  color: active ? Colors.white : A3eynColors.secondarySilver,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// شارة استوديو نابضة لحالة التصوير النشط (● قيد التصوير)
class StudioRecPulseBadge extends StatefulWidget {
  final bool isRecording;
  final String activeText;
  final String idleText;

  const StudioRecPulseBadge({
    super.key,
    required this.isRecording,
    this.activeText = 'قيد التصوير',
    this.idleText = 'وضع الاستعداد',
  });

  @override
  State<StudioRecPulseBadge> createState() => _StudioRecPulseBadgeState();
}

class _StudioRecPulseBadgeState extends State<StudioRecPulseBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulseCtrl,
      builder: (context, _) {
        final alpha = widget.isRecording
            ? (0.45 + (_pulseCtrl.value * 0.55))
            : 0.45;
        final dotColor = widget.isRecording
            ? A3eynColors.crimsonRec
            : A3eynColors.gold;

        return Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: widget.isRecording
                ? A3eynColors.crimsonRec.withValues(alpha: 0.18)
                : Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: dotColor.withValues(alpha: 0.75),
              width: 1.2,
            ),
          ),
          child: Center(
            widthFactor: 1.0,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: dotColor.withValues(alpha: alpha),
                    boxShadow: widget.isRecording
                        ? [
                            BoxShadow(
                              color: A3eynColors.crimsonRec
                                  .withValues(alpha: alpha * 0.8),
                              blurRadius: 8,
                              spreadRadius: 1.5,
                            ),
                          ]
                        : null,
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  widget.isRecording ? widget.activeText : widget.idleText,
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
      },
    );
  }
}

/// مؤثر موجات صوتية استوديو حي يتفاعل مع الصوت وحالة التشغيل
class StudioWaveformVisualizer extends StatefulWidget {
  final bool active;
  final double level; // 0.0 .. 1.0
  final Color color;
  final int barCount;
  final double height;

  const StudioWaveformVisualizer({
    super.key,
    required this.active,
    this.level = 0.25,
    this.color = A3eynColors.accentOrange,
    this.barCount = 15,
    this.height = 28,
  });

  @override
  State<StudioWaveformVisualizer> createState() =>
      _StudioWaveformVisualizerState();
}

class _StudioWaveformVisualizerState extends State<StudioWaveformVisualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        return SizedBox(
          width: widget.barCount * 5.5,
          height: widget.height,
          child: CustomPaint(
            painter: _WaveformBarsPainter(
              phase: _anim.value * 2 * math.pi,
              active: widget.active,
              level: widget.level,
              color: widget.color,
              barCount: widget.barCount,
            ),
          ),
        );
      },
    );
  }
}

class _WaveformBarsPainter extends CustomPainter {
  final double phase;
  final bool active;
  final double level;
  final Color color;
  final int barCount;

  _WaveformBarsPainter({
    required this.phase,
    required this.active,
    required this.level,
    required this.color,
    required this.barCount,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = active ? color : color.withValues(alpha: 0.30)
      ..style = PaintingStyle.fill;

    final spacing = size.width / barCount;
    final barW = (spacing * 0.56).clamp(2.2, 4.5);

    for (int i = 0; i < barCount; i++) {
      double factor = 0.20;
      if (active) {
        final wave1 = math.sin(phase + i * 0.62);
        final wave2 = math.cos(phase * 1.4 - i * 0.41);
        final energy = (0.35 + level * 0.95).clamp(0.28, 1.0);
        factor = (0.22 + ((wave1 + wave2 + 2.0) / 4.0) * 0.78 * energy)
            .clamp(0.18, 1.0);
      }
      final barH = size.height * factor;
      final x = i * spacing + (spacing - barW) / 2;
      final y = (size.height - barH) / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, barW, barH),
          const Radius.circular(99),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WaveformBarsPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.active != active ||
      oldDelegate.level != level;
}

/// زوايا إطار كاميرا سينمائية احترافية (Viewfinder Frame Brackets)
class StudioViewfinderCorners extends StatelessWidget {
  final Color color;
  final double cornerLength;
  final double strokeWidth;

  const StudioViewfinderCorners({
    super.key,
    this.color = A3eynColors.gold,
    this.cornerLength = 24,
    this.strokeWidth = 2.2,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _ViewfinderPainter(
          color: color.withValues(alpha: 0.45),
          len: cornerLength,
          stroke: strokeWidth,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _ViewfinderPainter extends CustomPainter {
  final Color color;
  final double len;
  final double stroke;

  _ViewfinderPainter({
    required this.color,
    required this.len,
    required this.stroke,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = stroke
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const m = 14.0;
    // أعلى اليسار
    canvas.drawLine(const Offset(m, m), Offset(m + len, m), p);
    canvas.drawLine(const Offset(m, m), Offset(m, m + len), p);
    // أعلى اليمين
    canvas.drawLine(Offset(size.width - m, m), Offset(size.width - m - len, m), p);
    canvas.drawLine(Offset(size.width - m, m), Offset(size.width - m, m + len), p);
    // أسفل اليسار
    canvas.drawLine(Offset(m, size.height - m), Offset(m + len, size.height - m), p);
    canvas.drawLine(Offset(m, size.height - m), Offset(m, size.height - m - len), p);
    // أسفل اليمين
    canvas.drawLine(
        Offset(size.width - m, size.height - m),
        Offset(size.width - m - len, size.height - m),
        p);
    canvas.drawLine(
        Offset(size.width - m, size.height - m),
        Offset(size.width - m, size.height - m - len),
        p);
  }

  @override
  bool shouldRepaint(covariant _ViewfinderPainter oldDelegate) => false;
}
