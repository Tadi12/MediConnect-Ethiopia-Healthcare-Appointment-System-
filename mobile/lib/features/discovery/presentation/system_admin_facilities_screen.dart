import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import '../../../core/config/api_config.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../domain/discovery_models.dart';

class SystemAdminFacilitiesScreen extends StatefulWidget {
  const SystemAdminFacilitiesScreen({
    super.key,
    required this.accessToken,
    this.client,
    this.baseUrl,
  });

  final String accessToken;
  final http.Client? client;
  final String? baseUrl;

  @override
  State<SystemAdminFacilitiesScreen> createState() =>
      _SystemAdminFacilitiesScreenState();
}

class _SystemAdminFacilitiesScreenState
    extends State<SystemAdminFacilitiesScreen> {
  List<FacilitySummary> _facilities = const [];
  bool _loading = true;
  String? _feedback;
  bool _feedbackSuccess = false;

  String get _base => widget.baseUrl ?? ApiConfig.baseUrl;
  http.Client get _http => widget.client ?? http.Client();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _feedback = null;
    });
    try {
      final res = await _http.get(
        Uri.parse('$_base/admin/facilities'),
        headers: {'Authorization': 'Bearer ${widget.accessToken}'},
      );
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception(
            (data['error'] as String?) ?? 'Could not load facilities.');
      }
      final raw = (data['items'] as List<dynamic>?) ?? const [];
      if (!mounted) return;
      setState(() {
        _facilities = raw
            .whereType<Map<String, dynamic>>()
            .map(FacilitySummary.fromJson)
            .toList();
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

  Future<void> _verify(String id, String status) async {
    try {
      final res = await _http.patch(
        Uri.parse('$_base/admin/facilities/$id/verify'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.accessToken}',
        },
        body: jsonEncode({'verificationStatus': status}),
      );
      if (res.statusCode < 200 || res.statusCode >= 300) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        throw Exception((data['error'] as String?) ?? 'Could not update.');
      }
      if (!mounted) return;
      setState(() {
        _feedback = 'Facility updated to $status.';
        _feedbackSuccess = true;
      });
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _feedback = e.toString().replaceFirst('Exception: ', '');
        _feedbackSuccess = false;
      });
    }
  }

  Future<void> _setActive(String id, bool isActive) async {
    try {
      final res = await _http.patch(
        Uri.parse('$_base/admin/facilities/$id/active'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.accessToken}',
        },
        body: jsonEncode({'isActive': isActive}),
      );
      if (res.statusCode < 200 || res.statusCode >= 300) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        throw Exception((data['error'] as String?) ?? 'Could not update.');
      }
      if (!mounted) return;
      setState(() {
        _feedback = isActive ? 'Facility activated.' : 'Facility deactivated.';
        _feedbackSuccess = true;
      });
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _feedback = e.toString().replaceFirst('Exception: ', '');
        _feedbackSuccess = false;
      });
    }
  }

  void _openAssignAdminSheet(FacilitySummary facility) {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final passCtrl = TextEditingController();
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
                  Text('Assign admin · ${facility.name}', style: t.titleLarge),
                  const SizedBox(height: Space.s8),
                  if (err != null) ...[
                    AuthFeedbackBanner(message: err!),
                    const SizedBox(height: Space.s8),
                  ],
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Full name'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Ethiopian phone (+251... or 09...)',
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password (min 8 chars)',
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
                                Uri.parse(
                                  '$_base/admin/facilities/${facility.facilityId}/assign-admin',
                                ),
                                headers: {
                                  'Content-Type': 'application/json',
                                  'Authorization':
                                      'Bearer ${widget.accessToken}',
                                },
                                body: jsonEncode({
                                  'fullName': nameCtrl.text.trim(),
                                  'email': emailCtrl.text.trim(),
                                  'phone': phoneCtrl.text.trim(),
                                  'password': passCtrl.text,
                                }),
                              );
                              if (res.statusCode < 200 ||
                                  res.statusCode >= 300) {
                                final d = jsonDecode(res.body)
                                    as Map<String, dynamic>;
                                throw Exception((d['error'] as String?) ??
                                    'Could not assign admin.');
                              }
                              if (!ctx.mounted) return;
                              Navigator.of(ctx).pop();
                              setState(() {
                                _feedback =
                                    'Assigned admin to ${facility.name}.';
                                _feedbackSuccess = true;
                              });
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
                        : const Text('Assign admin'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openRegisterFacilitySheet() {
    final nameCtrl = TextEditingController();
    final typeCtrl = TextEditingController(text: 'Private General Hospital');
    final regionCtrl = TextEditingController(text: 'Addis Ababa');
    final cityCtrl = TextEditingController(text: 'Addis Ababa');
    final addressCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final hoursCtrl = TextEditingController(text: 'Mon-Sat 08:00-17:00');
    final servicesCtrl = TextEditingController();
    final aboutCtrl = TextEditingController();
    final adminNameCtrl = TextEditingController();
    final adminEmailCtrl = TextEditingController();
    final adminPhoneCtrl = TextEditingController();
    final adminPassCtrl = TextEditingController();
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
                  Text('Register healthcare facility', style: t.titleLarge),
                  const SizedBox(height: Space.s8),
                  if (err != null) ...[
                    AuthFeedbackBanner(message: err!),
                    const SizedBox(height: Space.s8),
                  ],
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Facility name'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: typeCtrl,
                    decoration: const InputDecoration(labelText: 'Facility type'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: regionCtrl,
                    decoration: const InputDecoration(labelText: 'Region'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: cityCtrl,
                    decoration: const InputDecoration(labelText: 'City'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: addressCtrl,
                    decoration: const InputDecoration(labelText: 'Address'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: phoneCtrl,
                    decoration: const InputDecoration(labelText: 'Phone'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(labelText: 'Facility email'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: hoursCtrl,
                    decoration: const InputDecoration(labelText: 'Operating hours'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: servicesCtrl,
                    decoration: const InputDecoration(labelText: 'Healthcare services'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: aboutCtrl,
                    decoration: const InputDecoration(labelText: 'About facility'),
                  ),
                  const SizedBox(height: Space.s16),
                  Text('Initial Facility Administrator', style: t.titleSmall),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: adminNameCtrl,
                    decoration: const InputDecoration(labelText: 'Admin full name'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: adminEmailCtrl,
                    decoration: const InputDecoration(labelText: 'Admin email'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: adminPhoneCtrl,
                    decoration: const InputDecoration(labelText: 'Admin phone'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: adminPassCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Admin password'),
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
                              final body = <String, dynamic>{
                                'name': nameCtrl.text.trim(),
                                'facilityType': typeCtrl.text.trim(),
                                'region': regionCtrl.text.trim(),
                                'city': cityCtrl.text.trim(),
                                'address': addressCtrl.text.trim(),
                                if (phoneCtrl.text.trim().isNotEmpty)
                                  'phone': phoneCtrl.text.trim(),
                                if (emailCtrl.text.trim().isNotEmpty)
                                  'email': emailCtrl.text.trim(),
                                if (hoursCtrl.text.trim().isNotEmpty)
                                  'operatingHours': hoursCtrl.text.trim(),
                                if (servicesCtrl.text.trim().isNotEmpty)
                                  'services': servicesCtrl.text.trim(),
                                if (aboutCtrl.text.trim().isNotEmpty)
                                  'about': aboutCtrl.text.trim(),
                                if (adminEmailCtrl.text.trim().isNotEmpty)
                                  'admin': {
                                    'fullName': adminNameCtrl.text.trim(),
                                    'email': adminEmailCtrl.text.trim(),
                                    'phone': adminPhoneCtrl.text.trim(),
                                    'password': adminPassCtrl.text,
                                  },
                              };
                              final res = await _http.post(
                                Uri.parse('$_base/facilities'),
                                headers: {
                                  'Content-Type': 'application/json',
                                  'Authorization': 'Bearer ${widget.accessToken}',
                                },
                                body: jsonEncode(body),
                              );
                              if (res.statusCode < 200 || res.statusCode >= 300) {
                                final d = jsonDecode(res.body)
                                    as Map<String, dynamic>;
                                throw Exception((d['error'] as String?) ??
                                    'Could not register facility.');
                              }
                              if (!ctx.mounted) return;
                              Navigator.of(ctx).pop();
                              setState(() {
                                _feedback =
                                    'Registered ${nameCtrl.text.trim()}.';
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
                        : const Text('Register facility'),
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Platform facilities', style: t.headlineSmall),
                      const SizedBox(height: Space.s2),
                      Text(
                        'System Administrator · Platform overview',
                        style: t.bodySmall?.copyWith(color: c.text2),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_outlined),
                ),
              ],
            ),
            const SizedBox(height: Space.s12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(Space.s16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(Space.s12),
                      decoration: BoxDecoration(
                        color: c.bg,
                        borderRadius: Radii.md,
                        border: Border.all(color: c.borderSubtle),
                      ),
                      child: Icon(
                        Icons.apartment_outlined,
                        size: 24,
                        color: c.brand,
                      ),
                    ),
                    const SizedBox(width: Space.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total healthcare facilities',
                            style: t.labelMedium?.copyWith(color: c.text2),
                          ),
                          const SizedBox(height: Space.s2),
                          Text(
                            '${_facilities.length}',
                            style: t.headlineSmall?.copyWith(
                              fontFeatures: AppType.tabular,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Space.s12),
            FilledButton.icon(
              onPressed: _openRegisterFacilitySheet,
              icon: const Icon(Icons.add_business_outlined),
              label: const Text('Register facility & admin'),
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
            else
              for (final f in _facilities)
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.s12),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(Space.s16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(f.name, style: t.titleMedium),
                          const SizedBox(height: Space.s4),
                          Text(
                            '${f.facilityType} · ${f.city}',
                            style: t.bodyMedium?.copyWith(color: c.text2),
                          ),
                          const SizedBox(height: Space.s12),
                          Wrap(
                            spacing: Space.s8,
                            runSpacing: Space.s8,
                            children: [
                              OutlinedButton(
                                onPressed: () => _verify(f.facilityId, 'VERIFIED'),
                                child: const Text('Verify'),
                              ),
                              OutlinedButton(
                                onPressed: () =>
                                    _verify(f.facilityId, 'SUSPENDED'),
                                child: const Text('Suspend'),
                              ),
                              OutlinedButton(
                                onPressed: () => _setActive(f.facilityId, true),
                                child: const Text('Activate'),
                              ),
                              OutlinedButton(
                                onPressed: () =>
                                    _setActive(f.facilityId, false),
                                child: const Text('Deactivate'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => _openAssignAdminSheet(f),
                                icon: const Icon(Icons.person_add_outlined),
                                label: const Text('Assign admin'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}
