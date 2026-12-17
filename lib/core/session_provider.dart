import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'powers.dart';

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
  @override
  SessionState build() => const SessionState.loggedOut();

  void setFromLogin(Map<String, dynamic> json) {
    state = SessionState.fromLoginJson(json);
  }

  void clear() {
    state = const SessionState.loggedOut();
  }
}

final sessionProvider =
    NotifierProvider<SessionNotifier, SessionState>(SessionNotifier.new);
