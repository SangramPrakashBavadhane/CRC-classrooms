import '../core/supabase_config.dart';

/// Handles login verification against Supabase DB via `login_with_role` RPC.
class AuthService {
  Future<Map<String, dynamic>> loginWithRole({
    required String role,
    required String name,
    String code = '',
  }) async {
    final result = await SupabaseConfig.client.rpc(
      'login_with_role',
      params: {
        'p_role': role,
        'p_name': name.trim(),
        'p_code': code.trim(),
      },
    );

    if (result == null) {
      throw Exception('Empty response from login API.');
    }

    return Map<String, dynamic>.from(result as Map);
  }
}
