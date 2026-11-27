import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../utils.dart';
import 'challenge_detail_screen.dart';

const challengeTypes = ['Time Goal', 'Speed Race', 'Ranking Battle', 'Streak Challenge'];
const challengeIcons = [Icons.flag, Icons.bolt, Icons.emoji_events, Icons.local_fire_department];

String describeChallenge(Map c) {
  switch (c['type'] as int) {
    case 0: return 'Atteindre ${hm(c['targetSeconds'])} sur la période';
    case 1: return 'Premier à atteindre ${hm(c['targetSeconds'])}';
    case 2: return 'Le plus de temps d\'étude gagne';
    default: return '${(c['dailyMinSeconds'] as int) ~/ 60} min/jour pendant ${c['targetDays']} jours';
  }
}

class ChallengesScreen extends StatefulWidget {
  const ChallengesScreen({super.key});
  @override
  State<ChallengesScreen> createState() => _ChallengesScreenState();
}

class _ChallengesScreenState extends State<ChallengesScreen> {
  final _api = ApiService.instance;
  int _tab = 0;
  List<dynamic>? _items;
  List<dynamic>? _weekly;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _load() async {
    try {
      final c = await _api.challenges();
      final w = await _api.weekly();
      if (!mounted) return;
      setState(() { _items = c; _weekly = w; _error = null; });
    } catch (_) {
      if (mounted) setState(() => _error = 'Serveur injoignable.');
    }
  }

  Future<void> _join(Map c) async {
    try {
      await _api.joinChallenge(c['id']);
      _toast('Défi rejoint !');
      _load();
    } catch (e) {
      _toast(_api.errMsg(e));
    }
  }

  Future<void> _joinByCode() async {
    final ctl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rejoindre par code'),
        content: TextField(controller: ctl, autofocus: true, textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(hintText: 'Ex : K7M2QX')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text.trim()), child: const Text('Rejoindre')),
        ],
      ),
    );
    if (code == null || code.isEmpty) return;
    try {
      await _api.joinByCode(code);
      _toast('Défi rejoint !');
      _load();
    } catch (e) {
      _toast(_api.errMsg(e));
    }
  }

  Future<void> _create() async {
    final title = TextEditingController();
    final days = TextEditingController(text: '7');
    final targetMin = TextEditingController(text: '300');
    final dailyMin = TextEditingController(text: '30');
    final targetDays = TextEditingController(text: '5');
    var type = 0;
    var isPublic = true;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Nouveau défi'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: title, decoration: const InputDecoration(labelText: 'Titre')),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Type'),
                items: [for (var i = 0; i < 4; i++) DropdownMenuItem(value: i, child: Text(challengeTypes[i]))],
                onChanged: (v) => setS(() => type = v ?? 0),
              ),
              TextField(controller: days, keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Durée (jours)')),
              if (type == 0 || type == 1)
                TextField(controller: targetMin, keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Objectif (minutes)')),
              if (type == 3) ...[
                TextField(controller: dailyMin, keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Minimum par jour (minutes)')),
                TextField(controller: targetDays, keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Jours consécutifs à tenir')),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Défi public'),
                value: isPublic,
                onChanged: (v) => setS(() => isPublic = v),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Créer')),
          ],
        ),
      ),
    );
    if (ok != true || title.text.trim().isEmpty) return;

    final now = DateTime.now().toUtc();
    final d = int.tryParse(days.text) ?? 7;
    try {
      await _api.createChallenge({
        'title': title.text.trim(),
        'type': type,
        'startAt': now.subtract(const Duration(minutes: 1)).toIso8601String(),
        'endAt': now.add(Duration(days: d)).toIso8601String(),
        'targetSeconds': (int.tryParse(targetMin.text) ?? 0) * 60,
        'targetDays': int.tryParse(targetDays.text) ?? 0,
        'dailyMinSeconds': (int.tryParse(dailyMin.text) ?? 0) * 60,
        'isPublic': isPublic,
      });
      _toast('Défi créé !');
      _load();
    } catch (e) {
      _toast(_api.errMsg(e));
    }
  }

  String _statusFr(String s) => s == 'upcoming' ? 'À venir' : s == 'ended' ? 'Terminé' : 'En cours';

  Widget _challengeCard(Map c) {
    final type = c['type'] as int;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ChallengeDetailScreen(id: c['id'], title: c['title'])));
          _load();
        },
        child: AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: kPrimary.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(14)),
                child: Icon(challengeIcons[type], color: kPrimary),
              ),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c['title'], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                Text(challengeTypes[type], style: const TextStyle(fontSize: 12)),
              ])),
              Chip(label: Text(_statusFr(c['status']), style: const TextStyle(fontSize: 11)), visualDensity: VisualDensity.compact),
            ]),
            const SizedBox(height: 10),
            Text(describeChallenge(c)),
            const SizedBox(height: 6),
            Row(children: [
              const Icon(Icons.people_outline, size: 16),
              const SizedBox(width: 4),
              Text('${c['participants']} participant(s)', style: const TextStyle(fontSize: 12)),
              const SizedBox(width: 12),
              Text('${dm(c['startAt'])} → ${dm(c['endAt'])}', style: const TextStyle(fontSize: 12)),
              const Spacer(),
              if (c['joined'] != true && c['status'] != 'ended')
                FilledButton(onPressed: () => _join(c), child: const Text('Rejoindre')),
              if (c['joined'] == true) const Icon(Icons.check_circle, color: kAccent),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _weeklyList() {
    final list = _weekly ?? [];
    if (list.isEmpty) {
      return const Padding(padding: EdgeInsets.all(40), child: Center(child: Text('Personne n\'a encore étudié cette semaine.')));
    }
    return Column(children: [
      for (final e in list)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            child: Row(children: [
              SizedBox(width: 36, child: Text(
                  e['rank'] == 1 ? '🥇' : e['rank'] == 2 ? '🥈' : e['rank'] == 3 ? '🥉' : '${e['rank']}',
                  style: const TextStyle(fontSize: 20))),
              Expanded(child: Text(e['isMe'] == true ? '${e['username']} (moi)' : e['username'],
                  style: TextStyle(fontWeight: e['isMe'] == true ? FontWeight.w800 : FontWeight.w500,
                      color: e['isMe'] == true ? kPrimary : null))),
              Text(hm(e['seconds'] as int), style: const TextStyle(fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
        const Text('Défis', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14),
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 0, label: Text('Défis')),
            ButtonSegment(value: 1, label: Text('Classement')),
          ],
          selected: {_tab},
          onSelectionChanged: (v) => setState(() => _tab = v.first),
        ),
        const SizedBox(height: 16),
        if (_error != null) Text(_error!, style: const TextStyle(color: Colors.redAccent)),
        if (_tab == 0) ...[
          Row(children: [
            Expanded(child: GradientButton(label: 'Créer', icon: Icons.add, onPressed: _create)),
            const SizedBox(width: 12),
            Expanded(child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
              icon: const Icon(Icons.vpn_key_outlined), label: const Text('Code'),
              onPressed: _joinByCode)),
          ]),
          const SizedBox(height: 16),
          if (_items == null && _error == null) const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())),
          if (_items != null && _items!.isEmpty)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: Text('Aucun défi. Crée le premier !'))),
          for (final c in _items ?? []) _challengeCard(c as Map),
        ] else
          _weeklyList(),
      ]),
    );
  }
}

