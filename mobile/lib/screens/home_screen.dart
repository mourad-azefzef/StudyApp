import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _api = ApiService.instance;
  Map<String, dynamic>? _session;
  Map<String, dynamic>? _stats;
  List<dynamic> _subjects = [];
  String _name = '';
  String? _subjectId;
  Timer? _ticker;
  DateTime _syncedAt = DateTime.now();
  int _baseElapsed = 0;
  int _display = 0;
  int _mode = 0;
  bool _notified = false;
  String? _error;

  static const int pomodoroSeconds = 25 * 60;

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
      final subs = await _api.subjects();
      final p = await _api.profile();
      _apply(s);
      if (!mounted) return;
      setState(() {
        _stats = st;
        _subjects = subs;
        _name = (p['firstName'] ?? '').toString();
        _error = null;
        if (s != null && s['subjectId'] != null) _subjectId = s['subjectId'];
        if (s != null) _mode = s['mode'] as int;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Serveur injoignable. Tire pour réessayer.');
    }
  }

  void _apply(Map<String, dynamic>? s) {
    _session = s;
    _baseElapsed = (s?['elapsedSeconds'] ?? 0) as int;
    _syncedAt = DateTime.now();
    _display = _baseElapsed;
    if (s == null) _notified = false;
    if (mounted) setState(() {});
  }

  void _tick() {
    if (_session != null && _session!['status'] == 0) {
      final extra = DateTime.now().difference(_syncedAt).inSeconds;
      setState(() => _display = _baseElapsed + extra);
      final target = _session!['targetSeconds'];
      if (_mode == 1 && target != null && _display >= target && !_notified) {
        _notified = true;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Pomodoro terminé ! Prends 5 minutes de pause.')));
      }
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

  Future<void> _addSubject() async {
    final c = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nouvelle matière'),
        content: TextField(controller: c, autofocus: true, decoration: const InputDecoration(hintText: 'Ex : Mathématiques')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Ajouter')),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    try {
      final s = await _api.addSubject(name);
      final subs = await _api.subjects();
      if (mounted) setState(() { _subjects = subs; _subjectId = s['id']; });
    } catch (_) {
      if (mounted) setState(() => _error = 'Matière impossible (existe déjà ?).');
    }
  }

  String _fmt(int sec) {
    final h = sec ~/ 3600, m = (sec % 3600) ~/ 60, s = sec % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String _short(int sec) {
    final h = sec ~/ 3600, m = (sec % 3600) ~/ 60;
    return h > 0 ? '${h}h ${m.toString().padLeft(2, '0')}' : '$m min';
  }

  double _progress() {
    final target = _session?['targetSeconds'];
    if (target != null && target > 0) return _display / target;
    return (_display % 3600) / 3600;
  }

  @override
  Widget build(BuildContext context) {
    final running = _session != null && _session!['status'] == 0;
    final paused = _session != null && _session!['status'] == 1;
    final active = running || paused;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
        Text(_name.isEmpty ? 'Bonjour 👋' : 'Bonjour $_name 👋',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(active ? (running ? 'Concentre-toi, tu y es presque.' : 'Séance en pause.') : 'Prêt à étudier ?',
            style: TextStyle(color: dark ? Colors.white60 : Colors.black54)),
        if (_error != null)
          Padding(padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: const TextStyle(color: Colors.redAccent))),
        const SizedBox(height: 20),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          child: Column(children: [
            SizedBox(
              width: 260, height: 260,
              child: Stack(alignment: Alignment.center, children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(end: _progress().clamp(0.0, 1.0)),
                  duration: const Duration(milliseconds: 600),
                  builder: (_, v, __) => CustomPaint(
                    size: const Size(260, 260),
                    painter: _RingPainter(v, dark ? const Color(0x336C5CE7) : const Color(0x226C5CE7)),
                  ),
                ),
                Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_fmt(_display), style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w800, letterSpacing: 1)),
                  const SizedBox(height: 4),
                  Text(!active ? 'Prêt' : running ? 'En étude' : 'En pause',
                      style: TextStyle(color: running ? kAccent : Colors.orangeAccent, fontWeight: FontWeight.w600)),
                ]),
              ]),
            ),
            const SizedBox(height: 20),
            if (!active) SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 0, label: Text('Focus')),
                ButtonSegment(value: 1, label: Text('Pomodoro')),
                ButtonSegment(value: 2, label: Text('Chrono')),
              ],
              selected: {_mode},
              onSelectionChanged: (v) => setState(() => _mode = v.first),
            ),
            if (!active && _mode == 1)
              const Padding(padding: EdgeInsets.only(top: 8),
                  child: Text('25 min de travail, puis 5 min de pause', style: TextStyle(fontSize: 12))),
            const SizedBox(height: 18),
            if (!active) Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
              for (final s in _subjects)
                ChoiceChip(
                  label: Text(s['name']),
                  selected: _subjectId == s['id'],
                  onSelected: (_) => setState(() => _subjectId = _subjectId == s['id'] ? null : s['id']),
                ),
              ActionChip(avatar: const Icon(Icons.add, size: 18), label: const Text('Matière'), onPressed: _addSubject),
            ]),
            if (active && _subjectId != null)
              Chip(avatar: const Icon(Icons.menu_book, size: 18),
                  label: Text(_subjects.firstWhere((s) => s['id'] == _subjectId, orElse: () => {'name': 'Matière'})['name'])),
            const SizedBox(height: 22),
            if (!active) SizedBox(width: double.infinity,
                child: GradientButton(label: 'Démarrer', icon: Icons.play_arrow_rounded,
                    onPressed: () => _run(() => _api.start(_mode,
                        subjectId: _subjectId, targetSeconds: _mode == 1 ? pomodoroSeconds : null)))),
            if (running) SizedBox(width: double.infinity,
                child: GradientButton(label: 'Pause', icon: Icons.pause_rounded, onPressed: () => _run(_api.pause))),
            if (paused) SizedBox(width: double.infinity,
                child: GradientButton(label: 'Reprendre', icon: Icons.play_arrow_rounded, onPressed: () => _run(_api.resume))),
            if (active) Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SizedBox(width: double.infinity, child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
                icon: const Icon(Icons.stop_rounded), label: const Text('Terminer la séance'),
                onPressed: () => _run(_api.stop, finished: true))),
            ),
          ]),
        ),
        const SizedBox(height: 20),
        if (_stats != null) Row(children: [
          Expanded(child: _StatTile(Icons.today, "Aujourd'hui", _short(_stats!['todaySeconds']))),
          const SizedBox(width: 12),
          Expanded(child: _StatTile(Icons.date_range, 'Semaine', _short(_stats!['weekSeconds']))),
          const SizedBox(width: 12),
          Expanded(child: _StatTile(Icons.local_fire_department, 'Série', '${_stats!['currentStreakDays']} j')),
        ]),
      ]),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _StatTile(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      child: Column(children: [
        Icon(icon, color: kPrimary),
        const SizedBox(height: 8),
        Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 12)),
      ]),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color track;
  _RingPainter(this.progress, this.track);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 14;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawCircle(center, radius, base);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: 3 * math.pi / 2,
        colors: [kPrimary, kAccent, kPrimary],
      ).createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * progress, false, arc);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.progress != progress || old.track != track;
}


