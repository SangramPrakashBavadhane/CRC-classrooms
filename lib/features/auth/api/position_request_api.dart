import '../../../core/powers.dart';
import '../../../core/session_provider.dart';
import '../../../core/supabase_config.dart';

class DeptOption {
  final String id;
  final String shortCode;
  final String name;

  const DeptOption({
    required this.id,
    required this.shortCode,
    required this.name,
  });
}

class SectionOption {
  final String id;
  final String departmentId;
  final int year;
  final int semester;
  final String sectionName;
  final String label;

  const SectionOption({
    required this.id,
    required this.departmentId,
    required this.year,
    required this.semester,
    required this.sectionName,
    required this.label,
  });
}

class PositionFormLookups {
  final List<DeptOption> departments;
  final List<SectionOption> sections;

  const PositionFormLookups({
    required this.departments,
    required this.sections,
  });
}

/// Backend API for Option 7: Request for Position (CR or Professor).
class PositionRequestApi {
  static Future<PositionFormLookups> fetchLookups() async {
    final client = SupabaseConfig.client;
    final res = await Future.wait([
      client.from('departments').select('id, short_code, name').order('short_code'),
      client
          .from('sections')
          .select('id, department_id, year, semester, section_name')
          .order('year')
          .order('semester')
          .order('section_name'),
    ]);

    final deptRows = (res[0] as List<dynamic>).cast<Map<String, dynamic>>();
    final secRows = (res[1] as List<dynamic>).cast<Map<String, dynamic>>();

    final depts = deptRows
        .map(
          (d) => DeptOption(
            id: d['id'] as String,
            shortCode: (d['short_code'] as String?) ?? (d['name'] as String),
            name: d['name'] as String,
          ),
        )
        .toList();

    final deptCodeById = {for (final d in depts) d.id: d.shortCode};

    final sections = secRows.map((s) {
      final deptId = s['department_id'] as String;
      final year = (s['year'] as num).toInt();
      final sem = (s['semester'] as num).toInt();
      final secName = s['section_name'] as String;
      final shortCode = deptCodeById[deptId] ?? '';
      return SectionOption(
        id: s['id'] as String,
        departmentId: deptId,
        year: year,
        semester: sem,
        sectionName: secName,
        label: '$shortCode · Year $year · Sem $sem · Sec $secName',
      );
    }).toList();

    return PositionFormLookups(departments: depts, sections: sections);
  }

  static Future<void> submit({
    required SessionState session,
    required String fullName,
    required String email,
    required String phone,
    required String requestedRole, // 'CR' | 'PROFESSOR'
    required String code,
    String? sectionId,
    String? departmentId,
    String? designation,
  }) async {
    if (!session.hasPower(AppPowers.requestForPosition)) {
      throw Exception('Permission denied: request_for_position power required.');
    }

    final trimmedName = fullName.trim();
    final trimmedEmail = email.trim();
    final trimmedPhone = phone.trim();
    final trimmedCode = code.trim();

    if (trimmedName.isEmpty || trimmedEmail.isEmpty || trimmedCode.isEmpty) {
      throw Exception('Name, email, and access code are required.');
    }

    final client = SupabaseConfig.client;

    // 1. Check code is not already taken in the target profile table
    final profileTable =
        requestedRole == 'CR' ? 'cr_profiles' : 'professor_profiles';
    final existingCode = await client
        .from(profileTable)
        .select('id')
        .ilike('code', trimmedCode)
        .maybeSingle();
    if (existingCode != null) {
      throw Exception('Access code "$trimmedCode" is already in use.');
    }

    // 2. Find or create `persons` row
    String personId;
    Map<String, dynamic>? personRow;

    if (session.personId != 'guest' && session.personId.isNotEmpty) {
      personRow = await client
          .from('persons')
          .select()
          .eq('id', session.personId)
          .maybeSingle();
    }
    personRow ??= await client
        .from('persons')
        .select()
        .ilike('email', trimmedEmail)
        .maybeSingle();

    if (personRow == null) {
      final insertedPerson = await client
          .from('persons')
          .insert({
            'full_name': trimmedName,
            'email': trimmedEmail,
            'phone': trimmedPhone.isEmpty ? null : trimmedPhone,
          })
          .select()
          .single();
      personId = insertedPerson['id'] as String;
    } else {
      personId = personRow['id'] as String;
      if (requestedRole == 'CR' && personRow['cr_profile_id'] != null) {
        throw Exception('This person already has a CR profile request/role.');
      }
      if (requestedRole == 'PROFESSOR' &&
          personRow['professor_profile_id'] != null) {
        throw Exception(
          'This person already has a Professor profile request/role.',
        );
      }
    }

    // 3. Create PENDING profile row and link it on `persons`
    if (requestedRole == 'CR') {
      if (sectionId == null || sectionId.isEmpty) {
        throw Exception('Please select a section for CR.');
      }
      final createdProfile = await client
          .from('cr_profiles')
          .insert({
            'section_id': sectionId,
            'code': trimmedCode,
            'status': 'PENDING',
          })
          .select()
          .single();

      await client
          .from('persons')
          .update({'cr_profile_id': createdProfile['id']}).eq('id', personId);
    } else {
      if (departmentId == null || departmentId.isEmpty) {
        throw Exception('Please select a department for Professor.');
      }
      final createdProfile = await client
          .from('professor_profiles')
          .insert({
            'department_id': departmentId,
            'designation': designation?.trim().isEmpty == true
                ? null
                : designation?.trim(),
            'code': trimmedCode,
            'status': 'PENDING',
          })
          .select()
          .single();

      await client.from('persons').update({
        'professor_profile_id': createdProfile['id'],
      }).eq('id', personId);
    }

    // 4. Notify all approved Admins (non-blocking)
    await notifyAdmins(
      title: 'New Position Request: $requestedRole',
      body:
          '**$trimmedName** (**$trimmedEmail**) requested the **$requestedRole** '
          'role with code **$trimmedCode**. Open Approval Page → Positions to review.',
      relatedTable: requestedRole == 'CR' ? 'cr_profiles' : 'professor_profiles',
    );
  }

  /// Inserts non-blocking notification rows for one or more person IDs.
  /// Wrap variable values in `**...**`; Google Apps Script renders them bold.
  static Future<void> notifyPersons({
    required List<String> personIds,
    required String title,
    required String body,
    String? relatedTable,
    String? relatedId,
  }) async {
    try {
      final uniqueIds = personIds
          .where((id) => id.isNotEmpty && id != 'guest')
          .toSet()
          .toList();
      if (uniqueIds.isEmpty) return;

      await SupabaseConfig.client.from('notifications').insert([
        for (final id in uniqueIds)
          {
            'person_id': id,
            'title': title,
            'body': body,
            'related_table': relatedTable,
            'related_id': relatedId,
            'is_read': false,
          },
      ]);
    } catch (_) {
      // Never block or fail a booking/approval because of notification errors.
    }
  }

  /// Looks up all approved Admins and inserts notification rows for them.
  static Future<void> notifyAdmins({
    required String title,
    required String body,
    String? relatedTable,
    String? relatedId,
  }) async {
    try {
      final client = SupabaseConfig.client;
      final adminProfiles = await client
          .from('admin_profiles')
          .select('id')
          .eq('status', 'APPROVED');
      final adminProfileIds = (adminProfiles as List<dynamic>)
          .map((r) => r['id'] as String)
          .toList();
      if (adminProfileIds.isEmpty) return;

      final adminPersons = await client
          .from('persons')
          .select('id')
          .inFilter('admin_profile_id', adminProfileIds);
      final personIds = (adminPersons as List<dynamic>)
          .map((r) => r['id'] as String)
          .toList();

      await notifyPersons(
        personIds: personIds,
        title: title,
        body: body,
        relatedTable: relatedTable,
        relatedId: relatedId,
      );
    } catch (_) {
      // Non-blocking.
    }
  }
}
