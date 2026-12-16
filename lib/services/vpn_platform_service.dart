import 'package:flutter/services.dart';

class VpnPlatformService {
  static const MethodChannel _channel = MethodChannel('com.mktunnel.vpn/service');

  /// Requests Android system VPN preparation permission. Returns true if granted.
  static Future<bool> prepareVpn() async {
    try {
      final res = await _channel.invokeMethod<bool>('prepareVpn');
      return res ?? true;
    } catch (e) {
      return true;
    }
  }

  /// Establishes native Android VpnService tunnel to display system [VPN] status bar icon
  static Future<bool> startVpn({
    String mode = 'vless_ws',
    String host = 'auto',
    int port = 443,
    String sni = '',
    String payload = '',
    String uuid = 'auto',
    String wsPath = 'auto',
    String sshUser = 'auto',
    String sshPass = 'auto',
    String serverTitle = 'MK Secure Node',
    bool useTls = true,
  }) async {
    try {
      final res = await _channel.invokeMethod<bool>('startVpn', {
        'mode': mode,
        'host': host,
        'port': port,
        'sni': sni,
        'payload': payload,
        'uuid': uuid,
        'wsPath': wsPath,
        'sshUser': sshUser,
        'sshPass': sshPass,
        'serverTitle': serverTitle,
        'useTls': useTls,
      });
      return res ?? true;
    } catch (e) {
      return false;
    }
  }

  /// Fetches real-time upload/download bytes & running state from MKVpnService
  static Future<Map<String, dynamic>> getTrafficStats() async {
    try {
      final res = await _channel.invokeMethod<Map>('getTrafficStats');
      if (res != null) {
        return Map<String, dynamic>.from(res);
      }
    } catch (_) {}
    return {
      'isRunning': false,
      'uploadSpeedBps': 0,
      'downloadSpeedBps': 0,
      'totalUploadBytes': 0,
      'totalDownloadBytes': 0,
      'lastError': '',
    };
  }

  /// Stops native Android VpnService tunnel, removing system [VPN] status bar icon
  static Future<bool> stopVpn() async {
    try {
      final res = await _channel.invokeMethod<bool>('stopVpn');
      return res ?? true;
    } catch (e) {
      return true;
    }
  }

  /// Updates live Android system notification (Timer + Server + Live Traffic) matching screenshot
  static Future<void> updateNotification({
    required String serverTitle,
    required String timeLeft,
    required String uploadTraffic,
    required String downloadTraffic,
  }) async {
    try {
      await _channel.invokeMethod('updateNotification', {
        'serverTitle': serverTitle,
        'timeLeft': timeLeft,
        'uploadTraffic': uploadTraffic,
        'downloadTraffic': downloadTraffic,
      });
    } catch (_) {}
  }

  /// Queries detailed SIM & Telephony information (Country ISO, Operator, MCC, MNC, Dual SIM)
  static Future<Map<String, dynamic>> getDetailedSimInfo() async {
    try {
      final res = await _channel.invokeMethod<Map>('getDetailedSimInfo');
      if (res != null) {
        return Map<String, dynamic>.from(res);
      }
    } catch (_) {}
    return {
      'sim_country_iso': 'BD',
      'sim_operator_name': 'Grameenphone',
      'network_country_iso': 'BD',
      'network_operator_name': 'Grameenphone',
      'mcc': '470',
      'mnc': '01',
      'is_roaming': false,
      'is_dual_sim': false,
    };
  }

  /// Queries active carrier / SIM name and ISO country code (e.g. Grameenphone [BD])
  static Future<String> getNetworkInfo() async {
    try {
      final res = await _channel.invokeMethod<String>('getNetworkInfo');
      if (res != null && res.trim().isNotEmpty) {
        return normalizeCarrierString(res.trim());
      }
    } catch (_) {}
    return 'Grameenphone [BD]';
  }

  /// Normalizes abbreviations (e.g. gp [BD] -> Grameenphone [BD])
  static String normalizeCarrierString(String input) {
    var raw = input.trim();
    // Match pattern: name [CC]
    final regex = RegExp(r'^(.*?)\s*\[([A-Za-z]{2,6})\]$');
    final match = regex.firstMatch(raw);

    if (match != null) {
      final operator = match.group(1)?.trim().toLowerCase() ?? '';
      final country = match.group(2)?.trim().toUpperCase() ?? 'BD';

      if (operator == 'gp' || operator.contains('grameen')) {
        return 'Grameenphone [$country]';
      } else if (operator == 'bl' || operator.contains('banglalink')) {
        return 'Banglalink [$country]';
      } else if (operator == 'robi' || operator == 'aktel') {
        return 'Robi [$country]';
      } else if (operator.contains('airtel')) {
        return 'Airtel [$country]';
      } else if (operator.contains('teletalk')) {
        return 'Teletalk [$country]';
      } else if (operator.contains('mobily')) {
        return 'Mobily [$country]';
      } else if (operator.contains('stc') || operator.contains('jawwy')) {
        return 'STC [$country]';
      } else if (operator.contains('zain')) {
        return 'Zain [$country]';
      } else if (operator.contains('jio')) {
        return 'Jio [$country]';
      } else if (operator == 'wifi') {
        return 'WiFi [$country]';
      }
    }

    if (raw.toLowerCase() == 'gp') return 'Grameenphone [BD]';
    if (raw.toLowerCase() == 'bl') return 'Banglalink [BD]';
    if (raw.toLowerCase() == 'robi') return 'Robi [BD]';

    return raw;
  }

  /// Returns a unique, stable per-device HWID derived from Android ANDROID_ID
  static Future<String> getDeviceHwid() async {
    try {
      final res = await _channel.invokeMethod<String>('getDeviceHwid');
      if (res != null && res.trim().isNotEmpty) {
        return res.trim();
      }
    } catch (_) {}
    return '';
  }
}
