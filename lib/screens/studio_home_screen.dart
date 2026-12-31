import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../models/prompter_models.dart';
import '../state/prompter_controller.dart';
import '../theme/a3eyn_theme.dart';
import '../widgets/qr_code_box.dart';
import '../widgets/script_rich_renderer.dart';
import 'prompter_stage_screen.dart';

class StudioHomeScreen extends StatefulWidget {
  final PrompterController controller;
  final Future<void> Function() onRefreshWifiServer;

  const StudioHomeScreen({
    super.key,
    required this.controller,
    required this.onRefreshWifiServer,
  });

  @override
  State<StudioHomeScreen> createState() => _StudioHomeScreenState();
}

class _StudioHomeScreenState extends State<StudioHomeScreen> {
  late TextEditingController _titleTextCtrl;
  late TextEditingController _contentTextCtrl;
  String _syncedScriptId = '';
  bool _previewRichMode = false;
  int _compactTabIndex = 1; // للشاشات الضيقة: 0 المكتبة، 1 المحرر، 2 معايرة DJI والريموت

  PrompterController get ctrl => widget.controller;

  @override
  void initState() {
    super.initState();
    _titleTextCtrl = TextEditingController();
    _contentTextCtrl = TextEditingController();
    _syncTextControllersFromState(force: true);
    ctrl.addListener(_onControllerUpdated);
  }

  void _onControllerUpdated() {
    if (!mounted) return;
    _syncTextControllersFromState();
    setState(() {});
  }

  void _syncTextControllersFromState({bool force = false}) {
    final doc = ctrl.activeScript;
    if (force || doc.id != _syncedScriptId) {
      _syncedScriptId = doc.id;
      _titleTextCtrl.text = doc.title;
      _contentTextCtrl.text = doc.content;
    } else {
      // إذا تم تعديل النص لاسلكياً من الموبايل عبر Wi-Fi QR، نحدّث المحرر فوراً
      if (_contentTextCtrl.text != doc.content) {
        final prevSelection = _contentTextCtrl.selection;
        _contentTextCtrl.text = doc.content;
        if (prevSelection.isValid &&
            prevSelection.end <= _contentTextCtrl.text.length) {
          _contentTextCtrl.selection = prevSelection;
        }
      }
      if (_titleTextCtrl.text != doc.title) {
        _titleTextCtrl.text = doc.title;
      }
    }
  }

  @override
  void dispose() {
    ctrl.removeListener(_onControllerUpdated);
    _titleTextCtrl.dispose();
    _contentTextCtrl.dispose();
    super.dispose();
  }

  void _insertCueAtCursor(String snippet, {bool wrapSelection = false}) {
    final text = _contentTextCtrl.text;
    final sel = _contentTextCtrl.selection;

    String newText;
    int nextCursorOffset;

    if (!sel.isValid || sel.start < 0) {
      newText = '$text\n$snippet';
      nextCursorOffset = newText.length;
    } else if (wrapSelection && sel.start != sel.end) {
      final selected = text.substring(sel.start, sel.end);
      final wrapped = '*$selected*';
      newText = text.replaceRange(sel.start, sel.end, wrapped);
      nextCursorOffset = sel.start + wrapped.length;
    } else {
      newText = text.replaceRange(sel.start, sel.end, snippet);
      nextCursorOffset = sel.start + snippet.length;
    }

    _contentTextCtrl.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: nextCursorOffset),
    );
    ctrl.updateActiveScript(content: newText);
  }

  Future<void> _launchPrompter({bool autoStart = false}) async {
    await ctrl.enterPrompterStage(autoStart: autoStart);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PrompterStageScreen(controller: ctrl),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // إذا طلب الريموت اللاسلكي فتح شاشة التلقين وهي غير مفتوحة بعد
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isWideTablet = width >= 1060;
        final isMediumTablet = width >= 720 && width < 1060;

        return Scaffold(
          appBar: _buildTopStudioBar(context, isCompact: width < 720),
          bottomNavigationBar: width < 720
              ? NavigationBar(
                  backgroundColor: A3eynColors.primaryNavy,
                  indicatorColor: A3eynColors.accentOrange.withValues(alpha: 0.25),
                  selectedIndex: _compactTabIndex,
                  onDestinationSelected: (idx) =>
                      setState(() => _compactTabIndex = idx),
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.folder_copy_outlined),
                      selectedIcon:
                          Icon(Icons.folder_copy_rounded, color: A3eynColors.accentOrange),
                      label: 'السكريبتات',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.edit_note_rounded),
                      selectedIcon:
                          Icon(Icons.edit_note_rounded, color: A3eynColors.accentOrange),
                      label: 'المحرر الذكي',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.tune_rounded),
                      selectedIcon:
                          Icon(Icons.tune_rounded, color: A3eynColors.accentOrange),
                      label: 'معايرة DJI والريموت',
                    ),
                  ],
                )
              : null,
          drawer: isMediumTablet
              ? Drawer(
                  width: 340,
                  backgroundColor: A3eynColors.deepStudioBg,
                  child: SafeArea(child: _buildLibraryPane()),
                )
              : null,
          body: SafeArea(
            child: isWideTablet
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(width: 310, child: _buildLibraryPane()),
                      const VerticalDivider(
                          width: 1, color: A3eynColors.borderSubtle),
                      Expanded(flex: 6, child: _buildEditorPane()),
                      const VerticalDivider(
                          width: 1, color: A3eynColors.borderSubtle),
                      SizedBox(width: 370, child: _buildCalibrationAndRemotePane()),
                    ],
                  )
                : isMediumTablet
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(flex: 6, child: _buildEditorPane()),
                          const VerticalDivider(
                              width: 1, color: A3eynColors.borderSubtle),
                          SizedBox(
                              width: 345,
                              child: _buildCalibrationAndRemotePane()),
                        ],
                      )
                    : IndexedStack(
                        index: _compactTabIndex,
                        children: [
                          _buildLibraryPane(),
                          _buildEditorPane(),
                          _buildCalibrationAndRemotePane(),
                        ],
                      ),
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildTopStudioBar(BuildContext context,
      {required bool isCompact}) {
    final settings = ctrl.settings;
    return AppBar(
      toolbarHeight: 66,
      titleSpacing: 16,
      title: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: A3eynColors.deepStudioBg,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: A3eynColors.gold, width: 1.5),
            ),
            child: const Icon(
              Icons.subtitles_rounded,
              color: A3eynColors.accentOrange,
              size: 23,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Flexible(
                      child: Text(
                        'ملقن استوديو @a3eyn الاحترافي',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: A3eynColors.gold.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: A3eynColors.gold, width: 1),
                      ),
                      child: const Text(
                        'DJI 4P TABLET EDITION',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: A3eynColors.gold,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
                if (!isCompact)
                  Text(
                    settings.rigMode == RigMountMode.beamSplitter
                        ? 'الوضع النشط: زجاج عاكس أمام عدسة DJI (عكس المرآة + خلفية OLED نقية)'
                        : 'الوضع النشط: تثبيت التابلت مباشرة قرب عدسة DJI (بدون عكس + محاذاة الحافة)',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: A3eynColors.secondarySilver,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        if (!isCompact)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: BorderSide(
                  color: ctrl.wifiServerRunning
                      ? A3eynColors.emerald
                      : A3eynColors.borderSubtle,
                ),
              ),
              onPressed: () => _showWirelessRemoteDialog(context),
              icon: Icon(
                Icons.qr_code_2_rounded,
                color: ctrl.wifiServerRunning
                    ? A3eynColors.emerald
                    : A3eynColors.secondarySilver,
              ),
              label: Text(
                ctrl.wifiServerRunning
                    ? 'ريموت الموبايل (${ctrl.connectedRemoteClients})'
                    : 'ريموت QR',
              ),
            ),
          ),
        const SizedBox(width: 10),
        Padding(
          padding: const EdgeInsets.only(left: 16, top: 10, bottom: 10),
          child: FilledButton.icon(
            onPressed: () => _launchPrompter(autoStart: false),
            icon: const Icon(Icons.play_circle_fill_rounded, size: 22),
            label: Text(isCompact ? 'تلقين' : 'فتح شاشة التلقين'),
          ),
        ),
      ],
    );
  }

  // ==================== اللوحة ١: مكتبة السكريبتات والقوالب ====================
  Widget _buildLibraryPane() {
    final scripts = ctrl.filteredScripts;

    return Container(
      color: A3eynColors.deepStudioBg,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => ctrl.createNewScript(),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text('سكريبت جديد'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'إنشاء من قالب جاهز',
                onPressed: () => _showTemplatesSheet(context),
                icon: const Icon(Icons.auto_awesome_rounded,
                    color: A3eynColors.gold),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            onChanged: ctrl.setSearchQuery,
            decoration: const InputDecoration(
              hintText: 'ابحث في السكريبتات...',
              prefixIcon:
                  Icon(Icons.search_rounded, color: A3eynColors.secondarySilver),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: ScriptDocument.defaultCategories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final cat = ScriptDocument.defaultCategories[index];
                final selected = ctrl.selectedCategory == cat;
                return ChoiceChip(
                  label: Text(cat),
                  selected: selected,
                  selectedColor: A3eynColors.accentOrange,
                  backgroundColor: A3eynColors.primaryNavy,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : A3eynColors.secondarySilver,
                  ),
                  onSelected: (_) => ctrl.setCategoryFilter(cat),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: scripts.isEmpty
                ? const Center(
                    child: Text(
                      'لا توجد سكريبتات مطابقة للبحث',
                      style: TextStyle(color: A3eynColors.secondarySilver),
                    ),
                  )
                : ListView.separated(
                    itemCount: scripts.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final doc = scripts[index];
                      final isSelected = doc.id == ctrl.activeScript.id;
                      final estSec = doc.estimatedDurationSeconds(
                          wpm: ctrl.settings.estimatedWpm);

                      return InkWell(
                        onTap: () {
                          ctrl.selectScript(doc.id);
                          setState(() => _compactTabIndex = 1);
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? A3eynColors.cardNavy
                                : A3eynColors.primaryNavy,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected
                                  ? A3eynColors.accentOrange
                                  : A3eynColors.borderSubtle,
                              width: isSelected ? 1.8 : 1.0,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      doc.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () {
                                      ctrl.selectScript(doc.id);
                                      ctrl.updateActiveScript(
                                          isFavorite: !doc.isFavorite);
                                    },
                                    child: Icon(
                                      doc.isFavorite
                                          ? Icons.star_rounded
                                          : Icons.star_border_rounded,
                                      size: 20,
                                      color: doc.isFavorite
                                          ? A3eynColors.gold
                                          : A3eynColors.secondarySilver,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                doc.content.replaceAll('\n', ' '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: A3eynColors.secondarySilver
                                      .withValues(alpha: 0.8),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: A3eynColors.deepStudioBg,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '${doc.wordCount} كلمة • $estSecث',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: A3eynColors.gold,
                                      ),
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      InkWell(
                                        onTap: () => ctrl.duplicateScript(doc.id),
                                        child: const Padding(
                                          padding: EdgeInsets.all(4),
                                          child: Icon(Icons.copy_rounded,
                                              size: 16,
                                              color: A3eynColors.secondarySilver),
                                        ),
                                      ),
                                      if (ctrl.allScripts.length > 1)
                                        InkWell(
                                          onTap: () => ctrl.deleteScript(doc.id),
                                          child: const Padding(
                                            padding: EdgeInsets.all(4),
                                            child: Icon(
                                                Icons.delete_outline_rounded,
                                                size: 17,
                                                color: Color(0xFFF87171)),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  // ==================== اللوحة ٢: محرر السكريبت الذكي وحاسبة الريلز ====================
  Widget _buildEditorPane() {
    final doc = ctrl.activeScript;
    final settings = ctrl.settings;
    final words = doc.wordCount;
    final estSeconds =
        doc.estimatedDurationSeconds(wpm: settings.estimatedWpm);

    Color durationBadgeColor = A3eynColors.emerald;
    String durationHint = 'مثالي للريلز';
    if (estSeconds > 90) {
      durationBadgeColor = A3eynColors.accentOrange;
      durationHint = 'فيديو طويل';
    } else if (estSeconds > 62) {
      durationBadgeColor = A3eynColors.gold;
      durationHint = 'ريلز 90ث';
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // صف العنوان والتصنيف
          Row(
            children: [
              Expanded(
                flex: 5,
                child: TextField(
                  controller: _titleTextCtrl,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800),
                  decoration: const InputDecoration(
                    labelText: 'عنوان السكريبت',
                    prefixIcon: Icon(Icons.title_rounded,
                        color: A3eynColors.accentOrange),
                  ),
                  onChanged: (val) => ctrl.updateActiveScript(title: val),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: ScriptDocument.defaultCategories
                          .where((c) => c != 'الكل')
                          .contains(doc.category)
                      ? doc.category
                      : 'ريلز إعلاني',
                  dropdownColor: A3eynColors.cardNavy,
                  decoration: const InputDecoration(labelText: 'التصنيف'),
                  items: ScriptDocument.defaultCategories
                      .where((c) => c != 'الكل')
                      .map((cat) => DropdownMenuItem(
                            value: cat,
                            child: Text(cat,
                                style: const TextStyle(fontSize: 13.5)),
                          ))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      ctrl.updateActiveScript(category: val);
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // شريط الإحصائيات وقفل زمن الريلز + وضع المعاينة
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: A3eynColors.primaryNavy,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: A3eynColors.borderSubtle),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _statPill(Icons.notes_rounded, '$words كلمة',
                        A3eynColors.secondarySilver),
                    _statPill(
                      Icons.timer_rounded,
                      'المدة المتوقعة: $estSecondsث ($durationHint)',
                      durationBadgeColor,
                    ),
                    FilterChip(
                      selected: settings.targetDurationSeconds > 0,
                      selectedColor:
                          A3eynColors.accentOrange.withValues(alpha: 0.25),
                      checkmarkColor: A3eynColors.accentOrange,
                      label: Text(
                        settings.targetDurationSeconds > 0
                            ? 'قفل المدة: ${settings.targetDurationSeconds}ث'
                            : 'تفعيل قفل المدة (55ث)',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      onSelected: (enabled) {
                        ctrl.updateSettings(
                          settings.copyWith(
                            targetDurationSeconds:
                                enabled ? doc.targetSeconds.clamp(20, 600) : 0,
                          ),
                        );
                      },
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'لصق من الحافظة',
                      visualDensity: VisualDensity.compact,
                      onPressed: () async {
                        final data = await Clipboard.getData('text/plain');
                        if (data?.text != null && data!.text!.isNotEmpty) {
                          _insertCueAtCursor(data.text!);
                        }
                      },
                      icon: const Icon(Icons.content_paste_rounded, size: 19),
                    ),
                    IconButton(
                      tooltip: 'نسخ السكريبت',
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: doc.content));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('تم نسخ السكريبت للحافظة')),
                        );
                      },
                      icon: const Icon(Icons.copy_all_rounded, size: 19),
                    ),
                    const SizedBox(width: 6),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(
                          value: false,
                          icon: Icon(Icons.edit_rounded, size: 16),
                          label: Text('تحرير', style: TextStyle(fontSize: 12)),
                        ),
                        ButtonSegment(
                          value: true,
                          icon: Icon(Icons.visibility_rounded, size: 16),
                          label: Text('معاينة', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                      selected: {_previewRichMode},
                      onSelectionChanged: (s) =>
                          setState(() => _previewRichMode = s.first),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // شريط إدراج وسوم الإخراج الذكية بضغطة واحدة
          if (!_previewRichMode)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  const Text(
                    'وسوم الإخراج:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: A3eynColors.secondarySilver,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _cueInsertButton(
                      '[هوك]', '\n[هوك]\n', A3eynColors.accentOrange),
                  _cueInsertButton('[قيمة]', '\n[قيمة]\n', A3eynColors.gold),
                  _cueInsertButton('[CTA]', '\n[CTA]\n', A3eynColors.emerald),
                  _cueInsertButton(
                      'وقفة تنفس', '\n[وقفة 1ث]\n', A3eynColors.gold),
                  _cueInsertButton('تغيير نبرة', ' [تغيير نبرة] ',
                      const Color(0xFF38BDF8)),
                  _cueInsertButton('نبرة حماسية', ' [نبرة حماسية] ',
                      const Color(0xFF38BDF8)),
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ActionChip(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: A3eynColors.cardNavy,
                      side: const BorderSide(color: A3eynColors.accentOrange),
                      label: const Text(
                        '*تشديد كلمة*',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: A3eynColors.accentOrange,
                        ),
                      ),
                      onPressed: () =>
                          _insertCueAtCursor('*كلمة مهمة*', wrapSelection: true),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),

          // منطقة الكتابة أو المعاينة الحية
          Expanded(
            child: _previewRichMode
                ? Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: PrompterThemePalette.of(settings.colorTheme)
                          .background,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: A3eynColors.gold, width: 1.4),
                    ),
                    child: SingleChildScrollView(
                      child: ScriptRichRenderer(
                        content: doc.content,
                        settings: settings,
                        palette: PrompterThemePalette.of(settings.colorTheme),
                        scaleFactor: 0.62,
                      ),
                    ),
                  )
                : TextField(
                    controller: _contentTextCtrl,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 18,
                      height: 1.7,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: const InputDecoration(
                      hintText:
                          'اكتب السكريبت هنا... استخدم [هوك] و [قيمة] و [CTA]، وضع الكلمات المهمة بين *نجمتين* لتلوينها تلقائياً على شاشة الملقن...',
                      contentPadding: EdgeInsets.all(18),
                    ),
                    onChanged: (val) => ctrl.updateActiveScript(content: val),
                  ),
          ),
          const SizedBox(height: 12),

          // شريط الإطلاق السريع للتصوير
          Row(
            children: [
              Expanded(
                flex: 3,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  onPressed: () => _launchPrompter(autoStart: true),
                  icon: const Icon(Icons.rocket_launch_rounded),
                  label: Text(
                    settings.countdownSeconds > 0
                        ? 'ابدأ التصوير الآن (عد تنازلي ${settings.countdownSeconds}ث)'
                        : 'ابدأ التصوير الفوري الآن',
                    style: const TextStyle(
                        fontSize: 15.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    side: const BorderSide(color: A3eynColors.gold),
                  ),
                  onPressed: () => _launchPrompter(autoStart: false),
                  icon: const Icon(Icons.fullscreen_rounded,
                      color: A3eynColors.gold),
                  label: const Text('معاينة وضبط العدسة'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statPill(IconData icon, String text, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 5),
        Text(
          text,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _cueInsertButton(String label, String snippet, Color color) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: ActionChip(
        visualDensity: VisualDensity.compact,
        backgroundColor: color.withValues(alpha: 0.14),
        side: BorderSide(color: color),
        label: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        onPressed: () => _insertCueAtCursor(snippet),
      ),
    );
  }

  // ==================== اللوحة ٣: معايرة DJI 4P + ريموت Wi-Fi QR ====================
  Widget _buildCalibrationAndRemotePane() {
    final s = ctrl.settings;

    return Container(
      color: A3eynColors.deepStudioBg,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // ١. بطاقة التحكم اللاسلكي عبر الموبايل Wi-Fi / QR
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [A3eynColors.primaryNavy, A3eynColors.cardNavy],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: A3eynColors.gold, width: 1.3),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(Icons.wifi_tethering_rounded,
                        color: A3eynColors.emerald),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'ريموت الموبايل اللاسلكي (Wi-Fi / QR)',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'تحديث عنوان الشبكة',
                      onPressed: widget.onRefreshWifiServer,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'امسح الكود بكاميرا موبايلك للتحكم بالسرعة والتشغيل وتعديل النص عن بُعد والتابلت مركّب على كاميرا DJI (يعمل أوفلاين بدون إنترنت)',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: A3eynColors.secondarySilver,
                  ),
                ),
                const SizedBox(height: 12),
                QrCodeBox(data: ctrl.wifiServerUrl, size: 156),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () {
                    if (ctrl.wifiServerUrl.isNotEmpty) {
                      Clipboard.setData(
                          ClipboardData(text: ctrl.wifiServerUrl));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('تم نسخ رابط الريموت المحلي')),
                      );
                    }
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: A3eynColors.deepStudioBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.link_rounded,
                            size: 16, color: A3eynColors.gold),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            ctrl.wifiServerUrl.isEmpty
                                ? 'بانتظار شبكة Wi-Fi...'
                                : ctrl.wifiServerUrl,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: A3eynColors.gold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'الأجهزة المتصلة حالياً: ${ctrl.connectedRemoteClients}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: ctrl.connectedRemoteClients > 0
                        ? A3eynColors.emerald
                        : A3eynColors.secondarySilver,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ٢. وضع تثبيت التابلت مع كاميرا DJI 4P
          _sectionCard(
            title: 'معايرة التثبيت مع كاميرا DJI 4P',
            icon: Icons.camera_enhance_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _rigModeOptionCard(
                        selected: s.rigMode == RigMountMode.beamSplitter,
                        title: 'زجاج عاكس',
                        subtitle: 'Mirror + OLED أسود',
                        icon: Icons.flip_rounded,
                        onTap: () =>
                            ctrl.applyRigMountMode(RigMountMode.beamSplitter),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _rigModeOptionCard(
                        selected: s.rigMode == RigMountMode.directMount,
                        title: 'تثبيت مباشر',
                        subtitle: 'قرب حافة العدسة',
                        icon: Icons.tablet_android_rounded,
                        onTap: () =>
                            ctrl.applyRigMountMode(RigMountMode.directMount),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'اتجاه عكس الشاشة (Mirror 4-Way):',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _choiceChip(
                      'عادي',
                      s.mirrorMode == MirrorMode.none,
                      () => ctrl.updateSettings(
                          s.copyWith(mirrorMode: MirrorMode.none)),
                    ),
                    _choiceChip(
                      'مرآة أفقية (زجاج)',
                      s.mirrorMode == MirrorMode.horizontal,
                      () => ctrl.updateSettings(
                          s.copyWith(mirrorMode: MirrorMode.horizontal)),
                    ),
                    _choiceChip(
                      'مرآة عمودية',
                      s.mirrorMode == MirrorMode.vertical,
                      () => ctrl.updateSettings(
                          s.copyWith(mirrorMode: MirrorMode.vertical)),
                    ),
                    _choiceChip(
                      '180° مزدوج',
                      s.mirrorMode == MirrorMode.both,
                      () => ctrl.updateSettings(
                          s.copyWith(mirrorMode: MirrorMode.both)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'مسافة الوقوف عن عدسة DJI (تضبط عرض السطر لمنع حركة العين):',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _choiceChip(
                      'قريب 0.7م',
                      s.djiDistancePreset == DjiDistancePreset.close07m,
                      () => ctrl
                          .applyDjiDistancePreset(DjiDistancePreset.close07m),
                    ),
                    _choiceChip(
                      'متوسط 1.3م',
                      s.djiDistancePreset == DjiDistancePreset.medium13m,
                      () => ctrl
                          .applyDjiDistancePreset(DjiDistancePreset.medium13m),
                    ),
                    _choiceChip(
                      'بعيد 2.2م+',
                      s.djiDistancePreset == DjiDistancePreset.far22m,
                      () =>
                          ctrl.applyDjiDistancePreset(DjiDistancePreset.far22m),
                    ),
                  ],
                ),
                if (s.rigMode == RigMountMode.directMount) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'موقع عدسة DJI بالنسبة للتابلت:',
                    style:
                        TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _choiceChip(
                        'فوق التابلت',
                        s.lensEdgePosition == LensEdgePosition.top,
                        () => ctrl.updateSettings(
                            s.copyWith(lensEdgePosition: LensEdgePosition.top)),
                      ),
                      _choiceChip(
                        'تحت التابلت',
                        s.lensEdgePosition == LensEdgePosition.bottom,
                        () => ctrl.updateSettings(s.copyWith(
                            lensEdgePosition: LensEdgePosition.bottom)),
                      ),
                      _choiceChip(
                        'يمين التابلت',
                        s.lensEdgePosition == LensEdgePosition.right,
                        () => ctrl.updateSettings(s.copyWith(
                            lensEdgePosition: LensEdgePosition.right)),
                      ),
                      _choiceChip(
                        'يسار التابلت',
                        s.lensEdgePosition == LensEdgePosition.left,
                        () => ctrl.updateSettings(s.copyWith(
                            lensEdgePosition: LensEdgePosition.left)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ٣. السرعة والخط ومنطقة التركيز
          _sectionCard(
            title: 'السرعة، الخط، ومنطقة النظر',
            icon: Icons.speed_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _labeledSlider(
                  label: 'سرعة التمرير',
                  valueText: '${s.scrollSpeed.round()} (${s.estimatedWpm} ك/د)',
                  value: s.scrollSpeed,
                  min: 15,
                  max: 240,
                  onChanged: (v) => ctrl.updateSettings(
                    s.copyWith(scrollSpeed: v, targetDurationSeconds: 0),
                  ),
                ),
                _labeledSlider(
                  label: 'حجم الخط العربي',
                  valueText: '${s.fontSize.round()} pt',
                  value: s.fontSize,
                  min: 26,
                  max: 110,
                  onChanged: (v) => ctrl.updateSettings(
                    s.copyWith(
                        fontSize: v,
                        djiDistancePreset: DjiDistancePreset.custom),
                  ),
                ),
                _labeledSlider(
                  label: 'عرض منطقة النظر (Eye-Zone)',
                  valueText: '${(s.eyeZoneWidthFactor * 100).round()}%',
                  value: s.eyeZoneWidthFactor,
                  min: 0.35,
                  max: 0.96,
                  onChanged: (v) => ctrl.updateSettings(
                    s.copyWith(
                      eyeZoneWidthFactor: v,
                      djiDistancePreset: DjiDistancePreset.custom,
                    ),
                  ),
                ),
                _labeledSlider(
                  label: 'ارتفاع شريط العدسة البؤري',
                  valueText: '${(s.eyeLineVerticalPos * 100).round()}%',
                  value: s.eyeLineVerticalPos,
                  min: 0.18,
                  max: 0.80,
                  onChanged: (v) => ctrl.updateSettings(
                    s.copyWith(eyeLineVerticalPos: v),
                  ),
                ),
                _labeledSlider(
                  label: 'تباعد الأسطر',
                  valueText: s.lineHeight.toStringAsFixed(2),
                  value: s.lineHeight,
                  min: 1.25,
                  max: 2.20,
                  onChanged: (v) =>
                      ctrl.updateSettings(s.copyWith(lineHeight: v)),
                ),
                const SizedBox(height: 6),
                const Text(
                  'ثيم شاشة التلقين:',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: PrompterColorTheme.values.map((theme) {
                    final pal = PrompterThemePalette.of(theme);
                    return _choiceChip(
                      pal.label,
                      s.colorTheme == theme,
                      () => ctrl.updateSettings(s.copyWith(colorTheme: theme)),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ٤. المزامنة والتحكم الذكي بالصوت والبلوتوث
          _sectionCard(
            title: 'المزامنة والتحكم بدون لمس',
            icon: Icons.settings_remote_rounded,
            child: Column(
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    const Text(
                      'العد التنازلي قبل البدء:',
                      style: TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    Wrap(
                      spacing: 6,
                      children: [0, 3, 5, 10].map((sec) {
                        return _choiceChip(
                          sec == 0 ? 'فوري' : '$secث',
                          s.countdownSeconds == sec,
                          () => ctrl.updateSettings(
                              s.copyWith(countdownSeconds: sec)),
                        );
                      }).toList(),
                    ),
                  ],
                ),
                const Divider(height: 18, color: A3eynColors.borderSubtle),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeThumbColor: A3eynColors.accentOrange,
                  title: const Text(
                    'كلاكيت مزامنة DJI (فلاش + نغمة Slate)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'يصدر وميضاً ونغمة قبل النص لمزامنة صوت وفيديو DJI بالمونتاج',
                    style: TextStyle(
                        fontSize: 11, color: A3eynColors.secondarySilver),
                  ),
                  value: s.djiClapperSync,
                  onChanged: (v) =>
                      ctrl.updateSettings(s.copyWith(djiClapperSync: v)),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeThumbColor: A3eynColors.emerald,
                  title: const Text(
                    'التمرير الصوتي الذكي (يتحرك مع صوتك)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'يتوقف النص تلقائياً عندما تسكت أو ترتجل خارج النص',
                    style: TextStyle(
                        fontSize: 11, color: A3eynColors.secondarySilver),
                  ),
                  value: s.voiceScrollEnabled,
                  onChanged: (_) async {
                    final ok = await ctrl.toggleVoiceScroll();
                    if (!ok && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('يرجى منح صلاحية المايكروفون أولاً'),
                        ),
                      );
                    }
                  },
                ),
                if (s.voiceScrollEnabled)
                  _labeledSlider(
                    label: 'حساسية المايكروفون',
                    valueText: '${(s.voiceThreshold * 100).round()}%',
                    value: s.voiceThreshold,
                    min: 0.05,
                    max: 0.55,
                    onChanged: (v) =>
                        ctrl.updateSettings(s.copyWith(voiceThreshold: v)),
                  ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeThumbColor: A3eynColors.gold,
                  title: const Text(
                    'دعم ريموت البلوتوث وأزرار الصوت',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'تحكم بالسرعة والتشغيل من أي ريموت بلوتوث أو كيبورد',
                    style: TextStyle(
                        fontSize: 11, color: A3eynColors.secondarySilver),
                  ),
                  value: s.bluetoothVolumeRemote,
                  onChanged: (v) =>
                      ctrl.updateSettings(s.copyWith(bluetoothVolumeRemote: v)),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeThumbColor: A3eynColors.accentOrange,
                  title: const Text(
                    'تعتيم الأسطر خارج منطقة العدسة',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  value: s.focusDimming,
                  onChanged: (v) =>
                      ctrl.updateSettings(s.copyWith(focusDimming: v)),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeThumbColor: A3eynColors.accentOrange,
                  title: const Text(
                    'رفع سطوع التابلت 100% للزجاج العاكس',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  value: s.maxBrightnessOnPrompt,
                  onChanged: (v) =>
                      ctrl.updateSettings(s.copyWith(maxBrightnessOnPrompt: v)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: A3eynColors.primaryNavy,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: A3eynColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: A3eynColors.accentOrange),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _rigModeOptionCard({
    required bool selected,
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? A3eynColors.cardNavy : A3eynColors.deepStudioBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color:
                selected ? A3eynColors.accentOrange : A3eynColors.borderSubtle,
            width: selected ? 1.8 : 1.0,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: selected
                  ? A3eynColors.accentOrange
                  : A3eynColors.secondarySilver,
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            ),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 10.5,
                color: A3eynColors.secondarySilver,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _choiceChip(String label, bool selected, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? A3eynColors.accentOrange
              : A3eynColors.deepStudioBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color:
                selected ? A3eynColors.accentOrange : A3eynColors.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : A3eynColors.secondarySilver,
          ),
        ),
      ),
    );
  }

  Widget _labeledSlider({
    required String label,
    required String valueText,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              Text(
                valueText,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: A3eynColors.gold,
                ),
              ),
            ],
          ),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  void _showWirelessRemoteDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: A3eynColors.primaryNavy,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: A3eynColors.gold),
        ),
        title: const Text(
          'ريموت الموبايل عبر Wi-Fi / QR',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '١. تأكد أن الموبايل والتابلت على نفس شبكة Wi-Fi (أو افتح Hotspot من موبايلك للتابلت بدون إنترنت).\n٢. امسح الكود بكاميرا الموبايل لفتح ريموت المخرج فوراً:',
              textAlign: TextAlign.center,
              style:
                  TextStyle(fontSize: 13, color: A3eynColors.secondarySilver),
            ),
            const SizedBox(height: 16),
            QrCodeBox(data: ctrl.wifiServerUrl, size: 200),
            const SizedBox(height: 12),
            SelectableText(
              ctrl.wifiServerUrl,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: A3eynColors.gold,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  void _showTemplatesSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: A3eynColors.primaryNavy,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'اختر قالب سكريبت احترافي (@a3eyn)',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            ListTile(
              tileColor: A3eynColors.cardNavy,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              leading: const Icon(Icons.bolt_rounded,
                  color: A3eynColors.accentOrange),
              title: const Text('قالب ريلز تعليمي سريع (45-60 ثانية)',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('هيكل: هوك صادم -> 3 نقاط قيمة -> CTA واحد'),
              onTap: () {
                Navigator.pop(ctx);
                ctrl.createNewScript(
                  title: 'ريلز تعليمي — ٣ خطوات عملية',
                  category: 'محتوى تعليمي',
                  templateContent:
                      '[هوك]\n*٣ أخطاء* تمنع محتواك من التحول إلى مبيعات حقيقية حتى لو مشاهداتك عالية!\n\n[وقفة 1ث]\n\n[قيمة]\nالأول: تتكلم عن نفسك بدل ما تتكلم عن وجع العميل.\nالثاني: تنطي معلومات عامة بدون *خطوة تطبيقية واضحة*.\nالثالث: تختم الفيديو بدون طلب واحد مباشر.\n\n[CTA]\nاحفظ هذا الفيديو وطبّقه على ريلزك الجاي.',
                );
              },
            ),
            const SizedBox(height: 8),
            ListTile(
              tileColor: A3eynColors.cardNavy,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              leading:
                  const Icon(Icons.campaign_rounded, color: A3eynColors.gold),
              title: const Text('قالب إعلان ميتا بيعي مباشر (Direct Response)',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle:
                  const Text('هيكل: استدعاء الفئة -> المشكلة -> الحل والضمان -> CTA'),
              onTap: () {
                Navigator.pop(ctx);
                ctrl.createNewScript(
                  title: 'إعلان ميتا ممول — عرض مباشر',
                  category: 'بيع مباشر',
                  templateContent:
                      '[هوك]\nإذا عندك مشروع بالعراق أو الخليج وتصرف على إعلانات ميتا بدون عائد واضح.. *وقف الحملة واسمعني ٣٠ ثانية*.\n\n[وقفة 1ث]\n\n[قيمة]\nالإعلان الناجح اليوم يعتمد على *الرسالة البيعية والكرييتف* بنسبة ٨٠٪.\nلهذا جهزنا منظومة كتابة وإدارة حملات تركز على تكلفة المبيعة الفعلية مو مجرد لايكات.\n\n[CTA]\nاضغط الرابط جوّا الفيديو واحجز جلسة تشخيص حملتك الآن.',
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
