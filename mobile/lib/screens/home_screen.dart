import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../utils.dart';

class _Phase {
  final String label;
  final bool isBreak;
  final int length;
  final int done;
  final String key;
  _Phase(this.label, this.isBreak, this.length, this.done, this.key);
}

// 4 x (25 min travail + 5 min pause), la 4e pause dure 15 min
_Phase pomodoroPhase(int e) {
  const work = 25 * 60, shortB = 5 * 60, longB = 15 * 60;
  const cycle = 4 * work + 3 * shortB + longB;
  final turn = e ~/ cycle;
  var t = e % cycle;
  for (var i = 0; i < 4; i++) {
    if (t < work) return _Phase('Travail ${i + 1}/4', false, work, t, '$turn-$i-w');
    t -= work;
    final b = i == 3 ? longB : shortB;
    if (t < b) return _Phase(i == 3 ? 'Longue pause' : 'Pause', true, b, t, '$turn-$i-b');
    t -= b;
  }
  return _Phase('Travail 1/4', false, work, 0, '${turn + 1}-0-w');
}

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
  List<dynamic> _tasks = [];
  String? _taskId;
  String _name = '';
  String? _subjectId;
  Timer? _ticker;
  DateTime _syncedAt = DateTime.now();
  int _baseElapsed = 0;
  int _display = 0;
  int _mode = 0;
  String? _phaseKey;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = await _api.activeSession();
      final st = await _api.dashboard();
      final subs = await _api.subjects();
      final tk = await _api.tasks();
      final p = await _api.profile();
      _apply(s);
      if (!mounted) return;
      setState(() {
        _stats = st;
        _subjects = subs;
        _tasks = tk.where((t) => t['isDone'] != true).toList();
        _name = (p['firstName'] ?? '').toString();
        _error = null;
        if (s != null && s['subjectId'] != null) _subjectId = s['subjectId'];
        if (s != null) _taskId = s['taskId'];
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
    _phaseKey = (s != null && s['mode'] == 1) ? pomodoroPhase(_baseElapsed).key : null;
    if (mounted) setState(() {});
  }

  void _tick() {
    if (_session != null && _session!['status'] == 0) {
      final extra = DateTime.now().difference(_syncedAt).inSeconds;
      setState(() => _display = _baseElapsed + extra);
      if (_mode == 1) {
        final p = pomodoroPhase(_display);
        if (_phaseKey != null && p.key != _phaseKey) {
          HapticFeedback.heavyImpact();
          SystemSound.play(SystemSoundType.alert);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(p.isBreak ? '☕ Pause ! Respire un peu.' : '🔥 Au travail !')));
        }
        _phaseKey = p.key;
      }
    }
  }

  Future<void> _checkBadges() async {
    try {
      final p = await _api.progress();
      final fresh = p['newlyUnlocked'] as List;
      if (fresh.isNotEmpty && mounted) {
        final txt = fresh.map((b) => '${b['icon']} ${b['name']} (+${b['rewardXp']} XP)').join('  ');
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            duration: const Duration(seconds: 5), content: Text('Nouveau badge : $txt')));
      }
    } catch (_) {}
  }

  Future<void> _run(Future<Map<String, dynamic>> Function() action, {bool finished = false}) async {
    try {
      final s = await action();
      if (finished) {
        _apply(null);
        final st = await _api.dashboard();
        if (mounted) setState(() { _stats = st; _display = 0; _taskId = null; });
        _checkBadges();
      } else {
        _apply(s);
      }
      if (mounted) setState(() => _error = null);
    } catch (e) {
      if (mounted) setState(() => _error = _api.errMsg(e, 'Action impossible (serveur ?).'));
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

  double _progress() {
    if (_session != null && _mode == 1) {
      final p = pomodoroPhase(_display);
      return p.done / p.length;
    }
    return (_display % 3600) / 3600;
  }

  @override
  Widget build(BuildContext context) {
    final running = _session != null && _session!['status'] == 0;
    final paused = _session != null && _session!['status'] == 1;
    final active = running || paused;
    final pomo = active && _mode == 1;
    final ph = pomo ? pomodoroPhase(_display) : null;
    final shown = pomo ? ph!.length - ph.done : _display;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final statusText = !active
        ? 'Prêt'
        : paused
            ? 'En pause'
            : pomo
                ? ph!.label
                : 'En étude';
    final statusColor = paused ? Colors.orangeAccent : (pomo && ph!.isBreak ? Colors.lightGreenAccent : kAccent);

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
                  Text(clock(shown), style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w800, letterSpacing: 1)),
                  const SizedBox(height: 4),
                  Text(statusText, style: TextStyle(color: statusColor, fontWeight: FontWeight.w600)),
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
                  child: Text('25 min travail / 5 min pause, longue pause après 4 cycles', style: TextStyle(fontSize: 12))),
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
            if (!active && _tasks.isNotEmpty) Padding(
              padding: const EdgeInsets.only(top: 12),
              child: DropdownButtonFormField<String?>(
                value: _taskId,
                isExpanded: true,
                decoration: const InputDecoration(
                    labelText: 'Tâche (optionnel)', prefixIcon: Icon(Icons.checklist)),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Aucune')),
                  for (final t in _tasks)
                    DropdownMenuItem<String?>(
                        value: t['id'].toString(),
                        child: Text(t['title'].toString(), overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _taskId = v),
              ),
            ),
            if (active && _taskId != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Chip(
                  avatar: const Icon(Icons.checklist, size: 18),
                  label: Text(_tasks.firstWhere((t) => t['id'].toString() == _taskId,
                      orElse: () => {'title': 'Tâche'})['title'].toString()),
                ),
              ),
            if (active && _subjectId != null)
              Chip(avatar: const Icon(Icons.menu_book, size: 18),
                  label: Text(_subjects.firstWhere((s) => s['id'] == _subjectId, orElse: () => {'name': 'Matière'})['name'])),
            const SizedBox(height: 22),
            if (!active) SizedBox(width: double.infinity,
                child: GradientButton(label: 'Démarrer', icon: Icons.play_arrow_rounded,
                    onPressed: () => _run(() => _api.start(_mode, subjectId: _subjectId, taskId: _taskId)))),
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
          Expanded(child: _StatTile(Icons.today, "Aujourd'hui", hm(_stats!['todaySeconds']))),
          const SizedBox(width: 12),
          Expanded(child: _StatTile(Icons.date_range, 'Semaine', hm(_stats!['weekSeconds']))),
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

