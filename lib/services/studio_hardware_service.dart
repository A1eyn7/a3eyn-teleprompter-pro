import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';

class StudioHardwareService {
  static const MethodChannel _channel =
      MethodChannel('com.a3eyn.teleprompter/studio');

  final StreamController<double> _micLevelController =
      StreamController<double>.broadcast();
  final StreamController<String> _hardwareRemoteController =
      StreamController<String>.broadcast();

  Stream<double> get micLevelStream => _micLevelController.stream;
  Stream<String> get hardwareRemoteStream => _hardwareRemoteController.stream;

  StudioHardwareService() {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onMicLevel':
          final level = (call.arguments as num?)?.toDouble() ?? 0.0;
          _micLevelController.add(level);
          break;
        case 'onHardwareRemote':
          final cmd = call.arguments as String? ?? '';
          if (cmd.isNotEmpty) {
            _hardwareRemoteController.add(cmd);
          }
          break;
      }
    });
  }

  Future<void> setKeepScreenOn(bool enabled) async {
    try {
      await _channel.invokeMethod('setKeepScreenOn', {'enabled': enabled});
    } catch (_) {}
  }

  Future<void> setScreenBrightness(double brightness) async {
    try {
      await _channel.invokeMethod('setScreenBrightness', {'brightness': brightness});
    } catch (_) {}
  }

  Future<void> setInterceptRemoteKeys(bool enabled) async {
    try {
      await _channel.invokeMethod('setInterceptRemoteKeys', {'enabled': enabled});
    } catch (_) {}
  }

  Future<void> playCountdownTick() async {
    try {
      await _channel.invokeMethod('playCountdownTick');
    } catch (_) {
      SystemSound.play(SystemSoundType.click);
    }
  }

  Future<void> playClapperBeep() async {
    try {
      await _channel.invokeMethod('playClapperBeep');
    } catch (_) {
      SystemSound.play(SystemSoundType.click);
    }
  }

  Future<bool> requestMicPermission() async {
    try {
      final granted = await _channel.invokeMethod<bool>('requestMicPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> startVoiceMonitor() async {
    try {
      final ok = await _channel.invokeMethod<bool>('startVoiceMonitor');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopVoiceMonitor() async {
    try {
      await _channel.invokeMethod('stopVoiceMonitor');
    } catch (_) {}
  }

  Future<String> getLocalWifiIp() async {
    try {
      final nativeIp = await _channel.invokeMethod<String>('getLocalWifiIp');
      if (nativeIp != null && nativeIp.isNotEmpty && nativeIp != '127.0.0.1') {
        return nativeIp;
      }
    } catch (_) {}

    // Fallback pure Dart network discovery
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback && !addr.address.startsWith('169.254.')) {
            return addr.address;
          }
        }
      }
    } catch (_) {}

    return '127.0.0.1';
  }

  void dispose() {
    _micLevelController.close();
    _hardwareRemoteController.close();
  }
}
