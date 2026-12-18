import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeProvider extends ChangeNotifier {
  static const _themeKey = 'isDarkMode';
  bool _isDarkMode;
  bool _disposed = false;

  ThemeProvider({bool isDarkMode = false}) : _isDarkMode = isDarkMode;

  bool get isDarkMode => _isDarkMode;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Factory initializer to load saved theme from SharedPreferences
  static Future<ThemeProvider> create() async {
    final systemDefault =
        PlatformDispatcher.instance.platformBrightness == Brightness.dark;
    try {
      final prefs = await SharedPreferences.getInstance();
      final storedTheme = prefs.getBool(_themeKey);
      return ThemeProvider(isDarkMode: storedTheme ?? systemDefault);
    } catch (_) {
      return ThemeProvider(isDarkMode: systemDefault);
    }
  }

  /// Toggle between light and dark theme
  Future<void> toggleTheme() async {
    _isDarkMode = !_isDarkMode;
    _safeNotify();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_themeKey, _isDarkMode);
    } catch (_) {}
  }

  /// Explicitly set theme (dark/light)
  Future<void> setTheme(bool isDark) async {
    if (_isDarkMode != isDark) {
      _isDarkMode = isDark;
      _safeNotify();
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_themeKey, _isDarkMode);
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
