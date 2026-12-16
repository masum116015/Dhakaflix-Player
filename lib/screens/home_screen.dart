import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/media_item.dart';
import '../services/server_parser.dart';
import '../services/update_service.dart';
import 'browser_screen.dart';
import 'downloads_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _ipController =
      TextEditingController(text: '172.16.50.4');
  List<MediaEntry> _categories = [];
  bool _loading = false;
  String? _error;
  String _currentServer = '172.16.50.4';

  @override
  void initState() {
    super.initState();
    _loadSavedServer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      UpdateService.checkAndPrompt(context);
    });
  }

  Future<void> _loadSavedServer() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('last_server_ip');
    if (saved != null && saved.isNotEmpty) {
      _ipController.text = saved;
      _currentServer = saved;
    }
    _connectServer();
  }

  Future<void> _connectServer({bool closeDrawer = false}) async {
    final raw = _ipController.text.trim();
    if (raw.isEmpty) return;

    if (closeDrawer && mounted) {
      Navigator.of(context).pop();
    }

    setState(() {
      _loading = true;
      _error = null;
      _currentServer = raw;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_server_ip', raw);

      final items = await ServerParser.fetchDirectory(raw);
      if (!mounted) return;
      setState(() {
        _categories = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error =
            'Could not connect to $raw.\nMake sure you are on the same Wi-Fi/ISP network.\n\nDetails: $e';
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _ipController.dispose();
    super.dispose();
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
            onPressed: _loading ? null : () => _connectServer(),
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
              const SizedBox(height: 20),
              const Text(
                'SERVER SETTINGS',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _ipController,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: 'FTP / HTTP Server IP',
                  hintText: '172.16.50.4',
                  prefixIcon: const Icon(Icons.dns_outlined),
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onSubmitted: (_) => _connectServer(closeDrawer: true),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _loading
                    ? null
                    : () => _connectServer(closeDrawer: true),
                icon: const Icon(Icons.bolt),
                label: const Text('Load Server'),
              ),
              const SizedBox(height: 16),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.download_for_offline_outlined),
                title: const Text('Downloads'),
                subtitle: const Text('Offline movies & progress'),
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
                subtitle: const Text('Update app from GitHub'),
                onTap: () {
                  Navigator.pop(context);
                  UpdateService.checkAndPrompt(
                    context,
                    showNoUpdateMessage: true,
                  );
                },
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  'Active Server: $_currentServer',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
            ],
          ),
        ),
      ),
      body: _buildBody(),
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
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => _connectServer(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (_categories.isEmpty) {
      return const Center(
        child: Text('Open the menu (☰) to enter a server IP and tap Load.'),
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
