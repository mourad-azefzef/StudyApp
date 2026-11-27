import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _api = ApiService.instance;
  List<dynamic>? _items;
  Map<String, String> _names = {};
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final h = await _api.history();
      final subs = await _api.subjects();
      if (!mounted) return;
      setState(() {
        _items = h;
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

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
        const Text('Historique', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        if (_error != null) Text(_error!, style: const TextStyle(color: Colors.redAccent)),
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
                  decoration: BoxDecoration(
                      color: kPrimary.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(14)),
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
                  if (s['status'] == 3)
                    const Text('Rejetée', style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                ]),
              ]),
            ),
          ),
      ]),
    );
  }
}
