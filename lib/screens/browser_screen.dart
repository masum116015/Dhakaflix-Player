import 'package:flutter/material.dart';
import '../models/media_item.dart';
import '../services/download_manager.dart';
import '../services/server_parser.dart';
import '../widgets/movie_card.dart';
import 'downloads_screen.dart';
import 'player_screen.dart';

class BrowserScreen extends StatefulWidget {
  final String title;
  final String url;

  const BrowserScreen({super.key, required this.title, required this.url});

  @override
  State<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends State<BrowserScreen> {
  List<MediaEntry> _entries = [];
  String _searchQuery = '';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await ServerParser.fetchDirectory(widget.url);
      if (!mounted) return;
      setState(() {
        // thumbnails/subtitles are not listed as files
        _entries = items
            .where((e) => e.type != MediaEntryType.image)
            .toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load folder:\n$e';
        _loading = false;
      });
    }
  }

  List<MediaEntry> get _filtered {
    if (_searchQuery.trim().isEmpty) return _entries;
    final q = _searchQuery.toLowerCase();
    return _entries.where((e) => e.name.toLowerCase().contains(q)).toList();
  }

  void _open(MediaEntry item) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BrowserScreen(title: item.name, url: item.url),
      ),
    );
  }

  void _playVideo(MediaEntry item) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerScreen(title: item.name, mediaUrl: item.url),
      ),
    );
  }

  Future<void> _downloadFile(MediaEntry item) async {
    final result = await DownloadManager.instance.startDownload(item);
    if (!mounted) return;
    final message = switch (result) {
      DownloadStartResult.started =>
        'Download started — check the Downloads section for progress.',
      DownloadStartResult.alreadyDownloading =>
        'Already downloading. Check the Downloads section.',
      DownloadStartResult.alreadyDownloaded =>
        'Already downloaded and ready for offline playback.',
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'Downloads',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const DownloadsScreen()),
            ),
          ),
        ),
      );
  }

  Widget _fileTile(MediaEntry item) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(
        item.isFolder
            ? Icons.folder
            : item.isVideo
                ? Icons.play_circle_fill
                : Icons.insert_drive_file_outlined,
        color: item.isFolder
            ? Colors.amber
            : item.isVideo
                ? scheme.primary
                : Colors.grey,
      ),
      title: Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: item.size != null ? Text(item.size!) : null,
      trailing: item.isVideo
          ? Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                icon: const Icon(Icons.play_arrow),
                tooltip: 'Play',
                onPressed: () => _playVideo(item),
              ),
              IconButton(
                icon: const Icon(Icons.download),
                tooltip: 'Download',
                onPressed: () => _downloadFile(item),
              ),
            ])
          : item.isFolder
              ? const Icon(Icons.chevron_right)
              : IconButton(
                  icon: const Icon(Icons.download),
                  onPressed: () => _downloadFile(item)),
      onTap: () {
        if (item.isFolder) {
          _open(item);
        } else if (item.isVideo) {
          _playVideo(item);
        } else {
          _downloadFile(item);
        }
      },
    );
  }

  Widget _content(List<MediaEntry> items) {
    final posters =
        items.where((e) => e.isFolder && looksLikeMovieFolder(e.name)).toList();
    final others = items.where((e) => !posters.contains(e)).toList();

    return CustomScrollView(
      slivers: [
        if (posters.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.all(12),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                childAspectRatio: 0.55,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              delegate: SliverChildBuilderDelegate(
                (_, i) => MovieCard(
                  entry: posters[i],
                  onTap: () => openMovieCard(context, posters[i]),
                ),
                childCount: posters.length,
              ),
            ),
          ),
        SliverList(
          delegate: SliverChildBuilderDelegate(
            (_, i) => _fileTile(others[i]),
            childCount: others.length,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _filtered;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Filter in this folder...',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              FilledButton(
                                  onPressed: _load, child: const Text('Retry')),
                            ],
                          ),
                        ),
                      )
                    : items.isEmpty
                        ? const Center(child: Text('No items found.'))
                        : _content(items),
          ),
        ],
      ),
    );
  }
}
