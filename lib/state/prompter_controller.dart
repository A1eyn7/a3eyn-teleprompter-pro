import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/prompter_models.dart';
import '../services/studio_hardware_service.dart';

enum RemoteScrollAction {
  restart,
  nudgeUp,
  nudgeDown,
  jumpToRatio,
}

class RemoteScrollEvent {
  final RemoteScrollAction action;
  final double value;

  const RemoteScrollEvent(this.action, [this.value = 0.0]);
}

class PrompterController extends ChangeNotifier {
  static const String _prefsScriptsKey = 'a3eyn_prompter_scripts_v2';
  static const String _prefsSettingsKey = 'a3eyn_prompter_settings_v2';
  static const String _prefsActiveIdKey = 'a3eyn_prompter_active_id_v2';

  final StudioHardwareService hardware;

  List<ScriptDocument> _scripts = [];
  String _activeScriptId = '';
  String _selectedCategory = 'جميع النصوص';
  String _searchQuery = '';
  PrompterSettings _settings = const PrompterSettings();

  bool _isStageOpen = false;
  bool _isPlaying = false;
  bool _isCountingDown = false;
  int _countdownRemaining = 0;
  bool _showClapperFlash = false;
  double _scrollProgress = 0.0;
  int _elapsedSeconds = 0;
  DateTime? _playbackStartedAt;

  double _micLevel = 0.0;
  DateTime _lastVoiceDetectedAt = DateTime.fromMillisecondsSinceEpoch(0);

  bool _wifiServerRunning = false;
  String _wifiServerUrl = '';
  int _connectedRemoteClients = 0;

  Timer? _countdownTimer;
  Timer? _elapsedTimer;
  StreamSubscription<double>? _micSub;
  StreamSubscription<String>? _hwRemoteSub;

  final StreamController<RemoteScrollEvent> _scrollEventController =
      StreamController<RemoteScrollEvent>.broadcast();

  VoidCallback? onBroadcastToRemotes;

  PrompterController({required this.hardware}) {
    _micSub = hardware.micLevelStream.listen(_handleMicLevel);
    _hwRemoteSub = hardware.hardwareRemoteStream.listen(_handleHardwareRemote);
  }

  List<ScriptDocument> get allScripts => List.unmodifiable(_scripts);
  PrompterSettings get settings => _settings;
  String get selectedCategory => _selectedCategory;
  String get searchQuery => _searchQuery;
  bool get isStageOpen => _isStageOpen;
  bool get isPlaying => _isPlaying;
  bool get isCountingDown => _isCountingDown;
  int get countdownRemaining => _countdownRemaining;
  bool get showClapperFlash => _showClapperFlash;
  double get scrollProgress => _scrollProgress;
  int get elapsedSeconds => _elapsedSeconds;
  double get micLevel => _micLevel;
  bool get wifiServerRunning => _wifiServerRunning;
  String get wifiServerUrl => _wifiServerUrl;
  int get connectedRemoteClients => _connectedRemoteClients;
  Stream<RemoteScrollEvent> get scrollEvents => _scrollEventController.stream;

  /// عامل التسارع الانسيابي في بداية الانطلاق (Ease-in 0.85s) لمنع القفز المفاجئ للنص
  double get smoothVelocityMultiplier {
    if (_playbackStartedAt == null) return 1.0;
    final ms = DateTime.now().difference(_playbackStartedAt!).inMilliseconds;
    if (ms >= 850) return 1.0;
    final t = (ms / 850.0).clamp(0.15, 1.0);
    return t * t * (3.0 - 2.0 * t);
  }

  bool get isVoiceActivelySpeaking {
    if (!_settings.voiceScrollEnabled) return true;
    if (_micLevel >= _settings.voiceThreshold) return true;
    return DateTime.now().difference(_lastVoiceDetectedAt).inMilliseconds < 720;
  }

  bool get shouldAdvanceScroll =>
      _isPlaying && !_isCountingDown && isVoiceActivelySpeaking;

  List<ScriptDocument> get filteredScripts {
    return _scripts.where((doc) {
      final matchesCat = _selectedCategory == 'جميع النصوص' ||
          doc.category == _selectedCategory;
      final q = _searchQuery.trim().toLowerCase();
      final matchesSearch = q.isEmpty ||
          doc.title.toLowerCase().contains(q) ||
          doc.content.toLowerCase().contains(q);
      return matchesCat && matchesSearch;
    }).toList();
  }

  ScriptDocument get activeScript {
    if (_scripts.isEmpty) {
      return _seedDefaultScripts().first;
    }
    for (final s in _scripts) {
      if (s.id == _activeScriptId) return s;
    }
    return _scripts.first;
  }

  String get currentFocusSnippet {
    final lines = activeScript.content
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return '';
    final idx =
        (_scrollProgress * (lines.length - 1)).round().clamp(0, lines.length - 1);
    return lines[idx];
  }

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();

    final rawSettings = prefs.getString(_prefsSettingsKey);
    if (rawSettings != null) {
      try {
        _settings = PrompterSettings.fromJson(
          jsonDecode(rawSettings) as Map<String, dynamic>,
        );
      } catch (_) {}
    }

    final rawScripts = prefs.getString(_prefsScriptsKey);
    if (rawScripts != null) {
      try {
        _scripts = ScriptDocument.decodeList(rawScripts);
      } catch (_) {}
    }

    if (_scripts.isEmpty) {
      _scripts = _seedDefaultScripts();
      await _persistScripts();
    }

    _activeScriptId = prefs.getString(_prefsActiveIdKey) ?? _scripts.first.id;
    if (!_scripts.any((s) => s.id == _activeScriptId)) {
      _activeScriptId = _scripts.first.id;
    }

    notifyListeners();
  }

  Future<void> _persistScripts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsScriptsKey, ScriptDocument.encodeList(_scripts));
    await prefs.setString(_prefsActiveIdKey, _activeScriptId);
  }

  Future<void> _persistSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsSettingsKey, jsonEncode(_settings.toJson()));
  }

  void setCategoryFilter(String category) {
    _selectedCategory = category;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void selectScript(String id) {
    _activeScriptId = id;
    _scrollProgress = 0.0;
    _elapsedSeconds = 0;
    _persistScripts();
    _notifyAndBroadcast();
  }

  Future<ScriptDocument> createNewScript({
    String title = 'نص تصوير جديد',
    String category = 'مقاطع قصيرة',
    String? templateContent,
  }) async {
    final doc = ScriptDocument(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      category: category,
      targetSeconds: 55,
      updatedAt: DateTime.now(),
      content: templateContent ??
          '''[مقدمة جاذبة]
هل تعلم أن *الثواني الثلاث الأولى* من المقطع هي التي تحسم قرار المشاهد في المتابعة أو التجاوز؟

[وقفة قصيرة]

[الفكرة الرئيسية]
عندما تبدأ حديثك مباشرةً بالمشكلة التي يبحث جمهورك عن حلٍّ لها، وتقدّم *خطوة عملية واضحة* بلغة واثقة وموجزة، ترتفع نسبة المشاهدة الكاملة ويتضاعف التفاعل الحقيقي مع محتواك.

[دعوة لاتخاذ إجراء]
احفظ هذا المقطع للرجوع إليه عند تجهيز تصويرك القادم، وشاركنا سؤالك في التعليقات.''',
    );
    _scripts = [doc, ..._scripts];
    _activeScriptId = doc.id;
    await _persistScripts();
    _notifyAndBroadcast();
    return doc;
  }

  Future<void> updateActiveScript({
    String? title,
    String? category,
    String? content,
    int? targetSeconds,
    bool? isFavorite,
  }) async {
    final current = activeScript;
    final updated = current.copyWith(
      title: title ?? current.title,
      category: category ?? current.category,
      content: content ?? current.content,
      targetSeconds: targetSeconds ?? current.targetSeconds,
      isFavorite: isFavorite ?? current.isFavorite,
      updatedAt: DateTime.now(),
    );
    _scripts = _scripts.map((s) => s.id == current.id ? updated : s).toList();
    await _persistScripts();
    _notifyAndBroadcast();
  }

  Future<void> duplicateScript(String id) async {
    final orig =
        _scripts.firstWhere((s) => s.id == id, orElse: () => activeScript);
    final copy = orig.copyWith(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: '${orig.title} (نسخة إضافية)',
      updatedAt: DateTime.now(),
    );
    _scripts = [copy, ..._scripts];
    _activeScriptId = copy.id;
    await _persistScripts();
    _notifyAndBroadcast();
  }

  Future<void> deleteScript(String id) async {
    if (_scripts.length <= 1) return;
    _scripts = _scripts.where((s) => s.id != id).toList();
    if (_activeScriptId == id) {
      _activeScriptId = _scripts.first.id;
    }
    await _persistScripts();
    _notifyAndBroadcast();
  }

  Future<void> updateSettings(PrompterSettings newSettings) async {
    final prevVoice = _settings.voiceScrollEnabled;
    final prevBt = _settings.bluetoothVolumeRemote;
    _settings = newSettings;
    await _persistSettings();

    if (_isStageOpen) {
      if (_settings.bluetoothVolumeRemote != prevBt) {
        await hardware.setInterceptRemoteKeys(_settings.bluetoothVolumeRemote);
      }
      if (_settings.voiceScrollEnabled && !prevVoice) {
        await _ensureVoiceMonitoringStarted();
      } else if (!_settings.voiceScrollEnabled && prevVoice) {
        await hardware.stopVoiceMonitor();
      }
      if (_settings.maxBrightnessOnPrompt &&
          _settings.rigMode == RigMountMode.beamSplitter) {
        await hardware.setScreenBrightness(1.0);
      } else if (!_settings.maxBrightnessOnPrompt) {
        await hardware.setScreenBrightness(-1.0);
      }
    }

    _notifyAndBroadcast();
  }

  /// تفعيل أو إيقاف وضع تقسيم الشاشة لنصفين لوضع الكاميرا أمام التابلت
  Future<void> toggleSplitScreenCameraMode({bool? forceValue}) async {
    final next = forceValue ?? !_settings.splitScreenCameraMode;
    await updateSettings(
      _settings.copyWith(
        splitScreenCameraMode: next,
        // في وضع وضع الكاميرا مباشرة أمام التابلت نستخدم القراءة الطبيعية بدون عكس افتراضياً
        mirrorMode: next && _settings.rigMode == RigMountMode.directMount
            ? MirrorMode.none
            : _settings.mirrorMode,
      ),
    );
  }

  /// تبديل موضعي نصف الكاميرا ونصف النص (يمين ↔ يسار أو أعلى ↔ أسفل)
  Future<void> swapSplitHalves() async {
    await updateSettings(
      _settings.copyWith(cameraOnFirstHalf: !_settings.cameraOnFirstHalf),
    );
  }

  Future<void> applyRigMountMode(RigMountMode mode) async {
    if (mode == RigMountMode.beamSplitter) {
      await updateSettings(
        _settings.copyWith(
          rigMode: RigMountMode.beamSplitter,
          mirrorMode: MirrorMode.horizontal,
          lensEdgePosition: LensEdgePosition.center,
          colorTheme: PrompterColorTheme.oledStudio,
          maxBrightnessOnPrompt: true,
        ),
      );
    } else {
      await updateSettings(
        _settings.copyWith(
          rigMode: RigMountMode.directMount,
          mirrorMode: MirrorMode.none,
          lensEdgePosition: LensEdgePosition.top,
          maxBrightnessOnPrompt: false,
        ),
      );
    }
  }

  Future<void> applyDjiDistancePreset(DjiDistancePreset preset) async {
    switch (preset) {
      case DjiDistancePreset.close07m:
        await updateSettings(
          _settings.copyWith(
            djiDistancePreset: preset,
            eyeZoneWidthFactor: 0.54,
            fontSize: 40.0,
          ),
        );
        break;
      case DjiDistancePreset.medium13m:
        await updateSettings(
          _settings.copyWith(
            djiDistancePreset: preset,
            eyeZoneWidthFactor: 0.70,
            fontSize: 50.0,
          ),
        );
        break;
      case DjiDistancePreset.far22m:
        await updateSettings(
          _settings.copyWith(
            djiDistancePreset: preset,
            eyeZoneWidthFactor: 0.86,
            fontSize: 66.0,
          ),
        );
        break;
      case DjiDistancePreset.custom:
        await updateSettings(_settings.copyWith(djiDistancePreset: preset));
        break;
    }
  }

  Future<void> cycleMirrorMode() async {
    final nextIndex = (_settings.mirrorMode.index + 1) % MirrorMode.values.length;
    await updateSettings(
      _settings.copyWith(mirrorMode: MirrorMode.values[nextIndex]),
    );
  }

  Future<void> adjustSpeed(double delta) async {
    final updated = (_settings.scrollSpeed + delta).clamp(15.0, 240.0);
    await updateSettings(
      _settings.copyWith(
        scrollSpeed: updated,
        targetDurationSeconds: 0,
      ),
    );
  }

  Future<void> adjustFontSize(double delta) async {
    final updated = (_settings.fontSize + delta).clamp(24.0, 110.0);
    await updateSettings(
      _settings.copyWith(
        fontSize: updated,
        djiDistancePreset: DjiDistancePreset.custom,
      ),
    );
  }

  Future<bool> toggleVoiceScroll() async {
    final target = !_settings.voiceScrollEnabled;
    if (target) {
      final granted = await hardware.requestMicPermission();
      if (!granted) return false;
      await hardware.startVoiceMonitor();
      _lastVoiceDetectedAt = DateTime.now();
    } else {
      await hardware.stopVoiceMonitor();
    }
    await updateSettings(_settings.copyWith(voiceScrollEnabled: target));
    return true;
  }

  Future<void> _ensureVoiceMonitoringStarted() async {
    final granted = await hardware.requestMicPermission();
    if (granted) {
      await hardware.startVoiceMonitor();
    }
  }

  Future<void> enterPrompterStage({
    bool autoStart = false,
    bool? splitScreenMode,
  }) async {
    if (splitScreenMode != null &&
        splitScreenMode != _settings.splitScreenCameraMode) {
      await toggleSplitScreenCameraMode(forceValue: splitScreenMode);
    }
    _isStageOpen = true;
    await hardware.setKeepScreenOn(true);
    await hardware.setInterceptRemoteKeys(_settings.bluetoothVolumeRemote);
    if (_settings.maxBrightnessOnPrompt &&
        _settings.rigMode == RigMountMode.beamSplitter) {
      await hardware.setScreenBrightness(1.0);
    }
    if (_settings.voiceScrollEnabled) {
      await _ensureVoiceMonitoringStarted();
    }
    _notifyAndBroadcast();
    if (autoStart) {
      startWithCountdown();
    }
  }

  Future<void> exitPrompterStage() async {
    pause();
    _isStageOpen = false;
    await hardware.setKeepScreenOn(false);
    await hardware.setInterceptRemoteKeys(false);
    await hardware.setScreenBrightness(-1.0);
    await hardware.stopVoiceMonitor();
    _notifyAndBroadcast();
  }

  void togglePlay({bool useCountdownIfAtStart = true}) {
    if (_isCountingDown) {
      _cancelCountdown();
      _notifyAndBroadcast();
      return;
    }
    if (_isPlaying) {
      pause();
    } else {
      if (useCountdownIfAtStart &&
          _scrollProgress < 0.02 &&
          _settings.countdownSeconds > 0) {
        startWithCountdown();
      } else {
        playImmediate();
      }
    }
  }

  void startWithCountdown() {
    _cancelCountdown();
    if (_settings.countdownSeconds <= 0) {
      _triggerClapperThenPlay();
      return;
    }
    _isPlaying = false;
    _isCountingDown = true;
    _countdownRemaining = _settings.countdownSeconds;
    hardware.playCountdownTick();
    _notifyAndBroadcast();

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _countdownRemaining--;
      if (_countdownRemaining <= 0) {
        timer.cancel();
        _isCountingDown = false;
        _triggerClapperThenPlay();
      } else {
        hardware.playCountdownTick();
        _notifyAndBroadcast();
      }
    });
  }

  void _triggerClapperThenPlay() {
    if (_settings.djiClapperSync) {
      _showClapperFlash = true;
      hardware.playClapperBeep();
      _notifyAndBroadcast();
      Future.delayed(const Duration(milliseconds: 220), () {
        _showClapperFlash = false;
        playImmediate();
      });
    } else {
      playImmediate();
    }
  }

  void playImmediate() {
    _cancelCountdown();
    _isPlaying = true;
    _playbackStartedAt = DateTime.now();
    _lastVoiceDetectedAt = DateTime.now();
    _startElapsedTimer();
    _notifyAndBroadcast();
  }

  void pause() {
    _cancelCountdown();
    _isPlaying = false;
    _playbackStartedAt = null;
    _elapsedTimer?.cancel();
    _notifyAndBroadcast();
  }

  void restart({bool autoCountdown = false}) {
    pause();
    _scrollProgress = 0.0;
    _elapsedSeconds = 0;
    _scrollEventController.add(const RemoteScrollEvent(RemoteScrollAction.restart));
    _notifyAndBroadcast();
    if (autoCountdown) {
      startWithCountdown();
    }
  }

  void nudgeScroll(double pixelsDelta) {
    _scrollEventController.add(
      RemoteScrollEvent(
        pixelsDelta >= 0
            ? RemoteScrollAction.nudgeDown
            : RemoteScrollAction.nudgeUp,
        pixelsDelta.abs(),
      ),
    );
  }

  void jumpToRatio(double ratio) {
    final clamped = ratio.clamp(0.0, 1.0);
    _scrollProgress = clamped;
    _scrollEventController.add(
      RemoteScrollEvent(RemoteScrollAction.jumpToRatio, clamped),
    );
    _notifyAndBroadcast();
  }

  void reportScrollProgress(double ratio) {
    final clamped = ratio.clamp(0.0, 1.0);
    if ((clamped - _scrollProgress).abs() > 0.004) {
      _scrollProgress = clamped;
      _notifyAndBroadcast();
    }
  }

  void onReachedEndOfScript() {
    if (_settings.loopScript) {
      _scrollProgress = 0.0;
      _scrollEventController
          .add(const RemoteScrollEvent(RemoteScrollAction.restart));
    } else {
      pause();
    }
  }

  void setWifiServerState({
    required bool running,
    required String url,
    int? clientCount,
  }) {
    _wifiServerRunning = running;
    _wifiServerUrl = url;
    if (clientCount != null) {
      _connectedRemoteClients = clientCount;
    }
    notifyListeners();
  }

  void _startElapsedTimer() {
    _elapsedTimer?.cancel();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_isPlaying && !_isCountingDown) {
        _elapsedSeconds++;
        _notifyAndBroadcast();
      }
    });
  }

  void _cancelCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _isCountingDown = false;
    _countdownRemaining = 0;
  }

  void _handleMicLevel(double level) {
    _micLevel = level;
    if (level >= _settings.voiceThreshold) {
      _lastVoiceDetectedAt = DateTime.now();
    }
    if (_isStageOpen && _settings.voiceScrollEnabled) {
      notifyListeners();
    }
  }

  void _handleHardwareRemote(String action) {
    switch (action) {
      case 'REMOTE_TOGGLE_PLAY':
        togglePlay(useCountdownIfAtStart: false);
        break;
      case 'REMOTE_SPEED_UP':
        if (_isPlaying) {
          adjustSpeed(8.0);
        } else {
          nudgeScroll(-140.0);
        }
        break;
      case 'REMOTE_SPEED_DOWN':
        if (_isPlaying) {
          adjustSpeed(-8.0);
        } else {
          nudgeScroll(140.0);
        }
        break;
      case 'REMOTE_RESTART':
        restart();
        break;
      case 'REMOTE_NEXT_SECTION':
        final markers = activeScript.extractMarkers();
        for (final m in markers) {
          if (m.progressRatio > _scrollProgress + 0.03) {
            jumpToRatio(m.progressRatio);
            return;
          }
        }
        break;
    }
  }

  void _notifyAndBroadcast() {
    notifyListeners();
    onBroadcastToRemotes?.call();
  }

  Map<String, dynamic> buildRemoteStateSnapshot() {
    final doc = activeScript;
    return {
      'isStageOpen': _isStageOpen,
      'isPlaying': _isPlaying,
      'isCountingDown': _isCountingDown,
      'countdownRemaining': _countdownRemaining,
      'scrollProgress': double.parse(_scrollProgress.toStringAsFixed(3)),
      'elapsedSeconds': _elapsedSeconds,
      'speed': _settings.scrollSpeed.round(),
      'wpm': _settings.estimatedWpm,
      'fontSize': _settings.fontSize.round(),
      'eyeZoneWidth': (_settings.eyeZoneWidthFactor * 100).round(),
      'eyeLinePos': (_settings.eyeLineVerticalPos * 100).round(),
      'rigMode': _settings.rigMode.name,
      'mirrorMode': _settings.mirrorMode.name,
      'splitScreen': _settings.splitScreenCameraMode,
      'splitAxis': _settings.splitAxis.name,
      'cameraOnFirstHalf': _settings.cameraOnFirstHalf,
      'voiceScroll': _settings.voiceScrollEnabled,
      'clapperSync': _settings.djiClapperSync,
      'scriptId': doc.id,
      'scriptTitle': doc.title,
      'scriptContent': doc.content,
      'wordCount': doc.wordCount,
      'estimatedSeconds':
          doc.estimatedDurationSeconds(wpm: _settings.estimatedWpm),
      'currentLine': currentFocusSnippet,
      'markers': doc.extractMarkers().map((m) => m.toJson()).toList(),
      'scriptsList': _scripts
          .map((s) => {
                'id': s.id,
                'title': s.title,
                'category': s.category,
              })
          .toList(),
    };
  }

  List<ScriptDocument> _seedDefaultScripts() {
    final now = DateTime.now();
    return [
      ScriptDocument(
        id: 'seed_split_camera_guide',
        title: 'دليل التصوير الاحترافي بتقسيم الشاشة مع الكاميرا',
        category: 'معايرة الكاميرا',
        isFavorite: true,
        targetSeconds: 45,
        updatedAt: now,
        content: '''[مقدمة جاذبة]
مرحباً بك في *ملقن الاستوديو الاحترافي* المصمم خصيصاً لأجهزة الآيباد والتابلت وكاميرات التصوير الحديثة.

[وقفة قصيرة]

[الفكرة الرئيسية]
عند تفعيل *وضع تقسيم الشاشة لنصفين*، ضع عدسة الكاميرا مباشرةً أمام المنطقة المخصصة لها على أحد نصفي الشاشة.
بمجرد الضغط على زر *بدء التصوير*، يتحول النصف الموجود خلف الكاميرا إلى اللون الأسود المعتم تماماً لمنع أي انعكاس ضوئي على العدسة، بينما ينساب النص بوضوح تام في النصف المقابل بمحاذاة العدسة مباشرة.

[دعوة لاتخاذ إجراء]
جرّب الآن تبديل اتجاه التقسيم أو التحكم في السرعة لاسلكياً عبر مسح رمز الاستجابة السريعة بهاتفك.''',
      ),
      ScriptDocument(
        id: 'seed_marketing_reel',
        title: 'إعلان تسويقي — سر نجاح الحملات الإعلانية الممولة',
        category: 'إعلان تسويقي',
        isFavorite: true,
        targetSeconds: 50,
        updatedAt: now.subtract(const Duration(hours: 1)),
        content: '''[مقدمة جاذبة]
إذا كانت حملاتك الإعلانية تستهلك الميزانية دون تحقيق مبيعات فعلية، فالمشكلة غالباً *ليست في إعدادات الاستهداف*، بل في الثواني الثلاث الأولى من رسالتك!

[وقفة قصيرة]

[الفكرة الرئيسية]
منصات الإعلان الحديثة تقيس *تفاعل المشاهد الحقيقي* مع المقطع قبل أي عامل آخر.
عندما تبدأ بمقدمة تقليدية بطيئة، يتجاوز الجمهور إعلانك سريعاً فترتفع تكلفة الوصول تلقائياً.

[نبرة حماسية]
لتحقيق أفضل عائد استثماري من إعلاناتك، التزم بثلاث قواعد ذهبية:
أولاً: ابدأ بتسمية المشكلة التي تشغل عميلك بوضوح تام.
ثانياً: اعرض *نتيجة عملية موثقة* تمنحه الثقة في الحل الذي تقدمه.
ثالثاً: اختم بطلب واحد مباشر بعيداً عن التشتيت.

[وقفة قصيرة]

[دعوة لاتخاذ إجراء]
تواصل معنا اليوم عبر الرابط المرفق للحصول على خطة مراجعة متكاملة لحملاتك الإعلانية.''',
      ),
      ScriptDocument(
        id: 'seed_educational_episode',
        title: 'مقطع تعليمي — ثلاث ركائز لبناء الثقة أمام الكاميرا',
        category: 'محتوى تعليمي',
        isFavorite: false,
        targetSeconds: 52,
        updatedAt: now.subtract(const Duration(days: 1)),
        content: '''[مقدمة جاذبة]
الظهور الاحترافي أمام الكاميرا لا يعتمد على الحفظ الحرفي، بل يعتمد على *ثبات النظرة ووضوح النبرة*.

[وقفة قصيرة]

[الفكرة الرئيسية]
أهم ما يميز المتحدث المحترف هو الحفاظ على *التواصل البصري المباشر* مع العدسة دون أن يلاحظ المشاهد حركة العينين أثناء القراءة.
لذلك يضبط هذا الملقن عرض السطور بدقة مدروسة، ويمنحك مؤشرات التوقف والتلوين الصوتي في الوقت المناسب تماماً.

[دعوة لاتخاذ إجراء]
احفظ هذا النص كنموذج تدريبي، وابدأ تسجيل مقاطعك القادمة بثقة وانسيابية كاملة.''',
      ),
    ];
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _elapsedTimer?.cancel();
    _micSub?.cancel();
    _hwRemoteSub?.cancel();
    _scrollEventController.close();
    super.dispose();
  }
}
