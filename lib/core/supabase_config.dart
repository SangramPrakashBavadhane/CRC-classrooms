import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Holds Supabase initialization and one shared client getter for all services.
class SupabaseConfig {
  static SupabaseClient get client => Supabase.instance.client;

  static Future<void> initialize() async {
    await dotenv.load(fileName: '.env');

    final url = dotenv.env['SUPABASE_URL']?.trim() ?? '';
    final anonKey = dotenv.env['SUPABASE_ANON_KEY']?.trim() ?? '';

    if (url.isEmpty || anonKey.isEmpty) {
      throw Exception('Missing SUPABASE_URL or SUPABASE_ANON_KEY in .env');
    }

    await Supabase.initialize(
      url: url,
      anonKey: anonKey,
    );
  }

  /// Pings Supabase even before any tables exist.
  /// A "table not found" reply (PGRST205 / 42P01) proves the URL & key worked!
  static Future<String> testServerPing() async {
    try {
      await client.from('_connection_ping').select().limit(1);
      return 'Connected to Supabase!';
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST205' || e.code == '42P01') {
        return 'Connected to Supabase! Server reachable & key accepted.';
      }
      throw Exception('Supabase rejected request: ${e.message} (${e.code})');
    }
  }
}
