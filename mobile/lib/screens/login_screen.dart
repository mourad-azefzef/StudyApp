import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme.dart';
import 'main_shell.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController(text: 'test@example.com');
  final _pass = TextEditingController(text: 'Password123');
  String? _error;
  bool _loading = false;

  Future<void> _login() async {
    setState(() { _loading = true; _error = null; });
    final err = await ApiService.instance.login(_email.text.trim(), _pass.text);
    if (!mounted) return;
    setState(() { _loading = false; _error = err; });
    if (err == null) {
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const MainShell()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(children: [
          const AuthHeader(title: 'StudyApp', subtitle: 'Concentre-toi. Progresse. Gagne.'),
          Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(children: [
                const SizedBox(height: 8),
                TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: fieldDeco(context, 'Email', Icons.mail_outline)),
                const SizedBox(height: 14),
                TextField(
                    controller: _pass,
                    obscureText: true,
                    decoration: fieldDeco(context, 'Mot de passe', Icons.lock_outline)),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                  ),
                const SizedBox(height: 22),
                SizedBox(
                    width: double.infinity,
                    child: GradientButton(label: 'Se connecter', loading: _loading, onPressed: _login)),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const RegisterScreen())),
                  child: const Text("Pas de compte ? S'inscrire"),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
