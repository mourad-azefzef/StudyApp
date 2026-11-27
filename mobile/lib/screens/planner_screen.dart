import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import '../services/api_service.dart';

class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key});
  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  final _api = ApiService.instance;
  List<Map<String, dynamic>> _tasks = [];
  List<Map<String, dynamic>> _subjects = [];
  bool _loading = true;
  String? _error;
  DateTime _focused = DateTime.now();
  DateTime _selected = DateTime.now();

  static const _prioLabels = ['Basse', 'Moyenne', 'Haute'];
  static const _prioColors = [Colors.green, Colors.orange, Colors.red];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final t = await _api.tasks();
      final s = await _api.subjects();
      if (!mounted) return;
      setState(() {
        _tasks = t.map((e) => Map<String, dynamic>.from(e)).toList();
        _subjects = s.map((e) => Map<String, dynamic>.from(e)).toList();
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _api.errMsg(e, 'Impossible de charger les tâches.');
      });
    }
  }

  DateTime? _due(Map<String, dynamic> t) {
    final v = t['dueAt'];
    if (v == null) return null;
    final s = v.toString();
    final hasZone = s.endsWith('Z') || s.contains('+');
    return DateTime.parse(hasZone ? s : '${s}Z').toLocal();
  }

  int _prio(dynamic v) {
    if (v is int) return v;
    return {'Low': 0, 'Medium': 1, 'High': 2}[v.toString()] ?? 1;
  }

  String _fmt(DateTime d) {
    String p(int n) => n.toString().padLeft(2, '0');
    return '${p(d.day)}/${p(d.month)} ${p(d.hour)}:${p(d.minute)}';
  }

  String? _subjectName(dynamic id) {
    if (id == null) return null;
    for (final s in _subjects) {
      if (s['id'].toString() == id.toString()) return s['name'].toString();
    }
    return null;
  }

  List<Map<String, dynamic>> _onDay(DateTime d) => _tasks.where((t) {
        final due = _due(t);
        return due != null && isSameDay(due, d);
      }).toList();

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _complete(Map<String, dynamic> t) async {
    try {
      await _api.completeTask(t['id'].toString());
      await _load();
    } catch (e) {
      _snack(_api.errMsg(e));
    }
  }

  Future<void> _delete(Map<String, dynamic> t) async {
    try {
      await _api.deleteTask(t['id'].toString());
      await _load();
    } catch (e) {
      _snack(_api.errMsg(e));
    }
  }

  Future<void> _edit([Map<String, dynamic>? task]) async {
    final title = TextEditingController(text: task?['title']?.toString() ?? '');
    final minutes = TextEditingController(text: '${task?['estimatedMinutes'] ?? 30}');
    String? subjectId = task?['subjectId']?.toString();
    int prio = task == null ? 1 : _prio(task['priority']);
    DateTime? due = task == null
        ? DateTime(_selected.year, _selected.month, _selected.day, 18, 0)
        : _due(task);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(task == null ? 'Nouvelle tâche' : 'Modifier la tâche'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: title, decoration: const InputDecoration(labelText: 'Titre')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String?>(
                value: subjectId,
                decoration: const InputDecoration(labelText: 'Matière'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Aucune')),
                  ..._subjects.map((s) => DropdownMenuItem<String?>(
                      value: s['id'].toString(), child: Text(s['name'].toString()))),
                ],
                onChanged: (v) => setS(() => subjectId = v),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.event),
                label: Text(due == null ? 'Date et heure' : _fmt(due!)),
                onPressed: () async {
                  final base = due ?? DateTime.now();
                  final d = await showDatePicker(
                      context: ctx,
                      initialDate: base,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100));
                  if (d == null) return;
                  final t = await showTimePicker(
                      context: ctx, initialTime: TimeOfDay.fromDateTime(base));
                  setS(() => due = DateTime(
                      d.year, d.month, d.day, t?.hour ?? base.hour, t?.minute ?? base.minute));
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: minutes,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Durée estimée (minutes)'),
              ),
              const SizedBox(height: 12),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Basse')),
                  ButtonSegment(value: 1, label: Text('Moyenne')),
                  ButtonSegment(value: 2, label: Text('Haute')),
                ],
                selected: {prio},
                onSelectionChanged: (s) => setS(() => prio = s.first),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Enregistrer')),
          ],
        ),
      ),
    );

    if (ok != true) return;
    if (title.text.trim().isEmpty) {
      _snack('Le titre est obligatoire.');
      return;
    }
    final body = {
      'title': title.text.trim(),
      'subjectId': subjectId,
      'dueAt': due?.toUtc().toIso8601String(),
      'estimatedMinutes': (int.tryParse(minutes.text) ?? 30).clamp(1, 1440),
      'priority': prio,
    };
    try {
      if (task == null) {
        await _api.addTask(body);
      } else {
        await _api.updateTask(task['id'].toString(), body);
      }
      await _load();
    } catch (e) {
      _snack(_api.errMsg(e, 'Enregistrement impossible.'));
    }
  }

  Widget _head(String text, {Color? color}) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(text,
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color)),
      );

  Widget _tile(Map<String, dynamic> t) {
    final done = t['isDone'] == true;
    final over = t['isOverdue'] == true;
    final due = _due(t);
    final p = _prio(t['priority']).clamp(0, 2);
    final sub = _subjectName(t['subjectId']);
    final info = [
      if (due != null) _fmt(due),
      if (sub != null) sub,
      '${t['estimatedMinutes']} min',
    ].join(' • ');
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: ListTile(
        leading: Checkbox(value: done, onChanged: done ? null : (_) => _complete(t)),
        title: Text(t['title'].toString(),
            style: TextStyle(decoration: done ? TextDecoration.lineThrough : null)),
        subtitle: Text(info, style: TextStyle(color: over ? Colors.red : null)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Tooltip(message: _prioLabels[p], child: Icon(Icons.flag, color: _prioColors[p], size: 20)),
          PopupMenuButton<String>(
            onSelected: (v) => v == 'edit' ? _edit(t) : _delete(t),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Modifier')),
              PopupMenuItem(value: 'del', child: Text('Supprimer')),
            ],
          ),
        ]),
        onTap: done ? null : () => _edit(t),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final overdue = _tasks.where((t) => t['isOverdue'] == true).toList();
    final day = _onDay(_selected);
    final dayIds = day.map((t) => t['id']).toSet();
    final others = _tasks
        .where((t) =>
            t['isDone'] != true && t['isOverdue'] != true && !dayIds.contains(t['id']))
        .toList();

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Tâche'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.only(bottom: 90),
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(_error!, style: const TextStyle(color: Colors.red)),
                    ),
                  TableCalendar<Map<String, dynamic>>(
                    firstDay: DateTime(2020),
                    lastDay: DateTime(2100),
                    focusedDay: _focused,
                    startingDayOfWeek: StartingDayOfWeek.monday,
                    headerStyle: const HeaderStyle(formatButtonVisible: false, titleCentered: true),
                    selectedDayPredicate: (d) => isSameDay(d, _selected),
                    eventLoader: _onDay,
                    onDaySelected: (s, f) => setState(() {
                      _selected = s;
                      _focused = f;
                    }),
                    onPageChanged: (f) => _focused = f,
                  ),
                  if (overdue.isNotEmpty) ...[
                    _head('En retard (${overdue.length})', color: Colors.red),
                    ...overdue.map(_tile),
                  ],
                  _head('Le ${_selected.day.toString().padLeft(2, '0')}/${_selected.month.toString().padLeft(2, '0')}'),
                  if (day.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text('Aucune tâche ce jour-là.'),
                    ),
                  ...day.map(_tile),
                  if (others.isNotEmpty) ...[
                    _head('À venir / sans date'),
                    ...others.map(_tile),
                  ],
                ],
              ),
            ),
    );
  }
}
