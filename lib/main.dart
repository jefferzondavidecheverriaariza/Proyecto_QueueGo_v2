import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/supabase_config.dart';
import 'core/constants/app_constants.dart';
import 'core/di/service_locator.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'core/theme/neon_palette.dart';
import 'screens/intro/intro_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: '.env');

  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );

  ServiceLocator.init();

  final preferences = await SharedPreferences.getInstance();

  runApp(
    QueueGoApp(
      themeController: ThemeController(preferences),
      preferences: preferences,
    ),
  );
}

class QueueGoApp extends StatelessWidget {
  final ThemeController themeController;
  final SharedPreferences preferences;

  const QueueGoApp({
    super.key,
    required this.themeController,
    required this.preferences,
  });

  static ThemeData _dark() {
    final base = AppTheme.darkTheme;
    return _withInputs(
      base.copyWith(
      scaffoldBackgroundColor: Neon.bgDark,
      colorScheme: base.colorScheme.copyWith(
        primary: Neon.violet,
        secondary: Neon.cyan,
        tertiary: Neon.pink,
        surface: Neon.surfaceDark,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Neon.surfaceDark,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Neon.surfaceDark,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: const BorderSide(color: Neon.violet, width: 1.6),
      ),
      ),
      dark: true,
    );
  }

  /// Estilo de los campos de texto (se parte del tema existente para no
  /// depender del tipo exacto que usa cada versión de Flutter).
  static ThemeData _withInputs(ThemeData base, {required bool dark}) {
    OutlineInputBorder outline(Color color, [double width = 1]) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    final normal = dark ? Neon.fieldBorderDark : const Color(0xFFD9D2F5);

    return base.copyWith(
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: dark ? Neon.fieldDark : Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
        hintStyle: TextStyle(
          color: dark ? const Color(0xFF8E86B8) : const Color(0xFF8A82B0),
        ),
        labelStyle: TextStyle(
          color: dark ? const Color(0xFF9D95C7) : const Color(0xFF6F66A0),
        ),
        prefixIconColor: dark ? const Color(0xFFC3A6FF) : Neon.violet,
        suffixIconColor:
            dark ? const Color(0xFFA79DD6) : const Color(0xFF7A70B0),
        border: outline(normal),
        enabledBorder: outline(normal),
        focusedBorder: outline(Neon.violet, 1.7),
        errorBorder: outline(const Color(0xFFFF5470)),
        focusedErrorBorder: outline(const Color(0xFFFF5470), 1.7),
        disabledBorder: outline(normal),
      ),
    );
  }

  static ThemeData _light() {
    final base = AppTheme.lightTheme;
    return _withInputs(
      base.copyWith(
      scaffoldBackgroundColor: Neon.bgLight,
      colorScheme: base.colorScheme.copyWith(
        primary: Neon.violet,
        secondary: const Color(0xFF00B8D9),
        tertiary: const Color(0xFFE63BB8),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
      ),
      dark: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ThemeScope(
      controller: themeController,
      child: ListenableBuilder(
        listenable: themeController,
        builder: (context, _) {
          return MaterialApp(
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            theme: _light(),
            darkTheme: _dark(),
            themeMode: themeController.mode,
            home: IntroGate(preferences: preferences),
          );
        },
      ),
    );
  }
}
