import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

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

  @override
  void initState() {
    super.initState();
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
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _player.dispose();
    super.dispose();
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
              if (videoTracks.isEmpty)
                const ListTile(
                  title: Text(
                    'Single resolution file (original quality)',
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                )
              else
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
                ...audioTracks.map(
                  (t) => ListTile(
                    title: Text(t.title ?? t.language ?? 'Audio ${t.id}'),
                    trailing: _player.state.track.audio.id == t.id
                        ? const Icon(Icons.check, color: Colors.redAccent)
                        : null,
                    onTap: () {
                      _player.setAudioTrack(t);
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
      topButtonBar: [
        IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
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
      bottomButtonBar: const [
        MaterialPositionIndicator(),
        Spacer(),
        MaterialFullscreenButton(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final controlsTheme = _buildControlsTheme();
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: MaterialVideoControlsTheme(
          normal: controlsTheme,
          fullscreen: controlsTheme,
          child: Video(
            controller: _controller,
            fit: _fitModes[_fitIndex].$1,
          ),
        ),
      ),
    );
  }
}
