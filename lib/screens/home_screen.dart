import 'package:flutter/material.dart';
import '../models/media_item.dart';
import '../services/auth_service.dart';
import '../services/remote_config_service.dart';
import '../services/server_parser.dart';
import '../services/theme_controller.dart';
import '../services/update_service.dart';
import 'browser_screen.dart';
import 'downloads_screen.dart';

class HomeScreen extends StatefulWidget {
  final String? userEmail;
  final String? expireDate;
  final VoidCallback? onSignedOut;

  const HomeScreen({
    super.key,
    this.userEmail,
    this.expireDate,
    this.onSignedOut,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<MediaEntry> _categories = [];
  bool _loading = false;
  bool _connected = false;
  String? _error;
  String _notice = '';
  String _query = '';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _connectServer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      UpdateService.checkAndPrompt(context);
    });
  }

  static bool _isMovieOrSeriesCategory(MediaEntry item) {
    final text = '${item.name} ${item.url}'.toLowerCase();
    const blocked = [
      'game',
      'software',
      'other ftp',
      'dhaka-flix-8',
      'app',
      'driver',
      'os ',
      'windows',
      'iso',
      'crack',
      'ebook',
      'pdf',
    ];
    for (final word in blocked) {
      if (text.contains(word)) return false;
    }
    return true;
  }

  Future<void> _connectServer() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final access = await RemoteConfigService.checkAccess();
      if (!mounted) return;

      _notice = access.config.notice;

      if (!access.allowed) {
        setState(() {
          _connected = false;
          _categories = [];
          _error = access.blockReason ?? 'Please Try Sam Online Network';
          _loading = false;
        });
        return;
      }

      // Single lightweight request to the portal page — zero background crawling.
      final items = (await ServerParser.fetchDirectory(access.config.serverIp))
          .where(_isMovieOrSeriesCategory)
          .toList();
      if (!mounted) return;
      setState(() {
        _categories = items;
        _connected = true;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _connected = false;
        _error = 'Please Try Sam Online Network';
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<MediaEntry> get _filteredCategories {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _categories;
    return _categories
        .where((c) => c.name.toLowerCase().contains(q))
        .toList();
  }

  Widget _buildConnectionBanner() {
    final isOk = _connected;
    final color = isOk ? Colors.green : Colors.redAccent;
    final text = isOk
        ? 'Thanks for connecting with Sam online'
        : 'Please Try Sam Online Network';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('DhakaFlix Player'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload',
            onPressed: _loading ? null : _connectServer,
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Icon(
                    Icons.play_circle_filled,
                    size: 32,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DhakaFlix Player',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Lightweight Media Streamer',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildConnectionBanner(),
              const SizedBox(height: 12),
              const Divider(),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text(
                  'THEME',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey,
                  ),
                ),
              ),
              AnimatedBuilder(
                animation: ThemeController.instance,
                builder: (_, __) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode_outlined),
                        label: Text('Day'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode_outlined),
                        label: Text('Night'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.phone_android),
                        label: Text('Auto'),
                      ),
                    ],
                    selected: {ThemeController.instance.mode},
                    onSelectionChanged: (s) =>
                        ThemeController.instance.setMode(s.first),
                  ),
                ),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.download_for_offline_outlined),
                title: const Text('Downloads'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const DownloadsScreen()),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.system_update_outlined),
                title: const Text('Check for Updates'),
                onTap: () {
                  Navigator.pop(context);
                  UpdateService.checkAndPrompt(
                    context,
                    showNoUpdateMessage: true,
                  );
                },
              ),
              const Divider(),
              if (widget.userEmail != null)
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(
                    widget.userEmail!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: widget.expireDate != null
                      ? Text('Valid until: ${widget.expireDate}')
                      : null,
                ),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.redAccent),
                title: const Text(
                  'Logout',
                  style: TextStyle(color: Colors.redAccent),
                ),
                onTap: () async {
                  Navigator.pop(context);
                  await AuthService.signOut();
                  widget.onSignedOut?.call();
                },
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          if (_notice.isNotEmpty && _connected)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _notice,
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Filter categories...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      ),
                isDense: true,
              ),
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off, size: 48, color: Colors.redAccent),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _connectServer,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final list = _filteredCategories;
    if (list.isEmpty) {
      return Center(
        child: Text(
          _query.isEmpty
              ? 'Please Try Sam Online Network'
              : 'No matching category found.',
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 2.2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: list.length,
      itemBuilder: (context, index) {
        final item = list[index];
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => BrowserScreen(
                  title: item.name,
                  url: item.url,
                ),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.movie_filter_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
