import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/session_provider.dart';
import '../rooms/api/rooms_with_date_and_building.dart';
import 'api/cancel_class_api.dart';
import 'api/fetch_my_classes_api.dart';
import 'my_class_card.dart';

/// Option 8: My Classes Page wired to `FetchMyClassesApi` & `CancelClassApi`.
class MyClassesPage extends ConsumerStatefulWidget {
  const MyClassesPage({super.key});

  @override
  ConsumerState<MyClassesPage> createState() => _MyClassesPageState();
}

class _MyClassesPageState extends ConsumerState<MyClassesPage> {
  late final List<DateTime> _weekDates;
  late DateTime _selectedDate;

  List<MyClassItem> _classes = [];
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final todayIst = currentIstDate();
    _weekDates = [
      for (int i = 0; i < 7; i++) todayIst.add(Duration(days: i)),
    ];
    _selectedDate = todayIst;
    _loadClasses();
  }

  Future<void> _loadClasses() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = ref.read(sessionProvider);
      final list = await FetchMyClassesApi.fetchForDate(
        session: session,
        selectedDate: _selectedDate,
      );
      if (!mounted) return;
      setState(() {
        _classes = list;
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

  Future<void> _selectDate(DateTime date) async {
    setState(() => _selectedDate = date);
    await _loadClasses();
  }

  Future<void> _cancelClass(MyClassItem item) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final session = ref.read(sessionProvider);
      await CancelClassApi.cancelClass(
        session: session,
        slotId: item.slotId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cancelled ${item.courseOrSubject} (${item.roomLabel} · ${item.slotDate}). Room is now free.',
          ),
        ),
      );
      await _loadClasses();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
      // Reload in case a co-incharge already cancelled this class on another device
      await _loadClasses();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final isGuest = session.personId == 'guest' || session.personId.isEmpty;
    final nowIst = currentIstNow();
    final todayIst = DateTime(nowIst.year, nowIst.month, nowIst.day);
    final nowMinutes = nowIst.hour * 60 + nowIst.minute;
    final isSelectedToday = _selectedDate == todayIst;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Classes'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading || _submitting ? null : _loadClasses,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 58,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              itemCount: _weekDates.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, index) {
                final date = _weekDates[index];
                final isSelected = date == _selectedDate;
                final label = index == 0
                    ? 'Today · ${DateFormat('d MMM').format(date)}'
                    : DateFormat('EEE · d MMM').format(date);
                return ChoiceChip(
                  label: Text(label),
                  selected: isSelected,
                  onSelected: _loading ? null : (_) => _selectDate(date),
                );
              },
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _error!,
                                style: const TextStyle(color: Colors.red),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: _loadClasses,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _classes.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                isGuest
                                    ? 'Guest sessions have no assigned classes.\n'
                                        'Log in as a CR, Professor, or Admin to manage your classes.'
                                    : 'No classes assigned to you on '
                                        '${DateFormat('EEE, d MMM yyyy').format(_selectedDate)}.',
                                style: TextStyle(color: Colors.grey.shade600),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: _classes.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 12),
                            itemBuilder: (_, index) {
                              final item = _classes[index];
                              return MyClassCard(
                                item: item,
                                isToday: isSelectedToday,
                                nowMinutes: nowMinutes,
                                busy: _submitting,
                                onCancelConfirmed: () => _cancelClass(item),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
