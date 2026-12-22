import '../../../core/powers.dart';
import '../../../core/session_provider.dart';
import '../../../core/supabase_config.dart';

/// Backend API for Profile self-service updates:
/// - Power 13: `change_email` (own `persons.email`)
/// - Power 14: `change_access_code` (own `cr_profiles` / `professor_profiles` / `admin_profiles` code)
class ProfileUpdateApi {
  static bool canRoleChangeCode(SessionState session) {
    final role = session.roleLabel.toUpperCase();
    return role == 'CR' || role == 'PROFESSOR' || role == 'ADMIN';
  }

  /// Power 13: Updates the logged-in user's own email in `public.persons`.
  static Future<String> updateOwnEmail({
    required SessionState session,
    required String newEmail,
  }) async {
    if (!session.hasPower(AppPowers.changeEmail)) {
      throw Exception('Permission denied: change_email power required.');
    }
    if (session.personId == 'guest' || session.personId.isEmpty) {
      throw Exception('Guests cannot change email.');
    }

    final trimmed = newEmail.trim();
    if (trimmed.isEmpty || !trimmed.contains('@') || !trimmed.contains('.')) {
      throw Exception('Enter a valid email address.');
    }
    if (trimmed.toLowerCase() == session.email.toLowerCase()) {
      throw Exception('New email is the same as your current email.');
    }

    final client = SupabaseConfig.client;

    // Ensure no other person already uses this email
    final existing = await client
        .from('persons')
        .select('id')
        .ilike('email', trimmed)
        .neq('id', session.personId)
        .maybeSingle();
    if (existing != null) {
      throw Exception('This email is already registered to another account.');
    }

    await client
        .from('persons')
        .update({'email': trimmed})
        .eq('id', session.personId);

    try {
      await client.from('audit_logs').insert({
        'actor_person_id': session.personId,
        'action_type': 'EMAIL_CHANGED',
        'target_table': 'persons',
        'target_id': session.personId,
        'details': {
          'old_email': session.email,
          'new_email': trimmed,
        },
      });
    } catch (_) {}

    return trimmed;
  }

  /// Power 14: Updates the logged-in CR / Professor / Admin's own login code.
  static Future<void> updateOwnAccessCode({
    required SessionState session,
    required String currentCode,
    required String newCode,
  }) async {
    if (!session.hasPower(AppPowers.changeAccessCode)) {
      throw Exception('Permission denied: change_access_code power required.');
    }
    if (session.personId == 'guest' || session.personId.isEmpty) {
      throw Exception('Guests do not have an access code.');
    }

    final role = session.roleLabel.toUpperCase();
    String? table;
    String? fkColumn;
    if (role == 'CR') {
      table = 'cr_profiles';
      fkColumn = 'cr_profile_id';
    } else if (role == 'PROFESSOR') {
      table = 'professor_profiles';
      fkColumn = 'professor_profile_id';
    } else if (role == 'ADMIN') {
      table = 'admin_profiles';
      fkColumn = 'admin_profile_id';
    } else {
      throw Exception('Access code change is only available for CR, Professor, and Admin.');
    }

    final trimmedOld = currentCode.trim();
    final trimmedNew = newCode.trim();
    if (trimmedOld.isEmpty || trimmedNew.isEmpty) {
      throw Exception('Both current code and new code are required.');
    }
    if (trimmedNew.toLowerCase() == trimmedOld.toLowerCase()) {
      throw Exception('New access code must be different from the current code.');
    }

    final client = SupabaseConfig.client;

    // 1. Find ONLY this person's own profile ID
    final personRow = await client
        .from('persons')
        .select(fkColumn)
        .eq('id', session.personId)
        .single();
    final profileId = personRow[fkColumn] as String?;
    if (profileId == null || profileId.isEmpty) {
      throw Exception('No $role profile linked to your account.');
    }

    // 2. Verify current code matches DB
    final profileRow = await client
        .from(table)
        .select('code')
        .eq('id', profileId)
        .single();
    final dbCode = ((profileRow['code'] as String?) ?? '').trim();
    if (dbCode.toLowerCase() != trimmedOld.toLowerCase()) {
      throw Exception('Current access code is incorrect.');
    }

    // 3. Ensure new code is unique in this role table
    final taken = await client
        .from(table)
        .select('id')
        .ilike('code', trimmedNew)
        .neq('id', profileId)
        .maybeSingle();
    if (taken != null) {
      throw Exception('Code "$trimmedNew" is already in use. Choose another one.');
    }

    // 4. Update only this person's code
    await client
        .from(table)
        .update({'code': trimmedNew})
        .eq('id', profileId);

    try {
      await client.from('audit_logs').insert({
        'actor_person_id': session.personId,
        'action_type': 'CODE_CHANGED',
        'target_table': table,
        'target_id': profileId,
        'details': {
          'role': role,
        },
      });
    } catch (_) {}
  }
}
