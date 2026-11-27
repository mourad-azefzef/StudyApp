import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../utils.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _api = ApiService.instance;
  List<dynamic>? _items;
  Map<String, dynamic>? _stats;
  Map<String, String> _names = {};
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final h = await _api.history();
      final subs = await _api.subjects();
      final st = await _api.dashboard();
      if (!mounted) return;
      setState(() {
        _items = h;
        _stats = st;
        _names = {for (final s in subs) s['id'] as String: s['name'] as String};
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Serveur injoignable.');
    }
  }

  String _date(String iso) {
    final d = DateTime.parse(iso).toLocal();
    String p(int n) => n.toString().padLeft(2, '0');
    return '${p(d.day)}/${p(d.month)} à ${p(d.hour)}:${p(d.minute)}';
  }

  String _dur(int sec) {
    final h = sec ~/ 3600, m = (sec % 3600) ~/ 60, s = sec % 60;
    if (h > 0) return '${h}h ${m.toString().padLeft(2, '0')}min';
    if (m > 0) return '$m min ${s.toString().padLeft(2, '0')} s';
    return '$s s';
  }

  Widget _weekChart(List days) {
    final maxV = days.fold<int>(1, (m, d) => math.max(m, d['seconds'] as int));
    const letters = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('7 derniers jours', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 16),
        SizedBox(
          height: 150,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final d in days)
              Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Text((d['seconds'] as int) > 0 ? '${(d['seconds'] as int) ~/ 60}' : '',
                    style: const TextStyle(fontSize: 10)),
                const SizedBox(height: 4),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 600),
                  height: math.max(4.0, 100.0 * (d['seconds'] as int) / maxV),
                  margin: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    gradient: const LinearGradient(
                        colors: [kAccent, kPrimary], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                  ),
                ),
                const SizedBox(height: 4),
                Text(letters[DateTime.parse(d['date']).weekday - 1],
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ])),
          ]),
        ),
        const Padding(padding: EdgeInsets.only(top: 6), child: Text('Minutes étudiées par jour', style: TextStyle(fontSize: 11))),
      ]),
    );
  }

  Widget _subjectChart(List subs) {
    final total = subs.fold<int>(0, (a, s) => a + (s['seconds'] as int));
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Par matière', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 12),
        if (subs.isEmpty) const Text('Pas encore de données.'),
        for (final s in subs)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(s['name'], style: const TextStyle(fontWeight: FontWeight.w600))),
                Text(hm(s['seconds'] as int), style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                    minHeight: 10, color: kPrimary, backgroundColor: kPrimary.withValues(alpha: 0.12),
                    value: total == 0 ? 0 : (s['seconds'] as int) / total),
              ),
            ]),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
        const Text('Statistiques', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        if (_error != null) Text(_error!, style: const TextStyle(color: Colors.redAccent)),
        if (_stats != null) ...[
          _weekChart(_stats!['last7Days'] as List),
          const SizedBox(height: 16),
          _subjectChart(_stats!['bySubject'] as List),
          const SizedBox(height: 24),
        ],
        const Text('Séances', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        if (_items == null && _error == null) const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())),
        if (_items != null && _items!.isEmpty)
          const Padding(padding: EdgeInsets.all(40), child: Center(child: Text('Aucune séance pour le moment.'))),
        for (final s in _items ?? [])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: kPrimary.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(14)),
                  child: Icon([Icons.center_focus_strong, Icons.local_pizza_outlined, Icons.timer_outlined][s['mode'] as int], color: kPrimary),
                ),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_names[s['subjectId']] ?? 'Sans matière', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(height: 2),
                  Text(_date(s['startedAt']), style: const TextStyle(fontSize: 12)),
                ])),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(_dur(s['elapsedSeconds'] as int), style: const TextStyle(fontWeight: FontWeight.w800)),
                  if (s['status'] == 3) const Text('Rejetée', style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                ]),
              ]),
            ),
          ),
      ]),
    );
  }
}
