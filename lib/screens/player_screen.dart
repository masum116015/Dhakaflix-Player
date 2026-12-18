import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import '../models/media_item.dart';
import '../services/auth_service.dart';
import '../services/download_manager.dart';
import '../services/server_parser.dart';
import 'downloads_screen.dart';

class PlayerScreen extends StatefulWidget {
  final String title;
  final String mediaUrl;

  const PlayerScreen({
    super.key,
    required this.title,
    required this.mediaUrl,
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late final Player _player;
  late final VideoController _controller;

  static const _fitModes = [
    (BoxFit.contain, 'Fit'),
    (BoxFit.cover, 'Fill'),
    (BoxFit.fill, 'Stretch'),
  ];
  static const _speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  int _fitIndex = 0;
  double _currentSpeed = 1.0;
  bool _isLocked = false;
  bool _isFullscreen = false;
  bool _showUnlockButton = false;
  Timer? _unlockHideTimer;
  DateTime? _lastBackPress;

  static const _langNames = {
    'hin': 'Hindi', 'hi': 'Hindi', 'eng': 'English', 'en': 'English',
    'ben': 'Bengali', 'bn': 'Bengali', 'tam': 'Tamil', 'ta': 'Tamil',
    'tel': 'Telugu', 'te': 'Telugu', 'mal': 'Malayalam', 'kan': 'Kannada',
    'urd': 'Urdu', 'jpn': 'Japanese', 'kor': 'Korean', 'spa': 'Spanish',
    'fre': 'French', 'fra': 'French', 'ger': 'German', 'deu': 'German',
    'chi': 'Chinese', 'zho': 'Chinese', 'rus': 'Russian', 'ara': 'Arabic',
  };

  /// Languages written in the file name, e.g. [Hindi 5.1+English 5.1].
  List<String> _filenameLanguages() {
    final name = Uri.decodeFull(widget.mediaUrl.split('/').last);
    final found = <String>[];
    final re = RegExp(
        r'(Hindi|English|Bengali|Tamil|Telugu|Malayalam|Kannada|Urdu|Japanese|Korean|Spanish|French|German|Chinese|Russian|Arabic)',
        caseSensitive: false);
    for (final m in re.allMatches(name)) {
      final l = m.group(1)!;
      final cap = l[0].toUpperCase() + l.substring(1).toLowerCase();
      if (!found.contains(cap)) found.add(cap);
    }
    return found;
  }

  String _audioLabel(AudioTrack t, int index, int total) {
    String? lang;
    final code = t.language?.toLowerCase();
    if (code != null && _langNames.containsKey(code)) {
      lang = _langNames[code];
    }
    if (lang == null) {
      final fromName = _filenameLanguages();
      if (fromName.length == total && index < fromName.length) {
        lang = fromName[index];
      }
    }
    lang ??= (t.title != null && t.title!.isNotEmpty)
        ? t.title!
        : 'Audio ${index + 1}';
    final extra = <String>[];
    if (t.channels != null && t.channels!.isNotEmpty) extra.add(t.channels!);
    if (t.codec != null && t.codec!.isNotEmpty) extra.add(t.codec!.toUpperCase());
    return extra.isEmpty ? lang : '$lang  (${extra.join(' • ')})';
  }

  String _qualityOf(String name) {
    final m = RegExp(r'(2160p|1440p|1080p|720p|576p|480p|360p)',
            caseSensitive: false)
        .firstMatch(name);
    return m?.group(1)?.toLowerCase() ?? '';
  }

  Future<List<MediaEntry>> _loadVersions() async {
    final uri = Uri.parse(widget.mediaUrl);
    final segs = List<String>.from(uri.pathSegments)..removeLast();
    final parent = uri.replace(pathSegments: [...segs, '']).toString();
    final items = await ServerParser.fetchDirectory(parent);
    return items.where((e) => e.isVideo).toList();
  }

  void _switchVersion(MediaEntry e) {
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => PlayerScreen(title: e.name, mediaUrl: e.url),
    ));
  }

  @override
  void initState() {
    super.initState();
    AuthService.isVideoPlaying = true;
    // Cap buffer to 16 MB for low RAM usage on mobile devices.
    _player = Player(
      configuration: const PlayerConfiguration(
        bufferSize: 16 * 1024 * 1024,
      ),
    );
    _controller = VideoController(_player);
    _player.open(Media(widget.mediaUrl));
  }

  @override
  void dispose() {
    AuthService.isVideoPlaying = false;
    _unlockHideTimer?.cancel();
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _player.dispose();
    super.dispose();
  }

  void _toggleFullscreen() {
    setState(() => _isFullscreen = !_isFullscreen);
    if (_isFullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    }
  }

  void _toggleLock(bool lock) {
    _unlockHideTimer?.cancel();
    if (lock) {
      final isLandscape =
          MediaQuery.of(context).orientation == Orientation.landscape;
      SystemChrome.setPreferredOrientations(
        isLandscape
            ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
            : [DeviceOrientation.portraitUp],
      );
    } else {
      if (_isFullscreen) {
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
      } else {
        SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      }
    }
    setState(() {
      _isLocked = lock;
      _showUnlockButton = lock;
    });
    if (lock) {
      _scheduleHideUnlockButton();
    }
  }

  void _scheduleHideUnlockButton() {
    _unlockHideTimer?.cancel();
    _unlockHideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _isLocked) {
        setState(() => _showUnlockButton = false);
      }
    });
  }

  void _handleBackAttempt() {
    if (_isLocked) {
      setState(() => _showUnlockButton = true);
      _scheduleHideUnlockButton();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Screen is locked. Tap the lock icon to unlock.'),
            duration: Duration(milliseconds: 1200),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    final now = DateTime.now();
    if (_lastBackPress == null ||
        now.difference(_lastBackPress!) > const Duration(seconds: 2)) {
      _lastBackPress = now;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Press back again to exit player'),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    Navigator.of(context).pop();
  }

  Future<void> _downloadCurrentVideo() async {
    if (!widget.mediaUrl.startsWith('http://') &&
        !widget.mediaUrl.startsWith('https://')) {
      return;
    }
    final result = await DownloadManager.instance.startDownload(
      MediaEntry(
        name: widget.title,
        url: widget.mediaUrl,
        type: MediaEntryType.video,
      ),
    );
    if (!mounted) return;
    final message = switch (result) {
      DownloadStartResult.started =>
        'Download started — check the Downloads section for progress.',
      DownloadStartResult.alreadyDownloading =>
        'This video is already downloading. Check the Downloads section.',
      DownloadStartResult.alreadyDownloaded =>
        'This video is already downloaded and ready for offline playback.',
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

  void _cycleFitMode() {
    setState(() {
      _fitIndex = (_fitIndex + 1) % _fitModes.length;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Screen: ${_fitModes[_fitIndex].$2}'),
          duration: const Duration(milliseconds: 900),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _showSpeedSheet() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Playback Speed',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            ..._speeds.map(
              (speed) => ListTile(
                title: Text('${speed}x'),
                trailing: _currentSpeed == speed
                    ? const Icon(Icons.check, color: Colors.redAccent)
                    : null,
                onTap: () {
                  setState(() => _currentSpeed = speed);
                  _player.setRate(speed);
                  Navigator.pop(ctx);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showQualityAndTracksSheet() {
    final tracks = _player.state.tracks;
    final videoTracks = tracks.video
        .where((t) => t.id != 'auto' && t.id != 'no')
        .toList();
    final audioTracks = tracks.audio
        .where((t) => t.id != 'auto' && t.id != 'no')
        .toList();
    final subtitleTracks = tracks.subtitle
        .where((t) => t.id != 'auto' && t.id != 'no')
        .toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.5,
          maxChildSize: 0.85,
          builder: (_, scrollController) => ListView(
            controller: scrollController,
            children: [
              const ListTile(
                title: Text(
                  'Video Quality / Resolution',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              ListTile(
                title: const Text('Auto'),
                trailing: _player.state.track.video.id == 'auto'
                    ? const Icon(Icons.check, color: Colors.redAccent)
                    : null,
                onTap: () {
                  _player.setVideoTrack(VideoTrack.auto());
                  Navigator.pop(ctx);
                },
              ),
              FutureBuilder<List<MediaEntry>>(
                future: _loadVersions(),
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const ListTile(
                      title: Text('Searching other qualities...',
                          style: TextStyle(color: Colors.grey, fontSize: 13)),
                    );
                  }
                  final list = snap.data ?? [];
                  if (list.length < 2) {
                    return const ListTile(
                      title: Text(
                        'No other quality found in this folder',
                        style: TextStyle(color: Colors.grey, fontSize: 13),
                      ),
                    );
                  }
                  return Column(
                    children: list.map((e) {
                      final q = _qualityOf(e.name);
                      final current = e.url == widget.mediaUrl;
                      return ListTile(
                        title: Text(q.isEmpty ? e.name : '$q  •  ${e.size ?? ''}'),
                        subtitle: Text(e.name,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: current
                            ? const Icon(Icons.check, color: Colors.redAccent)
                            : null,
                        onTap: current
                            ? null
                            : () {
                                Navigator.pop(ctx);
                                _switchVersion(e);
                              },
                      );
                    }).toList(),
                  );
                },
              ),
              if (videoTracks.isNotEmpty)
                ...videoTracks.map((t) {
                  final label = (t.w != null && t.h != null)
                      ? '${t.h}p (${t.w}x${t.h})'
                      : (t.title ?? 'Track ${t.id}');
                  return ListTile(
                    title: Text(label),
                    trailing: _player.state.track.video.id == t.id
                        ? const Icon(Icons.check, color: Colors.redAccent)
                        : null,
                    onTap: () {
                      _player.setVideoTrack(t);
                      Navigator.pop(ctx);
                    },
                  );
                }),
              if (audioTracks.isNotEmpty) ...[
                const Divider(),
                const ListTile(
                  title: Text(
                    'Audio Track',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                ...audioTracks.asMap().entries.map(
                  (en) => ListTile(
                    title: Text(
                        _audioLabel(en.value, en.key, audioTracks.length)),
                    trailing: _player.state.track.audio.id == en.value.id
                        ? const Icon(Icons.check, color: Colors.redAccent)
                        : null,
                    onTap: () {
                      _player.setAudioTrack(en.value);
                      Navigator.pop(ctx);
                    },
                  ),
                ),
              ],
              if (subtitleTracks.isNotEmpty) ...[
                const Divider(),
                const ListTile(
                  title: Text(
                    'Subtitles',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                ListTile(
                  title: const Text('Off'),
                  trailing: _player.state.track.subtitle.id == 'no'
                      ? const Icon(Icons.check, color: Colors.redAccent)
                      : null,
                  onTap: () {
                    _player.setSubtitleTrack(SubtitleTrack.no());
                    Navigator.pop(ctx);
                  },
                ),
                ...subtitleTracks.map(
                  (t) => ListTile(
                    title: Text(t.title ?? t.language ?? 'Subtitle ${t.id}'),
                    trailing: _player.state.track.subtitle.id == t.id
                        ? const Icon(Icons.check, color: Colors.redAccent)
                        : null,
                    onTap: () {
                      _player.setSubtitleTrack(t);
                      Navigator.pop(ctx);
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  MaterialVideoControlsThemeData _buildControlsTheme() {
    return MaterialVideoControlsThemeData(
      volumeGesture: true,
      brightnessGesture: true,
      seekOnDoubleTap: true,
      seekBarHeight: 6,
      seekBarThumbSize: 18,
      seekBarContainerHeight: 44,
      seekBarMargin: const EdgeInsets.only(left: 16, right: 16, bottom: 52),
      bottomButtonBarMargin: const EdgeInsets.only(left: 16, right: 8, bottom: 6),
      topButtonBar: [
        IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: _handleBackAttempt,
        ),
        Expanded(
          child: Text(
            widget.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        if (widget.mediaUrl.startsWith('http://') ||
            widget.mediaUrl.startsWith('https://'))
          IconButton(
            icon: const Icon(Icons.download, color: Colors.white),
            tooltip: 'Download',
            onPressed: _downloadCurrentVideo,
          ),
        IconButton(
          icon: const Icon(Icons.lock_open, color: Colors.white),
          tooltip: 'Lock Screen',
          onPressed: () => _toggleLock(true),
        ),
        IconButton(
          icon: const Icon(Icons.aspect_ratio, color: Colors.white),
          tooltip: 'Screen Fit (${_fitModes[_fitIndex].$2})',
          onPressed: _cycleFitMode,
        ),
        IconButton(
          icon: const Icon(Icons.speed, color: Colors.white),
          tooltip: 'Speed (${_currentSpeed}x)',
          onPressed: _showSpeedSheet,
        ),
        IconButton(
          icon: const Icon(Icons.tune, color: Colors.white),
          tooltip: 'Quality & Tracks',
          onPressed: _showQualityAndTracksSheet,
        ),
      ],
      bottomButtonBar: [
        const MaterialPositionIndicator(),
        const Spacer(),
        IconButton(
          icon: Icon(
            _isFullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
            color: Colors.white,
          ),
          tooltip: _isFullscreen ? 'Exit Fullscreen' : 'Fullscreen',
          onPressed: _toggleFullscreen,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final controlsTheme = _buildControlsTheme();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBackAttempt();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            children: [
              MaterialVideoControlsTheme(
                normal: controlsTheme,
                fullscreen: controlsTheme,
                child: Video(
                  controller: _controller,
                  fit: _fitModes[_fitIndex].$1,
                  controls: _isLocked
                      ? NoVideoControls
                      : MaterialVideoControls,
                ),
              ),
              if (_isLocked)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      setState(() => _showUnlockButton = !_showUnlockButton);
                      if (_showUnlockButton) _scheduleHideUnlockButton();
                    },
                    child: _showUnlockButton
                        ? Align(
                            alignment: Alignment.topLeft,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.black54,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () => _toggleLock(false),
                                icon: const Icon(Icons.lock),
                                label: const Text('Unlock'),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
