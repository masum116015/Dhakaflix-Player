enum MediaEntryType {
  folder,
  video,
  subtitle,
  image,
  other,
}

class MediaEntry {
  final String name;
  final String url;
  final MediaEntryType type;
  final String? size;
  final String? date;

  const MediaEntry({
    required this.name,
    required this.url,
    required this.type,
    this.size,
    this.date,
  });

  bool get isFolder => type == MediaEntryType.folder;
  bool get isVideo => type == MediaEntryType.video;
}

class DownloadItem {
  final String id;
  final String fileName;
  final String url;
  final String localPath;
  double progress;
  int receivedBytes;
  int totalBytes;
  DownloadStatus status;
  String? errorMessage;

  DownloadItem({
    required this.id,
    required this.fileName,
    required this.url,
    required this.localPath,
    this.progress = 0.0,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.status = DownloadStatus.downloading,
    this.errorMessage,
  });
}

enum DownloadStatus {
  downloading,
  completed,
  failed,
  cancelled,
}
