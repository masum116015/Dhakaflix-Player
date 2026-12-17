import 'package:flutter/material.dart';
import '../models/media_item.dart';
import '../screens/browser_screen.dart';
import '../screens/player_screen.dart';
import '../services/server_parser.dart';

bool looksLikeMovieFolder(String name) =>
    name.length > 12 && RegExp(r'\(\d{4}\)').hasMatch(name);

/// Directly plays the first video inside a movie folder; falls back to
/// BrowserScreen if the folder contains subfolders (e.g. TV series seasons).
Future<void> openMovieCard(BuildContext context, MediaEntry entry) async {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator()),
  );

  try {
    final items = await ServerParser.fetchDirectory(entry.url);
    if (!context.mounted) return;
    Navigator.of(context).pop(); // close loading dialog

    final videos = items.where((e) => e.isVideo).toList();
    if (videos.isNotEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PlayerScreen(
            title: videos.first.name,
            mediaUrl: videos.first.url,
          ),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BrowserScreen(title: entry.name, url: entry.url),
      ),
    );
  } catch (_) {
    if (!context.mounted) return;
    Navigator.of(context).pop();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BrowserScreen(title: entry.name, url: entry.url),
      ),
    );
  }
}

class MovieCard extends StatelessWidget {
  final MediaEntry entry;
  final VoidCallback onTap;
  const MovieCard({super.key, required this.entry, required this.onTap});

  String get _title {
    final m = RegExp(r'^(.*?)\s*\((\d{4})\)').firstMatch(entry.name);
    return (m?.group(1) ?? entry.name).trim();
  }

  String get _meta {
    final y = RegExp(r'\((\d{4})\)').firstMatch(entry.name)?.group(1) ?? '';
    final q = RegExp(r'(2160p|1080p|720p|480p)', caseSensitive: false)
            .firstMatch(entry.name)
            ?.group(1) ??
        '';
    return [y, q].where((s) => s.isNotEmpty).join(' • ');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = entry.url.endsWith('/') ? entry.url : '${entry.url}/';
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SizedBox(
                width: double.infinity,
                child: Image.network(
                  '${base}a_AL_.jpg',
                  fit: BoxFit.cover,
                  cacheWidth: 300,
                  errorBuilder: (_, __, ___) => Container(
                    color: scheme.surfaceContainerHighest,
                    child: Icon(Icons.movie_outlined,
                        size: 40, color: scheme.primary),
                  ),
                  loadingBuilder: (_, child, p) => p == null
                      ? child
                      : Container(color: scheme.surfaceContainerHighest),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 13)),
                  if (_meta.isNotEmpty)
                    Text(_meta,
                        style: TextStyle(
                            fontSize: 11, color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
