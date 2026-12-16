import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import '../models/media_item.dart';

class ServerParser {
  static const _videoExtensions = {
    '.mp4',
    '.mkv',
    '.avi',
    '.mov',
    '.webm',
    '.m4v',
    '.flv',
    '.ts',
    '.wmv',
  };

  static const _subtitleExtensions = {
    '.srt',
    '.vtt',
    '.ass',
    '.ssa',
    '.sub',
  };

  static const _imageExtensions = {
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
  };

  static const _ignoredHosts = {
    'browsehappy.com',
    'larsjung.de',
    'facebook.com',
    'youtube.com',
    'google.com',
  };

  static String normalizeServerUrl(String input) {
    var trimmed = input.trim();
    if (trimmed.isEmpty) return '';
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'http://$trimmed';
    }
    if (!trimmed.endsWith('/')) {
      trimmed = '$trimmed/';
    }
    return trimmed;
  }

  /// Fetches and parses either a portal page (like 172.16.50.4)
  /// or an HTTP directory listing (h5ai / Apache / Nginx).
  static Future<List<MediaEntry>> fetchDirectory(String rawUrl) async {
    final normalized = normalizeServerUrl(rawUrl);
    final baseUri = Uri.parse(normalized);

    final response = await http
        .get(
          baseUri,
          headers: const {
            'User-Agent': 'Mozilla/5.0 (Android; DhakaFlixPlayer/1.0)',
            'Accept': 'text/html,application/xhtml+xml,*/*',
          },
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Server returned HTTP ${response.statusCode}');
    }

    final document = html_parser.parse(response.body);
    final seenUrls = <String>{};
    final entries = <MediaEntry>[];

    // 1. Check for h5ai fallback table first (e.g. 172.16.50.7 / 172.16.50.14)
    final fallbackTable = document.querySelector('#fallback table');
    if (fallbackTable != null) {
      final rows = fallbackTable.querySelectorAll('tr');
      for (final row in rows) {
        final anchor = row.querySelector('a[href]');
        if (anchor == null) continue;

        final href = anchor.attributes['href']?.trim() ?? '';
        if (_shouldIgnoreHref(href)) continue;

        final resolved = baseUri.resolve(href);
        if (_isIgnoredHost(resolved)) continue;

        final resolvedStr = resolved.toString();
        if (resolvedStr == normalized || !seenUrls.add(resolvedStr)) continue;

        final cells = row.querySelectorAll('td');
        final dateText = cells.length > 2 ? cells[2].text.trim() : null;
        final sizeText = cells.length > 3 ? cells[3].text.trim() : null;

        final rawName = anchor.text.trim();
        final displayName = _cleanName(rawName, resolved);
        if (displayName.isEmpty || displayName.toLowerCase() == 'parent directory') {
          continue;
        }

        entries.add(MediaEntry(
          name: displayName,
          url: resolvedStr,
          type: _detectType(resolvedStr, href),
          date: dateText?.isEmpty == true ? null : dateText,
          size: sizeText?.isEmpty == true ? null : sizeText,
        ));
      }
      return _sortEntries(entries);
    }

    // 2. Generic portal / Apache / Nginx HTML link parser (e.g. 172.16.50.4)
    final anchors = document.querySelectorAll('a[href]');
    for (final anchor in anchors) {
      final href = anchor.attributes['href']?.trim() ?? '';
      if (_shouldIgnoreHref(href)) continue;

      Uri resolved;
      try {
        resolved = baseUri.resolve(href);
      } catch (_) {
        continue;
      }

      if (resolved.scheme != 'http' && resolved.scheme != 'https') continue;
      if (_isIgnoredHost(resolved)) continue;

      final resolvedStr = resolved.toString();
      if (resolvedStr == normalized ||
          resolvedStr.endsWith('/index.html') ||
          !seenUrls.add(resolvedStr)) {
        continue;
      }

      final rawName = anchor.text.trim();
      final displayName = _cleanName(rawName, resolved);
      if (displayName.isEmpty ||
          displayName.toLowerCase() == 'home' ||
          displayName.toLowerCase() == 'parent directory') {
        continue;
      }

      entries.add(MediaEntry(
        name: displayName,
        url: resolvedStr,
        type: _detectType(resolvedStr, href),
      ));
    }

    return _sortEntries(entries);
  }

  static bool _shouldIgnoreHref(String href) {
    if (href.isEmpty ||
        href == '#' ||
        href == '/' ||
        href == '..' ||
        href == '../' ||
        href.startsWith('javascript:') ||
        href.startsWith('mailto:') ||
        href.startsWith('?')) {
      return true;
    }
    return false;
  }

  static bool _isIgnoredHost(Uri uri) {
    final host = uri.host.toLowerCase();
    return _ignoredHosts.any((ignored) => host == ignored || host.endsWith('.$ignored'));
  }

  static String _cleanName(String rawText, Uri resolved) {
    var name = rawText.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (name.isEmpty) {
      final segments = resolved.pathSegments.where((s) => s.isNotEmpty).toList();
      if (segments.isNotEmpty) {
        name = Uri.decodeComponent(segments.last);
      }
    }
    if (name.endsWith('/')) {
      name = name.substring(0, name.length - 1);
    }
    return name;
  }

  static MediaEntryType _detectType(String url, String href) {
    final lowerPath = Uri.parse(url).path.toLowerCase();
    if (href.endsWith('/') || lowerPath.endsWith('/')) {
      return MediaEntryType.folder;
    }
    for (final ext in _videoExtensions) {
      if (lowerPath.endsWith(ext)) return MediaEntryType.video;
    }
    for (final ext in _subtitleExtensions) {
      if (lowerPath.endsWith(ext)) return MediaEntryType.subtitle;
    }
    for (final ext in _imageExtensions) {
      if (lowerPath.endsWith(ext)) return MediaEntryType.image;
    }
    // Portal links without file extension are usually categories/folders
    final lastSegment = Uri.parse(url).pathSegments.isNotEmpty
        ? Uri.parse(url).pathSegments.last
        : '';
    if (!lastSegment.contains('.')) {
      return MediaEntryType.folder;
    }
    return MediaEntryType.other;
  }

  static List<MediaEntry> _sortEntries(List<MediaEntry> items) {
    items.sort((a, b) {
      // Videos first, then folders, then others
      int rank(MediaEntryType t) {
        switch (t) {
          case MediaEntryType.video:
            return 0;
          case MediaEntryType.folder:
            return 1;
          case MediaEntryType.subtitle:
            return 2;
          case MediaEntryType.image:
            return 3;
          case MediaEntryType.other:
            return 4;
        }
      }

      final r = rank(a.type).compareTo(rank(b.type));
      if (r != 0) return r;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return items;
  }
}
