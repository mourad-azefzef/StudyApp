import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../utils.dart';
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
  Map<String, dynamic>? _prog;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final p = await _api.profile();
      final st = await _api.dashboard();
      final pr = await _api.progress();
      if (mounted) setState(() { _p = p; _stats = st; _prog = pr; });
    } catch (_) {}
  }

  void _badge(Map b) => showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('${b['icon']} ${b['name']}'),
          content: Text('${b['description']}\n\nRécompense : +${b['rewardXp']} XP\n${b['unlocked'] == true ? 'Débloqué ✅' : 'Pas encore débloqué'}'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final initials = p == null
        ? '?'
        : '${(p['firstName'] as String).isNotEmpty ? p['firstName'][0] : ''}${(p['lastName'] as String).isNotEmpty ? p['lastName'][0] : ''}'.toUpperCase();
    final pr = _prog;
    double levelValue = 0;
    if (pr != null) {
      final start = pr['levelStartXp'] as int, next = pr['nextLevelXp'] as int, xp = pr['xp'] as int;
      levelValue = ((xp - start) / (next - start)).clamp(0.0, 1.0);
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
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
        if (pr != null) AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(gradient: kGradient, borderRadius: BorderRadius.circular(14)),
                child: Text('Niveau ${pr['level']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              ),
              const Spacer(),
              Text('${pr['xp']} / ${pr['nextLevelXp']} XP', style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                  minHeight: 12, value: levelValue, color: kAccent,
                  backgroundColor: kPrimary.withValues(alpha: 0.12)),
            ),
            const SizedBox(height: 6),
            const Text('1 XP par minute étudiée + récompenses des badges', style: TextStyle(fontSize: 11)),
          ]),
        ),
        const SizedBox(height: 16),
        if (pr != null) AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Badges', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 14),
            Wrap(spacing: 12, runSpacing: 14, children: [
              for (final b in pr['badges'] as List)
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _badge(b as Map),
                  child: Opacity(
                    opacity: b['unlocked'] == true ? 1 : 0.3,
                    child: SizedBox(width: 92, child: Column(children: [
                      Container(
                        width: 60, height: 60, alignment: Alignment.center,
                        decoration: BoxDecoration(color: kPrimary.withValues(alpha: 0.15), shape: BoxShape.circle),
                        child: Text(b['icon'], style: const TextStyle(fontSize: 28)),
                      ),
                      const SizedBox(height: 6),
                      Text(b['name'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                    ])),
                  ),
                ),
            ]),
          ]),
        ),
        const SizedBox(height: 16),
        if (_stats != null) AppCard(
          child: Column(children: [
            _row(Icons.schedule, 'Temps total', hm(_stats!['totalSeconds'])),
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
      ]),
    );
  }

  Widget _row(IconData i, String l, String v) => Row(children: [
        Icon(i, color: kPrimary),
        const SizedBox(width: 12),
        Expanded(child: Text(l)),
        Text(v, style: const TextStyle(fontWeight: FontWeight.w800)),
      ]);
}
