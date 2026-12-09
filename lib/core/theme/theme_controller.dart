import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Controla el modo de tema (claro / oscuro / sistema) y lo persiste.
class ThemeController extends ChangeNotifier {
  static const String _key = 'theme_mode';

  final SharedPreferences _preferences;
  ThemeMode _mode;

  ThemeController(this._preferences) : _mode = _read(_preferences);

  ThemeMode get mode => _mode;

  static ThemeMode _read(SharedPreferences prefs) {
    switch (prefs.getString(_key)) {
      case 'light':
        return ThemeMode.light;
      case 'system':
        return ThemeMode.system;
      default:
        // Primera vez: modo oscuro (donde mejor se ve el estilo neón).
        return ThemeMode.dark;
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();

    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await _preferences.setString(_key, value);
  }
}

/// Expone el ThemeController a toda la app sin depender de Supabase ni de pantallas.
class ThemeScope extends InheritedNotifier<ThemeController> {
  const ThemeScope({
    super.key,
    required ThemeController controller,
    required super.child,
  }) : super(notifier: controller);

  static ThemeController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ThemeScope>();
    assert(scope != null, 'ThemeScope no encontrado en el árbol de widgets.');
    return scope!.notifier!;
  }
}
