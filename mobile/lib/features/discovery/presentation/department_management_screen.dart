import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../core/config/api_config.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../../../../core/utils/error_message.dart';

class _Department {
  const _Department({
    required this.id,
    required this.facilityId,
    required this.name,
    required this.isActive,
    this.description,
    this.doctorCount = 0,
  });

  final String id;
  final String facilityId;
  final String name;
  final String? description;
  final bool isActive;
  final int doctorCount;

  factory _Department.fromJson(Map<String, dynamic> json) => _Department(
        id: json['departmentId'] as String,
        facilityId: json['facilityId'] as String,
        name: json['name'] as String,
        description: json['description'] as String?,
        isActive: json['isActive'] as bool? ?? true,
        doctorCount: (json['doctorCount'] as num?)?.toInt() ?? 0,
      );
}

class DepartmentManagementScreen extends StatefulWidget {
  const DepartmentManagementScreen({
    super.key,
    required this.accessToken,
    required this.facilityId,
    this.client,
    this.baseUrl,
    this.onOpenNotifications,
    this.hasUnreadNotifications = false,
  });

  final String accessToken;
  final String facilityId;
  final http.Client? client;
  final String? baseUrl;
  final VoidCallback? onOpenNotifications;
  final bool hasUnreadNotifications;

  @override
  State<DepartmentManagementScreen> createState() => _DepartmentManagementScreenState();
}

class _DepartmentManagementScreenState extends State<DepartmentManagementScreen> {
  final _searchController = TextEditingController();
  List<_Department> _departments = const [];
  bool _loading = true;
  String? _error;
  http.Client? _ownedClient;

  http.Client get _client => widget.client ?? (_ownedClient ??= http.Client());
  String get _base => widget.baseUrl ?? ApiConfig.baseUrl;

  List<_Department> get _visibleDepartments {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return _departments;
    return _departments.where((department) =>
        department.name.toLowerCase().contains(query) ||
        (department.description ?? '').toLowerCase().contains(query)).toList();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant DepartmentManagementScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.facilityId != widget.facilityId) _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _ownedClient?.close();
    super.dispose();
  }

  Future<Map<String, dynamic>> _request(Uri uri, {String method = 'GET', Map<String, dynamic>? body}) async {
    final headers = {
      'Authorization': 'Bearer ${widget.accessToken}',
      if (body != null) 'Content-Type': 'application/json',
    };
    final response = switch (method) {
      'POST' => await _client.post(uri, headers: headers, body: jsonEncode(body)),
      'PATCH' => await _client.patch(uri, headers: headers, body: jsonEncode(body)),
      _ => await _client.get(uri, headers: headers),
    };
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception((data['error'] as String?) ?? 'Department request failed.');
    }
    return data;
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final data = await _request(Uri.parse('$_base/facilities/${widget.facilityId}/departments'));
      final raw = (data['items'] as List<dynamic>?) ?? const [];
      if (!mounted) return;
      setState(() {
        _departments = raw.whereType<Map<String, dynamic>>().map(_Department.fromJson).toList();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() { _loading = false; _error = errorMessageOf(error); });
    }
  }

  Future<void> _editDepartment({_Department? department}) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: department?.name ?? '');
    final descriptionController = TextEditingController(text: department?.description ?? '');
    var saving = false;
    String? error;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, setDialogState) {
        final t = Theme.of(context).textTheme;
        final c = context.colors;
        return AlertDialog(
          title: Text(department == null ? 'Add department' : 'Edit department'),
          content: SizedBox(
            width: 480,
            child: Form(key: formKey, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Departments organize doctors and appointment discovery at your facility.', style: t.bodySmall?.copyWith(color: c.text2)),
              if (error != null) ...[const SizedBox(height: Space.s12), AuthFeedbackBanner(message: error!)],
              const SizedBox(height: Space.s16),
              TextFormField(
                controller: nameController,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Department name', prefixIcon: Icon(Icons.domain_outlined)),
                validator: (value) => (value == null || value.trim().length < 2) ? 'Enter at least 2 characters.' : null,
              ),
              const SizedBox(height: Space.s12),
              TextFormField(controller: descriptionController, maxLines: 3, maxLength: 1000, decoration: const InputDecoration(labelText: 'Description (optional)')),
            ]))),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.of(dialogContext).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: saving ? null : () async {
                if (!(formKey.currentState?.validate() ?? false)) return;
                setDialogState(() { saving = true; error = null; });
                try {
                  final path = '$_base/facilities/${widget.facilityId}/departments${department == null ? '' : '/${department.id}'}';
                  await _request(Uri.parse(path), method: department == null ? 'POST' : 'PATCH', body: {
                    'name': nameController.text.trim(),
                    'description': descriptionController.text.trim(),
                  });
                  if (!dialogContext.mounted) return;
                  Navigator.of(dialogContext).pop();
                  await _load();
                } catch (e) {
                  setDialogState(() { saving = false; error = errorMessageOf(e); });
                }
              },
              child: saving ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(department == null ? 'Add department' : 'Save changes'),
            ),
          ],
        );
      }),
    );
    nameController.dispose();
    descriptionController.dispose();
  }

  Future<void> _toggleActive(_Department department) async {
    try {
      await _request(
        Uri.parse('$_base/facilities/${widget.facilityId}/departments/${department.id}'),
        method: 'PATCH',
        body: {'isActive': !department.isActive},
      );
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${department.name} ${department.isActive ? 'paused' : 'activated'}.'),
          duration: const Duration(milliseconds: 1500),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessageOf(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return LayoutBuilder(builder: (context, constraints) {
      final s = AppStrings(context.watch<AppSettingsCubit>().state.language);
      final wide = constraints.maxWidth >= 850;
      final departments = _visibleDepartments;
      final activeCount = _departments.where((department) => department.isActive).length;
      final pausedCount = _departments.length - activeCount;
      final doctorCount = _departments.fold<int>(0, (sum, department) => sum + department.doctorCount);
      return MediConnectTealPage(
        header: MediConnectTealHeader(
          title: s.t('Department management'),
          subtitle: s.pick(
            en: 'Organize clinical services and manage department availability.',
            am: 'የክሊኒክ አገልግሎቶችን ያደራጁ እና የክፍሎችን ተገኝነት ያስተዳድሩ።',
            om: 'Tajaajiloota yaalaa qindeessaa fi argama kutaalee bulchaa.',
            ti: 'ክሊኒካዊ ኣገልግሎታት ኣወዳድቡን ተረኽቦ ክፍልታት ኣመሓድሩን።',
          ),
          onOpenNotifications: widget.onOpenNotifications,
          hasUnreadNotifications: widget.hasUnreadNotifications,
          actions: [
            StitchIconButton(
              tooltip: s.t('Refresh'),
              onPressed: _loading ? null : _load,
              icon: Icons.refresh_outlined,
              onTeal: true,
              visualSize: 40,
              iconSize: 20,
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1240),
            child: Padding(
              padding: EdgeInsets.all(wide ? Space.s24 : Space.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
          const SizedBox(height: Space.s20),
          LayoutBuilder(
            builder: (context, metricBox) {
              final cols = metricBox.maxWidth >= 600
                  ? 4
                  : metricBox.maxWidth >= 260
                  ? 2
                  : 1;
              final itemWidth =
                  (metricBox.maxWidth - Space.s12 * (cols - 1)) / cols;
              return Wrap(
                spacing: Space.s12,
                runSpacing: Space.s12,
                children: [
                  SizedBox(
                    width: itemWidth,
                    child: _metric(
                      context,
                      'Departments',
                      _departments.length,
                      Icons.domain_outlined,
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: _metric(
                      context,
                      'Active',
                      activeCount,
                      Icons.check_circle_outline,
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: _metric(
                      context,
                      'Paused',
                      pausedCount,
                      Icons.pause_circle_outline,
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: _metric(
                      context,
                      'Doctors assigned',
                      doctorCount,
                      Icons.medical_services_outlined,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: Space.s20),
          Wrap(
            spacing: Space.s12,
            runSpacing: Space.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: wide ? 440 : double.infinity,
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Search departments',
                    prefixIcon: Icon(Icons.search_outlined),
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: () => _editDepartment(),
                icon: const Icon(Icons.add_outlined),
                label: Text(
                  s.pick(
                    en: 'Add department',
                    am: 'ክፍል ያክሉ',
                    om: 'Kutaa dabali',
                    ti: 'ክፍሊ ወስኽ',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s16),
          if (_error != null)
            StitchErrorState(
              title: s.pick(
                en: 'Could not load departments',
                am: 'ክፍሎችን መጫን አልተቻለም',
                om: 'Kutaalee fe\'uun hin danda\'amne',
                ti: 'ክፍልታት ምጽዓን ኣይተኻእለን',
              ),
              message: _error!,
              icon: Icons.wifi_off_rounded,
              retryLabel: s.t('Retry connection'),
              onRetry: _load,
            )
          else if (_loading)
            const StitchSkeletonCard()
          else if (departments.isEmpty)
            StitchEmptyState(
              icon: _departments.isEmpty ? Icons.domain_outlined : Icons.search_off_outlined,
              title: _departments.isEmpty
                  ? s.pick(
                      en: 'No departments yet',
                      am: 'እስካሁን ምንም ክፍል የለም',
                      om: 'Hanga ammaatti kutaan hin jiru',
                      ti: 'ክሳብ ሕጂ ክፍሊ የለን',
                    )
                  : s.pick(
                      en: 'No matching departments',
                      am: 'የሚመሳሰል ክፍል የለም',
                      om: 'Kutaan walsimu hin jiru',
                      ti: 'ዝሰማማዕ ክፍሊ የለን',
                    ),
              subtitle: _departments.isEmpty
                  ? s.pick(
                      en: 'Add the clinical departments that patients can book.',
                      am: 'ታካሚዎች ቀጠሮ ሊይዙባቸው የሚችሉ ክፍሎችን ያክሉ።',
                      om: 'Kutaalee yaalaa dhukkubsattoonni beellama qabachuu danda\'an dabalaa.',
                      ti: 'ሕሙማት ቆጸራ ክሕዙሎም ዝኽእሉ ክፍልታት ወስኹ።',
                    )
                  : s.pick(
                      en: 'Try another search term.',
                      am: 'ሌላ የፍለጋ ቃል ይሞክሩ።',
                      om: 'Jecha barbaachaa biraa yaalaa.',
                      ti: 'ካልእ ናይ ምድላይ ቃል ፈትኑ።',
                    ),
              actionLabel: _departments.isEmpty
                  ? s.pick(
                      en: 'Add department',
                      am: 'ክፍል ያክሉ',
                      om: 'Kutaa dabali',
                      ti: 'ክፍሊ ወስኽ',
                    )
                  : null,
              onAction: _departments.isEmpty ? () => _editDepartment() : null,
            )
          else if (wide)
            for (var i = 0; i < departments.length; i += 2) ...[
              if (i > 0) const SizedBox(height: Space.s12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _departmentCard(context, departments[i])),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: i + 1 < departments.length
                        ? _departmentCard(context, departments[i + 1])
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ]
          else
            for (var i = 0; i < departments.length; i++) ...[
              if (i > 0) const SizedBox(height: Space.s12),
              _departmentCard(context, departments[i]),
            ],
        ]),
      ))),);
    });
  }

  Widget _metric(BuildContext context, String label, int value, IconData icon) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: c.surface1, borderRadius: Radii.md, border: Border.all(color: c.borderSubtle)),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: Space.s12, vertical: Space.s12), child: Row(children: [
        Icon(icon, color: c.brand, size: 20),
        const SizedBox(width: Space.s12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value.toString(), style: t.titleMedium?.copyWith(fontFeatures: AppType.tabular)),
          Text(label, style: t.bodySmall?.copyWith(color: c.text2)),
        ])),
      ])),
    );
  }

  Widget _departmentCard(BuildContext context, _Department department) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Card(child: Padding(padding: const EdgeInsets.all(Space.s16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Text(department.name, style: t.titleLarge)),
        const SizedBox(width: Space.s8),
        Icon(department.isActive ? Icons.check_circle_outline : Icons.pause_circle_outline, color: department.isActive ? c.success : c.text3, size: 20),
        const SizedBox(width: Space.s4),
        Text(department.isActive ? 'Active' : 'Paused', style: t.bodySmall?.copyWith(color: department.isActive ? c.success : c.text2)),
      ]),
      if (department.description?.isNotEmpty == true) ...[
        const SizedBox(height: Space.s8),
        Text(department.description!, style: t.bodyMedium?.copyWith(color: c.text2)),
      ],
      const SizedBox(height: Space.s12),
      Row(children: [
        Icon(Icons.medical_services_outlined, size: 18, color: c.text2),
        const SizedBox(width: Space.s8),
        Expanded(child: Text(department.doctorCount.toString() + (department.doctorCount == 1 ? ' doctor assigned' : ' doctors assigned'), style: t.bodySmall?.copyWith(color: c.text2))),
      ]),
      const SizedBox(height: Space.s8),
      Wrap(spacing: Space.s8, runSpacing: Space.s4, children: [
        TextButton(onPressed: () => _editDepartment(department: department), child: const Text('Edit')),
        TextButton(onPressed: () => _toggleActive(department), child: Text(department.isActive ? 'Pause' : 'Activate')),
      ]),
    ])));
  }
}
