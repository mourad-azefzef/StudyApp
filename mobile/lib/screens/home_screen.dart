import 'dart:async';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'login_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _api = ApiService.instance;
  Map<String, dynamic>? _session;
  Map<String, dynamic>? _stats;
  Timer? _ticker;
  DateTime _syncedAt = DateTime.now();
  int _baseElapsed = 0;
  int _display = 0;
  int _mode = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() { _ticker?.cancel(); super.dispose(); }

  Future<void> _load() async {
    try {
      final s = await _api.activeSession();
      final st = await _api.dashboard();
      _apply(s);
      if (mounted) setState(() { _stats = st; _error = null; });
    } catch (_) {
      if (mounted) setState(() => _error = 'Serveur injoignable.');
    }
  }

  void _apply(Map<String, dynamic>? s) {
    _session = s;
    _baseElapsed = (s?['elapsedSeconds'] ?? 0) as int;
    _syncedAt = DateTime.now();
    _display = _baseElapsed;
    if (mounted) setState(() {});
  }

  void _tick() {
    if (_session != null && _session!['status'] == 0) {
      final extra = DateTime.now().difference(_syncedAt).inSeconds;
      setState(() => _display = _baseElapsed + extra);
    }
  }

  Future<void> _run(Future<Map<String, dynamic>> Function() action, {bool finished = false}) async {
    try {
      final s = await action();
      if (finished) {
        _apply(null);
        final st = await _api.dashboard();
        if (mounted) setState(() { _stats = st; _display = 0; });
      } else {
        _apply(s);
      }
      if (mounted) setState(() => _error = null);
    } catch (_) {
      if (mounted) setState(() => _error = 'Action impossible (serveur ?).');
    }
  }

  String _fmt(int sec) {
    final h = sec ~/ 3600, m = (sec % 3600) ~/ 60, s = sec % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final running = _session != null && _session!['status'] == 0;
    final paused = _session != null && _session!['status'] == 1;
    final active = running || paused;

    return Scaffold(
      appBar: AppBar(title: const Text('StudyApp'), actions: [
        IconButton(icon: const Icon(Icons.logout), onPressed: () async {
          await _api.logout();
          if (!mounted) return;
          Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const LoginScreen()));
        }),
      ]),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(24), children: [
          if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
          Center(child: Text(_fmt(_display),
              style: const TextStyle(fontSize: 56, fontWeight: FontWeight.bold))),
          const SizedBox(height: 8),
          Center(child: Text(!active ? 'Prêt' : running ? 'En étude' : 'En pause')),
          const SizedBox(height: 16),
          if (!active) SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Focus')),
              ButtonSegment(value: 1, label: Text('Pomodoro')),
              ButtonSegment(value: 2, label: Text('Chrono')),
            ],
            selected: {_mode},
            onSelectionChanged: (v) => setState(() => _mode = v.first),
          ),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (!active) FilledButton.icon(
              icon: const Icon(Icons.play_arrow), label: const Text('Démarrer'),
              onPressed: () => _run(() => _api.start(_mode))),
            if (running) FilledButton.icon(
              icon: const Icon(Icons.pause), label: const Text('Pause'),
              onPressed: () => _run(_api.pause)),
            if (paused) FilledButton.icon(
              icon: const Icon(Icons.play_arrow), label: const Text('Reprendre'),
              onPressed: () => _run(_api.resume)),
            const SizedBox(width: 12),
            if (active) OutlinedButton.icon(
              icon: const Icon(Icons.stop), label: const Text('Terminer'),
              onPressed: () => _run(_api.stop, finished: true)),
          ]),
          const SizedBox(height: 32),
          if (_stats != null) Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Statistiques', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 8),
              Text("Aujourd'hui : ${_fmt(_stats!['todaySeconds'])}"),
              Text('Cette semaine : ${_fmt(_stats!['weekSeconds'])}'),
              Text('Total : ${_fmt(_stats!['totalSeconds'])}'),
              Text('Séances : ${_stats!['sessionCount']}'),
              Text('Série : ${_stats!['currentStreakDays']} jour(s)'),
            ]),
          )),
        ]),
      ),
    );
  }
}
