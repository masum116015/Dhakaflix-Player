import 'package:flutter/material.dart';
import '../models/media_item.dart';
import '../services/download_manager.dart';
import 'player_screen.dart';

class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  @override
  void initState() {
    super.initState();
    DownloadManager.instance.loadSavedDownloads();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Downloads')),
      body: AnimatedBuilder(
        animation: DownloadManager.instance,
        builder: (context, _) {
          final items = DownloadManager.instance.items;
          if (items.isEmpty) {
            return const Center(
              child: Text('No downloads yet.'),
            );
          }
          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final item = items[index];
              final percent = (item.progress * 100).toStringAsFixed(0);
              return ListTile(
                title: Text(
                  item.fileName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 6),
                    if (item.status == DownloadStatus.downloading) ...[
                      LinearProgressIndicator(value: item.progress),
                      const SizedBox(height: 4),
                      Text(
                        '$percent% • ${DownloadManager.formatBytes(item.receivedBytes)} / ${DownloadManager.formatBytes(item.totalBytes)}',
                      ),
                    ] else if (item.status == DownloadStatus.completed) ...[
                      const Text('Completed • Tap to play offline'),
                    ] else if (item.status == DownloadStatus.cancelled) ...[
                      const Text('Cancelled'),
                    ] else ...[
                      Text('Failed: ${item.errorMessage ?? "Unknown error"}'),
                    ],
                  ],
                ),
                trailing: item.status == DownloadStatus.downloading
                    ? IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () =>
                            DownloadManager.instance.cancelDownload(item.id),
                      )
                    : IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () =>
                            DownloadManager.instance.removeDownload(item),
                      ),
                onTap: item.status == DownloadStatus.completed
                    ? () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PlayerScreen(
                              title: item.fileName,
                              mediaUrl: item.localPath,
                            ),
                          ),
                        );
                      }
                    : null,
              );
            },
          );
        },
      ),
    );
  }
}
