import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/media_item.dart';
import '../widgets/movie_card.dart';
import 'server_parser.dart';

/// Builds a light movie-folder index (category -> year -> movie folders)
/// once, caches it for 24h, and does fuzzy keyword matching locally.
class SearchService extends ChangeNotifier {
  static final SearchService instance = SearchService._();
  SearchService._();

  final List<MediaEntry> index = [];
  bool building = false;
  int pending = 0;
  String _builtFor = '';

  Future<void> ensureIndex(String server, List<MediaEntry> categories) async {
    if (building || (_builtFor == server && index.isNotEmpty)) return;
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString('search_index_$server');
    final ts = prefs.getInt('search_index_ts_$server') ?? 0;
    if (cached != null &&
        DateTime.now().millisecondsSinceEpoch - ts < 86400000) {
      index
        ..clear()
        ..addAll((jsonDecode(cached) as List).map((e) => MediaEntry(
            name: e[0] as String,
            url: e[1] as String,
            type: MediaEntryType.folder)));
      _builtFor = server;
      notifyListeners();
      return;
    }
    await rebuild(server, categories);
  }

  Future<void> rebuild(String server, List<MediaEntry> categories) async {
    if (building) return;
    building = true;
    index.clear();
    notifyListeners();

    final queue = <(String, int)>[
      for (final c in categories.where((c) => c.isFolder)) (c.url, 0)
    ];
    pending = queue.length;
    final seen = <String>{};

    Future<void> worker() async {
      while (queue.isNotEmpty) {
        final (url, depth) = queue.removeLast();
        try {
          final items = await ServerParser.fetchDirectory(url);
          for (final e in items.where((e) => e.isFolder)) {
            if (!seen.add(e.url)) continue;
            if (looksLikeMovieFolder(e.name)) {
              index.add(e);
            } else if (depth < 2) {
              queue.add((e.url, depth + 1));
              pending++;
            }
          }
        } catch (_) {}
        pending--;
        notifyListeners();
      }
    }

    await Future.wait(List.generate(6, (_) => worker()));

    building = false;
    _builtFor = server;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('search_index_$server',
        jsonEncode(index.map((e) => [e.name, e.url]).toList()));
    await prefs.setInt(
        'search_index_ts_$server', DateTime.now().millisecondsSinceEpoch);
    notifyListeners();
  }

  List<String> _tokens(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9\u0900-\u097F]+'), ' ')
      .split(' ')
      .where((t) => t.isNotEmpty)
      .toList();

  int _lev(String a, String b) {
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final c = a[i - 1] == b[j - 1] ? 0 : 1;
        cur[j] = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + c]
            .reduce((x, y) => x < y ? x : y);
      }
      prev = cur;
    }
    return prev[b.length];
  }

  double _score(List<String> q, String title) {
    final tTokens = _tokens(title);
    final joined = tTokens.join(' ');
    var total = 0.0;
    for (final t in q) {
      if (joined.contains(t)) {
        total += 1;
        continue;
      }
      final maxD = t.length >= 6 ? 2 : (t.length >= 4 ? 1 : 0);
      if (maxD == 0) continue;
      for (final w in tTokens) {
        if ((w.length - t.length).abs() <= maxD && _lev(t, w) <= maxD) {
          total += 0.6;
          break;
        }
      }
    }
    return total / q.length;
  }

  /// Exact matches first, similar titles after.
  List<MediaEntry> search(String query) {
    final q = _tokens(query);
    if (q.isEmpty) return [];
    final scored = <(double, MediaEntry)>[];
    for (final e in index) {
      final s = _score(q, e.name);
      if (s >= 0.4) scored.add((s, e));
    }
    scored.sort((a, b) => b.$1.compareTo(a.$1));
    return scored.take(120).map((e) => e.$2).toList();
  }
}
