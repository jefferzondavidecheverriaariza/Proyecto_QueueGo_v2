import 'package:flutter_dotenv/flutter_dotenv.dart';

class SupabaseConfig {
  static String get url {
    final value = dotenv.env['SUPABASE_URL'];

    if (value == null || value.isEmpty) {
      throw Exception('SUPABASE_URL no está configurada en el archivo .env');
    }

    return value;
  }

  static String get publishableKey {
    final value = dotenv.env['SUPABASE_PUBLISHABLE_KEY'];

    if (value == null || value.isEmpty) {
      throw Exception(
        'SUPABASE_PUBLISHABLE_KEY no está configurada en el archivo .env',
      );
    }

    return value;
  }
}
