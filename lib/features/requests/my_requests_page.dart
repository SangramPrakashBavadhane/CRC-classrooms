import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_theme.dart';
import '../../core/session_provider.dart';
import 'api/request_api.dart';
import 'request_single_slot_page.dart';

/// Option 4: Requests Page (for the requester).
/// Shows all Single-Slot & Weekly TT requests sent by the current user,
/// including Admin's `remark`/comment for alternate room suggestions.
class MyRequestsPage extends ConsumerStatefulWidget {
  const MyRequestsPage({super.key});

  @override
  ConsumerState<MyRequestsPage> createState() => _MyRequestsPageState();
}

class _MyRequestsPageState extends ConsumerState<MyRequestsPage> {
  static const List<String> _days = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  MyRequestsResult? _result;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = ref.read(sessionProvider);
      final data = await RequestApi.fetchMyRequests(session);
      if (!mounted) return;
      setState(() {
        _result = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Widget _statusPill(String status) {
    final (Color bg, Color border, Color fg) = switch (status) {
      'APPROVED' => (
          AppTheme.emeraldBg,
          AppTheme.emeraldBorder,
          AppTheme.emeraldIcon,
        ),
      'REJECTED' => (AppTheme.roseBg, AppTheme.roseBorder, AppTheme.roseIcon),
      'ALT_ROOM_OFFERED' => (
          AppTheme.blueBg,
          AppTheme.blueBorder,
          AppTheme.blueIcon,
        ),
      _ => (AppTheme.amberBg, AppTheme.amberBorder, AppTheme.amberIcon),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Text(
        status,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final singles = _result?.singleRequests ?? const <MySingleRequestItem>[];
    final weeklies = _result?.weeklyRequests ?? const <MyWeeklyRequestItem>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Requests Page'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!, textAlign: TextAlign.center),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    Text(
                      'My Single-Slot Requests (${singles.length})',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    if (singles.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('No single-slot requests sent yet.'),
                        ),
                      ),
                    for (final req in singles)
                      Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${req.roomLabel} · ${req.targetDate} · ${req.timeRange}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  _statusPill(req.status),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text('Purpose: ${req.purpose}'),
                              Text('Section: ${req.sectionLabel}'),
                              Text('In-charge: ${req.inchargeNames}'),
                              if (req.remark != null &&
                                  req.remark!.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Admin Comment: ${req.remark}',
                                    style: TextStyle(
                                      color: Colors.amber.shade900,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                              if (req.status == 'ALT_ROOM_OFFERED') ...[
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const RequestSingleSlotPage(),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.add_box_outlined, size: 18),
                                  label: const Text('Request Suggested Room'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      'My Weekly Timetable Requests (${weeklies.length})',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    if (weeklies.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('No weekly timetable requests sent yet.'),
                        ),
                      ),
                    for (final w in weeklies)
                      Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Text(
                            '${w.roomLabel} · ${_days[w.dayOfWeek - 1]} ${w.timeRange} (${w.requestType})',
                          ),
                          subtitle: Text(
                            '${w.subject} · ${w.sectionLabel}'
                            '${w.remark != null ? '\nComment: ${w.remark}' : ''}',
                          ),
                          trailing: _statusPill(w.status),
                        ),
                      ),
                  ],
                ),
    );
  }
}
