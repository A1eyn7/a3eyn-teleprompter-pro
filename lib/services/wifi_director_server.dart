import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../models/prompter_models.dart';
import '../state/prompter_controller.dart';

class WifiDirectorServer {
  final PrompterController controller;
  final Future<void> Function({
    required bool open,
    bool autoStart,
    bool? splitScreenMode,
  }) onRemoteStageToggle;

  HttpServer? _server;
  final Set<WebSocket> _clients = {};
  int _port = 8787;

  WifiDirectorServer({
    required this.controller,
    required this.onRemoteStageToggle,
  }) {
    controller.onBroadcastToRemotes = broadcastState;
  }

  Future<void> startOrRefresh() async {
    if (_server == null) {
      for (int candidatePort in [8787, 8788, 8899, 0]) {
        try {
          _server = await HttpServer.bind(
            InternetAddress.anyIPv4,
            candidatePort,
            shared: true,
          );
          _port = _server!.port;
          _server!.listen(_handleHttpRequest, onError: (_) {});
          break;
        } catch (_) {}
      }
    }

    final ip = await controller.hardware.getLocalWifiIp();
    final running = _server != null;
    final url = running ? 'http://$ip:$_port' : '';
    controller.setWifiServerState(
      running: running,
      url: url,
      clientCount: _clients.length,
    );
  }

  Future<void> _handleHttpRequest(HttpRequest request) async {
    final path = request.uri.path;

    request.response.headers.set('Access-Control-Allow-Origin', '*');
    request.response.headers
        .set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    request.response.headers
        .set('Access-Control-Allow-Headers', 'Content-Type');

    if (request.method == 'OPTIONS') {
      request.response.statusCode = HttpStatus.noContent;
      await request.response.close();
      return;
    }

    if (path == '/ws' && WebSocketTransformer.isUpgradeRequest(request)) {
      try {
        final ws = await WebSocketTransformer.upgrade(request);
        _clients.add(ws);
        _updateClientCount();

        ws.add(jsonEncode({
          'type': 'state',
          'data': controller.buildRemoteStateSnapshot(),
        }));

        ws.listen(
          (raw) {
            if (raw is String) {
              try {
                final payload = jsonDecode(raw) as Map<String, dynamic>;
                _executeCommand(payload);
              } catch (_) {}
            }
          },
          onDone: () {
            _clients.remove(ws);
            _updateClientCount();
          },
          onError: (_) {
            _clients.remove(ws);
            _updateClientCount();
          },
        );
      } catch (_) {}
      return;
    }

    if (path == '/api/state' && request.method == 'GET') {
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(controller.buildRemoteStateSnapshot()));
      await request.response.close();
      return;
    }

    if (path == '/api/command' && request.method == 'POST') {
      try {
        final body = await utf8.decoder.bind(request).join();
        final payload = jsonDecode(body) as Map<String, dynamic>;
        await _executeCommand(payload);
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({
          'ok': true,
          'state': controller.buildRemoteStateSnapshot(),
        }));
      } catch (e) {
        request.response.statusCode = HttpStatus.badRequest;
        request.response.write(jsonEncode({'ok': false, 'error': '$e'}));
      }
      await request.response.close();
      return;
    }

    request.response.headers.contentType =
        ContentType('text', 'html', charset: 'utf-8');
    request.response.write(_buildMobileDirectorHtml());
    await request.response.close();
  }

  Future<void> _executeCommand(Map<String, dynamic> cmd) async {
    final action = cmd['action'] as String? ?? '';
    switch (action) {
      case 'togglePlay':
        if (!controller.isStageOpen) {
          await onRemoteStageToggle(open: true, autoStart: true);
        } else {
          controller.togglePlay(useCountdownIfAtStart: false);
        }
        break;
      case 'startCountdown':
        if (!controller.isStageOpen) {
          await onRemoteStageToggle(open: true, autoStart: true);
        } else {
          controller.startWithCountdown();
        }
        break;
      case 'pause':
        controller.pause();
        break;
      case 'restart':
        controller.restart(autoCountdown: cmd['autoCountdown'] == true);
        break;
      case 'openStage':
        await onRemoteStageToggle(open: true, autoStart: false);
        break;
      case 'openSplitStage':
        await onRemoteStageToggle(
          open: true,
          autoStart: false,
          splitScreenMode: true,
        );
        break;
      case 'closeStage':
        await onRemoteStageToggle(open: false, autoStart: false);
        break;
      case 'toggleSplit':
        await controller.toggleSplitScreenCameraMode();
        break;
      case 'swapHalves':
        await controller.swapSplitHalves();
        break;
      case 'setSpeed':
        final speed = (cmd['value'] as num?)?.toDouble();
        if (speed != null) {
          await controller.updateSettings(
            controller.settings.copyWith(
              scrollSpeed: speed.clamp(15.0, 240.0),
              targetDurationSeconds: 0,
            ),
          );
        }
        break;
      case 'adjustSpeed':
        final delta = (cmd['delta'] as num?)?.toDouble() ?? 0.0;
        await controller.adjustSpeed(delta);
        break;
      case 'adjustFont':
        final delta = (cmd['delta'] as num?)?.toDouble() ?? 0.0;
        await controller.adjustFontSize(delta);
        break;
      case 'nudge':
        final delta = (cmd['delta'] as num?)?.toDouble() ?? 0.0;
        controller.nudgeScroll(delta);
        break;
      case 'jumpToRatio':
        final ratio = (cmd['value'] as num?)?.toDouble() ?? 0.0;
        controller.jumpToRatio(ratio);
        break;
      case 'cycleMirror':
        await controller.cycleMirrorMode();
        break;
      case 'setRigMode':
        final rawMode = cmd['mode'] as String? ?? '';
        if (rawMode == RigMountMode.beamSplitter.name) {
          await controller.applyRigMountMode(RigMountMode.beamSplitter);
        } else if (rawMode == RigMountMode.directMount.name) {
          await controller.applyRigMountMode(RigMountMode.directMount);
        }
        break;
      case 'toggleVoice':
        await controller.toggleVoiceScroll();
        break;
      case 'toggleClapper':
        await controller.updateSettings(
          controller.settings.copyWith(
            djiClapperSync: !controller.settings.djiClapperSync,
          ),
        );
        break;
      case 'selectScript':
        final id = cmd['id'] as String? ?? '';
        if (id.isNotEmpty) {
          controller.selectScript(id);
        }
        break;
      case 'updateScript':
        final title = cmd['title'] as String?;
        final content = cmd['content'] as String?;
        await controller.updateActiveScript(title: title, content: content);
        break;
    }
    broadcastState();
  }

  void broadcastState() {
    if (_clients.isEmpty) return;
    final encoded = jsonEncode({
      'type': 'state',
      'data': controller.buildRemoteStateSnapshot(),
    });
    final dead = <WebSocket>[];
    for (final ws in _clients) {
      try {
        ws.add(encoded);
      } catch (_) {
        dead.add(ws);
      }
    }
    if (dead.isNotEmpty) {
      _clients.removeAll(dead);
      _updateClientCount();
    }
  }

  void _updateClientCount() {
    controller.setWifiServerState(
      running: _server != null,
      url: controller.wifiServerUrl,
      clientCount: _clients.length,
    );
  }

  Future<void> dispose() async {
    for (final ws in _clients) {
      try {
        await ws.close();
      } catch (_) {}
    }
    _clients.clear();
    await _server?.close(force: true);
    _server = null;
  }

  String _buildMobileDirectorHtml() {
    return r'''<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
<title>وحدة التحكم اللاسلكية — ملقن الاستوديو الاحترافي</title>
<style>
  :root {
    --navy: #14243D;
    --bg: #08101E;
    --card: #182C49;
    --orange: #FF741F;
    --gold: #D4AF37;
    --silver: #C5C6C1;
    --emerald: #10B981;
    --border: #29446B;
  }
  * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
  body {
    margin: 0; padding: 0 0 36px;
    font-family: system-ui, -apple-system, "Segoe UI", Tahoma, Arial, sans-serif;
    background: var(--bg); color: #fff;
  }
  header {
    background: var(--navy);
    border-bottom: 1px solid var(--border);
    padding: 14px 16px;
    display: flex; align-items: center; justify-content: space-between;
    position: sticky; top: 0; z-index: 20;
  }
  .brand { font-weight: 800; font-size: 15.5px; }
  .badge {
    font-size: 11.5px; padding: 4px 10px; border-radius: 99px;
    background: rgba(16,185,129,0.18); border: 1px solid var(--emerald); color: #6EE7B7;
    display: inline-flex; align-items: center; justify-content: center; font-weight: 700;
  }
  .badge.offline { background: rgba(239,68,68,0.2); border-color: #EF4444; color: #FCA5A5; }
  .tabs {
    display: grid; grid-template-columns: 1fr 1fr; gap: 8px;
    padding: 12px 14px 4px; max-width: 540px; margin: 0 auto;
  }
  button {
    display: inline-flex; align-items: center; justify-content: center;
    text-align: center; font-family: inherit; cursor: pointer;
    transition: transform 0.1s ease, background 0.15s ease;
  }
  button:active { transform: scale(0.97); }
  .tab-btn {
    height: 44px; border-radius: 13px; border: 1px solid var(--border);
    background: var(--navy); color: var(--silver); font-weight: 700; font-size: 13.5px;
  }
  .tab-btn.active { background: var(--orange); border-color: var(--orange); color: #fff; }
  .container { padding: 10px 14px; max-width: 540px; margin: 0 auto; }
  .card {
    background: var(--navy); border: 1px solid var(--border);
    border-radius: 16px; padding: 14px; margin-bottom: 12px;
  }
  .live-monitor {
    background: #000; border: 1.5px solid var(--gold);
    border-radius: 16px; padding: 14px; text-align: center; margin-bottom: 12px;
  }
  .live-label { font-size: 11.5px; color: var(--gold); font-weight: 700; margin-bottom: 6px; }
  .live-line {
    font-size: 16.5px; font-weight: 700; line-height: 1.55; min-height: 52px;
    display: flex; align-items: center; justify-content: center;
  }
  .hero-play {
    width: 100%; height: 58px; border-radius: 16px; border: none;
    background: linear-gradient(180deg, #FF8235, #E05808); color: #fff;
    font-size: 18px; font-weight: 800;
    box-shadow: 0 8px 22px rgba(255,116,31,0.32);
    margin-bottom: 10px;
  }
  .hero-play.playing {
    background: linear-gradient(180deg, #DC2626, #991B1B);
    box-shadow: 0 8px 22px rgba(220,38,38,0.32);
  }
  .grid-3 { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; margin-bottom: 10px; }
  .grid-2 { display: grid; grid-template-columns: repeat(2, 1fr); gap: 8px; margin-bottom: 10px; }
  button.ctrl {
    height: 46px; padding: 0 10px;
    background: var(--card); color: #fff; border: 1px solid var(--border);
    border-radius: 13px; font-size: 13px; font-weight: 700;
  }
  button.ctrl.active-state {
    border-color: var(--gold); background: rgba(212,175,55,0.20); color: #FFE082;
  }
  .slider-head { display: flex; justify-content: space-between; font-size: 13px; font-weight: 700; margin-bottom: 6px; }
  .val { color: var(--gold); }
  input[type=range] { width: 100%; accent-color: var(--orange); height: 28px; }
  .markers { display: flex; gap: 6px; overflow-x: auto; padding-bottom: 4px; }
  .marker-chip {
    height: 34px; white-space: nowrap; background: #0B1526; border: 1px solid var(--gold);
    color: var(--gold); border-radius: 10px; padding: 0 12px; font-size: 12px; font-weight: 700;
  }
  textarea, input[type=text], select {
    width: 100%; background: #08101D; color: #fff; border: 1px solid var(--border);
    border-radius: 12px; padding: 12px; font-size: 15px; font-family: inherit;
  }
  textarea { min-height: 240px; line-height: 1.7; resize: vertical; }
  .hidden { display: none; }
</style>
</head>
<body>
<header>
  <div class="brand">ملقن الاستوديو الاحترافي</div>
  <div id="connBadge" class="badge">متصل بالتابلت</div>
</header>

<div class="tabs">
  <button id="tabDeckBtn" class="tab-btn active" onclick="switchTab('deck')">لوحة التحكم بالتصوير</button>
  <button id="tabEditBtn" class="tab-btn" onclick="switchTab('edit')">تحرير النص عن بُعد</button>
</div>

<div id="deckPane" class="container">
  <div class="live-monitor">
    <div class="live-label">السطر الحالي أمام العدسة • الإنجاز <span id="progressTxt">0%</span></div>
    <div id="liveLine" class="live-line">جاهز لبدء الإلقاء...</div>
    <input type="range" id="scrubSlider" min="0" max="100" value="0" oninput="onScrub(this.value)">
  </div>

  <button id="playBtn" class="hero-play" onclick="sendCmd({action:'togglePlay'})">بدء التصوير الآن</button>

  <div class="grid-3">
    <button class="ctrl" onclick="sendCmd({action:'startCountdown'})">عد تنازلي وكلاكيت</button>
    <button class="ctrl" onclick="sendCmd({action:'restart'})">إعادة من البداية</button>
    <button id="stageBtn" class="ctrl" onclick="toggleStage()">فتح الشاشة</button>
  </div>

  <div class="card">
    <div style="font-size:12.5px;font-weight:700;margin-bottom:8px;color:var(--gold);">وضع تقسيم الشاشة لنصفين مع الكاميرا:</div>
    <div class="grid-2" style="margin-bottom:0;">
      <button id="splitBtn" class="ctrl" onclick="sendCmd({action:'toggleSplit'})">تقسيم الشاشة للكاميرا</button>
      <button class="ctrl" onclick="sendCmd({action:'swapHalves'})">تبديل موضعي النصفين</button>
    </div>
  </div>

  <div class="grid-2">
    <button class="ctrl" onclick="sendCmd({action:'nudge', delta:-160})">رفع النص قليلاً</button>
    <button class="ctrl" onclick="sendCmd({action:'nudge', delta:160})">إنزال النص قليلاً</button>
  </div>

  <div id="markersCard" class="card">
    <div style="font-size:12px;color:var(--silver);margin-bottom:8px;font-weight:700;">الانتقال الفوري للأقسام:</div>
    <div id="markersBox" class="markers"></div>
  </div>

  <div class="card">
    <div class="slider-head">
      <span>سرعة القراءة</span>
      <span id="speedVal" class="val">140 كلمة في الدقيقة</span>
    </div>
    <input type="range" id="speedSlider" min="15" max="240" value="68" oninput="onSpeedSlide(this.value)">
    <div class="grid-2" style="margin-top:6px;">
      <button class="ctrl" onclick="sendCmd({action:'adjustSpeed', delta:-8})">تبطيء السرعة</button>
      <button class="ctrl" onclick="sendCmd({action:'adjustSpeed', delta:8})">زيادة السرعة</button>
    </div>
    <div class="grid-2" style="margin-bottom:0;">
      <button class="ctrl" onclick="sendCmd({action:'adjustFont', delta:-4})">تصغير حجم الخط</button>
      <button class="ctrl" onclick="sendCmd({action:'adjustFont', delta:4})">تكبير حجم الخط</button>
    </div>
  </div>

  <div class="card">
    <div style="font-size:12.5px;font-weight:700;margin-bottom:8px;">إعدادات العدسة والصوت:</div>
    <div class="grid-3" style="margin-bottom:0;">
      <button id="mirrorBtn" class="ctrl" onclick="sendCmd({action:'cycleMirror'})">اتجاه المرآة</button>
      <button id="voiceBtn" class="ctrl" onclick="sendCmd({action:'toggleVoice'})">التتبع الصوتي</button>
      <button id="clapBtn" class="ctrl" onclick="sendCmd({action:'toggleClapper'})">إشارة الكلاكيت</button>
    </div>
  </div>
</div>

<div id="editPane" class="container hidden">
  <div class="card">
    <label style="font-size:12.5px;font-weight:700;display:block;margin-bottom:6px;">اختيار النص المحفوظ:</label>
    <select id="scriptsSelect" onchange="sendCmd({action:'selectScript', id:this.value})"></select>
  </div>
  <div class="card">
    <label style="font-size:12.5px;font-weight:700;display:block;margin-bottom:6px;">عنوان النص:</label>
    <input type="text" id="editTitle" style="margin-bottom:10px;">
    <label style="font-size:12.5px;font-weight:700;display:block;margin-bottom:6px;">محتوى النص:</label>
    <textarea id="editContent"></textarea>
    <button class="hero-play" style="margin-top:12px;font-size:16px;height:50px;" onclick="pushScriptUpdate()">حفظ وتحديث التابلت فوراً</button>
  </div>
</div>

<script>
  let ws = null;
  let latestState = {};
  let editingDirty = false;

  document.getElementById('editContent').addEventListener('input', () => { editingDirty = true; });
  document.getElementById('editTitle').addEventListener('input', () => { editingDirty = true; });

  function switchTab(tab) {
    const isDeck = tab === 'deck';
    document.getElementById('deckPane').classList.toggle('hidden', !isDeck);
    document.getElementById('editPane').classList.toggle('hidden', isDeck);
    document.getElementById('tabDeckBtn').classList.toggle('active', isDeck);
    document.getElementById('tabEditBtn').classList.toggle('active', !isDeck);
    if (!isDeck && latestState.scriptContent !== undefined) {
      document.getElementById('editTitle').value = latestState.scriptTitle || '';
      document.getElementById('editContent').value = latestState.scriptContent || '';
      editingDirty = false;
    }
  }

  function connectWs() {
    const proto = location.protocol === 'https:' ? 'wss:' : 'ws:';
    ws = new WebSocket(proto + '//' + location.host + '/ws');
    ws.onopen = () => {
      const b = document.getElementById('connBadge');
      b.textContent = 'متصل لحظياً';
      b.classList.remove('offline');
    };
    ws.onmessage = (ev) => {
      try {
        const msg = JSON.parse(ev.data);
        if (msg.type === 'state') renderState(msg.data);
      } catch (_) {}
    };
    ws.onclose = () => {
      const b = document.getElementById('connBadge');
      b.textContent = 'جاري إعادة الاتصال...';
      b.classList.add('offline');
      setTimeout(connectWs, 1500);
    };
  }

  async function sendCmd(payload) {
    if (navigator.vibrate) navigator.vibrate(16);
    if (ws && ws.readyState === WebSocket.OPEN) {
      ws.send(JSON.stringify(payload));
      return;
    }
    try {
      const res = await fetch('/api/command', {
        method: 'POST',
        headers: {'Content-Type': 'application/json'},
        body: JSON.stringify(payload)
      });
      const json = await res.json();
      if (json.state) renderState(json.state);
    } catch (_) {}
  }

  function onSpeedSlide(val) {
    sendCmd({action: 'setSpeed', value: Number(val)});
  }

  function onScrub(val) {
    sendCmd({action: 'jumpToRatio', value: Number(val) / 100});
  }

  function toggleStage() {
    if (latestState.isStageOpen) {
      sendCmd({action: 'closeStage'});
    } else {
      sendCmd({action: 'openStage'});
    }
  }

  function pushScriptUpdate() {
    const title = document.getElementById('editTitle').value;
    const content = document.getElementById('editContent').value;
    editingDirty = false;
    sendCmd({action: 'updateScript', title, content});
    switchTab('deck');
  }

  function renderState(s) {
    latestState = s;
    const playBtn = document.getElementById('playBtn');
    if (s.isCountingDown) {
      playBtn.textContent = 'عد تنازلي... ' + s.countdownRemaining;
      playBtn.classList.add('playing');
    } else if (s.isPlaying) {
      playBtn.textContent = 'إيقاف مؤقت';
      playBtn.classList.add('playing');
    } else {
      playBtn.textContent = 'بدء التصوير الآن';
      playBtn.classList.remove('playing');
    }

    const pct = Math.round((s.scrollProgress || 0) * 100);
    document.getElementById('progressTxt').textContent = pct + '%';
    document.getElementById('scrubSlider').value = pct;
    document.getElementById('liveLine').textContent = s.currentLine || 'جاهز لبدء الإلقاء...';
    document.getElementById('speedVal').textContent = s.wpm + ' كلمة في الدقيقة';
    document.getElementById('speedSlider').value = s.speed;

    const stageBtn = document.getElementById('stageBtn');
    stageBtn.textContent = s.isStageOpen ? 'العودة للاستوديو' : 'فتح الشاشة';
    stageBtn.classList.toggle('active-state', !!s.isStageOpen);

    document.getElementById('splitBtn').classList.toggle('active-state', !!s.splitScreen);
    document.getElementById('mirrorBtn').classList.toggle('active-state', s.mirrorMode && s.mirrorMode !== 'none');
    document.getElementById('voiceBtn').classList.toggle('active-state', !!s.voiceScroll);
    document.getElementById('clapBtn').classList.toggle('active-state', !!s.clapperSync);

    const markersBox = document.getElementById('markersBox');
    const markers = s.markers || [];
    markersBox.innerHTML = '';
    if (markers.length === 0) {
      document.getElementById('markersCard').style.display = 'none';
    } else {
      document.getElementById('markersCard').style.display = 'block';
      markers.forEach(m => {
        const btn = document.createElement('button');
        btn.className = 'marker-chip';
        btn.textContent = m.label;
        btn.onclick = () => sendCmd({action: 'jumpToRatio', value: m.progressRatio});
        markersBox.appendChild(btn);
      });
    }

    const sel = document.getElementById('scriptsSelect');
    if (Array.isArray(s.scriptsList)) {
      sel.innerHTML = '';
      s.scriptsList.forEach(item => {
        const opt = document.createElement('option');
        opt.value = item.id;
        opt.textContent = item.title + ' (' + item.category + ')';
        if (item.id === s.scriptId) opt.selected = true;
        sel.appendChild(opt);
      });
    }

    if (!editingDirty) {
      document.getElementById('editTitle').value = s.scriptTitle || '';
      document.getElementById('editContent').value = s.scriptContent || '';
    }
  }

  connectWs();
</script>
</body>
</html>''';
  }
}
