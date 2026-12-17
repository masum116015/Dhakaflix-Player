import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

class UpdateInfo {
  final String version;
  final int buildNumber;
  final String apkUrl;
  final String releaseNotes;

  UpdateInfo({
    required this.version,
    required this.buildNumber,
    required this.apkUrl,
    required this.releaseNotes,
  });
}

class UpdateService {
  static const String _repoOwner = 'masum116015';
  static const String _repoName = 'Dhakaflix-Player';

  static Future<UpdateInfo?> checkForUpdate() async {
    if (!Platform.isAndroid) return null;

    final packageInfo = await PackageInfo.fromPlatform();
    final currentBuild = int.tryParse(packageInfo.buildNumber) ?? 1;

    final uri = Uri.parse(
      'https://api.github.com/repos/$_repoOwner/$_repoName/releases/latest',
    );
    final response = await http
        .get(uri, headers: const {'Accept': 'application/vnd.github+json'})
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) return null;

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final tagName = (data['tag_name'] as String? ?? '').trim();
    final latestBuild = _extractBuildNumber(tagName);

    if (latestBuild <= currentBuild) return null;

    final assets = (data['assets'] as List<dynamic>? ?? []);
    String? apkUrl;
    for (final asset in assets) {
      final name = (asset['name'] as String? ?? '').toLowerCase();
      if (name.endsWith('.apk')) {
        apkUrl = asset['browser_download_url'] as String?;
        break;
      }
    }

    if (apkUrl == null) return null;

    return UpdateInfo(
      version: tagName,
      buildNumber: latestBuild,
      apkUrl: apkUrl,
      releaseNotes: (data['body'] as String? ?? 'New update available.').trim(),
    );
  }

  /// Extracts the trailing number from tags like "v1.0.5" -> 5.
  static int _extractBuildNumber(String tag) {
    final cleaned = tag.replaceFirst(RegExp(r'^v'), '');
    final parts = cleaned.split('.');
    if (parts.isEmpty) return 0;
    return int.tryParse(parts.last) ?? 0;
  }

  static Future<void> checkAndPrompt(
    BuildContext context, {
    bool showNoUpdateMessage = false,
  }) async {
    try {
      final update = await checkForUpdate();
      if (!context.mounted) return;

      if (update == null) {
        if (showNoUpdateMessage) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('You are already on the latest version!')),
          );
        }
        return;
      }

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => _UpdateDialog(update: update),
      );
    } catch (_) {
      if (showNoUpdateMessage && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not check for updates.')),
        );
      }
    }
  }
}

class _UpdateDialog extends StatefulWidget {
  final UpdateInfo update;
  const _UpdateDialog({required this.update});

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  bool _downloading = false;
  double _progress = 0.0;
  String? _error;

  Future<void> _downloadAndInstall() async {
    setState(() {
      _downloading = true;
      _progress = 0.0;
      _error = null;
    });

    try {
      final dir = await getTemporaryDirectory();
      final apkPath = '${dir.path}/dhakaflix-update-${widget.update.version}.apk';

      await Dio().download(
        widget.update.apkUrl,
        apkPath,
        onReceiveProgress: (received, total) {
          if (total > 0 && mounted) {
            setState(() => _progress = received / total);
          }
        },
      );

      if (mounted) Navigator.of(context).pop();
      await OpenFilex.open(apkPath);
    } catch (_) {
      if (mounted) {
        setState(() {
          _downloading = false;
          _error = 'Download interrupted. Please check your internet and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pct = (_progress * 100).toStringAsFixed(0);
    return AlertDialog(
      title: Text('Update Available (${widget.update.version})'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('A new version is ready to install.'),
          if (_downloading) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(value: _progress),
            const SizedBox(height: 8),
            Text('Downloading update... $pct%'),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          ],
        ],
      ),
      actions: [
        if (!_downloading)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Later'),
          ),
        FilledButton(
          onPressed: _downloading ? null : _downloadAndInstall,
          child: Text(_downloading ? 'Downloading...' : 'Update Now'),
        ),
      ],
    );
  }
}
