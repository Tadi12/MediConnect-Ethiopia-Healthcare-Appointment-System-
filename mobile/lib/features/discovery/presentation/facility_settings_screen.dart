import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import '../../../core/config/api_config.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';

class FacilitySettingsScreen extends StatefulWidget {
  const FacilitySettingsScreen({
    super.key,
    required this.accessToken,
    this.facilityId,
    this.client,
    this.baseUrl,
  });

  final String accessToken;
  final String? facilityId;
  final http.Client? client;
  final String? baseUrl;

  @override
  State<FacilitySettingsScreen> createState() => _FacilitySettingsScreenState();
}

class _FacilitySettingsScreenState extends State<FacilitySettingsScreen> {
  final _nameCtrl = TextEditingController();
  final _hoursCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _servicesCtrl = TextEditingController();
  final _aboutCtrl = TextEditingController();

  String? _facilityId;
  String _approvalPolicy = 'MANUAL';
  List<Map<String, dynamic>> _departments = const [];
  bool _loading = true;
  bool _saving = false;
  String? _feedback;
  bool _feedbackSuccess = false;

  String get _base => widget.baseUrl ?? ApiConfig.baseUrl;
  http.Client get _http => widget.client ?? http.Client();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _hoursCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _servicesCtrl.dispose();
    _aboutCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _feedback = null;
    });
    try {
      final res = await _http.get(
        Uri.parse('$_base/facilities/my-facility'),
        headers: {'Authorization': 'Bearer ${widget.accessToken}'},
      );
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception(
          (data['error'] as String?) ?? 'Could not load facility settings.',
        );
      }
      final facility =
          (data['facility'] as Map<String, dynamic>?) ?? data;
      final depts = (data['departments'] as List<dynamic>?) ??
          (facility['departments'] as List<dynamic>?) ??
          const [];
      if (!mounted) return;
      setState(() {
        _facilityId = (facility['facilityId'] as String?) ?? widget.facilityId;
        _nameCtrl.text = (facility['name'] as String?) ?? '';
        _hoursCtrl.text = (facility['operatingHours'] as String?) ?? '';
        _phoneCtrl.text = (facility['phone'] as String?) ?? '';
        _emailCtrl.text = (facility['email'] as String?) ?? '';
        _addressCtrl.text = (facility['address'] as String?) ?? '';
        _servicesCtrl.text = (facility['services'] as String?) ?? '';
        _aboutCtrl.text = (facility['about'] as String?) ?? '';
        _approvalPolicy = (facility['approvalPolicy'] as String?) ?? 'MANUAL';
        _departments = depts.whereType<Map<String, dynamic>>().toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _feedback = e.toString().replaceFirst('Exception: ', '');
        _feedbackSuccess = false;
      });
    }
  }

  Future<void> _saveFacility() async {
    final fid = _facilityId;
    if (fid == null || fid.isEmpty) return;
    setState(() {
      _saving = true;
      _feedback = null;
    });
    try {
      final body = <String, dynamic>{
        'name': _nameCtrl.text.trim(),
        'address': _addressCtrl.text.trim(),
        'operatingHours': _hoursCtrl.text.trim().isEmpty
            ? null
            : _hoursCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
        'email': _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
        'services': _servicesCtrl.text.trim().isEmpty
            ? null
            : _servicesCtrl.text.trim(),
        'about': _aboutCtrl.text.trim().isEmpty ? null : _aboutCtrl.text.trim(),
      };
      final res = await _http.patch(
        Uri.parse('$_base/facilities/$fid'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.accessToken}',
        },
        body: jsonEncode(body),
      );
      if (res.statusCode < 200 || res.statusCode >= 300) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        throw Exception(
          (data['error'] as String?) ?? 'Could not save facility settings.',
        );
      }
      if (!mounted) return;
      setState(() {
        _saving = false;
        _feedback = 'Facility settings updated.';
        _feedbackSuccess = true;
      });
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _feedback = e.toString().replaceFirst('Exception: ', '');
        _feedbackSuccess = false;
      });
    }
  }

  void _openAddDepartmentSheet() {
    final fid = _facilityId;
    if (fid == null || fid.isEmpty) return;
    final deptNameCtrl = TextEditingController();
    final deptDescCtrl = TextEditingController();
    bool busy = false;
    String? err;

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final t = Theme.of(ctx).textTheme;
          final c = ctx.colors;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              Space.s16,
              0,
              Space.s16,
              Space.s16 +
                  MediaQuery.viewPaddingOf(ctx).bottom +
                  MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Add department', style: t.titleLarge),
                  const SizedBox(height: Space.s8),
                  if (err != null) ...[
                    AuthFeedbackBanner(message: err!),
                    const SizedBox(height: Space.s8),
                  ],
                  TextField(
                    controller: deptNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Department name',
                      prefixIcon: Icon(Icons.local_hospital_outlined),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: deptDescCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Description (optional)',
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () async {
                            setSheetState(() {
                              busy = true;
                              err = null;
                            });
                            try {
                              final res = await _http.post(
                                Uri.parse('$_base/facilities/$fid/departments'),
                                headers: {
                                  'Content-Type': 'application/json',
                                  'Authorization':
                                      'Bearer ${widget.accessToken}',
                                },
                                body: jsonEncode({
                                  'name': deptNameCtrl.text.trim(),
                                  if (deptDescCtrl.text.trim().isNotEmpty)
                                    'description': deptDescCtrl.text.trim(),
                                }),
                              );
                              if (res.statusCode < 200 ||
                                  res.statusCode >= 300) {
                                final d = jsonDecode(res.body)
                                    as Map<String, dynamic>;
                                throw Exception((d['error'] as String?) ??
                                    'Could not add department.');
                              }
                              if (!ctx.mounted) return;
                              Navigator.of(ctx).pop();
                              setState(() {
                                _feedback =
                                    'Added department ${deptNameCtrl.text.trim()}.';
                                _feedbackSuccess = true;
                              });
                              _load();
                            } catch (e) {
                              setSheetState(() {
                                busy = false;
                                err = e
                                    .toString()
                                    .replaceFirst('Exception: ', '');
                              });
                            }
                          },
                    child: busy
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: c.onBrand,
                            ),
                          )
                        : const Text('Add department'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
        return ListView(
          padding: EdgeInsets.all(edge),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Facility settings', style: t.headlineSmall),
                      const SizedBox(height: Space.s2),
                      Text(
                        'Approval policy: $_approvalPolicy',
                        style: t.bodySmall?.copyWith(color: c.text2),
                      ),
                    ],
                  ),
                ),
                StitchIconButton(
                  tooltip: 'Refresh',
                  onPressed: _load,
                  icon: Icons.refresh_outlined,
                ),
              ],
            ),
            if (_feedback != null) ...[
              const SizedBox(height: Space.s12),
              AuthFeedbackBanner(
                message: _feedback!,
                isSuccess: _feedbackSuccess,
              ),
            ],
            const SizedBox(height: Space.s16),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: Space.s32),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              StitchCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Facility profile', style: t.titleMedium),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(labelText: 'Name'),
                    ),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _addressCtrl,
                      decoration: const InputDecoration(labelText: 'Address'),
                    ),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _hoursCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Operating hours',
                      ),
                    ),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'Phone'),
                    ),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Email'),
                    ),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _servicesCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'Services'),
                    ),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _aboutCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'About'),
                    ),
                    const SizedBox(height: Space.s16),
                    FilledButton(
                      onPressed: _saving ? null : _saveFacility,
                      child: _saving
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: c.onBrand,
                              ),
                            )
                          : const Text('Save changes'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.s20),
              Row(
                children: [
                  Expanded(
                    child: Text('Departments', style: t.titleMedium),
                  ),
                  OutlinedButton.icon(
                    onPressed: _openAddDepartmentSheet,
                    icon: const Icon(Icons.add_outlined),
                    label: const Text('Add department'),
                  ),
                ],
              ),
              const SizedBox(height: Space.s12),
              if (_departments.isEmpty)
                const StitchEmptyState(
                  icon: Icons.domain_outlined,
                  title: 'No departments yet',
                  subtitle: 'Add clinical departments for your facility.',
                )
              else
                for (final dept in _departments)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Space.s8),
                    child: StitchCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (dept['name'] as String?) ?? 'Department',
                            style: t.titleSmall,
                          ),
                          if (dept['description'] is String &&
                              (dept['description'] as String).isNotEmpty) ...[
                            const SizedBox(height: Space.s4),
                            Text(
                              dept['description'] as String,
                              style: t.bodySmall?.copyWith(color: c.text2),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
            ],
          ],
        );
      },
    );
  }
}
