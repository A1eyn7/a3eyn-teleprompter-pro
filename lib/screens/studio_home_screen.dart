import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/prompter_models.dart';
import '../state/prompter_controller.dart';
import '../theme/a3eyn_theme.dart';
import '../widgets/qr_code_box.dart';
import '../widgets/script_rich_renderer.dart';
import '../widgets/studio_ui.dart';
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
  int _compactTabIndex = 1;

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

  Future<void> _launchPrompter({
    bool autoStart = false,
    bool? splitScreenMode,
  }) async {
    await ctrl.enterPrompterStage(
      autoStart: autoStart,
      splitScreenMode: splitScreenMode,
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 320),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (_, animation, _) =>
            PrompterStageScreen(controller: ctrl),
        transitionsBuilder: (_, animation, _, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.97, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isWideTablet = width >= 1080;
        final isMediumTablet = width >= 740 && width < 1080;

        return Scaffold(
          appBar: _buildTopStudioBar(
            context,
            isCompact: width < 740,
            showDrawerMenu: isMediumTablet,
          ),
          bottomNavigationBar: width < 740
              ? _buildCompactBottomBar()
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
                      SizedBox(width: 315, child: _buildLibraryPane()),
                      const VerticalDivider(
                          width: 1, color: A3eynColors.borderSubtle),
                      Expanded(flex: 6, child: _buildEditorPane()),
                      const VerticalDivider(
                          width: 1, color: A3eynColors.borderSubtle),
                      SizedBox(
                          width: 375, child: _buildCalibrationAndRemotePane()),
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
                            width: 350,
                            child: _buildCalibrationAndRemotePane(),
                          ),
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

  Widget _buildCompactBottomBar() {
    final items = [
      (Icons.library_books_rounded, 'مكتبة النصوص'),
      (Icons.edit_note_rounded, 'محرر النصوص'),
      (Icons.tune_rounded, 'إعدادات الكاميرا'),
    ];

    return Container(
      height: 66,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const BoxDecoration(
        color: A3eynColors.primaryNavy,
        border: Border(top: BorderSide(color: A3eynColors.borderSubtle)),
      ),
      child: Row(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: StudioButton(
                label: items[i].$2,
                icon: items[i].$1,
                height: 46,
                fontSize: 12.5,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                variant: _compactTabIndex == i
                    ? StudioButtonVariant.primary
                    : StudioButtonVariant.secondary,
                onPressed: () => setState(() => _compactTabIndex = i),
              ),
            ),
          ],
        ],
      ),
    );
  }

  PreferredSizeWidget _buildTopStudioBar(
    BuildContext context, {
    required bool isCompact,
    required bool showDrawerMenu,
  }) {
    final settings = ctrl.settings;
    return AppBar(
      toolbarHeight: 70,
      automaticallyImplyLeading: showDrawerMenu,
      titleSpacing: showDrawerMenu ? 4 : 16,
      title: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [A3eynColors.cardNavy, A3eynColors.deepStudioBg],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: A3eynColors.gold, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: A3eynColors.accentOrange.withValues(alpha: 0.20),
                  blurRadius: 12,
                ),
              ],
            ),
            child: const Icon(
              Icons.subtitles_rounded,
              color: A3eynColors.accentOrange,
              size: 24,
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
                        'ملقن الاستوديو الاحترافي',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: A3eynTheme.uiFont,
                          fontSize: 17.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      height: 24,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: A3eynColors.gold.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: A3eynColors.gold, width: 1),
                      ),
                      child: const Center(
                        child: Text(
                          'إصدار التابلت والكاميرات',
                          textHeightBehavior: TextHeightBehavior(
                            applyHeightToFirstAscent: false,
                            applyHeightToLastDescent: false,
                          ),
                          style: TextStyle(
                            fontFamily: A3eynTheme.uiFont,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                            color: A3eynColors.gold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (!isCompact)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      settings.splitScreenCameraMode
                          ? 'الوضع الحالي: تقسيم الشاشة لنصفين لوضع الكاميرا أمام التابلت وبدء التصوير'
                          : settings.rigMode == RigMountMode.beamSplitter
                              ? 'الوضع الحالي: شاشة كاملة مع عكس النص للزجاج العاكس أمام الكاميرا'
                              : 'الوضع الحالي: شاشة كاملة للقراءة المباشرة بمحاذاة عدسة الكاميرا',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: A3eynTheme.uiFont,
                        fontSize: 11.5,
                        color: A3eynColors.secondarySilver,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        if (!isCompact) ...[
          Center(
            child: StudioButton(
              label: ctrl.wifiServerRunning
                  ? 'التحكم بالهاتف (${ctrl.connectedRemoteClients})'
                  : 'التحكم بالهاتف',
              icon: Icons.qr_code_2_rounded,
              variant: ctrl.connectedRemoteClients > 0
                  ? StudioButtonVariant.emerald
                  : StudioButtonVariant.secondary,
              height: 44,
              fontSize: 13,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              onPressed: () => _showWirelessRemoteDialog(context),
            ),
          ),
          const SizedBox(width: 10),
          Center(
            child: StudioButton(
              label: 'تقسيم الشاشة للكاميرا',
              icon: Icons.vertical_split_rounded,
              variant: StudioButtonVariant.gold,
              height: 44,
              fontSize: 13,
              padding: const EdgeInsets.symmetric(horizontal: 15),
              onPressed: () =>
                  _launchPrompter(autoStart: false, splitScreenMode: true),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Center(
            child: StudioButton(
              label: isCompact ? 'بدء التلقين' : 'فتح شاشة التلقين',
              icon: Icons.play_circle_fill_rounded,
              variant: StudioButtonVariant.primary,
              glowing: true,
              height: 44,
              fontSize: 13.5,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              onPressed: () => _launchPrompter(autoStart: false),
            ),
          ),
        ),
      ],
    );
  }

  // ==================== اللوحة الأولى: مكتبة النصوص والقوالب ====================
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
                child: StudioButton(
                  label: 'إنشاء نص جديد',
                  icon: Icons.add_rounded,
                  height: 46,
                  expand: true,
                  onPressed: () => ctrl.createNewScript(),
                ),
              ),
              const SizedBox(width: 8),
              StudioIconButton(
                icon: Icons.auto_awesome_rounded,
                tooltip: 'اختيار من النماذج الجاهزة',
                size: 46,
                isActive: true,
                activeColor: A3eynColors.gold,
                onPressed: () => _showTemplatesSheet(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            onChanged: ctrl.setSearchQuery,
            decoration: const InputDecoration(
              hintText: 'ابحث في عناوين ومحتوى النصوص...',
              prefixIcon: Icon(
                Icons.search_rounded,
                color: A3eynColors.secondarySilver,
              ),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: ScriptDocument.defaultCategories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final cat = ScriptDocument.defaultCategories[index];
                return StudioChip(
                  label: cat,
                  selected: ctrl.selectedCategory == cat,
                  onTap: () => ctrl.setCategoryFilter(cat),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: scripts.isEmpty
                ? const Center(
                    child: Text(
                      'لا توجد نصوص مطابقة لبحثك الحالي',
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

                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ctrl.selectScript(doc.id);
                          setState(() => _compactTabIndex = 1);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? A3eynColors.cardNavy
                                : A3eynColors.primaryNavy,
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: isSelected
                                  ? A3eynColors.accentOrange
                                  : A3eynColors.borderSubtle,
                              width: isSelected ? 1.7 : 1.0,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: A3eynColors.accentOrange
                                          .withValues(alpha: 0.16),
                                      blurRadius: 12,
                                    ),
                                  ]
                                : null,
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
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () {
                                      ctrl.selectScript(doc.id);
                                      ctrl.updateActiveScript(
                                          isFavorite: !doc.isFavorite);
                                    },
                                    child: Icon(
                                      doc.isFavorite
                                          ? Icons.star_rounded
                                          : Icons.star_border_rounded,
                                      size: 21,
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
                                  height: 1.45,
                                  color: A3eynColors.secondarySilver
                                      .withValues(alpha: 0.82),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    height: 26,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10),
                                    decoration: BoxDecoration(
                                      color: A3eynColors.deepStudioBg,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Center(
                                      child: Text(
                                        '${doc.wordCount} كلمة • $estSec ثانية',
                                        textHeightBehavior:
                                            const TextHeightBehavior(
                                          applyHeightToFirstAscent: false,
                                          applyHeightToLastDescent: false,
                                        ),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          height: 1.1,
                                          color: A3eynColors.gold,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Tooltip(
                                        message: 'تكرار النص',
                                        child: InkWell(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          onTap: () =>
                                              ctrl.duplicateScript(doc.id),
                                          child: const Padding(
                                            padding: EdgeInsets.all(5),
                                            child: Icon(
                                              Icons.copy_rounded,
                                              size: 16,
                                              color:
                                                  A3eynColors.secondarySilver,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (ctrl.allScripts.length > 1)
                                        Tooltip(
                                          message: 'حذف النص',
                                          child: InkWell(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            onTap: () =>
                                                ctrl.deleteScript(doc.id),
                                            child: const Padding(
                                              padding: EdgeInsets.all(5),
                                              child: Icon(
                                                Icons.delete_outline_rounded,
                                                size: 17,
                                                color: Color(0xFFF87171),
                                              ),
                                            ),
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

  // ==================== اللوحة الثانية: محرر النصوص الذكي ====================
  Widget _buildEditorPane() {
    final doc = ctrl.activeScript;
    final settings = ctrl.settings;
    final words = doc.wordCount;
    final estSeconds =
        doc.estimatedDurationSeconds(wpm: settings.estimatedWpm);

    Color durationBadgeColor = A3eynColors.emerald;
    String durationHint = 'مناسب للمقاطع القصيرة';
    if (estSeconds > 90) {
      durationBadgeColor = A3eynColors.accentOrange;
      durationHint = 'مقطع طويل';
    } else if (estSeconds > 62) {
      durationBadgeColor = A3eynColors.gold;
      durationHint = 'مقطع متوسط';
    }

    final categories = ScriptDocument.defaultCategories
        .where((c) => c != 'جميع النصوص')
        .toList();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // العنوان والتصنيف
          Row(
            children: [
              Expanded(
                flex: 5,
                child: TextField(
                  controller: _titleTextCtrl,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700),
                  decoration: const InputDecoration(
                    labelText: 'عنوان النص',
                    prefixIcon: Icon(
                      Icons.article_rounded,
                      color: A3eynColors.accentOrange,
                    ),
                  ),
                  onChanged: (val) => ctrl.updateActiveScript(title: val),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: categories.contains(doc.category)
                      ? doc.category
                      : categories.first,
                  dropdownColor: A3eynColors.cardNavy,
                  decoration: const InputDecoration(labelText: 'التصنيف'),
                  items: categories
                      .map(
                        (cat) => DropdownMenuItem(
                          value: cat,
                          child: Text(
                            cat,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13.5),
                          ),
                        ),
                      )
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

          // شريط الإحصائيات وأدوات النسخ والمعاينة
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: A3eynColors.primaryNavy,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: A3eynColors.borderSubtle),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _statPill(
                      Icons.notes_rounded,
                      '$words كلمة',
                      A3eynColors.secondarySilver,
                    ),
                    _statPill(
                      Icons.timer_rounded,
                      'الزمن المقدر: $estSeconds ثانية ($durationHint)',
                      durationBadgeColor,
                    ),
                    StudioChip(
                      label: settings.targetDurationSeconds > 0
                          ? 'تثبيت الزمن: ${settings.targetDurationSeconds} ثانية'
                          : 'تثبيت زمن القراءة (٥٥ ثانية)',
                      icon: Icons.lock_clock_rounded,
                      selected: settings.targetDurationSeconds > 0,
                      height: 34,
                      onTap: () {
                        final enable = settings.targetDurationSeconds <= 0;
                        ctrl.updateSettings(
                          settings.copyWith(
                            targetDurationSeconds:
                                enable ? doc.targetSeconds.clamp(20, 600) : 0,
                          ),
                        );
                      },
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    StudioIconButton(
                      icon: Icons.content_paste_rounded,
                      tooltip: 'لصق نص من الحافظة',
                      size: 38,
                      onPressed: () async {
                        final data = await Clipboard.getData('text/plain');
                        if (data?.text != null && data!.text!.isNotEmpty) {
                          _insertCueAtCursor(data.text!);
                        }
                      },
                    ),
                    const SizedBox(width: 6),
                    StudioIconButton(
                      icon: Icons.copy_all_rounded,
                      tooltip: 'نسخ النص بالكامل',
                      size: 38,
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: doc.content));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('تم نسخ النص إلى الحافظة بنجاح'),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 10),
                    StudioSegmentedBar<bool>(
                      height: 38,
                      selectedValue: _previewRichMode,
                      onChanged: (val) =>
                          setState(() => _previewRichMode = val),
                      items: const [
                        StudioSegmentItem(
                          value: false,
                          label: 'تحرير النص',
                          icon: Icons.edit_rounded,
                        ),
                        StudioSegmentItem(
                          value: true,
                          label: 'معاينة العرض',
                          icon: Icons.visibility_rounded,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // شريط إدراج علامات الإخراج المتمركزة
          if (!_previewRichMode)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  const Text(
                    'إدراج علامة إخراج:',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: A3eynColors.secondarySilver,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _cueButton('مقدمة جاذبة', '\n[مقدمة جاذبة]\n',
                      A3eynColors.accentOrange),
                  _cueButton(
                      'الفكرة الرئيسية', '\n[الفكرة الرئيسية]\n', A3eynColors.gold),
                  _cueButton('دعوة لاتخاذ إجراء', '\n[دعوة لاتخاذ إجراء]\n',
                      A3eynColors.emerald),
                  _cueButton(
                      'وقفة قصيرة', '\n[وقفة قصيرة]\n', A3eynColors.gold),
                  _cueButton(
                      'نبرة حماسية', ' [نبرة حماسية] ', A3eynColors.skyInfo),
                  StudioChip(
                    label: 'تمييز كلمة مهمة',
                    icon: Icons.auto_fix_high_rounded,
                    selected: false,
                    accentColor: A3eynColors.accentOrange,
                    height: 34,
                    onTap: () =>
                        _insertCueAtCursor('*كلمة مهمة*', wrapSelection: true),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),

          // مساحة المحرر أو المعاينة الحية
          Expanded(
            child: _previewRichMode
                ? Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: PrompterThemePalette.of(settings.colorTheme)
                          .background,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: A3eynColors.gold, width: 1.4),
                    ),
                    child: SingleChildScrollView(
                      child: ScriptRichRenderer(
                        content: doc.content,
                        settings: settings,
                        palette: PrompterThemePalette.of(settings.colorTheme),
                        scaleFactor: 0.65,
                      ),
                    ),
                  )
                : TextField(
                    controller: _contentTextCtrl,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    style: TextStyle(
                      fontFamily: settings.fontChoice.fontFamily,
                      fontSize: 18.5,
                      height: 1.75,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: const InputDecoration(
                      hintText:
                          'اكتب نص الإلقاء هنا بوضوح... يمكنك استخدام علامات الإخراج بالأعلى أو إحاطة الكلمات المهمة بنجمتين *مثل هذا* لتمييزها تلقائياً أثناء القراءة...',
                      contentPadding: EdgeInsets.all(20),
                    ),
                    onChanged: (val) => ctrl.updateActiveScript(content: val),
                  ),
          ),
          const SizedBox(height: 14),

          // أزرار الإطلاق الاحترافية المتمركزة بالتساوي على عرض المحرر
          Row(
            children: [
              Expanded(
                child: StudioButton(
                  label: 'تقسيم الشاشة لنصفين مع الكاميرا',
                  icon: Icons.vertical_split_rounded,
                  variant: StudioButtonVariant.gold,
                  height: 52,
                  fontSize: 14,
                  expand: true,
                  glowing: true,
                  onPressed: () =>
                      _launchPrompter(autoStart: false, splitScreenMode: true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StudioButton(
                  label: settings.countdownSeconds > 0
                      ? 'بدء التصوير الكامل (عد ${settings.countdownSeconds} ثوانٍ)'
                      : 'بدء التصوير الكامل فوراً',
                  icon: Icons.videocam_rounded,
                  variant: StudioButtonVariant.primary,
                  height: 52,
                  fontSize: 14,
                  expand: true,
                  glowing: true,
                  onPressed: () =>
                      _launchPrompter(autoStart: true, splitScreenMode: false),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statPill(IconData icon, String text, Color color) {
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: A3eynColors.deepStudioBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Center(
        widthFactor: 1.0,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Text(
              text,
              textHeightBehavior: const TextHeightBehavior(
                applyHeightToFirstAscent: false,
                applyHeightToLastDescent: false,
              ),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1.15,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cueButton(String label, String snippet, Color color) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: StudioChip(
        label: label,
        selected: false,
        accentColor: color,
        height: 34,
        onTap: () => _insertCueAtCursor(snippet),
      ),
    );
  }

  // ==================== اللوحة الثالثة: إعدادات تقسيم الشاشة والكاميرا والتحكم اللاسلكي ====================
  Widget _buildCalibrationAndRemotePane() {
    final s = ctrl.settings;

    return Container(
      color: A3eynColors.deepStudioBg,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // ١. بطاقة خاصية تقسيم الشاشة لنصفين لوضع الكاميرا أمام الآيباد أو التابلت
          _sectionCard(
            title: 'تقسيم الشاشة لنصفين لوضع الكاميرا',
            icon: Icons.vertical_split_rounded,
            highlightGold: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'عند وضع الكاميرا مباشرةً أمام الآيباد أو التابلت، يقسم هذا الوضع الشاشة إلى نصفين: نصف معتم خلف عدسة الكاميرا لمنع التوهج، ونصف يعرض النص بمحاذاة العدسة تماماً.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: A3eynColors.secondarySilver,
                  ),
                ),
                const SizedBox(height: 12),
                StudioButton(
                  label: s.splitScreenCameraMode
                      ? 'وضع تقسيم الشاشة مفعّل — افتح شاشة التصوير'
                      : 'تفعيل وفتح شاشة التصوير المقسمة الآن',
                  icon: Icons.videocam_rounded,
                  variant: s.splitScreenCameraMode
                      ? StudioButtonVariant.primary
                      : StudioButtonVariant.gold,
                  height: 46,
                  fontSize: 13.5,
                  expand: true,
                  onPressed: () =>
                      _launchPrompter(autoStart: false, splitScreenMode: true),
                ),
                const SizedBox(height: 12),
                const Text(
                  'اتجاه تقسيم الشاشة:',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: StudioButton(
                        label: 'جانبي (يمين ويسار)',
                        icon: Icons.vertical_split_rounded,
                        height: 42,
                        fontSize: 12,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        variant: s.splitAxis == SplitAxisMode.sideBySide
                            ? StudioButtonVariant.primary
                            : StudioButtonVariant.secondary,
                        onPressed: () => ctrl.updateSettings(
                          s.copyWith(
                            splitScreenCameraMode: true,
                            splitAxis: SplitAxisMode.sideBySide,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StudioButton(
                        label: 'طولي (أعلى وأسفل)',
                        icon: Icons.horizontal_split_rounded,
                        height: 42,
                        fontSize: 12,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        variant: s.splitAxis == SplitAxisMode.topBottom
                            ? StudioButtonVariant.primary
                            : StudioButtonVariant.secondary,
                        onPressed: () => ctrl.updateSettings(
                          s.copyWith(
                            splitScreenCameraMode: true,
                            splitAxis: SplitAxisMode.topBottom,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                StudioButton(
                  label: s.cameraOnFirstHalf
                      ? 'تبديل الموضع (الكاميرا حالياً في النصف الأول)'
                      : 'تبديل الموضع (الكاميرا حالياً في النصف الثاني)',
                  icon: Icons.swap_horiz_rounded,
                  variant: StudioButtonVariant.secondary,
                  height: 40,
                  fontSize: 12,
                  expand: true,
                  onPressed: () => ctrl.swapSplitHalves(),
                ),
                const SizedBox(height: 6),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeThumbColor: A3eynColors.accentOrange,
                  title: const Text(
                    'إعتام كامل خلف الكاميرا عند بدء التصوير',
                    style:
                        TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  value: s.pureBlackBehindCamera,
                  onChanged: (v) => ctrl
                      .updateSettings(s.copyWith(pureBlackBehindCamera: v)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ٢. بطاقة التحكم اللاسلكي عبر الهاتف
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [A3eynColors.primaryNavy, A3eynColors.cardNavy],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: A3eynColors.borderSubtle),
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
                        'التحكم اللاسلكي من الهاتف (بدون إنترنت)',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    StudioIconButton(
                      icon: Icons.refresh_rounded,
                      tooltip: 'تحديث اتصال الشبكة المحلية',
                      size: 36,
                      onPressed: widget.onRefreshWifiServer,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'امسح الرمز بكاميرا هاتفك المتصل بنفس شبكة التابلت للتحكم في السرعة وتقسيم الشاشة وتعديل النص عن بُعد.',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.45,
                    color: A3eynColors.secondarySilver,
                  ),
                ),
                const SizedBox(height: 12),
                QrCodeBox(data: ctrl.wifiServerUrl, size: 150),
                const SizedBox(height: 10),
                StudioButton(
                  label: ctrl.wifiServerUrl.isEmpty
                      ? 'بانتظار الاتصال بالشبكة المحلية'
                      : 'نسخ رابط التحكم: ${ctrl.wifiServerUrl}',
                  icon: Icons.link_rounded,
                  variant: StudioButtonVariant.secondary,
                  height: 38,
                  fontSize: 12,
                  onPressed: () {
                    if (ctrl.wifiServerUrl.isNotEmpty) {
                      Clipboard.setData(
                          ClipboardData(text: ctrl.wifiServerUrl));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('تم نسخ رابط التحكم المحلي بنجاح'),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ٣. معايرة الزجاج العاكس واتجاه النص والمسافة
          _sectionCard(
            title: 'معايرة الزجاج العاكس ومسافة العدسة',
            icon: Icons.camera_enhance_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: StudioButton(
                        label: 'قراءة مباشرة',
                        icon: Icons.tablet_mac_rounded,
                        height: 44,
                        fontSize: 12.5,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        variant: s.rigMode == RigMountMode.directMount
                            ? StudioButtonVariant.primary
                            : StudioButtonVariant.secondary,
                        onPressed: () =>
                            ctrl.applyRigMountMode(RigMountMode.directMount),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StudioButton(
                        label: 'زجاج عاكس',
                        icon: Icons.flip_rounded,
                        height: 44,
                        fontSize: 12.5,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        variant: s.rigMode == RigMountMode.beamSplitter
                            ? StudioButtonVariant.primary
                            : StudioButtonVariant.secondary,
                        onPressed: () =>
                            ctrl.applyRigMountMode(RigMountMode.beamSplitter),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'اتجاه عكس النص:',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StudioChip(
                      label: 'طبيعي',
                      selected: s.mirrorMode == MirrorMode.none,
                      onTap: () => ctrl.updateSettings(
                          s.copyWith(mirrorMode: MirrorMode.none)),
                    ),
                    StudioChip(
                      label: 'عكس أفقي للزجاج',
                      selected: s.mirrorMode == MirrorMode.horizontal,
                      onTap: () => ctrl.updateSettings(
                          s.copyWith(mirrorMode: MirrorMode.horizontal)),
                    ),
                    StudioChip(
                      label: 'عكس عمودي',
                      selected: s.mirrorMode == MirrorMode.vertical,
                      onTap: () => ctrl.updateSettings(
                          s.copyWith(mirrorMode: MirrorMode.vertical)),
                    ),
                    StudioChip(
                      label: 'تدوير ١٨٠°',
                      selected: s.mirrorMode == MirrorMode.both,
                      onTap: () => ctrl.updateSettings(
                          s.copyWith(mirrorMode: MirrorMode.both)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'مسافة الجلوس أو الوقوف أمام الكاميرا:',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StudioChip(
                      label: 'قريبة (٧٠ سم)',
                      selected:
                          s.djiDistancePreset == DjiDistancePreset.close07m,
                      onTap: () => ctrl
                          .applyDjiDistancePreset(DjiDistancePreset.close07m),
                    ),
                    StudioChip(
                      label: 'متوسطة (١٫٣ متر)',
                      selected:
                          s.djiDistancePreset == DjiDistancePreset.medium13m,
                      onTap: () => ctrl
                          .applyDjiDistancePreset(DjiDistancePreset.medium13m),
                    ),
                    StudioChip(
                      label: 'بعيدة (٢٫٢ متر)',
                      selected: s.djiDistancePreset == DjiDistancePreset.far22m,
                      onTap: () =>
                          ctrl.applyDjiDistancePreset(DjiDistancePreset.far22m),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ٤. الخطوط، السرعة، والألوان
          _sectionCard(
            title: 'الخطوط العربية، السرعة، والسمة البصرية',
            icon: Icons.text_fields_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'نوع الخط العربي في شاشة التلقين:',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: PrompterFontChoice.values.map((f) {
                    return StudioChip(
                      label: f.arabicLabel,
                      selected: s.fontChoice == f,
                      onTap: () =>
                          ctrl.updateSettings(s.copyWith(fontChoice: f)),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                _labeledSlider(
                  label: 'سرعة التمرير',
                  valueText: '${s.estimatedWpm} كلمة في الدقيقة',
                  value: s.scrollSpeed,
                  min: 15,
                  max: 240,
                  onChanged: (v) => ctrl.updateSettings(
                    s.copyWith(scrollSpeed: v, targetDurationSeconds: 0),
                  ),
                ),
                _labeledSlider(
                  label: 'حجم الخط العربي',
                  valueText: '${s.fontSize.round()} نقطة',
                  value: s.fontSize,
                  min: 24,
                  max: 110,
                  onChanged: (v) => ctrl.updateSettings(
                    s.copyWith(
                      fontSize: v,
                      djiDistancePreset: DjiDistancePreset.custom,
                    ),
                  ),
                ),
                _labeledSlider(
                  label: 'عرض عمود القراءة لتثبيت نظرة العين',
                  valueText: '${(s.eyeZoneWidthFactor * 100).round()}٪',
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
                  label: 'ارتفاع شريط التركيز البؤري',
                  valueText: '${(s.eyeLineVerticalPos * 100).round()}٪',
                  value: s.eyeLineVerticalPos,
                  min: 0.18,
                  max: 0.78,
                  onChanged: (v) =>
                      ctrl.updateSettings(s.copyWith(eyeLineVerticalPos: v)),
                ),
                const SizedBox(height: 6),
                const Text(
                  'ألوان شاشة التلقين:',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: PrompterColorTheme.values.map((theme) {
                    final pal = PrompterThemePalette.of(theme);
                    return StudioChip(
                      label: pal.label,
                      selected: s.colorTheme == theme,
                      onTap: () =>
                          ctrl.updateSettings(s.copyWith(colorTheme: theme)),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ٥. المؤثرات السينمائية والتحكم الذكي
          _sectionCard(
            title: 'المؤثرات السينمائية والتحكم الصوتي',
            icon: Icons.auto_awesome_motion_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    const Text(
                      'العد التنازلي قبل التصوير:',
                      style: TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    Wrap(
                      spacing: 6,
                      children: [0, 3, 5, 10].map((sec) {
                        return StudioChip(
                          label: sec == 0 ? 'فوري' : '$sec ثوانٍ',
                          height: 32,
                          selected: s.countdownSeconds == sec,
                          onTap: () => ctrl.updateSettings(
                              s.copyWith(countdownSeconds: sec)),
                        );
                      }).toList(),
                    ),
                  ],
                ),
                const Divider(height: 20, color: A3eynColors.borderSubtle),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeThumbColor: A3eynColors.gold,
                  title: const Text(
                    'المؤثرات البصرية والتوهج البؤري السينمائي',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'إطار الكاميرا الاحترافي وحلقة العد المتحركة والموجات الصوتية',
                    style: TextStyle(
                        fontSize: 11, color: A3eynColors.secondarySilver),
                  ),
                  value: s.cinemaEffects,
                  onChanged: (v) =>
                      ctrl.updateSettings(s.copyWith(cinemaEffects: v)),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeThumbColor: A3eynColors.accentOrange,
                  title: const Text(
                    'إشارة الكلاكيت الضوئية والصوتية للمزامنة',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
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
                    'التتبع الصوتي الذكي عبر المايكروفون',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'ينساب النص أثناء حديثك ويتوقف تلقائياً عند السكوت',
                    style: TextStyle(
                        fontSize: 11, color: A3eynColors.secondarySilver),
                  ),
                  value: s.voiceScrollEnabled,
                  onChanged: (_) async {
                    final ok = await ctrl.toggleVoiceScroll();
                    if (!ok && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('يرجى السماح بصلاحية المايكروفون أولاً'),
                        ),
                      );
                    }
                  },
                ),
                if (s.voiceScrollEnabled)
                  _labeledSlider(
                    label: 'حساسية التقاط الصوت',
                    valueText: '${(s.voiceThreshold * 100).round()}٪',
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
                    'التحكم عبر جهاز البلوتوث وأزرار الصوت',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  value: s.bluetoothVolumeRemote,
                  onChanged: (v) =>
                      ctrl.updateSettings(s.copyWith(bluetoothVolumeRemote: v)),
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
    bool highlightGold = false,
  }) {
    return Material(
      color: A3eynColors.primaryNavy,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: highlightGold ? A3eynColors.gold : A3eynColors.borderSubtle,
          width: highlightGold ? 1.4 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: highlightGold
                      ? A3eynColors.gold
                      : A3eynColors.accentOrange,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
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
              Flexible(
                child: Text(
                  label,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                valueText,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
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
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: A3eynColors.gold),
        ),
        title: const Text(
          'التحكم اللاسلكي من الهاتف',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'اربط الهاتف والتابلت على نفس شبكة الواي فاي (أو نقطة الاتصال الشخصية بدون إنترنت)، ثم امسح الرمز بكاميرا الهاتف لفتح وحدة التحكم الفورية:',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: A3eynColors.secondarySilver,
              ),
            ),
            const SizedBox(height: 16),
            QrCodeBox(data: ctrl.wifiServerUrl, size: 196),
            const SizedBox(height: 12),
            SelectableText(
              ctrl.wifiServerUrl,
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: A3eynColors.gold,
              ),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          StudioButton(
            label: 'إغلاق النافذة',
            variant: StudioButtonVariant.secondary,
            height: 42,
            onPressed: () => Navigator.pop(ctx),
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'اختر نموذج نص احترافي جاهز للتصوير',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            ListTile(
              tileColor: A3eynColors.cardNavy,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              leading: const Icon(Icons.bolt_rounded,
                  color: A3eynColors.accentOrange),
              title: const Text('نموذج مقطع تعليمي قصير (٤٥ إلى ٦٠ ثانية)',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text(
                  'مبني على: مقدمة جاذبة ثم ثلاث نقاط عملية ثم دعوة واضحة'),
              onTap: () {
                Navigator.pop(ctx);
                ctrl.createNewScript(
                  title: 'مقطع تعليمي — ثلاث خطوات عملية',
                  category: 'محتوى تعليمي',
                  templateContent:
                      '''[مقدمة جاذبة]
ثلاثة أخطاء شائعة تمنع محتواك المرئي من التحول إلى *نتائج حقيقية* مهما ارتفع عدد المشاهدات!

[وقفة قصيرة]

[الفكرة الرئيسية]
الخطأ الأول: التركيز على مقدمات طويلة بدلاً من الدخول المباشر في اهتمام المشاهد.
الخطأ الثاني: تقديم نصائح نظرية عامة دون *خطوة تطبيقية واضحة*.
الخطأ الثالث: إنهاء المقطع دون توجيه المشاهد إلى خطوة تالية محددة.

[دعوة لاتخاذ إجراء]
احفظ هذا النموذج وطبّقه في تصويرك القادم لتلاحظ الفرق بنفسك.''',
                );
              },
            ),
            const SizedBox(height: 10),
            ListTile(
              tileColor: A3eynColors.cardNavy,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              leading:
                  const Icon(Icons.campaign_rounded, color: A3eynColors.gold),
              title: const Text('نموذج إعلان تسويقي مباشر للخدمات والمنتجات',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text(
                  'مبني على: مخاطبة الفئة المستهدفة ثم الحل والبرهان ثم طلب التواصل'),
              onTap: () {
                Navigator.pop(ctx);
                ctrl.createNewScript(
                  title: 'إعلان تسويقي — عرض خدمة احترافية',
                  category: 'إعلان تسويقي',
                  templateContent:
                      '''[مقدمة جاذبة]
إذا كنت تدير مشروعاً تجارياً وتبحث عن *مضاعفة مبيعاتك الفعلية* بدلاً من إهدار الميزانية على نتائج غير قابلة للقياس، فهذه الرسالة موجهة إليك.

[وقفة قصيرة]

[الفكرة الرئيسية]
الإعلان الناجح يعتمد أولاً على *قوة الرسالة الإقناعية ووضوح العرض* أمام العميل المناسب.
لذلك صممنا منهجية متكاملة تربط المحتوى الإعلاني برحلة شراء سلسة ومباشرة.

[دعوة لاتخاذ إجراء]
اضغط على الرابط المرفق أسفل المقطع لحجز جلستك الاستشارية الآن.''',
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
