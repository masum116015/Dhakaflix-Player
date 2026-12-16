import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../models/media_item.dart';

class DownloadManager extends ChangeNotifier {
  static final DownloadManager instance = DownloadManager._();
  DownloadManager._();

  final Dio _dio = Dio();
  final List<DownloadItem> _items = [];
  final Map<String, CancelToken> _cancelTokens = {};

  List<DownloadItem> get items => List.unmodifiable(_items);

  Future<Directory> _getDownloadDirectory() async {
    if (Platform.isAndroid) {
      final extDir = await getExternalStorageDirectory();
      if (extDir != null) {
        final moviesDir = Directory('${extDir.path}/DhakaFlixDownloads');
        if (!await moviesDir.exists()) {
          await moviesDir.create(recursive: true);
        }
        return moviesDir;
      }
    }
    final appDir = await getApplicationDocumentsDirectory();
    final moviesDir = Directory('${appDir.path}/DhakaFlixDownloads');
    if (!await moviesDir.exists()) {
      await moviesDir.create(recursive: true);
    }
    return moviesDir;
  }

  Future<void> startDownload(MediaEntry entry) async {
    final dir = await _getDownloadDirectory();
    final safeName = entry.name.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
    final savePath = '${dir.path}/$safeName';
    final id = '${DateTime.now().millisecondsSinceEpoch}_$safeName';

    final task = DownloadItem(
      id: id,
      fileName: entry.name,
      url: entry.url,
      localPath: savePath,
    );

    final cancelToken = CancelToken();
    _cancelTokens[id] = cancelToken;
    _items.insert(0, task);
    notifyListeners();

    try {
      await _dio.download(
        entry.url,
        savePath,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          task.receivedBytes = received;
          task.totalBytes = total;
          if (total > 0) {
            task.progress = received / total;
          }
          notifyListeners();
        },
      );
      task.status = DownloadStatus.completed;
      task.progress = 1.0;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        task.status = DownloadStatus.cancelled;
      } else {
        task.status = DownloadStatus.failed;
        task.errorMessage = e.message ?? 'Download failed';
      }
    } catch (e) {
      task.status = DownloadStatus.failed;
      task.errorMessage = e.toString();
    } finally {
      _cancelTokens.remove(id);
      notifyListeners();
    }
  }

  void cancelDownload(String id) {
    _cancelTokens[id]?.cancel('Cancelled by user');
  }

  Future<void> removeDownload(DownloadItem item) async {
    cancelDownload(item.id);
    final file = File(item.localPath);
    if (await file.exists()) {
      await file.delete();
    }
    _items.removeWhere((i) => i.id == item.id);
    notifyListeners();
  }

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB'];
    var size = bytes.toDouble();
    var unitIndex = 0;
    while (size >= 1024 && unitIndex < units.length - 1) {
      size /= 1024;
      unitIndex++;
    }
    return '${size.toStringAsFixed(1)} ${units[unitIndex]}';
  }
}
