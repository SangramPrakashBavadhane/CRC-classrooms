import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session_provider.dart';
import 'api/position_request_api.dart';

/// Option 7: Request for Position (CR or Professor) wired to Supabase.
class RequestPositionPage extends ConsumerStatefulWidget {
  const RequestPositionPage({super.key});

  @override
  ConsumerState<RequestPositionPage> createState() =>
      _RequestPositionPageState();
}

class _RequestPositionPageState extends ConsumerState<RequestPositionPage> {
  String _requestedRole = 'CR'; // 'CR' | 'PROFESSOR'

  late TextEditingController _nameCtrl;
  late TextEditingController _emailCtrl;
  late TextEditingController _phoneCtrl;
  final _codeCtrl = TextEditingController();
  final _designationCtrl = TextEditingController(text: 'Assistant Professor');

  PositionFormLookups? _lookups;
  String? _selectedDeptId;
  String? _selectedSectionId;

  bool _loadingLookups = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final session = ref.read(sessionProvider);
    final isGuest = session.personId == 'guest';
    _nameCtrl = TextEditingController(text: isGuest ? '' : session.displayName);
    _emailCtrl = TextEditingController(
      text: isGuest || session.email == '-' ? '' : session.email,
    );
    _phoneCtrl = TextEditingController(
      text: isGuest || session.phone == '-' ? '' : session.phone,
    );
    _loadLookups();
  }

  Future<void> _loadLookups() async {
    try {
      final data = await PositionRequestApi.fetchLookups();
      if (!mounted) return;
      final defaultDept =
          data.departments.isNotEmpty ? data.departments.first.id : null;
      final deptSections = data.sections
          .where((s) => s.departmentId == defaultDept)
          .toList();
      setState(() {
        _lookups = data;
        _selectedDeptId = defaultDept;
        _selectedSectionId =
            deptSections.isNotEmpty ? deptSections.first.id : null;
        _loadingLookups = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loadingLookups = false;
      });
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _codeCtrl.dispose();
    _designationCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final session = ref.read(sessionProvider);
      await PositionRequestApi.submit(
        session: session,
        fullName: _nameCtrl.text,
        email: _emailCtrl.text,
        phone: _phoneCtrl.text,
        requestedRole: _requestedRole,
        code: _codeCtrl.text,
        sectionId: _requestedRole == 'CR' ? _selectedSectionId : null,
        departmentId: _selectedDeptId,
        designation: _requestedRole == 'PROFESSOR' ? _designationCtrl.text : null,
      );
      if (!mounted) return;
      _codeCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Position request submitted (PENDING Admin approval).'),
        ),
      );
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final depts = _lookups?.departments ?? const <DeptOption>[];
    final deptSections = (_lookups?.sections ?? const <SectionOption>[])
        .where((s) => s.departmentId == _selectedDeptId)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Request for Position')),
      body: _loadingLookups
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'CR', label: Text('CR')),
                    ButtonSegment(value: 'PROFESSOR', label: Text('Professor')),
                  ],
                  selected: {_requestedRole},
                  onSelectionChanged: (v) =>
                      setState(() => _requestedRole = v.first),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Full Name *',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email *',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Phone',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          value: depts.any((d) => d.id == _selectedDeptId)
                              ? _selectedDeptId
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Department',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            for (final d in depts)
                              DropdownMenuItem(
                                value: d.id,
                                child: Text('${d.shortCode} · ${d.name}'),
                              ),
                          ],
                          onChanged: (val) {
                            if (val == null) return;
                            final nextSections = (_lookups?.sections ?? [])
                                .where((s) => s.departmentId == val)
                                .toList();
                            setState(() {
                              _selectedDeptId = val;
                              _selectedSectionId = nextSections.isNotEmpty
                                  ? nextSections.first.id
                                  : null;
                            });
                          },
                        ),
                        const SizedBox(height: 12),
                        if (_requestedRole == 'CR') ...[
                          DropdownButtonFormField<String>(
                            value: deptSections.any(
                                    (s) => s.id == _selectedSectionId)
                                ? _selectedSectionId
                                : null,
                            decoration: const InputDecoration(
                              labelText: 'Section',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final s in deptSections)
                                DropdownMenuItem(
                                  value: s.id,
                                  child: Text(
                                    'Year ${s.year} · Sem ${s.semester} · Sec ${s.sectionName}',
                                  ),
                                ),
                            ],
                            onChanged: (val) =>
                                setState(() => _selectedSectionId = val),
                          ),
                          const SizedBox(height: 12),
                        ] else ...[
                          TextField(
                            controller: _designationCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Designation',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextField(
                          controller: _codeCtrl,
                          decoration: InputDecoration(
                            labelText: _requestedRole == 'CR'
                                ? 'Desired CR Login Code * (e.g. CR-ECE3A)'
                                : 'Desired Prof Login Code * (e.g. PROF-312)',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _error!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ],
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _submitting ? null : _submit,
                          child: Text(
                            _submitting
                                ? 'Submitting...'
                                : 'Submit Position Request',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
