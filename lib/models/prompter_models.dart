import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../theme/a3eyn_theme.dart';

/// وضع تثبيت التابلت مع الكاميرا
enum RigMountMode {
  beamSplitter, // زجاج عاكس أمام العدسة (عكس أفقي للنص + خلفية سوداء معتمة)
  directMount,  // تثبيت مباشر أمام أو قرب الكاميرا (قراءة طبيعية بدون عكس)
}

/// اتجاه تقسيم الشاشة لنصفين عند وضع الكاميرا أمام الآيباد أو التابلت
enum SplitAxisMode {
  sideBySide, // تقسيم جانبي: نصف أيمن ونصف أيسر (مثالي للوضع الأفقي للتابلت)
  topBottom,  // تقسيم طولي: نصف علوي ونصف سفلي (مثالي للوضع العمودي للتابلت)
}

/// وضع عكس النص (٤ اتجاهات)
enum MirrorMode {
  none,       // قراءة طبيعية
  horizontal, // عكس أفقي للزجاج العاكس
  vertical,   // عكس عمودي
  both,       // تدوير كامل ١٨٠ درجة
}

/// موقع عدسة الكاميرا بالنسبة لشاشة التابلت في الوضع الكامل
enum LensEdgePosition {
  center, // منتصف الشاشة
  top,    // أعلى الشاشة
  bottom, // أسفل الشاشة
  right,  // يمين الشاشة
  left,   // يسار الشاشة
}

/// معايرة المسافة بين المتحدث وعدسة الكاميرا لمنع تشتت حركة العين
enum DjiDistancePreset {
  close07m,  // مسافة قريبة (٧٠ سم)
  medium13m, // مسافة متوسطة (١٫٣ متر)
  far22m,    // مسافة بعيدة (٢٫٢ متر فأكثر)
  custom,    // تخصيص يدوي
}

/// الخط العربي المختار لشاشة التلقين
enum PrompterFontChoice {
  ibmPlex, // خط آي بي إم العربي المتوازن
  tajawal, // خط تجوّل الانسيابي
  cairo,   // خط القاهرة العريض
}

extension PrompterFontChoiceExt on PrompterFontChoice {
  String get fontFamily {
    switch (this) {
      case PrompterFontChoice.ibmPlex:
        return 'IBMPlexSansArabic';
      case PrompterFontChoice.tajawal:
        return 'Tajawal';
      case PrompterFontChoice.cairo:
        return 'Cairo';
    }
  }

  String get arabicLabel {
    switch (this) {
      case PrompterFontChoice.ibmPlex:
        return 'آي بي إم العربي';
      case PrompterFontChoice.tajawal:
        return 'تجوّل الاحترافي';
      case PrompterFontChoice.cairo:
        return 'القاهرة العريض';
    }
  }
}

/// السمة اللونية لشاشة التلقين
enum PrompterColorTheme {
  oledStudio,     // أسود نقي مع نص أبيض ناصع
  cinemaYellow,   // أسود نقي مع نص أصفر عالي التباين
  broadcastGreen, // أسود نقي مع نص أخضر تلفزيوني
  navyDirect,     // كحلي داكن مريح للعين
}

class PrompterThemePalette {
  final Color background;
  final Color primaryText;
  final Color emphasisText;
  final Color focusBandColor;
  final String label;

  const PrompterThemePalette({
    required this.background,
    required this.primaryText,
    required this.emphasisText,
    required this.focusBandColor,
    required this.label,
  });

  static PrompterThemePalette of(PrompterColorTheme theme) {
    switch (theme) {
      case PrompterColorTheme.oledStudio:
        return const PrompterThemePalette(
          background: A3eynColors.oledBlack,
          primaryText: Colors.white,
          emphasisText: A3eynColors.accentOrange,
          focusBandColor: A3eynColors.accentOrange,
          label: 'أسود نقي وأبيض ناصع',
        );
      case PrompterColorTheme.cinemaYellow:
        return const PrompterThemePalette(
          background: A3eynColors.oledBlack,
          primaryText: Color(0xFFFFEA00),
          emphasisText: Color(0xFFFF741F),
          focusBandColor: Color(0xFFFFEA00),
          label: 'أصفر سينمائي عالي التباين',
        );
      case PrompterColorTheme.broadcastGreen:
        return const PrompterThemePalette(
          background: A3eynColors.oledBlack,
          primaryText: Color(0xFF00E676),
          emphasisText: A3eynColors.gold,
          focusBandColor: Color(0xFF00E676),
          label: 'أخضر بث تلفزيوني',
        );
      case PrompterColorTheme.navyDirect:
        return const PrompterThemePalette(
          background: Color(0xFF08111E),
          primaryText: Color(0xFFF8FAFC),
          emphasisText: A3eynColors.gold,
          focusBandColor: A3eynColors.accentOrange,
          label: 'كحلي داكن مريح للعين',
        );
    }
  }
}

class PrompterSettings {
  final RigMountMode rigMode;
  final MirrorMode mirrorMode;
  final LensEdgePosition lensEdgePosition;
  final DjiDistancePreset djiDistancePreset;
  final PrompterFontChoice fontChoice;

  // خاصية تقسيم الشاشة لنصفين لوضع الكاميرا أمام الآيباد أو التابلت
  final bool splitScreenCameraMode;
  final SplitAxisMode splitAxis;
  final bool cameraOnFirstHalf; // true: الكاميرا في النصف الأول (الأيمن/العلوي)، false: في النصف الثاني
  final double splitRatio; // 0.35 .. 0.65 (الافتراضي 0.50 = نصفين متساويين)
  final bool pureBlackBehindCamera; // إعتام كامل خلف الكاميرا أثناء التصوير لمنع انعكاس الضوء

  // إعدادات النص والتمرير والمؤثرات
  final double scrollSpeed;
  final int targetDurationSeconds;
  final double fontSize;
  final double fontWeightValue;
  final double lineHeight;
  final double eyeZoneWidthFactor;
  final double eyeLineVerticalPos;
  final bool focusDimming;
  final bool cinemaEffects; // المؤثرات البصرية والضوئية وحلقة العد التنازلي
  final int countdownSeconds;
  final bool djiClapperSync;
  final bool maxBrightnessOnPrompt;
  final bool voiceScrollEnabled;
  final double voiceThreshold;
  final bool bluetoothVolumeRemote;
  final PrompterColorTheme colorTheme;
  final TextAlign textAlign;
  final bool showHudOverlay;
  final bool loopScript;

  const PrompterSettings({
    this.rigMode = RigMountMode.directMount,
    this.mirrorMode = MirrorMode.none,
    this.lensEdgePosition = LensEdgePosition.center,
    this.djiDistancePreset = DjiDistancePreset.medium13m,
    this.fontChoice = PrompterFontChoice.ibmPlex,
    this.splitScreenCameraMode = false,
    this.splitAxis = SplitAxisMode.sideBySide,
    this.cameraOnFirstHalf = true,
    this.splitRatio = 0.50,
    this.pureBlackBehindCamera = true,
    this.scrollSpeed = 68.0,
    this.targetDurationSeconds = 0,
    this.fontSize = 48.0,
    this.fontWeightValue = 700.0,
    this.lineHeight = 1.62,
    this.eyeZoneWidthFactor = 0.72,
    this.eyeLineVerticalPos = 0.38,
    this.focusDimming = true,
    this.cinemaEffects = true,
    this.countdownSeconds = 3,
    this.djiClapperSync = true,
    this.maxBrightnessOnPrompt = true,
    this.voiceScrollEnabled = false,
    this.voiceThreshold = 0.15,
    this.bluetoothVolumeRemote = true,
    this.colorTheme = PrompterColorTheme.oledStudio,
    this.textAlign = TextAlign.center,
    this.showHudOverlay = true,
    this.loopScript = false,
  });

  bool get mirrorX =>
      mirrorMode == MirrorMode.horizontal || mirrorMode == MirrorMode.both;
  bool get mirrorY =>
      mirrorMode == MirrorMode.vertical || mirrorMode == MirrorMode.both;

  FontWeight get fontWeight {
    if (fontWeightValue >= 750) return FontWeight.w700;
    if (fontWeightValue >= 600) return FontWeight.w600;
    return FontWeight.w500;
  }

  int get estimatedWpm => (75 + (scrollSpeed * 0.95)).round().clamp(70, 260);

  PrompterSettings copyWith({
    RigMountMode? rigMode,
    MirrorMode? mirrorMode,
    LensEdgePosition? lensEdgePosition,
    DjiDistancePreset? djiDistancePreset,
    PrompterFontChoice? fontChoice,
    bool? splitScreenCameraMode,
    SplitAxisMode? splitAxis,
    bool? cameraOnFirstHalf,
    double? splitRatio,
    bool? pureBlackBehindCamera,
    double? scrollSpeed,
    int? targetDurationSeconds,
    double? fontSize,
    double? fontWeightValue,
    double? lineHeight,
    double? eyeZoneWidthFactor,
    double? eyeLineVerticalPos,
    bool? focusDimming,
    bool? cinemaEffects,
    int? countdownSeconds,
    bool? djiClapperSync,
    bool? maxBrightnessOnPrompt,
    bool? voiceScrollEnabled,
    double? voiceThreshold,
    bool? bluetoothVolumeRemote,
    PrompterColorTheme? colorTheme,
    TextAlign? textAlign,
    bool? showHudOverlay,
    bool? loopScript,
  }) {
    return PrompterSettings(
      rigMode: rigMode ?? this.rigMode,
      mirrorMode: mirrorMode ?? this.mirrorMode,
      lensEdgePosition: lensEdgePosition ?? this.lensEdgePosition,
      djiDistancePreset: djiDistancePreset ?? this.djiDistancePreset,
      fontChoice: fontChoice ?? this.fontChoice,
      splitScreenCameraMode:
          splitScreenCameraMode ?? this.splitScreenCameraMode,
      splitAxis: splitAxis ?? this.splitAxis,
      cameraOnFirstHalf: cameraOnFirstHalf ?? this.cameraOnFirstHalf,
      splitRatio: splitRatio ?? this.splitRatio,
      pureBlackBehindCamera:
          pureBlackBehindCamera ?? this.pureBlackBehindCamera,
      scrollSpeed: scrollSpeed ?? this.scrollSpeed,
      targetDurationSeconds:
          targetDurationSeconds ?? this.targetDurationSeconds,
      fontSize: fontSize ?? this.fontSize,
      fontWeightValue: fontWeightValue ?? this.fontWeightValue,
      lineHeight: lineHeight ?? this.lineHeight,
      eyeZoneWidthFactor: eyeZoneWidthFactor ?? this.eyeZoneWidthFactor,
      eyeLineVerticalPos: eyeLineVerticalPos ?? this.eyeLineVerticalPos,
      focusDimming: focusDimming ?? this.focusDimming,
      cinemaEffects: cinemaEffects ?? this.cinemaEffects,
      countdownSeconds: countdownSeconds ?? this.countdownSeconds,
      djiClapperSync: djiClapperSync ?? this.djiClapperSync,
      maxBrightnessOnPrompt:
          maxBrightnessOnPrompt ?? this.maxBrightnessOnPrompt,
      voiceScrollEnabled: voiceScrollEnabled ?? this.voiceScrollEnabled,
      voiceThreshold: voiceThreshold ?? this.voiceThreshold,
      bluetoothVolumeRemote:
          bluetoothVolumeRemote ?? this.bluetoothVolumeRemote,
      colorTheme: colorTheme ?? this.colorTheme,
      textAlign: textAlign ?? this.textAlign,
      showHudOverlay: showHudOverlay ?? this.showHudOverlay,
      loopScript: loopScript ?? this.loopScript,
    );
  }

  Map<String, dynamic> toJson() => {
        'rigMode': rigMode.name,
        'mirrorMode': mirrorMode.name,
        'lensEdgePosition': lensEdgePosition.name,
        'djiDistancePreset': djiDistancePreset.name,
        'fontChoice': fontChoice.name,
        'splitScreenCameraMode': splitScreenCameraMode,
        'splitAxis': splitAxis.name,
        'cameraOnFirstHalf': cameraOnFirstHalf,
        'splitRatio': splitRatio,
        'pureBlackBehindCamera': pureBlackBehindCamera,
        'scrollSpeed': scrollSpeed,
        'targetDurationSeconds': targetDurationSeconds,
        'fontSize': fontSize,
        'fontWeightValue': fontWeightValue,
        'lineHeight': lineHeight,
        'eyeZoneWidthFactor': eyeZoneWidthFactor,
        'eyeLineVerticalPos': eyeLineVerticalPos,
        'focusDimming': focusDimming,
        'cinemaEffects': cinemaEffects,
        'countdownSeconds': countdownSeconds,
        'djiClapperSync': djiClapperSync,
        'maxBrightnessOnPrompt': maxBrightnessOnPrompt,
        'voiceScrollEnabled': voiceScrollEnabled,
        'voiceThreshold': voiceThreshold,
        'bluetoothVolumeRemote': bluetoothVolumeRemote,
        'colorTheme': colorTheme.name,
        'textAlign': textAlign.name,
        'showHudOverlay': showHudOverlay,
        'loopScript': loopScript,
      };

  factory PrompterSettings.fromJson(Map<String, dynamic> json) {
    T parseEnum<T extends Enum>(List<T> values, String? raw, T fallback) {
      if (raw == null) return fallback;
      for (final v in values) {
        if (v.name == raw) return v;
      }
      return fallback;
    }

    return PrompterSettings(
      rigMode: parseEnum(
          RigMountMode.values, json['rigMode'] as String?, RigMountMode.directMount),
      mirrorMode: parseEnum(
          MirrorMode.values, json['mirrorMode'] as String?, MirrorMode.none),
      lensEdgePosition: parseEnum(LensEdgePosition.values,
          json['lensEdgePosition'] as String?, LensEdgePosition.center),
      djiDistancePreset: parseEnum(DjiDistancePreset.values,
          json['djiDistancePreset'] as String?, DjiDistancePreset.medium13m),
      fontChoice: parseEnum(PrompterFontChoice.values,
          json['fontChoice'] as String?, PrompterFontChoice.ibmPlex),
      splitScreenCameraMode: json['splitScreenCameraMode'] as bool? ?? false,
      splitAxis: parseEnum(SplitAxisMode.values, json['splitAxis'] as String?,
          SplitAxisMode.sideBySide),
      cameraOnFirstHalf: json['cameraOnFirstHalf'] as bool? ?? true,
      splitRatio: (json['splitRatio'] as num?)?.toDouble() ?? 0.50,
      pureBlackBehindCamera: json['pureBlackBehindCamera'] as bool? ?? true,
      scrollSpeed: (json['scrollSpeed'] as num?)?.toDouble() ?? 68.0,
      targetDurationSeconds:
          (json['targetDurationSeconds'] as num?)?.toInt() ?? 0,
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 48.0,
      fontWeightValue: (json['fontWeightValue'] as num?)?.toDouble() ?? 700.0,
      lineHeight: (json['lineHeight'] as num?)?.toDouble() ?? 1.62,
      eyeZoneWidthFactor:
          (json['eyeZoneWidthFactor'] as num?)?.toDouble() ?? 0.72,
      eyeLineVerticalPos:
          (json['eyeLineVerticalPos'] as num?)?.toDouble() ?? 0.38,
      focusDimming: json['focusDimming'] as bool? ?? true,
      cinemaEffects: json['cinemaEffects'] as bool? ?? true,
      countdownSeconds: (json['countdownSeconds'] as num?)?.toInt() ?? 3,
      djiClapperSync: json['djiClapperSync'] as bool? ?? true,
      maxBrightnessOnPrompt: json['maxBrightnessOnPrompt'] as bool? ?? true,
      voiceScrollEnabled: json['voiceScrollEnabled'] as bool? ?? false,
      voiceThreshold: (json['voiceThreshold'] as num?)?.toDouble() ?? 0.15,
      bluetoothVolumeRemote: json['bluetoothVolumeRemote'] as bool? ?? true,
      colorTheme: parseEnum(PrompterColorTheme.values,
          json['colorTheme'] as String?, PrompterColorTheme.oledStudio),
      textAlign: parseEnum(
          TextAlign.values, json['textAlign'] as String?, TextAlign.center),
      showHudOverlay: json['showHudOverlay'] as bool? ?? true,
      loopScript: json['loopScript'] as bool? ?? false,
    );
  }
}

class ScriptSectionMarker {
  final String label;
  final double progressRatio;
  final int lineIndex;

  const ScriptSectionMarker({
    required this.label,
    required this.progressRatio,
    required this.lineIndex,
  });

  Map<String, dynamic> toJson() => {
        'label': label,
        'progressRatio': progressRatio,
        'lineIndex': lineIndex,
      };
}

class ScriptDocument {
  final String id;
  final String title;
  final String category;
  final String content;
  final bool isFavorite;
  final int targetSeconds;
  final DateTime updatedAt;

  const ScriptDocument({
    required this.id,
    required this.title,
    required this.category,
    required this.content,
    this.isFavorite = false,
    this.targetSeconds = 55,
    required this.updatedAt,
  });

  static const List<String> defaultCategories = [
    'جميع النصوص',
    'مقاطع قصيرة',
    'محتوى تعليمي',
    'إعلان تسويقي',
    'فيديو طويل',
    'معايرة الكاميرا',
  ];

  int get wordCount {
    final cleaned = content
        .replaceAll(RegExp(r'\[[^\]]*\]'), ' ')
        .replaceAll('*', ' ')
        .trim();
    if (cleaned.isEmpty) return 0;
    return cleaned.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
  }

  int estimatedDurationSeconds({int wpm = 130}) {
    final words = wordCount;
    if (words == 0) return 0;
    final pauses = RegExp(r'\[(وقفة|pause)[^\]]*\]', caseSensitive: false)
        .allMatches(content)
        .length;
    return ((words / wpm) * 60).round() + (pauses * 2);
  }

  List<ScriptSectionMarker> extractMarkers() {
    final lines = content.split('\n');
    if (lines.isEmpty) return const [];
    final markers = <ScriptSectionMarker>[];
    final tagRegex = RegExp(r'\[([^\]]+)\]|^#{1,3}\s+(.+)$');
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;
      final match = tagRegex.firstMatch(line);
      if (match != null) {
        final rawTag = (match.group(1) ?? match.group(2) ?? '').trim();
        if (rawTag.isEmpty) continue;
        final lower = rawTag.toLowerCase();
        if (lower.startsWith('وقفة') || lower == 'pause') continue;
        final ratio = lines.length <= 1
            ? 0.0
            : (i / (lines.length - 1)).clamp(0.0, 1.0);
        markers.add(ScriptSectionMarker(
          label: rawTag,
          progressRatio: ratio,
          lineIndex: i,
        ));
      }
    }
    return markers;
  }

  ScriptDocument copyWith({
    String? id,
    String? title,
    String? category,
    String? content,
    bool? isFavorite,
    int? targetSeconds,
    DateTime? updatedAt,
  }) {
    return ScriptDocument(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      content: content ?? this.content,
      isFavorite: isFavorite ?? this.isFavorite,
      targetSeconds: targetSeconds ?? this.targetSeconds,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'content': content,
        'isFavorite': isFavorite,
        'targetSeconds': targetSeconds,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory ScriptDocument.fromJson(Map<String, dynamic> json) {
    return ScriptDocument(
      id: json['id'] as String? ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      title: json['title'] as String? ?? 'نص جديد بدون عنوان',
      category: json['category'] as String? ?? 'مقاطع قصيرة',
      content: json['content'] as String? ?? '',
      isFavorite: json['isFavorite'] as bool? ?? false,
      targetSeconds: (json['targetSeconds'] as num?)?.toInt() ?? 55,
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? DateTime.now(),
    );
  }

  static String encodeList(List<ScriptDocument> docs) =>
      jsonEncode(docs.map((d) => d.toJson()).toList());

  static List<ScriptDocument> decodeList(String raw) {
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((item) => ScriptDocument.fromJson(item as Map<String, dynamic>))
        .toList();
  }
}
