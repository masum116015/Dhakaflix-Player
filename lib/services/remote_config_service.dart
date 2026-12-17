import 'dart:convert';
import 'package:http/http.dart' as http;

class RemoteConfig {
  final String serverIp;
  final List<String> allowedIps;
  final bool maintenance;
  final String notice;

  const RemoteConfig({
    this.serverIp = '172.16.50.4',
    this.allowedIps = const [],
    this.maintenance = false,
    this.notice = '',
  });
}

class AccessCheckResult {
  final bool allowed;
  final RemoteConfig config;
  final String? blockReason;

  const AccessCheckResult({
    required this.allowed,
    required this.config,
    this.blockReason,
  });
}

class RemoteConfigService {
  static List<String> _configUrls() {
    final ts = DateTime.now().millisecondsSinceEpoch;
    return [
      'https://raw.githubusercontent.com/masum116015/Dhakaflix-Player/main/config.json?t=$ts',
      'https://cdn.jsdelivr.net/gh/masum116015/Dhakaflix-Player@main/config.json',
    ];
  }

  static const _ipUrls = [
    'https://api.ipify.org?format=json',
    'https://ipwho.is/',
  ];

  static Future<RemoteConfig> fetchConfig() async {
    for (final url in _configUrls()) {
      try {
        final res = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 8));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          return RemoteConfig(
            serverIp: (data['server_ip'] as String? ?? '172.16.50.4').trim(),
            allowedIps: (data['allowed_ips'] as List<dynamic>? ?? [])
                .map((e) => e.toString().trim())
                .where((e) => e.isNotEmpty)
                .toList(),
            maintenance: data['maintenance'] == true,
            notice: (data['notice'] as String? ?? '').trim(),
          );
        }
      } catch (_) {}
    }
    return const RemoteConfig();
  }

  static Future<String?> fetchPublicIp() async {
    for (final url in _ipUrls) {
      try {
        final res = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 6));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final ip = (data['ip'] as String?)?.trim();
          if (ip != null && ip.isNotEmpty) return ip;
        }
      } catch (_) {}
    }
    return null;
  }

  static Future<AccessCheckResult> checkAccess() async {
    final config = await fetchConfig();

    if (config.maintenance) {
      return AccessCheckResult(
        allowed: false,
        config: config,
        blockReason: config.notice.isNotEmpty
            ? config.notice
            : 'Service is under maintenance. Please try again later.',
      );
    }

    if (config.allowedIps.isNotEmpty) {
      final userIp = await fetchPublicIp();
      if (userIp == null || !_isIpAllowed(userIp, config.allowedIps)) {
        return AccessCheckResult(
          allowed: false,
          config: config,
          blockReason: 'Please Try Sam Online Network',
        );
      }
    }

    return AccessCheckResult(allowed: true, config: config);
  }

  static bool _isIpAllowed(String ip, List<String> rules) {
    final ipInt = _ipv4ToInt(ip);
    for (final rule in rules) {
      if (rule == ip) return true;
      if (rule.contains('/') && ipInt != null) {
        final parts = rule.split('/');
        if (parts.length == 2) {
          final baseInt = _ipv4ToInt(parts[0]);
          final prefix = int.tryParse(parts[1]);
          if (baseInt != null && prefix != null && prefix >= 0 && prefix <= 32) {
            final mask = prefix == 0 ? 0 : (0xFFFFFFFF << (32 - prefix)) & 0xFFFFFFFF;
            if ((ipInt & mask) == (baseInt & mask)) return true;
          }
        }
      }
    }
    return false;
  }

  static int? _ipv4ToInt(String ip) {
    final parts = ip.split('.');
    if (parts.length != 4) return null;
    int result = 0;
    for (final p in parts) {
      final octet = int.tryParse(p);
      if (octet == null || octet < 0 || octet > 255) return null;
      result = (result << 8) | octet;
    }
    return result;
  }
}
