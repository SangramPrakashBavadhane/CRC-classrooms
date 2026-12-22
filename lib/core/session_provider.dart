import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'powers.dart';
import 'supabase_config.dart';

const String _kSavedSessionKey = 'crc_saved_session';

/// Holds the active logged-in user and their DB power IDs / power names.
class SessionState {
  final bool isLoggedIn;
  final String personId;
  final String displayName;
  final String email;
  final String phone;
  final String roleLabel;
  final String? sectionLabel;
  final List<int> powerIds;
  final Set<String> powers;

  const SessionState({
    required this.isLoggedIn,
    required this.personId,
    required this.displayName,
    required this.email,
    required this.phone,
    required this.roleLabel,
    this.sectionLabel,
    required this.powerIds,
    required this.powers,
  });

  const SessionState.loggedOut()
      : isLoggedIn = false,
        personId = '',
        displayName = '',
        email = '',
        phone = '',
        roleLabel = '',
        sectionLabel = null,
        powerIds = const [],
        powers = const {};

  bool hasPower(String power) => powers.contains(power);

  bool hasAnyPower(List<String> list) =>
      list.isEmpty || list.any(powers.contains);

  Map<String, dynamic> toJson() => {
        'person_id': personId,
        'full_name': displayName,
        'email': email,
        'phone': phone,
        'role_label': roleLabel,
        'section_label': sectionLabel,
        'power_ids': powerIds,
      };

  factory SessionState.fromLoginJson(Map<String, dynamic> json) {
    final rawIds = (json['power_ids'] as List<dynamic>? ?? []);
    final ids = rawIds.map((e) => (e as num).toInt()).toList();
    final resolvedPowers = ids
        .map((id) => AppPowers.idToName[id])
        .whereType<String>()
        .toSet();

    return SessionState(
      isLoggedIn: true,
      personId: (json['person_id'] as String?) ?? '',
      displayName: (json['full_name'] as String?) ?? 'User',
      email: (json['email'] as String?) ?? '-',
      phone: (json['phone'] as String?) ?? '-',
      roleLabel: (json['role_label'] as String?) ?? 'User',
      sectionLabel: json['section_label'] as String?,
      powerIds: ids,
      powers: resolvedPowers,
    );
  }
}

class SessionNotifier extends Notifier<SessionState> {
  final SessionState _initial;

  SessionNotifier([this._initial = const SessionState.loggedOut()]);

  @override
  SessionState build() => _initial;

  /// Loads any previously saved session from localStorage / device storage.
  static Future<SessionState?> loadSavedSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kSavedSessionKey);
      if (raw == null || raw.isEmpty) return null;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final restored = SessionState.fromLoginJson(map);
      return restored.isLoggedIn ? restored : null;
    } catch (_) {
      return null;
    }
  }

  /// Saves session in memory and persists it locally across refreshes/restarts.
  void setFromLogin(Map<String, dynamic> json) {
    state = SessionState.fromLoginJson(json);
    _persist(state);
  }

  /// Refreshes `power_ids` from Supabase so changed/revoked powers take effect.
  Future<void> refreshPowersFromDb() async {
    final current = state;
    if (!current.isLoggedIn) return;

    try {
      final client = SupabaseConfig.client;
      final role = current.roleLabel.toUpperCase();
      List<int>? freshIds;

      if (role == 'GUEST' || current.personId == 'guest') {
        final rows = await client.from('powers').select('id').order('id');
        freshIds = (rows as List<dynamic>)
            .map((r) => (r['id'] as num).toInt())
            .toList();
      } else if (current.personId.isNotEmpty) {
        final person = await client
            .from('persons')
            .select(
              'cr_profile_id, professor_profile_id, admin_profile_id, student_profile_id',
            )
            .eq('id', current.personId)
            .maybeSingle();
        if (person == null) {
          clear();
          return;
        }

        String? table;
        String? profileId;
        bool checkApproved = true;

        if (role == 'CR') {
          table = 'cr_profiles';
          profileId = person['cr_profile_id'] as String?;
        } else if (role == 'PROFESSOR') {
          table = 'professor_profiles';
          profileId = person['professor_profile_id'] as String?;
        } else if (role == 'ADMIN') {
          table = 'admin_profiles';
          profileId = person['admin_profile_id'] as String?;
        } else if (role == 'STUDENT') {
          table = 'student_profiles';
          profileId = person['student_profile_id'] as String?;
          checkApproved = false;
        }

        if (table != null && profileId != null) {
          final cols = checkApproved ? 'power_ids, status' : 'power_ids';
          final profile = await client
              .from(table)
              .select(cols)
              .eq('id', profileId)
              .maybeSingle();
          if (profile == null ||
              (checkApproved && profile['status'] != 'APPROVED')) {
            clear();
            return;
          }
          freshIds = (profile['power_ids'] as List<dynamic>? ?? [])
              .map((e) => (e as num).toInt())
              .toList();
        }
      }

      if (freshIds != null) {
        final updated = SessionState(
          isLoggedIn: true,
          personId: current.personId,
          displayName: current.displayName,
          email: current.email,
          phone: current.phone,
          roleLabel: current.roleLabel,
          sectionLabel: current.sectionLabel,
          powerIds: freshIds,
          powers: freshIds
              .map((id) => AppPowers.idToName[id])
              .whereType<String>()
              .toSet(),
        );
        state = updated;
        await _persist(updated);
      }
    } catch (_) {
      // Keep cached session if offline / transient error.
    }
  }

  /// Updates the cached email in memory & local storage after DB change.
  void updateEmail(String newEmail) {
    final current = state;
    if (!current.isLoggedIn) return;
    final updated = SessionState(
      isLoggedIn: true,
      personId: current.personId,
      displayName: current.displayName,
      email: newEmail,
      phone: current.phone,
      roleLabel: current.roleLabel,
      sectionLabel: current.sectionLabel,
      powerIds: current.powerIds,
      powers: current.powers,
    );
    state = updated;
    _persist(updated);
  }

  /// Clears session in memory and removes saved login from local storage.
  void clear() {
    state = const SessionState.loggedOut();
    _removePersisted();
  }

  Future<void> _persist(SessionState s) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kSavedSessionKey, jsonEncode(s.toJson()));
    } catch (_) {}
  }

  Future<void> _removePersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kSavedSessionKey);
    } catch (_) {}
  }
}

final sessionProvider =
    NotifierProvider<SessionNotifier, SessionState>(SessionNotifier.new);
