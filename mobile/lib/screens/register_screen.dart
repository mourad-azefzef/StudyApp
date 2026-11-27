import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme.dart';
import 'main_shell.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _user = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  String? _error;
  bool _loading = false;

  Future<void> _register() async {
    if (_first.text.trim().isEmpty || _last.text.trim().isEmpty ||
        _user.text.trim().length < 3 || !_email.text.contains('@') ||
        _pass.text.length < 8) {
      setState(() => _error = 'Remplis tous les champs (pseudo 3+, mot de passe 8+ caractères).');
      return;
    }
    setState(() { _loading = true; _error = null; });
    final err = await ApiService.instance.register({
      'firstName': _first.text.trim(),
      'lastName': _last.text.trim(),
      'username': _user.text.trim(),
      'email': _email.text.trim(),
      'password': _pass.text,
      'country': 'TN',
      'timeZoneId': 'Africa/Tunis',
    });
    if (!mounted) return;
    setState(() { _loading = false; _error = err; });
    if (err == null) {
      Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainShell()), (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(children: [
          const AuthHeader(title: 'Créer un compte', subtitle: 'Rejoins la communauté des étudiants'),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              Row(children: [
                Expanded(child: TextField(controller: _first, decoration: fieldDeco(context, 'Prénom', Icons.person_outline))),
                const SizedBox(width: 12),
                Expanded(child: TextField(controller: _last, decoration: fieldDeco(context, 'Nom', Icons.badge_outlined))),
              ]),
              const SizedBox(height: 14),
              TextField(controller: _user, decoration: fieldDeco(context, 'Pseudonyme', Icons.alternate_email)),
              const SizedBox(height: 14),
              TextField(controller: _email, keyboardType: TextInputType.emailAddress,
                  decoration: fieldDeco(context, 'Email', Icons.mail_outline)),
              const SizedBox(height: 14),
              TextField(controller: _pass, obscureText: true,
                  decoration: fieldDeco(context, 'Mot de passe (8+)', Icons.lock_outline)),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                ),
              const SizedBox(height: 22),
              SizedBox(width: double.infinity,
                  child: GradientButton(label: "S'inscrire", loading: _loading, onPressed: _register)),
              TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Déjà un compte ? Se connecter')),
            ]),
          ),
        ]),
      ),
    );
  }
}
