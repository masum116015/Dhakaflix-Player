import 'package:flutter/material.dart';
import '../models/media_item.dart';
import '../services/download_manager.dart';
import '../services/server_parser.dart';
import 'downloads_screen.dart';
import 'player_screen.dart';

class BrowserScreen extends StatefulWidget {
  final String title;
  final String url;

  const BrowserScreen({
    super.key,
    required this.title,
    required this.url,
  });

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
      setState(() {
        _entries = items;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Failed to load folder:\n$e';
        _loading = false;
      });
    }
  }

  List<MediaEntry> get _filteredEntries {
    if (_searchQuery.trim().isEmpty) return _entries;
    final q = _searchQuery.toLowerCase();
    return _entries.where((e) => e.name.toLowerCase().contains(q)).toList();
  }

  void _playVideo(MediaEntry item) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerScreen(
          title: item.name,
          mediaUrl: item.url,
        ),
      ),
    );
  }

  void _downloadFile(MediaEntry item) {
    DownloadManager.instance.startDownload(item);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Downloading: ${item.name}'),
        action: SnackBarAction(
          label: 'View',
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const DownloadsScreen()),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredEntries;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search in ${widget.title}...',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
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
                                onPressed: _load,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : items.isEmpty
                        ? const Center(child: Text('No items found.'))
                        : ListView.separated(
                            itemCount: items.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final item = items[index];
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
                                          ? Theme.of(context)
                                              .colorScheme
                                              .primary
                                          : Colors.grey,
                                ),
                                title: Text(
                                  item.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: item.size != null
                                    ? Text(item.size!)
                                    : null,
                                trailing: item.isVideo
                                    ? Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            icon: const Icon(Icons.play_arrow),
                                            tooltip: 'Play',
                                            onPressed: () => _playVideo(item),
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.download),
                                            tooltip: 'Download',
                                            onPressed: () =>
                                                _downloadFile(item),
                                          ),
                                        ],
                                      )
                                    : item.isFolder
                                        ? const Icon(Icons.chevron_right)
                                        : IconButton(
                                            icon: const Icon(Icons.download),
                                            onPressed: () =>
                                                _downloadFile(item),
                                          ),
                                onTap: () {
                                  if (item.isFolder) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => BrowserScreen(
                                          title: item.name,
                                          url: item.url,
                                        ),
                                      ),
                                    );
                                  } else if (item.isVideo) {
                                    _playVideo(item);
                                  } else {
                                    _downloadFile(item);
                                  }
                                },
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
