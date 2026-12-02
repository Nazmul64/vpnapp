import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

class VpnApiService {
  // Common backend hosts (Primary Live Production API Server & local fallbacks)
  static const List<String> candidateBaseUrls = [
    'https://mktunnelvpn.xyz',   // Official Live Production API Server
    'http://89.116.28.187:8000', // Contabo VPS Host
    'http://89.116.28.187',      // Contabo VPS Web Server
    'http://192.168.0.102:8000', // Local PC Wi-Fi IP (Phone testing)
    'http://10.0.2.2:8000',      // Android Emulator host loopback
    'http://127.0.0.1:8000',     // Local machine / Desktop / Chrome Web test
    'http://localhost:8000',     // Localhost fallback
  ];

  static String activeBaseUrl = candidateBaseUrls[0];
  static String deviceHwid = 'MK-982A-44B1-FE29-8802';
  static String apiKey = 'mk_vpn_live_api_key_2026';

  /// Set custom API host
  static void setBaseUrl(String url) {
    if (url.endsWith('/')) {
      activeBaseUrl = url.substring(0, url.length - 1);
    } else {
      activeBaseUrl = url;
    }
  }

  /// Generic GET request with timeout and candidate fallbacks
  static Future<Map<String, dynamic>?> get(String path) async {
    final urlsToTry = [
      activeBaseUrl,
      ...candidateBaseUrls.where((u) => u != activeBaseUrl),
    ];

    for (final baseUrl in urlsToTry) {
      try {
        final uri = Uri.parse('$baseUrl$path');
        final response = await http.get(
          uri,
          headers: {
            'Accept': 'application/json',
            'X-API-KEY': apiKey,
            'X-HWID': deviceHwid,
          },
        ).timeout(const Duration(seconds: 4));

        if (response.statusCode >= 200 && response.statusCode < 300) {
          activeBaseUrl = baseUrl;
          return jsonDecode(response.body) as Map<String, dynamic>;
        }
      } catch (_) {
        continue;
      }
    }

    return null;
  }

  /// Generic POST request with headers
  static Future<Map<String, dynamic>?> post(String path, Map<String, dynamic> data) async {
    final urlsToTry = [
      activeBaseUrl,
      ...candidateBaseUrls.where((u) => u != activeBaseUrl),
    ];

    for (final baseUrl in urlsToTry) {
      try {
        final uri = Uri.parse('$baseUrl$path');
        final response = await http.post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'X-API-KEY': apiKey,
            'X-HWID': deviceHwid,
          },
          body: jsonEncode(data),
        ).timeout(const Duration(seconds: 5));

        if (response.body.isNotEmpty) {
          activeBaseUrl = baseUrl;
          return jsonDecode(response.body) as Map<String, dynamic>;
        }
      } catch (_) {
        continue;
      }
    }

    return null;
  }

  // --- CORE SYSTEM CALLS ---
  static Future<Map<String, dynamic>?> initApp() async {
    return await post('/api/v1/init', {
      'device_uuid': deviceHwid,
      'device_model': 'Android Device',
      'current_config_version': '1.2.93',
    });
  }

  static Future<Map<String, dynamic>?> fetchSyncConfig() async => get('/api/v1/config/sync');
  static Future<Map<String, dynamic>?> fetchRemoteConfig() async => get('/api/v1/config/sync');

  /// Detect Country & Operator based on Telephony Info (SRS 2.2)
  static Future<Map<String, dynamic>?> detectNetwork({
    required String countryIso,
    String? operatorName,
    String? mcc,
    String? mnc,
  }) async {
    final query = 'country_iso=$countryIso&operator_name=${Uri.encodeComponent(operatorName ?? '')}&mcc=${mcc ?? ''}&mnc=${mnc ?? ''}';
    return await get('/api/v1/network/detect?$query');
  }

  /// Get Local Networks for detected Operator & Country (SRS 4.2)
  static Future<List<Map<String, dynamic>>?> fetchLocalNetworks({
    required String country,
    String? operator,
    String? mcc,
    String? mnc,
  }) async {
    final query = 'country=$country&operator=${Uri.encodeComponent(operator ?? '')}&mcc=${mcc ?? ''}&mnc=${mnc ?? ''}';
    final res = await get('/api/v1/networks/local?$query');
    if (res != null && res['networks'] is List) {
      return List<Map<String, dynamic>>.from(res['networks']);
    }
    return null;
  }

  /// Get All Networks for Country / Global (SRS 4.3)
  static Future<List<Map<String, dynamic>>?> fetchAllNetworks({String? country}) async {
    final query = country != null ? '?country=$country' : '';
    final res = await get('/api/v1/networks/all$query');
    if (res != null && res['networks'] is List) {
      return List<Map<String, dynamic>>.from(res['networks']);
    }
    return null;
  }

  /// Get list of supported countries (SRS 2.1)
  static Future<List<Map<String, dynamic>>?> fetchCountries() async {
    final res = await get('/api/v1/countries');
    if (res != null && res['countries'] is List) {
      return List<Map<String, dynamic>>.from(res['countries']);
    }
    return null;
  }

  /// Add rewarded ad time credit (18,000s / 5 hours) to server database
  static Future<Map<String, dynamic>?> addRewardAdTime() async {
    return await post('/api/v1/time/add-reward', {
      'device_uuid': deviceHwid,
    });
  }
  static Future<List<Map<String, dynamic>>?> fetchServers() async {
    final res = await get('/api/v1/config/sync');
    if (res != null && res['servers'] != null) {
      if (res['servers'] is Map && res['servers']['all'] != null) {
        return List<Map<String, dynamic>>.from(res['servers']['all']);
      }
    }
    final legacy = await get('/api/v1/mobile/servers');
    if (legacy != null && legacy['success'] == true && legacy['servers'] != null) {
      return List<Map<String, dynamic>>.from(legacy['servers']);
    }
    return null;
  }

  // --- DRAWER FEATURES & TOOLS APIs ---

  /// 1. Test Server Connectivity (POST /api/v1/tools/test-server)
  static Future<Map<String, dynamic>?> testServer(String ip, int port, {String protocol = 'TCP'}) async {
    return await post('/api/v1/tools/test-server', {
      'ip': ip,
      'port': port,
      'protocol': protocol,
    });
  }

  /// 1. Custom Servers Sync (POST & GET /api/v1/user/custom-servers)
  static Future<Map<String, dynamic>?> saveCustomServer(Map<String, dynamic> serverData) async {
    serverData['hwid'] = deviceHwid;
    return await post('/api/v1/user/custom-servers', serverData);
  }

  static Future<List<Map<String, dynamic>>> fetchCustomServers() async {
    final res = await get('/api/v1/user/custom-servers?hwid=$deviceHwid');
    if (res != null && res['status'] == true && res['data'] != null) {
      return List<Map<String, dynamic>>.from(res['data']);
    }
    return [];
  }

  /// 2. Config Encrypt & Decrypt (POST /api/v1/config/encrypt & decrypt)
  static Future<Map<String, dynamic>?> encryptConfig(Map<String, dynamic> payload) async {
    return await post('/api/v1/config/encrypt', payload);
  }

  static Future<Map<String, dynamic>?> decryptConfig(String encryptedData) async {
    return await post('/api/v1/config/decrypt', {
      'encrypted_data': encryptedData,
      'hwid': deviceHwid,
    });
  }

  /// 3. Redeem Time Voucher (POST /api/v1/voucher/redeem)
  static Future<Map<String, dynamic>?> redeemVoucher(String voucherCode) async {
    return await post('/api/v1/voucher/redeem', {
      'device_uuid': deviceHwid,
      'hwid': deviceHwid,
      'voucher_code': voucherCode.trim(),
    });
  }

  /// 3. Add Rewarded Ad Time (POST /api/v1/time/add-reward)
  static Future<Map<String, dynamic>?> addAdTime({int minutes = 300}) async {
    return await post('/api/v1/time/add-reward', {
      'device_uuid': deviceHwid,
      'hwid': deviceHwid,
      'minutes': minutes,
    });
  }

  /// 4. Register Device & Verify Status (POST /api/v1/device/register)
  static Future<Map<String, dynamic>?> registerDevice({String model = 'Android Phone', String os = 'Android 14'}) async {
    return await post('/api/v1/device/register', {
      'hwid': deviceHwid,
      'model': model,
      'os': os,
    });
  }

  /// 5. Beginner Tutorials (GET /api/v1/tutorials)
  static Future<List<Map<String, dynamic>>> fetchTutorials() async {
    final res = await get('/api/v1/tutorials');
    if (res != null && res['status'] == true && res['data'] != null) {
      return List<Map<String, dynamic>>.from(res['data']);
    }
    return [];
  }

  /// 6. IP Address Checker (GET /api/v1/tools/ip-info)
  static Future<Map<String, dynamic>?> fetchIpInfo() async {
    final res = await get('/api/v1/tools/ip-info');
    if (res != null && res['status'] == true && res['data'] != null) {
      return Map<String, dynamic>.from(res['data']);
    }
    return null;
  }

  /// 7. HostName Finder (POST /api/v1/tools/hostname-lookup)
  static Future<Map<String, dynamic>?> lookupHostname(String domainOrIp) async {
    return await post('/api/v1/tools/hostname-lookup', {
      'domain_or_ip': domainOrIp.trim(),
    });
  }

  /// 8. SlowDNS Resolvers (GET /api/v1/tools/slowdns-list)
  static Future<List<Map<String, dynamic>>> fetchSlowDnsList() async {
    final res = await get('/api/v1/tools/slowdns-list');
    if (res != null && res['status'] == true && res['data'] != null) {
      return List<Map<String, dynamic>>.from(res['data']);
    }
    return [];
  }

  /// 9. Mobile IP Hunter Presets (GET /api/v1/tools/ip-hunter-presets)
  static Future<List<Map<String, dynamic>>> fetchIpHunterPresets() async {
    final res = await get('/api/v1/tools/ip-hunter-presets');
    if (res != null && res['status'] == true && res['data'] != null) {
      return List<Map<String, dynamic>>.from(res['data']);
    }
    return [];
  }

  /// 10. Protocols & V2Ray/OpenVPN Settings (GET /api/v1/settings/protocols)
  static Future<Map<String, dynamic>?> fetchProtocolSettings() async {
    final res = await get('/api/v1/settings/protocols');
    if (res != null && res['status'] == true && res['data'] != null) {
      return Map<String, dynamic>.from(res['data']);
    }
    return null;
  }

  /// 13. Theme Settings (GET /api/v1/settings/theme)
  static Future<Map<String, dynamic>?> fetchThemeSettings() async {
    final res = await get('/api/v1/settings/theme');
    if (res != null && res['status'] == true && res['data'] != null) {
      return Map<String, dynamic>.from(res['data']);
    }
    return null;
  }
}
