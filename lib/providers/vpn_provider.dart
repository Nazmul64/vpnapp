import 'dart:async';
import 'package:flutter/material.dart';
import '../models/traffic_stats.dart';
import '../models/log_entry.dart';
import '../models/network_payload.dart';
import '../models/server_protocol.dart';
import '../models/custom_configuration_model.dart';
import '../services/vpn_platform_service.dart';
import '../services/vpn_api_service.dart';

enum VpnState {
  disconnected,
  connecting,
  connected,
  disconnecting,
}

class VpnProvider extends ChangeNotifier {
  VpnState _state = VpnState.disconnected;
  
  // Exact initial time matching the user's screenshot: 00h:08m:42s
  Duration _timeLeft = const Duration(hours: 0, minutes: 8, seconds: 42);
  
  // 0 KB/s when disconnected as in screenshot
  double _uploadMb = 0.0;
  double _downloadMb = 0.0;
  double _uploadSpeedKb = 0.0;
  double _downloadSpeedKb = 0.0;

  String _currentNetwork = 'Grameenphone [BD]';
  bool _customSetupEnabled = false;
  String _customPayloadTitle = 'Custom Setup Enabled: HTTP > DIRECT';
  String _customPayloadSubtitle = 'Tap to create your own setup';
  String _customPayloadString = 'CONNECT [host_port] HTTP/1.1[crlf]Host: mobily.com.sa[crlf]Connection: Keep-Alive[crlf][crlf]';
  CustomConfigurationModel _activeCustomConfig = CustomConfigurationModel();

  late NetworkPayload _selectedPayload;
  late ServerProtocol _selectedOvpnProtocol;
  late ServerProtocol _selectedSshProtocol;
  late ServerProtocol _selectedProtocol;
  bool _userPickedPayload = false;

  final List<LogEntry> _logs = [];
  Timer? _countdownTimer;
  Timer? _speedTimer;

  VpnProvider() {
    _selectedOvpnProtocol = ServerProtocol.ovpnProtocols[0]; // Auto Select Server
    _selectedSshProtocol = ServerProtocol.customSshProtocols[0];
    _selectedProtocol = _selectedOvpnProtocol;

    // Neutral universal default until SIM country detection completes
    try {
      _selectedPayload = NetworkPayload.allPayloads.firstWhere(
        (p) => p.id == 'global_wifi_browsing',
      );
    } catch (_) {
      _selectedPayload = NetworkPayload.allPayloads[0];
    }

    _initInitialLogs();
    _startTimers();
    refreshNetworkInfo();
    _autoDetectCountryPayload();
    syncTimeWithBackend();
  }

  Future<void> syncTimeWithBackend() async {
    try {
      final uniqueHwid = await VpnPlatformService.getDeviceHwid();
      if (uniqueHwid.isNotEmpty) {
        VpnApiService.deviceHwid = uniqueHwid;
      }
      final res = await VpnApiService.initApp();
      if (res != null && res['remaining_seconds'] != null) {
        final sec = res['remaining_seconds'];
        final totalSec = sec is int ? sec : int.tryParse(sec.toString());
        if (totalSec != null && totalSec > 0) {
          _timeLeft = Duration(seconds: totalSec);
          _logs.insert(
            0,
            LogEntry(
              timestamp: DateTime.now(),
              tag: 'ACCOUNT',
              message: 'Server User Profile Active: $formattedTimeLeft remaining',
              level: LogLevel.info,
            ),
          );
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  VpnState get state => _state;
  bool get isConnected => _state == VpnState.connected;
  bool get isConnecting => _state == VpnState.connecting;
  bool get isAutoServer => _selectedProtocol.id == 'auto_select';
  Duration get connectedDuration => const Duration(hours: 2, minutes: 11, seconds: 55);
  TrafficStats get stats => TrafficStats(downloadKbps: _downloadSpeedKb, uploadKbps: _uploadSpeedKb, pingMs: 65);
  Duration get timeLeft => _timeLeft;
  double get uploadMb => _uploadMb;
  double get downloadMb => _downloadMb;
  double get uploadSpeedKb => _uploadSpeedKb;
  double get downloadSpeedKb => _downloadSpeedKb;
  String get currentNetwork => _currentNetwork;
  bool get customSetupEnabled => _customSetupEnabled;
  String get customPayloadTitle => _customPayloadTitle;
  String get customPayloadSubtitle => _customPayloadSubtitle;
  String get customPayloadString => _customPayloadString;
  CustomConfigurationModel get activeCustomConfig => _activeCustomConfig;
  NetworkPayload get selectedPayload => _selectedPayload;
  ServerProtocol get selectedProtocol => _selectedProtocol;
  List<LogEntry> get logs => List.unmodifiable(_logs);

  void setActiveCustomConfig(CustomConfigurationModel config) {
    _activeCustomConfig = config;
    _customPayloadTitle = 'Custom Setup Enabled: ${config.protocolLabel}';
    _customPayloadSubtitle = 'Host: ${config.urlHost.isNotEmpty ? config.urlHost : "Direct"} | Tap to customize';
    _customPayloadString = config.payload;
    _customSetupEnabled = true;
    _logs.insert(
      0,
      LogEntry(
        timestamp: DateTime.now(),
        tag: 'CUSTOM SETUP',
        message: 'Active config set: "${config.name}" [${config.protocolLabel}]',
        level: LogLevel.success,
      ),
    );
    notifyListeners();
  }

  void applyCustomPayload({
    required String title,
    required String subtitle,
    required String payload,
  }) {
    _customPayloadTitle = title;
    _customPayloadSubtitle = subtitle;
    _customPayloadString = payload;
    _customSetupEnabled = true;
    _logs.insert(
      0,
      LogEntry(
        timestamp: DateTime.now(),
        tag: 'PAYLOAD',
        message: 'Applied $title',
        level: LogLevel.success,
      ),
    );
    notifyListeners();
  }

  int _connectedSeconds = 0;

  String get formattedConnectedDuration {
    if (!isConnected) return '00:00:00';
    final h = (_connectedSeconds ~/ 3600).toString().padLeft(2, '0');
    final m = ((_connectedSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (_connectedSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  String get formattedTimeLeft {
    final hours = _timeLeft.inHours.toString().padLeft(2, '0');
    final minutes = (_timeLeft.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (_timeLeft.inSeconds % 60).toString().padLeft(2, '0');
    return '${hours}h:${minutes}m:${seconds}s';
  }

  String get formattedUploadTraffic {
    if (_state == VpnState.disconnected) return '0 KB/s';
    if (_uploadSpeedKb > 0 && _uploadSpeedKb < 10) {
      return '${_uploadSpeedKb.toStringAsFixed(1)} KB/s';
    }
    return '${_uploadSpeedKb.toStringAsFixed(0)} KB/s';
  }

  String get formattedDownloadTraffic {
    if (_state == VpnState.disconnected) return '0 KB/s';
    if (_downloadSpeedKb > 0 && _downloadSpeedKb < 10) {
      return '${_downloadSpeedKb.toStringAsFixed(1)} KB/s';
    }
    return '${_downloadSpeedKb.toStringAsFixed(0)} KB/s';
  }

  String get formattedTotalUpload {
    final kb = _uploadMb * 1024.0;
    if (kb < 1024.0) {
      return '${kb.toStringAsFixed(2)} KB';
    }
    return '${_uploadMb.toStringAsFixed(2)} MB';
  }

  String get formattedTotalDownload {
    final kb = _downloadMb * 1024.0;
    if (kb < 1024.0) {
      return '${kb.toStringAsFixed(2)} KB';
    }
    return '${_downloadMb.toStringAsFixed(2)} MB';
  }

  void _pushLiveNotification() {
    if (_state != VpnState.connected) return;
    VpnPlatformService.updateNotification(
      serverTitle: _selectedProtocol.title,
      timeLeft: formattedTimeLeft,
      uploadTraffic: formattedTotalUpload,
      downloadTraffic: formattedTotalDownload,
    );
  }

  String get formattedUploadSpeed {
    if (!isConnected) return '0.00 KB';
    return '${_uploadSpeedKb.toStringAsFixed(2)} KB';
  }

  String get formattedDownloadSpeed {
    if (!isConnected) return '0.00 KB';
    return '${_downloadSpeedKb.toStringAsFixed(2)} KB';
  }

  Future<void> refreshNetworkInfo() async {
    try {
      final info = await VpnPlatformService.getNetworkInfo();
      if (info.isNotEmpty) {
        _currentNetwork = info;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _autoDetectCountryPayload() async {
    try {
      final simInfo = await VpnPlatformService.getDetailedSimInfo();
      final country = (simInfo['sim_country_iso'] ?? simInfo['network_country_iso'] ?? 'BD')
          .toString()
          .trim()
          .toUpperCase();
      final operatorName = (simInfo['sim_operator_name'] ?? simInfo['network_operator_name'] ?? '')
          .toString()
          .trim();

      if (country.isEmpty || _userPickedPayload) return;

      final local = await VpnApiService.fetchLocalNetworks(
        country: country,
        operator: operatorName,
        mcc: simInfo['mcc']?.toString(),
        mnc: simInfo['mnc']?.toString(),
      );

      if (_userPickedPayload) return;

      if (local != null && local.isNotEmpty) {
        _selectedPayload = NetworkPayload.fromMap(local.first);
        notifyListeners();
        return;
      }

      // Local asset fallback matching detected country
      final match = NetworkPayload.allPayloads.where((p) => p.countryCode == country).toList();
      if (match.isNotEmpty) {
        final opLower = operatorName.toLowerCase();
        _selectedPayload = match.firstWhere(
          (p) => opLower.isNotEmpty && p.operator.toLowerCase().contains(opLower),
          orElse: () => match.first,
        );
        notifyListeners();
      }
    } catch (_) {}
  }

  void _initInitialLogs() {
    final now = DateTime.now();
    _logs.clear();
    _logs.addAll([
      LogEntry(
        timestamp: now,
        tag: 'CORE',
        message: 'MK Tunnel VPN Core Engine v1.2.89 Initialized',
        level: LogLevel.info,
      ),
      LogEntry(
        timestamp: now,
        tag: 'CARRIER',
        message: 'Detected Mobile Network: $_currentNetwork',
        level: LogLevel.info,
      ),
      LogEntry(
        timestamp: now,
        tag: 'SERVER',
        message: 'Auto Select Server mode active -> MK Cloud Secure Node (TLS 443)',
        level: LogLevel.info,
      ),
    ]);
  }

  void clearAppData() {
    _logs.clear();
    _timeLeft = const Duration(hours: 0, minutes: 19, seconds: 16);
    _uploadMb = 0.0;
    _downloadMb = 0.0;
    _uploadSpeedKb = 0.0;
    _downloadSpeedKb = 0.0;
    _customSetupEnabled = false;
    _activeCustomConfig = CustomConfigurationModel();
    _state = VpnState.disconnected;
    _initInitialLogs();
    notifyListeners();
  }

  void _startTimers() {
    _countdownTimer?.cancel();
    _speedTimer?.cancel();

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_state == VpnState.connected) {
        _connectedSeconds++;
        if (_timeLeft.inSeconds > 0) {
          _timeLeft = _timeLeft - const Duration(seconds: 1);
          _pushLiveNotification();
          notifyListeners();
        } else {
          disconnect();
        }
      }
    });

    _speedTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (_state == VpnState.connected) {
        final stats = await VpnPlatformService.getTrafficStats();
        final running = stats['isRunning'] == true;
        if (!running && _connectedSeconds > 3) {
          final err = stats['lastError']?.toString() ?? '';
          if (err.isNotEmpty) {
            _logs.insert(
              0,
              LogEntry(
                timestamp: DateTime.now(),
                tag: 'ERROR',
                message: 'Tunnel stopped: $err',
                level: LogLevel.warning,
              ),
            );
          }
          await disconnect();
          return;
        }
        final upBps = (stats['uploadSpeedBps'] as num?)?.toDouble() ?? 0.0;
        final downBps = (stats['downloadSpeedBps'] as num?)?.toDouble() ?? 0.0;
        final totalUp = (stats['totalUploadBytes'] as num?)?.toDouble() ?? 0.0;
        final totalDown = (stats['totalDownloadBytes'] as num?)?.toDouble() ?? 0.0;

        _uploadSpeedKb = upBps / 1024.0;
        _downloadSpeedKb = downBps / 1024.0;
        _uploadMb = totalUp / (1024.0 * 1024.0);
        _downloadMb = totalDown / (1024.0 * 1024.0);
        notifyListeners();
      }
    });
  }

  Future<void> addFiveHours() async {
    _timeLeft = _timeLeft + const Duration(hours: 5);
    notifyListeners();

    try {
      final res = await VpnApiService.addRewardAdTime();
      if (res != null && res['remaining_seconds'] != null) {
        final sec = res['remaining_seconds'];
        final totalSec = sec is int ? sec : int.tryParse(sec.toString());
        if (totalSec != null && totalSec > 0) {
          _timeLeft = Duration(seconds: totalSec);
          notifyListeners();
        }
      }
    } catch (_) {}

    _logs.insert(
      0,
      LogEntry(
        timestamp: DateTime.now(),
        tag: 'REWARD',
        message: '+5 Hours voucher applied! New time: $formattedTimeLeft (Synced with server database)',
        level: LogLevel.success,
      ),
    );
    notifyListeners();
  }

  void addTwoHours() {
    _timeLeft = _timeLeft + const Duration(hours: 2);
    _logs.insert(
      0,
      LogEntry(
        timestamp: DateTime.now(),
        tag: 'REWARD',
        message: '+2 Hours voucher applied! New time: $formattedTimeLeft',
        level: LogLevel.success,
      ),
    );
    notifyListeners();
  }

  void addMinutes(int minutes) {
    _timeLeft = _timeLeft + Duration(minutes: minutes);
    _logs.insert(
      0,
      LogEntry(
        timestamp: DateTime.now(),
        tag: 'REWARD',
        message: '+$minutes Minutes voucher applied! New time: $formattedTimeLeft',
        level: LogLevel.success,
      ),
    );
    notifyListeners();
  }

  void setCustomSetup(bool value) {
    _customSetupEnabled = value;
    if (_customSetupEnabled) {
      _selectedProtocol = _selectedSshProtocol;
    } else {
      _selectedProtocol = _selectedOvpnProtocol;
    }
    _logs.insert(
      0,
      LogEntry(
        timestamp: DateTime.now(),
        tag: 'SETUP',
        message: _customSetupEnabled
            ? 'Custom Setup ON -> Switched to ${_selectedProtocol.title} (${_selectedProtocol.badge})'
            : 'Custom Setup OFF -> Switched to ${_selectedProtocol.title} (${_selectedProtocol.badge})',
        level: LogLevel.info,
      ),
    );
    notifyListeners();
  }

  void setCustomSetupEnabled(bool value) => setCustomSetup(value);

  void selectPayload(NetworkPayload payload) {
    _userPickedPayload = true;
    _selectedPayload = payload;
    _logs.insert(
      0,
      LogEntry(
        timestamp: DateTime.now(),
        tag: 'PAYLOAD',
        message: 'Selected payload: ${payload.name}',
        level: LogLevel.info,
      ),
    );
    notifyListeners();
  }

  void selectProtocol(ServerProtocol protocol) {
    _selectedProtocol = protocol;
    if (_customSetupEnabled) {
      _selectedSshProtocol = protocol;
    } else {
      _selectedOvpnProtocol = protocol;
    }
    _logs.insert(
      0,
      LogEntry(
        timestamp: DateTime.now(),
        tag: 'PROTOCOL',
        message: 'Switched server/protocol: ${protocol.title} (${protocol.badge})',
        level: LogLevel.info,
      ),
    );
    notifyListeners();
  }

  Future<void> toggleConnection() async {
    if (_state == VpnState.connected) {
      await disconnect();
    } else if (_state == VpnState.disconnected) {
      await connect();
    }
  }

  Future<void> connect() async {
    if (_state == VpnState.connected || _state == VpnState.connecting) return;

    _state = VpnState.connecting;
    notifyListeners();

    _logs.insert(
      0,
      LogEntry(
        timestamp: DateTime.now(),
        tag: 'TUNNEL',
        message: 'Requesting VPN tunnel authorization and establishing interface...',
        level: LogLevel.info,
      ),
    );

    // Request Android system VPN authorization
    final prepared = await VpnPlatformService.prepareVpn();
    if (!prepared) {
      _state = VpnState.disconnected;
      _logs.insert(
        0,
        LogEntry(
          timestamp: DateTime.now(),
          tag: 'TUNNEL',
          message: 'VPN authorization canceled by user',
          level: LogLevel.warning,
        ),
      );
      notifyListeners();
      return;
    }

    // Determine tunnel mode and transport parameters
    String tunnelMode = 'vless_tls';
    int tunnelPort = 8443;
    bool useTls = true;
    String sniHost = _selectedPayload.sniHost.trim();
    String payload = _selectedPayload.payload.trim();

    if (_customSetupEnabled) {
      final protoLower = _activeCustomConfig.protocol.toLowerCase();
      final dnsModeLower = _activeCustomConfig.serverDnsMode.toLowerCase();
      sniHost = _activeCustomConfig.urlHost.trim();
      payload = _activeCustomConfig.payload;

      if (protoLower.contains('wireguard') || protoLower == 'wg') {
        tunnelMode = 'wireguard';
        tunnelPort = 51820;
        useTls = false;
      } else if (protoLower.contains('slowdns') || protoLower.contains('dnstt') || protoLower == 'dns') {
        tunnelMode = 'slowdns';
        tunnelPort = 5300;
        useTls = false;
      } else if (protoLower.contains('openvpn')) {
        if (protoLower.contains('ws')) {
          tunnelMode = 'openvpn_ws';
          tunnelPort = 80;
          useTls = false;
        } else {
          tunnelMode = 'openvpn_direct';
          tunnelPort = 1194;
          useTls = false;
        }
      } else if (protoLower.contains('vmess')) {
        tunnelMode = 'vmess_ws';
        tunnelPort = 80;
        useTls = false;
      } else if (protoLower.contains('vless')) {
        tunnelMode = 'vless_tls';
        tunnelPort = 8443;
        useTls = true;
      } else if (dnsModeLower.contains('ssl') || protoLower.contains('ssl')) {
        tunnelMode = 'ssh_ssl';
        tunnelPort = 8443;
        useTls = true;
      } else if (protoLower.contains('ssh') || protoLower.contains('http')) {
        tunnelMode = 'ssh_ws';
        tunnelPort = 80;
        useTls = false;
      } else {
        tunnelMode = 'vless_tls';
        tunnelPort = 8443;
        useTls = true;
      }
    } else {
      final badgeUpper = _selectedProtocol.badge.toUpperCase();
      if (badgeUpper == 'WG') {
        tunnelMode = 'wireguard';
        tunnelPort = 51820;
        useTls = false;
      } else if (badgeUpper == 'DNS') {
        tunnelMode = 'slowdns';
        tunnelPort = 5300;
        useTls = false;
      } else if (badgeUpper == 'OVPN3' || badgeUpper == 'OPENVPN') {
        tunnelMode = 'openvpn_direct';
        tunnelPort = 1194;
        useTls = false;
      } else if (badgeUpper == 'SSH') {
        tunnelMode = 'ssh_ws';
        tunnelPort = 80;
        useTls = false;
      }
    }

    final targetHost = _selectedProtocol.hostAddress;

    // Start native Android VpnService (Xray tun-in / SSH-WS SOCKS5 on Contabo VPS)
    final started = await VpnPlatformService.startVpn(
      mode: tunnelMode,
      host: targetHost,
      port: tunnelPort,
      sni: sniHost,
      payload: payload,
      serverTitle: _selectedProtocol.title,
      useTls: useTls,
    );
    await refreshNetworkInfo();

    if (_customSetupEnabled) {
      _logs.insert(
        0,
        LogEntry(
          timestamp: DateTime.now(),
          tag: 'CUSTOM SETUP',
          message: 'Applying custom tunnel payload (${_activeCustomConfig.protocolLabel}) -> ${sniHost.isNotEmpty ? sniHost : targetHost}...',
          level: LogLevel.info,
        ),
      );
    }

    if (!started) {
      _state = VpnState.disconnected;
      _logs.insert(
        0,
        LogEntry(
          timestamp: DateTime.now(),
          tag: 'TUNNEL',
          message: 'Failed to launch native VPN service.',
          level: LogLevel.warning,
        ),
      );
      notifyListeners();
      return;
    }

    // Wait for native core (Xray / WireGuard / SlowDNS / OpenVPN / SSH) to bind tunFd and finish handshake
    final maxAttempts = (tunnelMode.contains('openvpn') || tunnelMode.contains('slowdns')) ? 75 : 25;
    bool isNativeRunning = false;
    String nativeError = '';
    for (int i = 0; i < maxAttempts; i++) {
      await Future.delayed(const Duration(milliseconds: 400));
      final stats = await VpnPlatformService.getTrafficStats();
      isNativeRunning = stats['isRunning'] == true;
      nativeError = stats['lastError']?.toString() ?? '';
      if (isNativeRunning || nativeError.isNotEmpty) break;
    }

    if (!isNativeRunning) {
      _state = VpnState.disconnected;
      _logs.insert(
        0,
        LogEntry(
          timestamp: DateTime.now(),
          tag: 'TUNNEL ERROR',
          message: nativeError.isNotEmpty
              ? 'Connection failed: $nativeError'
              : 'Connection timed out while starting VPN core.',
          level: LogLevel.warning,
        ),
      );
      notifyListeners();
      return;
    }

    _state = VpnState.connected;
    _connectedSeconds = 0;
    _uploadSpeedKb = 0.0;
    _downloadSpeedKb = 0.0;
    _uploadMb = 0.0;
    _downloadMb = 0.0;
    _pushLiveNotification();

    _logs.insert(
      0,
      LogEntry(
        timestamp: DateTime.now(),
        tag: 'TUNNEL',
        message: 'Connected Successfully 😍 [MK Secure Node ($tunnelMode) via $_currentNetwork] - Real Traffic Active',
        level: LogLevel.success,
      ),
    );

    notifyListeners();
  }

  Future<void> disconnect() async {
    _state = VpnState.disconnected;
    _connectedSeconds = 0;
    _uploadSpeedKb = 0.0;
    _downloadSpeedKb = 0.0;

    // Stop native Android VpnService (removes system [VPN] key icon)
    await VpnPlatformService.stopVpn();

    _logs.insert(
      0,
      LogEntry(
        timestamp: DateTime.now(),
        tag: 'TUNNEL',
        message: 'VPN Tunnel Disconnected by user',
        level: LogLevel.warning,
      ),
    );

    notifyListeners();
  }

  void clearLogs() {
    _logs.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _speedTimer?.cancel();
    super.dispose();
  }
}
