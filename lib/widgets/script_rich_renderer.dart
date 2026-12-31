import 'package:material_ui/material_ui.dart';
import '../models/prompter_models.dart';
import '../theme/a3eyn_theme.dart';

/// يعرض سطور السكريبت مع تمييز وسوم الإخراج الملونة مثل [هوك]، [قيمة]، [CTA]، [وقفة]، والكلمات المحاطة بـ *نجمتين*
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

    return Column(
      crossAxisAlignment: _crossAxisForAlign(settings.textAlign),
      children: [
        for (int i = 0; i < lines.length; i++)
          _buildLineWidget(lines[i], effectiveFontSize),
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

  Widget _buildLineWidget(String rawLine, double fontSize) {
    final trimmed = rawLine.trim();
    if (trimmed.isEmpty) {
      return SizedBox(height: fontSize * 0.65);
    }

    // فحص سطر الوقفة الكامل [وقفة ...] أو [PAUSE]
    final pauseOnlyMatch =
        RegExp(r'^\[(وقفة|pause)([^\]]*)\]$', caseSensitive: false)
            .firstMatch(trimmed);
    if (pauseOnlyMatch != null) {
      final detail = (pauseOnlyMatch.group(2) ?? '').trim();
      return Padding(
        padding: EdgeInsets.symmetric(vertical: fontSize * 0.32),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: fontSize * 0.45,
            vertical: fontSize * 0.14,
          ),
          decoration: BoxDecoration(
            color: A3eynColors.gold.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: A3eynColors.gold.withValues(alpha: 0.65),
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.pause_circle_filled_rounded,
                color: A3eynColors.gold,
                size: fontSize * 0.55,
              ),
              SizedBox(width: fontSize * 0.2),
              Text(
                detail.isEmpty ? 'وقفة تنفّس وتثبيت نظر بالعدسة' : 'وقفة $detail',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: (fontSize * 0.46).clamp(13.0, 42.0),
                  fontWeight: FontWeight.w700,
                  color: A3eynColors.gold,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // بناء الفقرة الغنية بالوسوم والكلمات المشددة *...*
    final spans = _parseRichSpans(rawLine, fontSize);

    return Padding(
      padding: EdgeInsets.only(bottom: fontSize * 0.28),
      child: RichText(
        textAlign: settings.textAlign,
        textDirection: TextDirection.rtl,
        text: TextSpan(
          style: TextStyle(
            fontFamily: 'Cairo',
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
                horizontal: (fontSize * 0.30).clamp(8.0, 20.0),
                vertical: (fontSize * 0.08).clamp(2.0, 8.0),
              ),
              decoration: BoxDecoration(
                color: cueColor.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: cueColor, width: 1.5),
              ),
              child: Text(
                bracketCue,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: (fontSize * 0.52).clamp(13.0, 44.0),
                  fontWeight: FontWeight.w800,
                  color: cueColor,
                  height: 1.2,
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
              fontWeight: FontWeight.w900,
              decoration: TextDecoration.underline,
              decorationColor: palette.emphasisText.withValues(alpha: 0.55),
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
    if (lower.contains('هوك') || lower.contains('hook')) {
      return A3eynColors.accentOrange;
    }
    if (lower.contains('cta') || lower.contains('طلب') || lower.contains('ختام')) {
      return A3eynColors.emerald;
    }
    if (lower.contains('قيمة') || lower.contains('value') || lower.contains('نتيجة')) {
      return A3eynColors.gold;
    }
    if (lower.contains('وقفة') || lower.contains('pause')) {
      return A3eynColors.gold;
    }
    return const Color(0xFF38BDF8);
  }
}
