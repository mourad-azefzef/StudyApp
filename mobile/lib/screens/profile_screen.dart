import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme.dart';
import 'login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _api = ApiService.instance;
  Map<String, dynamic>? _p;
  Map<String, dynamic>? _stats;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final p = await _api.profile();
      final st = await _api.dashboard();
      if (mounted) setState(() { _p = p; _stats = st; });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final initials = p == null
        ? '?'
        : '${(p['firstName'] as String).isNotEmpty ? p['firstName'][0] : ''}${(p['lastName'] as String).isNotEmpty ? p['lastName'][0] : ''}'.toUpperCase();
    return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
      const Text('Profil', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
      const SizedBox(height: 20),
      AppCard(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          Container(
            width: 88, height: 88, alignment: Alignment.center,
            decoration: const BoxDecoration(gradient: kGradient, shape: BoxShape.circle),
            child: Text(initials, style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 14),
          Text(p == null ? '...' : '${p['firstName']} ${p['lastName']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          Text(p == null ? '' : '@${p['username']}'),
          const SizedBox(height: 4),
          Text(p == null ? '' : p['email']),
        ]),
      ),
      const SizedBox(height: 16),
      if (_stats != null) AppCard(
        child: Column(children: [
          _row(Icons.schedule, 'Temps total', _hm(_stats!['totalSeconds'])),
          const Divider(height: 24),
          _row(Icons.event_available, 'Séances', '${_stats!['sessionCount']}'),
          const Divider(height: 24),
          _row(Icons.local_fire_department, 'Série en cours', '${_stats!['currentStreakDays']} jour(s)'),
        ]),
      ),
      const SizedBox(height: 24),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
        icon: const Icon(Icons.logout), label: const Text('Se déconnecter'),
        onPressed: () async {
          await _api.logout();
          if (!context.mounted) return;
          Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
        },
      ),
    ]);
  }

  String _hm(int sec) => '${sec ~/ 3600}h ${((sec % 3600) ~/ 60).toString().padLeft(2, '0')}min';

  Widget _row(IconData i, String l, String v) => Row(children: [
        Icon(i, color: kPrimary),
        const SizedBox(width: 12),
        Expanded(child: Text(l)),
        Text(v, style: const TextStyle(fontWeight: FontWeight.w800)),
      ]);
}
