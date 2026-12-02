import 'dart:async';
import 'package:flutter/material.dart';
import '../models/config_item.dart';
import '../models/network_payload.dart';
import '../models/server_protocol.dart';
import '../services/vpn_api_service.dart';
import '../services/vpn_ad_service.dart';

class ConfigProvider extends ChangeNotifier {
  bool _isOfficialTab = true;
  String _searchQuery = '';
  String _selectedConfigId = 'sa_mobily_1';
  bool _isLoading = false;
  int _configVersion = 1;
  String _appName = 'MK Tunnel VPN';
  String? _announcement;
  bool _maintenanceMode = false;
  Map<String, dynamic> _features = {};
  Map<String, dynamic> _credentials = {};
  Map<String, dynamic> _ads = {};
  List<NetworkPayload> _dynamicPayloads = [];
  List<NetworkPayload> _localPayloads = [];
  List<NetworkPayload> _allPayloads = [];
  List<ServerProtocol> _remoteProtocols = [];

  List<NetworkPayload> get dynamicPayloads => List.unmodifiable(_dynamicPayloads);
  List<NetworkPayload> get localPayloads => List.unmodifiable(_localPayloads);
  List<NetworkPayload> get allPayloads => List.unmodifiable(_allPayloads);
  List<ServerProtocol> get remoteProtocols => List.unmodifiable(_remoteProtocols);

  String _developerName = 'Nazmul Islam';
  String _developerFacebook = 'https://facebook.com';
  String _adminWhatsapp = '+8801700000000';
  String _adminTelegram = 'https://t.me/mrtunnelvpn';
  String _adminEmail = 'support@mrtunnelvpn.com';

  String _privacyPolicyUrl = 'https://mktunnelvpn.xyz/privacy-policy';
  String _termsUrl = 'https://mktunnelvpn.xyz/terms-and-conditions';
  String _privacyPolicy = '';
  String _termsConditions = '';
  Color _primaryThemeColor = const Color(0xFF43A047); // Default green matching mobile app design
  bool _themeDarkMode = false;
  Timer? _autoSyncTimer;

  String get appName => _appName;
  String get developerName => _developerName;
  String get developerFacebook => _developerFacebook;
  String get adminWhatsapp => _adminWhatsapp;
  String get adminTelegram => _adminTelegram;
  String get adminEmail => _adminEmail;

  final List<ConfigItem> _configs = [
    const ConfigItem(
      id: 'contabo_de_1',
      name: '🇩🇪 Contabo Europe | MK Premium Node 1',
      group: 'EUROPE NODES',
      tags: ['OPENVPN', 'WS', 'Port 443'],
      iconType: ConfigIconType.custom,
      pingMs: 65,
      isOfficial: true,
      protocol: 'OPENVPN WS',
      serverAddress: '89.116.28.187',
      port: 443,
    ),
    const ConfigItem(
      id: 'sa_mobily_1',
      name: '🇸🇦 KSA | Mobily High-Speed WS',
      group: 'KSA NODES',
      tags: ['OPENVPN', 'WS', 'Port 443'],
      iconType: ConfigIconType.custom,
      pingMs: 55,
      isOfficial: true,
      protocol: 'OPENVPN WS',
      serverAddress: 'sa-mobily-1.mktunnelvpn.xyz',
      port: 443,
    ),
    const ConfigItem(
      id: 'sa_stc_1',
      name: '🇸🇦 KSA | STC Ultra Fast Xray',
      group: 'KSA NODES',
      tags: ['XRAY', 'WS', 'Port 443'],
      iconType: ConfigIconType.custom,
      pingMs: 62,
      isOfficial: true,
      protocol: 'XRAY WS',
      serverAddress: 'sa-stc-1.mktunnelvpn.xyz',
      port: 443,
    ),
    const ConfigItem(
      id: 'sg_node_1',
      name: '🇸🇬 SG | Singapore Fast Hysteria',
      group: 'ASIA NODES',
      tags: ['HYSTERIA', 'UDP', 'Port 443'],
      iconType: ConfigIconType.custom,
      pingMs: 110,
      isOfficial: true,
      protocol: 'HYSTERIA',
      serverAddress: 'sg-node-1.mktunnelvpn.xyz',
      port: 443,
    ),
    const ConfigItem(
      id: 'de_node_1',
      name: '🇩🇪 DE | Frankfurt OpenConnect',
      group: 'EUROPE NODES',
      tags: ['OCSERV', 'WS', 'Port 443'],
      iconType: ConfigIconType.custom,
      pingMs: 145,
      isOfficial: true,
      protocol: 'OPENCONNECT WS',
      serverAddress: 'de-node-1.mktunnelvpn.xyz',
      port: 443,
    ),
    const ConfigItem(
      id: 'imo_bypass_1',
      name: 'All sim Imo bypass',
      group: 'BD CONFIGS',
      tags: ['SSH', 'TCP', 'Proxy+Payload'],
      iconType: ConfigIconType.imo,
      pingMs: 245,
      isOfficial: true,
      protocol: 'SSH',
    ),
    const ConfigItem(
      id: 'robi_airtel_social',
      name: 'Robi-Airtel Social Pack Bypass',
      group: 'BD CONFIGS',
      tags: ['SSH', 'TCP', 'SNI'],
      iconType: ConfigIconType.robi,
      pingMs: 230,
      isOfficial: true,
      protocol: 'SSH',
    ),
  ];

  final List<ConfigItem> _myConfigs = [
    const ConfigItem(
      id: 'custom_ssh_1',
      name: 'Custom SSH Cloudflare Sni',
      group: 'MY CONFIGS',
      tags: ['SSH', 'TLS', 'SNI'],
      iconType: ConfigIconType.custom,
      pingMs: 180,
      isOfficial: false,
    ),
  ];

  ConfigProvider() {
    // Initial sync
    syncWithBackend();
    // Auto-poll every 5 seconds so any changes made in Admin Panel reflect in running app instantly
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      syncWithBackend(silent: true);
    });
  }

  @override
  void dispose() {
    _autoSyncTimer?.cancel();
    super.dispose();
  }

  bool get isOfficialTab => _isOfficialTab;
  String get searchQuery => _searchQuery;
  String get selectedConfigId => _selectedConfigId;
  bool get isLoading => _isLoading;
  int get configVersion => _configVersion;
  String? get announcement => _announcement;
  bool get maintenanceMode => _maintenanceMode;
  Map<String, dynamic> get features => _features;
  Map<String, dynamic> get credentials => _credentials;
  Map<String, dynamic> get ads => _ads;
  Color get primaryColor => _primaryThemeColor;
  bool get themeDarkMode => _themeDarkMode;
  String get privacyPolicyUrl => _privacyPolicyUrl;
  String get termsUrl => _termsUrl;
  String get privacyPolicy => _privacyPolicy;
  String get termsConditions => _termsConditions;

  ConfigItem get selectedConfig {
    return _configs.firstWhere(
      (c) => c.id == _selectedConfigId,
      orElse: () => _myConfigs.firstWhere(
        (c) => c.id == _selectedConfigId,
        orElse: () => _configs.first,
      ),
    );
  }

  List<ConfigItem> get displayedConfigs {
    final list = _isOfficialTab ? _configs : _myConfigs;
    if (_searchQuery.trim().isEmpty) return list;
    return list.where((c) => c.name.toLowerCase().contains(_searchQuery.toLowerCase())).toList();
  }

  void setOfficialTab(bool value) {
    _isOfficialTab = value;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void selectConfig(String id) {
    _selectedConfigId = id;
    notifyListeners();
  }

  void addConfig(ConfigItem item) {
    if (item.isOfficial) {
      _configs.add(item);
    } else {
      _myConfigs.add(item);
    }
    notifyListeners();
  }

  /// Fetch and cache dynamic local and all networks for a detected country/operator from remote API
  Future<void> refreshGlobalNetworks({
    required String country,
    String? operator,
    String? mcc,
    String? mnc,
  }) async {
    try {
      final local = await VpnApiService.fetchLocalNetworks(
        country: country,
        operator: operator,
        mcc: mcc,
        mnc: mnc,
      );
      if (local != null && local.isNotEmpty) {
        final localList = local.map((m) => NetworkPayload.fromMap(m)).toList();
        final existingNames = localList.map((e) => e.name.toLowerCase()).toSet();
        for (final fallback in NetworkPayload.allPayloads) {
          if (fallback.countryCode == country.toUpperCase() &&
              !existingNames.contains(fallback.name.toLowerCase())) {
            localList.add(fallback);
            existingNames.add(fallback.name.toLowerCase());
          }
        }
        _localPayloads = localList;
      }

      // Fetch ALL countries & operators worldwide for "All Networks" tab (no country filter)
      final all = await VpnApiService.fetchAllNetworks();
      if (all != null && all.isNotEmpty) {
        final remoteAll = all.map((m) => NetworkPayload.fromMap(m)).toList();
        final existingNames = remoteAll.map((e) => e.name.toLowerCase()).toSet();
        for (final fallback in NetworkPayload.allPayloads) {
          if (!existingNames.contains(fallback.name.toLowerCase())) {
            remoteAll.add(fallback);
            existingNames.add(fallback.name.toLowerCase());
          }
        }
        _allPayloads = remoteAll;
      }

      notifyListeners();
    } catch (e) {
      debugPrint('Error refreshing global networks: $e');
    }
  }

  /// Synchronize remote JSON configuration from Laravel Backend
  Future<bool> syncWithBackend({bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      notifyListeners();
    }

    try {
      final res = await VpnApiService.fetchRemoteConfig();
      if (res != null && res['success'] == true) {
        final data = (res['data'] as Map<String, dynamic>?) ?? res;

        // Parse config version
        final v = data['config_version'];
        if (v is int) {
          _configVersion = v;
        } else if (v is String) {
          final digits = v.replaceAll(RegExp(r'[^0-9]'), '');
          _configVersion = int.tryParse(digits) ?? _configVersion;
        }

        _appName = (data['app_name'] as String?) ?? _appName;
        _announcement = data['announcement'] as String?;
        _maintenanceMode = data['maintenance_mode'] as bool? ?? false;
        _features = (data['features'] as Map<String, dynamic>?) ?? {};
        _credentials = (data['credentials'] as Map<String, dynamic>?) ?? {};

        // Parse AdMob configuration & on/off switches
        if (res['admob'] != null && res['admob'] is Map) {
          _ads = Map<String, dynamic>.from(res['admob'] as Map);
        } else if (data['ads'] != null && data['ads'] is Map) {
          _ads = Map<String, dynamic>.from(data['ads'] as Map);
        }
        if (_ads.isNotEmpty) {
          VpnAdService.preloadAds(_ads);
        }

        // Parse dynamic preset configs / SIM packages from Laravel MySQL Database
        List<dynamic>? presetList;
        if (res['preset_configs'] is List) {
          presetList = res['preset_configs'] as List<dynamic>;
        } else if (data['preset_configs'] is List) {
          presetList = data['preset_configs'] as List<dynamic>;
        }

        if (presetList != null && presetList.isNotEmpty) {
          final List<NetworkPayload> fetchedPayloads = [];
          for (final p in presetList) {
            if (p is! Map) continue;
            final map = Map<String, dynamic>.from(p);
            final id = map['id']?.toString() ?? 'preset_${fetchedPayloads.length}';
            final name = map['name']?.toString() ?? map['title']?.toString() ?? 'Network Package';
            final subtitle = map['subtitle']?.toString() ?? 'Working | Promo';
            final operator = map['operator']?.toString() ?? map['operator_name']?.toString() ?? 'All SIM';
            final networkTag = map['network_tag']?.toString() ?? '${operator.toLowerCase()} [${map['country_code'] ?? 'BD'}]';
            final countryCode = map['country_code']?.toString() ?? 'BD';
            final isLocal = map['is_local'] as bool? ?? (countryCode == 'BD');
            final iconStr = map['icon']?.toString() ?? map['icon_type']?.toString() ?? 'sim5g';

            NetworkIconType iconType = NetworkIconType.sim5g;
            if (iconStr == 'globe') {
              iconType = NetworkIconType.globe;
            } else if (iconStr == 'airtel') {
              iconType = NetworkIconType.airtel;
            } else if (iconStr == 'pubg') {
              iconType = NetworkIconType.pubg;
            } else if (iconStr == 'mobily') {
              iconType = NetworkIconType.mobily;
            } else if (iconStr == 'stc') {
              iconType = NetworkIconType.stc;
            } else if (iconStr == 'jawwy') {
              iconType = NetworkIconType.jawwy;
            } else if (iconStr == 'salam') {
              iconType = NetworkIconType.salam;
            } else if (iconStr == 'wifi') {
              iconType = NetworkIconType.wifi;
            } else {
              iconType = NetworkIconType.sim5g;
            }

            fetchedPayloads.add(NetworkPayload(
              id: id,
              name: name,
              operator: operator,
              networkTag: networkTag,
              subtitle: subtitle,
              iconType: iconType,
              countryCode: countryCode,
              isLocal: isLocal,
              sniHost: (map['sni_host'] ?? map['sni_host_encrypted'] ?? '').toString(),
              payload: (map['payload'] ?? map['payload_encrypted'] ?? '').toString(),
            ));
          }

          if (fetchedPayloads.isNotEmpty) {
            _dynamicPayloads = fetchedPayloads;
          }
        }

        _privacyPolicyUrl = data['privacy_policy_url'] as String? ?? _privacyPolicyUrl;
        _termsUrl = data['terms_url'] as String? ?? _termsUrl;
        _privacyPolicy = data['privacy_policy'] as String? ?? _privacyPolicy;
        _termsConditions = data['terms_conditions'] as String? ?? _termsConditions;

        if (data['theme'] != null && data['theme']['primary_color'] != null) {
          final hex = data['theme']['primary_color'].toString().replaceAll('#', '');
          if (hex.length == 6) {
            _primaryThemeColor = Color(int.parse('FF$hex', radix: 16));
          }
          _themeDarkMode = data['theme']['dark_mode'] as bool? ?? false;
        }

        if (data['developer'] != null) {
          _developerName = data['developer']['name'] as String? ?? _developerName;
          _developerFacebook = data['developer']['facebook_url'] as String? ?? _developerFacebook;
        }

        if (data['contact'] != null) {
          _adminWhatsapp = data['contact']['whatsapp'] as String? ?? _adminWhatsapp;
          _adminTelegram = data['contact']['telegram'] as String? ?? _adminTelegram;
          _adminEmail = data['contact']['email'] as String? ?? _adminEmail;
        } else if (res['telegram'] != null && res['telegram'] is Map) {
          _adminTelegram = res['telegram']['channel'] as String? ?? _adminTelegram;
        }

        // Parse servers list (supports both /api/v1/mobile/config and /api/v1/config/sync formats)
        List<dynamic>? serversList;
        if (data['servers'] is List) {
          serversList = data['servers'] as List<dynamic>;
        } else if (data['servers'] is Map && data['servers']['all'] is List) {
          serversList = data['servers']['all'] as List<dynamic>;
        }

        if (serversList != null && serversList.isNotEmpty) {
          // Remove old remote nodes, retain custom ones
          _configs.removeWhere((c) => c.isOfficial);
          const unconfiguredDummyIps = {
            '139.99.144.72',
            '51.89.155.20',
            '139.180.208.55',
            '196.200.160.12',
          };
          final List<ServerProtocol> syncedProtocols = [];

          for (final s in serversList) {
            final serverMap = s as Map<String, dynamic>;
            final flag = serverMap['flag_emoji'] as String? ?? serverMap['flag_icon'] as String? ?? '🌐';
            final country = serverMap['country'] as String? ?? 'VPN';
            final countryCode = (serverMap['country_code'] as String? ?? 'DE').toUpperCase();
            final name = serverMap['server_name'] as String? ?? serverMap['name'] as String? ?? 'Server';
            final protocol = serverMap['protocol'] as String? ?? serverMap['category'] as String? ?? 'OPENVPN';
            final rawHost = (serverMap['host_ip'] ?? serverMap['ip_address'] ?? serverMap['host'] ?? serverMap['hostname'] ?? '').toString().trim();

            _configs.add(ConfigItem(
              id: 'server_${serverMap['id']}',
              name: '$flag $name',
              group: '$country NODES',
              tags: [protocol, 'Port ${serverMap['port'] ?? 443}'],
              iconType: ConfigIconType.custom,
              pingMs: serverMap['ping_ms'] as int? ?? (serverMap['load'] as int? ?? 120),
              isOfficial: true,
              protocol: protocol,
              serverAddress: serverMap['hostname'] as String? ?? serverMap['host'] as String? ?? (serverMap['ip_address'] as String? ?? ''),
              port: serverMap['port'] as int? ?? 443,
            ));

            // Add real active VPS nodes (skipping unconfigured dummy sample IPs & Contabo duplicates)
            if (rawHost.isNotEmpty &&
                rawHost != '89.116.28.187' &&
                !unconfiguredDummyIps.contains(rawHost) &&
                !rawHost.contains('mktunnelvpn.xyz')) {
              final upperProto = protocol.toUpperCase();
              final badge = upperProto.contains('SSH') ? 'SSH' : 'OVPN';
              syncedProtocols.add(ServerProtocol(
                id: 'remote_${serverMap['id']}',
                title: name,
                subtitle: badge == 'SSH' ? 'SSH Websocket' : 'Live VPS ($countryCode)',
                badge: badge,
                countryCode: countryCode,
                countryName: country,
                flagEmoji: flag,
                isVip: badge == 'OVPN',
                hostAddress: rawHost,
              ));
            }
          }

          _remoteProtocols = syncedProtocols;

          if (_configs.isNotEmpty) {
            _selectedConfigId = _configs.first.id;
          }
        }

        _isLoading = false;
        notifyListeners();
        return true;
      }
    } catch (e) {
      debugPrint('Sync error: $e');
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }
}
