
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppPreferences extends ChangeNotifier {
  AppPreferences._();

  static final AppPreferences instance = AppPreferences._();

  ThemeMode themeMode = ThemeMode.system;
  Color primaryColor = const Color(0xFF6554D9);

  static const List<Color> availableColors = [
    Color(0xFF6554D9),
    Color(0xFF2196F3),
    Color(0xFF009688),
    Color(0xFFE91E63),
    Color(0xFFFF9800),
  ];

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();

    final savedTheme = prefs.getString('themeMode');
    switch (savedTheme) {
      case 'light':
        themeMode = ThemeMode.light;
        break;
      case 'dark':
        themeMode = ThemeMode.dark;
        break;
      default:
        themeMode = ThemeMode.system;
    }

    final savedColor = prefs.getInt('primaryColor');
    if (savedColor != null) {
      primaryColor = Color(savedColor);
    }

    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('themeMode', mode.name);

    notifyListeners();
  }

  Future<void> setPrimaryColor(Color color) async {
    primaryColor = color;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('primaryColor', color.toARGB32());

    notifyListeners();
  }
}
