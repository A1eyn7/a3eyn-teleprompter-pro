import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../theme/a3eyn_theme.dart';

/// وضع تثبيت التابلت مع كاميرا DJI
enum RigMountMode {
  beamSplitter, // زجاج عاكس أمام عدسة DJI (يفعّل Mirror X + OLED أسود نقي + سطوع كامل)
  directMount,  // تثبيت مباشر فوق أو بجانب عدسة DJI (بدون عكس + محاذاة لحافة العدسة)
}

/// وضع عكس الشاشة (4 اتجاهات لأي وضعية للزجاج العاكس أو الحامل)
enum MirrorMode {
  none,       // قراءة عادية
  horizontal, // عكس أفقي (قياسي للزجاج العاكس 45 درجة)
  vertical,   // عكس عمودي
  both,       // دوران 180 درجة
}

/// موقع عدسة كاميرا DJI بالنسبة للتابلت (لتقريب عمود القراءة لأقرب نقطة للعدسة)
enum LensEdgePosition {
  center, // وسط الزجاج العاكس
  top,    // العدسة أعلى التابلت
  bottom, // العدسة أسفل التابلت
  right,  // العدسة يمين التابلت
  left,   // العدسة يسار التابلت
}

/// معايرة المسافة ومجال رؤية عدسة DJI 4P لمنع تشتت حركة العين يميناً ويساراً
enum DjiDistancePreset {
  close07m,  // قريب 0.6 - 0.8 م (عدسة واسعة / ريلز قريب)
  medium13m, // متوسط 1.2 - 1.5 م (استوديو قياسي)
  far22m,    // بعيد 2.0 - 3.0 م (لقطة واسعة / وقوف)
  custom,    // تخصيص يدوي
}

/// ثيم ألوان شاشة التلقين
enum PrompterColorTheme {
  oledStudio,     // أسود OLED #000000 + نص أبيض ناصع + وسوم برتقالي وذهبي
  cinemaYellow,   // أسود OLED #000000 + نص أصفر سينمائي فائق التباين للزجاج العاكس القوي
  broadcastGreen, // أسود OLED #000000 + نص أخضر استوديو مريح للعين
  navyDirect,     // كحلي @a3eyn داكن للقراءة المباشرة بدون زجاج عاكس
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
          label: 'OLED استوديو نقي',
        );
      case PrompterColorTheme.cinemaYellow:
        return const PrompterThemePalette(
          background: A3eynColors.oledBlack,
          primaryText: Color(0xFFFFEA00),
          emphasisText: Color(0xFFFF741F),
          focusBandColor: Color(0xFFFFEA00),
          label: 'أصفر سينمائي للزجاج العاكس',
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
          label: 'كحلي @a3eyn للقراءة المباشرة',
        );
    }
  }
}

class PrompterSettings {
  final RigMountMode rigMode;
  final MirrorMode mirrorMode;
  final LensEdgePosition lensEdgePosition;
  final DjiDistancePreset djiDistancePreset;
  final double scrollSpeed; // سرعة التمرير (15 - 240 بكسل/ثانية)
  final int targetDurationSeconds; // 0 = سرعة يدوية، >0 = ضبط تلقائي للانتهاء في مدة محددة
  final double fontSize; // 26 - 110
  final double fontWeightValue; // 500 - 800
  final double lineHeight; // 1.25 - 2.2
  final double eyeZoneWidthFactor; // 0.35 - 0.96 (تحديد عرض السطر لمنع حركة حدقة العين)
  final double eyeLineVerticalPos; // 0.18 - 0.80 (موقع خط النظر العمودي)
  final bool focusDimming; // تعتيم الأسطر خارج شريط التركيز
  final int countdownSeconds; // 0, 3, 5, 10
  final bool djiClapperSync; // فلاش + نغمة كلاكيت لمزامنة كاميرا DJI
  final bool maxBrightnessOnPrompt; // رفع سطوع التابلت 100% تلقائياً للزجاج العاكس
  final bool voiceScrollEnabled; // التمرير الصوتي الذكي (يتحرك مع الكلام ويقف مع السكوت)
  final double voiceThreshold; // حساسية التقاط الصوت (0.05 - 0.55)
  final bool bluetoothVolumeRemote; // التحكم عبر ريموت البلوتوث وأزرار الصوت
  final PrompterColorTheme colorTheme;
  final TextAlign textAlign;
  final bool showHudOverlay;
  final bool loopScript;

  const PrompterSettings({
    this.rigMode = RigMountMode.beamSplitter,
    this.mirrorMode = MirrorMode.horizontal,
    this.lensEdgePosition = LensEdgePosition.center,
    this.djiDistancePreset = DjiDistancePreset.medium13m,
    this.scrollSpeed = 68.0,
    this.targetDurationSeconds = 0,
    this.fontSize = 52.0,
    this.fontWeightValue = 700.0,
    this.lineHeight = 1.58,
    this.eyeZoneWidthFactor = 0.66,
    this.eyeLineVerticalPos = 0.36,
    this.focusDimming = true,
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
    if (fontWeightValue >= 800) return FontWeight.w800;
    if (fontWeightValue >= 700) return FontWeight.w700;
    if (fontWeightValue >= 600) return FontWeight.w600;
    return FontWeight.w500;
  }

  /// تحويل سرعة البكسل التقريبية إلى معدل كلمات في الدقيقة لعرضها للمذيع
  int get estimatedWpm => (75 + (scrollSpeed * 0.95)).round().clamp(70, 260);

  PrompterSettings copyWith({
    RigMountMode? rigMode,
    MirrorMode? mirrorMode,
    LensEdgePosition? lensEdgePosition,
    DjiDistancePreset? djiDistancePreset,
    double? scrollSpeed,
    int? targetDurationSeconds,
    double? fontSize,
    double? fontWeightValue,
    double? lineHeight,
    double? eyeZoneWidthFactor,
    double? eyeLineVerticalPos,
    bool? focusDimming,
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
      scrollSpeed: scrollSpeed ?? this.scrollSpeed,
      targetDurationSeconds: targetDurationSeconds ?? this.targetDurationSeconds,
      fontSize: fontSize ?? this.fontSize,
      fontWeightValue: fontWeightValue ?? this.fontWeightValue,
      lineHeight: lineHeight ?? this.lineHeight,
      eyeZoneWidthFactor: eyeZoneWidthFactor ?? this.eyeZoneWidthFactor,
      eyeLineVerticalPos: eyeLineVerticalPos ?? this.eyeLineVerticalPos,
      focusDimming: focusDimming ?? this.focusDimming,
      countdownSeconds: countdownSeconds ?? this.countdownSeconds,
      djiClapperSync: djiClapperSync ?? this.djiClapperSync,
      maxBrightnessOnPrompt: maxBrightnessOnPrompt ?? this.maxBrightnessOnPrompt,
      voiceScrollEnabled: voiceScrollEnabled ?? this.voiceScrollEnabled,
      voiceThreshold: voiceThreshold ?? this.voiceThreshold,
      bluetoothVolumeRemote: bluetoothVolumeRemote ?? this.bluetoothVolumeRemote,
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
        'scrollSpeed': scrollSpeed,
        'targetDurationSeconds': targetDurationSeconds,
        'fontSize': fontSize,
        'fontWeightValue': fontWeightValue,
        'lineHeight': lineHeight,
        'eyeZoneWidthFactor': eyeZoneWidthFactor,
        'eyeLineVerticalPos': eyeLineVerticalPos,
        'focusDimming': focusDimming,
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
      rigMode: parseEnum(RigMountMode.values, json['rigMode'] as String?, RigMountMode.beamSplitter),
      mirrorMode: parseEnum(MirrorMode.values, json['mirrorMode'] as String?, MirrorMode.horizontal),
      lensEdgePosition: parseEnum(LensEdgePosition.values, json['lensEdgePosition'] as String?, LensEdgePosition.center),
      djiDistancePreset: parseEnum(DjiDistancePreset.values, json['djiDistancePreset'] as String?, DjiDistancePreset.medium13m),
      scrollSpeed: (json['scrollSpeed'] as num?)?.toDouble() ?? 68.0,
      targetDurationSeconds: (json['targetDurationSeconds'] as num?)?.toInt() ?? 0,
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 52.0,
      fontWeightValue: (json['fontWeightValue'] as num?)?.toDouble() ?? 700.0,
      lineHeight: (json['lineHeight'] as num?)?.toDouble() ?? 1.58,
      eyeZoneWidthFactor: (json['eyeZoneWidthFactor'] as num?)?.toDouble() ?? 0.66,
      eyeLineVerticalPos: (json['eyeLineVerticalPos'] as num?)?.toDouble() ?? 0.36,
      focusDimming: json['focusDimming'] as bool? ?? true,
      countdownSeconds: (json['countdownSeconds'] as num?)?.toInt() ?? 3,
      djiClapperSync: json['djiClapperSync'] as bool? ?? true,
      maxBrightnessOnPrompt: json['maxBrightnessOnPrompt'] as bool? ?? true,
      voiceScrollEnabled: json['voiceScrollEnabled'] as bool? ?? false,
      voiceThreshold: (json['voiceThreshold'] as num?)?.toDouble() ?? 0.15,
      bluetoothVolumeRemote: json['bluetoothVolumeRemote'] as bool? ?? true,
      colorTheme: parseEnum(PrompterColorTheme.values, json['colorTheme'] as String?, PrompterColorTheme.oledStudio),
      textAlign: parseEnum(TextAlign.values, json['textAlign'] as String?, TextAlign.center),
      showHudOverlay: json['showHudOverlay'] as bool? ?? true,
      loopScript: json['loopScript'] as bool? ?? false,
    );
  }
}

class ScriptSectionMarker {
  final String label;
  final double progressRatio; // 0.0 .. 1.0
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
    'الكل',
    'ريلز إعلاني',
    'محتوى تعليمي',
    'بيع مباشر',
    'يوتيوب / طويل',
    'معايرة DJI',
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
    final pauses = RegExp(r'\[(وقفة|PAUSE)[^\]]*\]', caseSensitive: false)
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
        // Skip minor inline pauses from main jump bar unless it's a section cue
        final lower = rawTag.toLowerCase();
        if (lower.startsWith('وقفة') || lower == 'pause') continue;
        final ratio = lines.length <= 1 ? 0.0 : (i / (lines.length - 1)).clamp(0.0, 1.0);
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
      id: json['id'] as String? ?? DateTime.now().millisecondsSinceEpoch.toString(),
      title: json['title'] as String? ?? 'سكريبت بدون عنوان',
      category: json['category'] as String? ?? 'ريلز إعلاني',
      content: json['content'] as String? ?? '',
      isFavorite: json['isFavorite'] as bool? ?? false,
      targetSeconds: (json['targetSeconds'] as num?)?.toInt() ?? 55,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? DateTime.now(),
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
