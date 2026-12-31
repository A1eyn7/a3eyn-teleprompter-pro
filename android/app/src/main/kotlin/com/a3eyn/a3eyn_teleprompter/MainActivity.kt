package com.a3eyn.a3eyn_teleprompter

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.MediaRecorder
import android.media.ToneGenerator
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.KeyEvent
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.net.Inet4Address
import java.net.NetworkInterface
import kotlin.concurrent.thread
import kotlin.math.sqrt

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.a3eyn.teleprompter/studio"
    private var methodChannel: MethodChannel? = null
    private var interceptRemoteKeys = false

    @Volatile
    private var isMonitoringMic = false
    private var audioRecord: AudioRecord? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel = channel

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "setKeepScreenOn" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    runOnUiThread {
                        if (enabled) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                    }
                    result.success(true)
                }
                "setScreenBrightness" -> {
                    val brightness = call.argument<Double>("brightness") ?: -1.0
                    runOnUiThread {
                        val params = window.attributes
                        params.screenBrightness = if (brightness < 0.0) {
                            WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
                        } else {
                            brightness.toFloat().coerceIn(0.05f, 1.0f)
                        }
                        window.attributes = params
                    }
                    result.success(true)
                }
                "setInterceptRemoteKeys" -> {
                    interceptRemoteKeys = call.argument<Boolean>("enabled") ?: false
                    result.success(true)
                }
                "playCountdownTick" -> {
                    try {
                        val toneGen = ToneGenerator(AudioManager.STREAM_MUSIC, 70)
                        toneGen.startTone(ToneGenerator.TONE_PROP_ACK, 75)
                        mainHandler.postDelayed({
                            try {
                                toneGen.release()
                            } catch (_: Exception) {}
                        }, 160)
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                "playClapperBeep" -> {
                    try {
                        val toneGen = ToneGenerator(AudioManager.STREAM_MUSIC, 100)
                        toneGen.startTone(ToneGenerator.TONE_PROP_BEEP2, 200)
                        mainHandler.postDelayed({
                            try {
                                toneGen.release()
                            } catch (_: Exception) {}
                        }, 320)
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                "getLocalWifiIp" -> {
                    result.success(resolveLocalIpv4())
                }
                "requestMicPermission" -> {
                    if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
                        == PackageManager.PERMISSION_GRANTED
                    ) {
                        result.success(true)
                    } else {
                        pendingPermissionResult = result
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.RECORD_AUDIO),
                            7001
                        )
                    }
                }
                "startVoiceMonitor" -> {
                    if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
                        != PackageManager.PERMISSION_GRANTED
                    ) {
                        result.success(false)
                    } else {
                        startMicLoop()
                        result.success(true)
                    }
                }
                "stopVoiceMonitor" -> {
                    stopMicLoop()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 7001) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }

    private fun startMicLoop() {
        if (isMonitoringMic) return
        val sampleRate = 16000
        val minBuf = AudioRecord.getMinBufferSize(
            sampleRate,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        if (minBuf <= 0) return

        try {
            val recorder = AudioRecord(
                MediaRecorder.AudioSource.MIC,
                sampleRate,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                minBuf * 2
            )
            if (recorder.state != AudioRecord.STATE_INITIALIZED) {
                recorder.release()
                return
            }
            audioRecord = recorder
            isMonitoringMic = true
            recorder.startRecording()

            thread(start = true, isDaemon = true, name = "A3eynVoiceMonitor") {
                val buffer = ShortArray(1024)
                while (isMonitoringMic) {
                    val read = try {
                        recorder.read(buffer, 0, buffer.size)
                    } catch (_: Exception) {
                        -1
                    }
                    if (read > 0) {
                        var sum = 0.0
                        for (i in 0 until read) {
                            val s = buffer[i] / 32768.0
                            sum += s * s
                        }
                        val rms = sqrt(sum / read)
                        val normalized = (rms * 6.5).coerceIn(0.0, 1.0)
                        mainHandler.post {
                            if (isMonitoringMic) {
                                methodChannel?.invokeMethod("onMicLevel", normalized)
                            }
                        }
                    }
                    try {
                        Thread.sleep(55)
                    } catch (_: InterruptedException) {
                        break
                    }
                }
            }
        } catch (_: SecurityException) {
            isMonitoringMic = false
        } catch (_: Exception) {
            isMonitoringMic = false
        }
    }

    private fun stopMicLoop() {
        isMonitoringMic = false
        try {
            audioRecord?.stop()
        } catch (_: Exception) {}
        try {
            audioRecord?.release()
        } catch (_: Exception) {}
        audioRecord = null
    }

    private fun resolveLocalIpv4(): String {
        try {
            val interfaces = NetworkInterface.getNetworkInterfaces()?.toList() ?: emptyList()
            var fallbackIp: String? = null
            for (nif in interfaces) {
                if (!nif.isUp || nif.isLoopback) continue
                val name = nif.name.lowercase()
                for (addr in nif.inetAddresses) {
                    if (addr is Inet4Address && !addr.isLoopbackAddress) {
                        val ip = addr.hostAddress ?: continue
                        if (ip.startsWith("169.254.")) continue
                        if (name.startsWith("wlan") || name.startsWith("ap") || name.startsWith("eth") || name.startsWith("swlan")) {
                            return ip
                        }
                        if (fallbackIp == null) {
                            fallbackIp = ip
                        }
                    }
                }
            }
            if (fallbackIp != null) return fallbackIp
        } catch (_: Exception) {}

        try {
            val wifiManager = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
            @Suppress("DEPRECATION")
            val ipInt = wifiManager?.connectionInfo?.ipAddress ?: 0
            if (ipInt != 0) {
                return String.format(
                    "%d.%d.%d.%d",
                    ipInt and 0xff,
                    ipInt shr 8 and 0xff,
                    ipInt shr 16 and 0xff,
                    ipInt shr 24 and 0xff
                )
            }
        } catch (_: Exception) {}

        return "127.0.0.1"
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if (interceptRemoteKeys) {
            val actionName = when (keyCode) {
                KeyEvent.KEYCODE_VOLUME_UP, KeyEvent.KEYCODE_PAGE_UP -> "REMOTE_SPEED_UP"
                KeyEvent.KEYCODE_VOLUME_DOWN, KeyEvent.KEYCODE_PAGE_DOWN -> "REMOTE_SPEED_DOWN"
                KeyEvent.KEYCODE_CAMERA,
                KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE,
                KeyEvent.KEYCODE_HEADSETHOOK,
                KeyEvent.KEYCODE_MEDIA_PLAY,
                KeyEvent.KEYCODE_MEDIA_PAUSE -> "REMOTE_TOGGLE_PLAY"
                KeyEvent.KEYCODE_MEDIA_NEXT -> "REMOTE_NEXT_SECTION"
                KeyEvent.KEYCODE_MEDIA_PREVIOUS -> "REMOTE_RESTART"
                else -> null
            }
            if (actionName != null) {
                methodChannel?.invokeMethod("onHardwareRemote", actionName)
                return true
            }
        }
        return super.onKeyDown(keyCode, event)
    }

    override fun onDestroy() {
        stopMicLoop()
        super.onDestroy()
    }
}
