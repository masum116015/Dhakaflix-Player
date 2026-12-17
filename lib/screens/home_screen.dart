import 'package:flutter/material.dart';
import '../models/media_item.dart';
import '../services/server_parser.dart';
import '../services/update_service.dart';
import '../services/search_service.dart';
import '../services/theme_controller.dart';
import '../widgets/movie_card.dart';
import 'browser_screen.dart';
import 'downloads_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const String _serverUrl = '172.16.50.4';

  List<MediaEntry> _categories = [];
  bool _loading = false;
  bool _connected = false;
  String? _error;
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
      final items = (await ServerParser.fetchDirectory(_serverUrl))
          .where(_isMovieOrSeriesCategory)
          .toList();
      if (!mounted) return;
      setState(() {
        _categories = items;
        _connected = true;
        _loading = false;
      });
      SearchService.instance.ensureIndex(_serverUrl, items);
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
              ListTile(
                leading: const Icon(Icons.manage_search),
                title: const Text('Rebuild search index'),
                onTap: () {
                  Navigator.pop(context);
                  SearchService.instance.rebuild(_serverUrl, _categories);
                },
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
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search movies & content...',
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
          Expanded(
            child: _query.trim().isEmpty ? _buildBody() : _buildResults(),
          ),
        ],
      ),
    );
  }

  Widget _buildResults() {
    return AnimatedBuilder(
      animation: SearchService.instance,
      builder: (context, _) {
        final s = SearchService.instance;
        final results = s.search(_query);
        return Column(
          children: [
            if (s.building)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Indexing server... ${s.index.length} found',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: results.isEmpty
                  ? Center(
                      child: Text(
                        s.building
                            ? 'Searching...'
                            : 'No matching content found.',
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        childAspectRatio: 0.55,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                      ),
                      itemCount: results.length,
                      itemBuilder: (_, i) => MovieCard(
                        entry: results[i],
                        onTap: () => openMovieCard(context, results[i]),
                      ),
                    ),
            ),
          ],
        );
      },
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
    if (_categories.isEmpty) {
      return const Center(
        child: Text('Please Try Sam Online Network'),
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
      itemCount: _categories.length,
      itemBuilder: (context, index) {
        final item = _categories[index];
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
