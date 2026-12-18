import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../models/media_item.dart';

enum DownloadStartResult {
  started,
  alreadyDownloading,
  alreadyDownloaded,
}

class DownloadManager extends ChangeNotifier {
  static final DownloadManager instance = DownloadManager._();
  DownloadManager._();

  final Dio _dio = Dio();
  final List<DownloadItem> _items = [];
  final Map<String, CancelToken> _cancelTokens = {};

  List<DownloadItem> get items => List.unmodifiable(_items);

  bool get hasActiveDownloads =>
      _items.any((i) => i.status == DownloadStatus.downloading);

  Future<Directory> _getDownloadDirectory() async {
    if (Platform.isAndroid) {
      // Prefer the public Download/DhakaFlix folder so files stay in phone
      // storage, appear in File Manager, and survive app uninstall.
      try {
        final publicDir = Directory('/storage/emulated/0/Download/DhakaFlix');
        if (!await publicDir.exists()) {
          await publicDir.create(recursive: true);
        }
        // Verify write access with a quick probe file.
        final probe = File('${publicDir.path}/.probe');
        await probe.writeAsString('ok');
        await probe.delete();
        return publicDir;
      } catch (_) {
        // Fallback to app external storage if OS restricts public Download.
        final extDir = await getExternalStorageDirectory();
        if (extDir != null) {
          final moviesDir = Directory('${extDir.path}/DhakaFlixDownloads');
          if (!await moviesDir.exists()) {
            await moviesDir.create(recursive: true);
          }
          return moviesDir;
        }
      }
    }
    final appDir = await getApplicationDocumentsDirectory();
    final moviesDir = Directory('${appDir.path}/DhakaFlixDownloads');
    if (!await moviesDir.exists()) {
      await moviesDir.create(recursive: true);
    }
    return moviesDir;
  }

  /// Loads previously downloaded files from disk so they persist across restarts.
  Future<void> loadSavedDownloads() async {
    try {
      final dir = await _getDownloadDirectory();
      if (!await dir.exists()) return;
      final files = dir.listSync().whereType<File>().toList()
        ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
      var changed = false;
      for (final f in files) {
        final name = f.path.split(Platform.pathSeparator).last;
        if (name.startsWith('.')) continue;
        final existsInList = _items.any((i) => i.localPath == f.path);
        if (!existsInList) {
          _items.add(
            DownloadItem(
              id: 'saved_${f.path.hashCode}',
              fileName: name,
              url: '',
              localPath: f.path,
              progress: 1.0,
              status: DownloadStatus.completed,
            ),
          );
          changed = true;
        }
      }
      if (changed) notifyListeners();
    } catch (_) {}
  }

  Future<DownloadStartResult> startDownload(MediaEntry entry) async {
    for (final existing in _items) {
      if (existing.url == entry.url) {
        if (existing.status == DownloadStatus.downloading) {
          return DownloadStartResult.alreadyDownloading;
        }
        if (existing.status == DownloadStatus.completed &&
            await File(existing.localPath).exists()) {
          return DownloadStartResult.alreadyDownloaded;
        }
      }
    }

    final dir = await _getDownloadDirectory();
    final safeName = entry.name.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
    final savePath = '${dir.path}/$safeName';
    if (await File(savePath).exists()) {
      final alreadyTracked = _items.any((i) => i.localPath == savePath);
      if (!alreadyTracked) {
        _items.insert(
          0,
          DownloadItem(
            id: '${DateTime.now().millisecondsSinceEpoch}_$safeName',
            fileName: entry.name,
            url: entry.url,
            localPath: savePath,
            progress: 1.0,
            status: DownloadStatus.completed,
          ),
        );
        notifyListeners();
      }
      return DownloadStartResult.alreadyDownloaded;
    }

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

    _runDownload(task, cancelToken);
    return DownloadStartResult.started;
  }

  Future<void> _runDownload(DownloadItem task, CancelToken cancelToken) async {
    try {
      await _dio.download(
        task.url,
        task.localPath,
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
      _cancelTokens.remove(task.id);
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
