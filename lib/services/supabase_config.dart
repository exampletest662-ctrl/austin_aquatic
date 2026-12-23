import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseConfig {
  SupabaseConfig._();

  static Future<void> initialize() async {
    final url = dotenv.env['SUPABASE_URL']!;
    final key = dotenv.env['SUPABASE_PUBLISHABLE_KEY']!;

    await Supabase.initialize(url: url, publishableKey: key);
  }

  static SupabaseClient get client => Supabase.instance.client;
}
