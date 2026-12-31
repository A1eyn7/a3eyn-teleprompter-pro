import 'package:material_ui/material_ui.dart';
import '../models/prompter_models.dart';
import '../theme/a3eyn_theme.dart';

/// عارض النصوص الاحترافي مع تلوين وسوم الإخراج والكلمات المميزة بـ *نجمتين* وتوسيط متوازن للشارات
class ScriptRichRenderer extends StatelessWidget {
  final String content;
  final PrompterSettings settings;
  final PrompterThemePalette palette;
  final double scaleFactor;

  const ScriptRichRenderer({
    super.key,
    required this.content,
    required this.settings,
    required this.palette,
    this.scaleFactor = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final lines = content.split('\n');
    final effectiveFontSize = settings.fontSize * scaleFactor;
    final selectedFont = settings.fontChoice.fontFamily;

    return Column(
      crossAxisAlignment: _crossAxisForAlign(settings.textAlign),
      children: [
        for (int i = 0; i < lines.length; i++)
          _buildLineWidget(lines[i], effectiveFontSize, selectedFont),
      ],
    );
  }

  CrossAxisAlignment _crossAxisForAlign(TextAlign align) {
    switch (align) {
      case TextAlign.left:
        return CrossAxisAlignment.end;
      case TextAlign.center:
        return CrossAxisAlignment.center;
      default:
        return CrossAxisAlignment.start;
    }
  }

  Widget _buildLineWidget(String rawLine, double fontSize, String fontFamily) {
    final trimmed = rawLine.trim();
    if (trimmed.isEmpty) {
      return SizedBox(height: fontSize * 0.60);
    }

    // شريط الوقفة الإخراجية [وقفة ...]
    final pauseOnlyMatch =
        RegExp(r'^\[(وقفة|pause)([^\]]*)\]$', caseSensitive: false)
            .firstMatch(trimmed);
    if (pauseOnlyMatch != null) {
      final detail = (pauseOnlyMatch.group(2) ?? '').trim();
      final badgeText = detail.isEmpty
          ? 'وقفة قصيرة • حافظ على تواصلك البصري مع العدسة'
          : 'وقفة $detail • حافظ على ثبات نظرك في العدسة';

      return Padding(
        padding: EdgeInsets.symmetric(vertical: fontSize * 0.34),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: (fontSize * 0.48).clamp(14.0, 28.0),
            vertical: (fontSize * 0.18).clamp(6.0, 14.0),
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                A3eynColors.gold.withValues(alpha: 0.22),
                A3eynColors.gold.withValues(alpha: 0.08),
              ],
            ),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: A3eynColors.gold.withValues(alpha: 0.72),
              width: 1.4,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.pause_circle_filled_rounded,
                color: A3eynColors.gold,
                size: (fontSize * 0.52).clamp(16.0, 34.0),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  badgeText,
                  textAlign: TextAlign.center,
                  textHeightBehavior: const TextHeightBehavior(
                    applyHeightToFirstAscent: false,
                    applyHeightToLastDescent: false,
                  ),
                  style: TextStyle(
                    fontFamily: A3eynTheme.uiFont,
                    fontSize: (fontSize * 0.42).clamp(13.0, 30.0),
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: A3eynColors.gold,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // شارة عنوان المشهد المستقل على سطر منفرد مثل [مقدمة جاذبة]
    final standaloneCueMatch = RegExp(r'^\[([^\]]+)\]$').firstMatch(trimmed);
    if (standaloneCueMatch != null) {
      final cueLabel = standaloneCueMatch.group(1)!.trim();
      final cueColor = _colorForCue(cueLabel);
      return Padding(
        padding: EdgeInsets.only(top: fontSize * 0.25, bottom: fontSize * 0.24),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: (fontSize * 0.42).clamp(12.0, 24.0),
            vertical: (fontSize * 0.14).clamp(5.0, 12.0),
          ),
          decoration: BoxDecoration(
            color: cueColor.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: cueColor, width: 1.5),
            boxShadow: settings.cinemaEffects
                ? [
                    BoxShadow(
                      color: cueColor.withValues(alpha: 0.22),
                      blurRadius: 12,
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                _iconForCue(cueLabel),
                size: (fontSize * 0.46).clamp(14.0, 28.0),
                color: cueColor,
              ),
              const SizedBox(width: 7),
              Text(
                cueLabel,
                textAlign: TextAlign.center,
                textHeightBehavior: const TextHeightBehavior(
                  applyHeightToFirstAscent: false,
                  applyHeightToLastDescent: false,
                ),
                style: TextStyle(
                  fontFamily: A3eynTheme.uiFont,
                  fontSize: (fontSize * 0.46).clamp(13.5, 32.0),
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                  color: cueColor,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final spans = _parseRichSpans(rawLine, fontSize);

    return Padding(
      padding: EdgeInsets.only(bottom: fontSize * 0.30),
      child: RichText(
        textAlign: settings.textAlign,
        textDirection: TextDirection.rtl,
        text: TextSpan(
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: fontSize,
            height: settings.lineHeight,
            fontWeight: settings.fontWeight,
            color: palette.primaryText,
          ),
          children: spans,
        ),
      ),
    );
  }

  List<InlineSpan> _parseRichSpans(String text, double fontSize) {
    final spans = <InlineSpan>[];
    final tokenRegex = RegExp(r'\[([^\]]+)\]|\*([^*]+)\*');
    int cursor = 0;

    for (final match in tokenRegex.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }

      final bracketCue = match.group(1);
      final starredWord = match.group(2);

      if (bracketCue != null) {
        final cueColor = _colorForCue(bracketCue);
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              padding: EdgeInsets.symmetric(
                horizontal: (fontSize * 0.28).clamp(9.0, 18.0),
                vertical: (fontSize * 0.08).clamp(3.0, 8.0),
              ),
              decoration: BoxDecoration(
                color: cueColor.withValues(alpha: 0.20),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: cueColor, width: 1.3),
              ),
              child: Text(
                bracketCue,
                textAlign: TextAlign.center,
                textHeightBehavior: const TextHeightBehavior(
                  applyHeightToFirstAscent: false,
                  applyHeightToLastDescent: false,
                ),
                style: TextStyle(
                  fontFamily: A3eynTheme.uiFont,
                  fontSize: (fontSize * 0.45).clamp(12.5, 32.0),
                  fontWeight: FontWeight.w700,
                  color: cueColor,
                  height: 1.15,
                ),
              ),
            ),
          ),
        );
      } else if (starredWord != null) {
        spans.add(
          TextSpan(
            text: starredWord,
            style: TextStyle(
              color: palette.emphasisText,
              fontWeight: FontWeight.w700,
              shadows: settings.cinemaEffects
                  ? [
                      Shadow(
                        color: palette.emphasisText.withValues(alpha: 0.45),
                        blurRadius: 10,
                      ),
                    ]
                  : null,
            ),
          ),
        );
      }

      cursor = match.end;
    }

    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }

    return spans;
  }

  Color _colorForCue(String cue) {
    final lower = cue.toLowerCase();
    if (lower.contains('مقدمة') ||
        lower.contains('هوك') ||
        lower.contains('hook') ||
        lower.contains('افتتاح')) {
      return A3eynColors.accentOrange;
    }
    if (lower.contains('دعوة') ||
        lower.contains('ختام') ||
        lower.contains('خاتمة') ||
        lower.contains('cta') ||
        lower.contains('طلب')) {
      return A3eynColors.emerald;
    }
    if (lower.contains('قيمة') ||
        lower.contains('فكرة') ||
        lower.contains('محور') ||
        lower.contains('نتيجة') ||
        lower.contains('value')) {
      return A3eynColors.gold;
    }
    if (lower.contains('وقفة') || lower.contains('pause')) {
      return A3eynColors.gold;
    }
    return A3eynColors.skyInfo;
  }

  IconData _iconForCue(String cue) {
    final lower = cue.toLowerCase();
    if (lower.contains('مقدمة') || lower.contains('هوك')) {
      return Icons.bolt_rounded;
    }
    if (lower.contains('دعوة') || lower.contains('خاتمة') || lower.contains('cta')) {
      return Icons.ads_click_rounded;
    }
    if (lower.contains('قيمة') || lower.contains('فكرة') || lower.contains('محور')) {
      return Icons.auto_awesome_rounded;
    }
    return Icons.record_voice_over_rounded;
  }
}
