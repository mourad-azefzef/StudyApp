import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../utils.dart';
import 'challenges_screen.dart';

class ChallengeDetailScreen extends StatefulWidget {
  final String id;
  final String title;
  const ChallengeDetailScreen({super.key, required this.id, required this.title});
  @override
  State<ChallengeDetailScreen> createState() => _ChallengeDetailScreenState();
}

class _ChallengeDetailScreenState extends State<ChallengeDetailScreen> {
  final _api = ApiService.instance;
  Map<String, dynamic>? _d;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final d = await _api.ranking(widget.id);
      if (mounted) setState(() { _d = d; _error = null; });
    } catch (e) {
      if (mounted) setState(() => _error = _api.errMsg(e, 'Impossible de charger le classement.'));
    }
  }

  String _value(Map e, int type) {
    switch (type) {
      case 1: return e['reached'] == true ? '✅ ${hm(e['seconds'])}' : hm(e['seconds']);
      case 3: return '${e['streakDays']} j';
      default: return e['reached'] == true ? '✅ ${hm(e['seconds'])}' : hm(e['seconds']);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
          if (_error != null) Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          if (d == null && _error == null) const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())),
          if (d != null) ...[
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(challengeIcons[d['type'] as int], color: kPrimary),
                  const SizedBox(width: 8),
                  Text(challengeTypes[d['type'] as int], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                ]),
                const SizedBox(height: 8),
                Text(describeChallenge(d)),
                const SizedBox(height: 4),
                Text('Du ${dm(d['startAt'])} au ${dm(d['endAt'])}', style: const TextStyle(fontSize: 12)),
                if (d['code'] != null) ...[
                  const Divider(height: 24),
                  Row(children: [
                    const Text('Code d\'invitation : '),
                    Text(d['code'], style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 2, fontSize: 18)),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.copy),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: d['code']));
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Code copié')));
                      },
                    ),
                  ]),
                ],
              ]),
            ),
            const SizedBox(height: 16),
            const Text('Classement', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            for (final e in d['entries'] as List)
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
                    Text(_value(e as Map, d['type'] as int), style: const TextStyle(fontWeight: FontWeight.w800)),
                  ]),
                ),
              ),
          ],
        ]),
      ),
    );
  }
}
