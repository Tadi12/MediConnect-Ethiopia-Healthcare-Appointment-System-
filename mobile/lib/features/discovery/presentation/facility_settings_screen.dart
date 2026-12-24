import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../../../core/utils/error_message.dart';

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
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _categoryCtrl = TextEditingController();
  final _regionCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _subCityCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _hoursCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _logoUrlCtrl = TextEditingController();
  final _servicesCtrl = TextEditingController();
  final _aboutCtrl = TextEditingController();

  String? _facilityId;
  String _verificationStatus = 'PENDING';
  String _approvalPolicy = 'MANUAL';
  bool _isListed = false;
  bool _loading = true;
  bool _saving = false;
  bool _savingFromBottom = false;
  String? _feedback;
  bool _feedbackSuccess = false;
  http.Client? _ownedClient;

  String get _base => widget.baseUrl ?? ApiConfig.baseUrl;
  http.Client get _http => widget.client ?? (_ownedClient ??= http.Client());

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant FacilitySettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.facilityId != widget.facilityId) _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _categoryCtrl.dispose();
    _regionCtrl.dispose();
    _cityCtrl.dispose();
    _subCityCtrl.dispose();
    _addressCtrl.dispose();
    _hoursCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _logoUrlCtrl.dispose();
    _servicesCtrl.dispose();
    _aboutCtrl.dispose();
    _ownedClient?.close();
    super.dispose();
  }

  Future<void> _load({bool clearFeedback = true}) async {
    setState(() {
      _loading = true;
      if (clearFeedback) _feedback = null;
    });
    try {
      final res = await _http.get(
        Uri.parse('$_base/facilities/my-facility'),
        headers: {'Authorization': 'Bearer ${widget.accessToken}'},
      );
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception(
          (data['error'] as String?) ?? 'Could not load facility profile.',
        );
      }
      final facility = (data['facility'] as Map<String, dynamic>?) ?? data;
      if (!mounted) return;
      setState(() {
        _facilityId = (facility['facilityId'] as String?) ?? widget.facilityId;
        _nameCtrl.text = (facility['name'] as String?) ?? '';
        _categoryCtrl.text = (facility['facilityType'] as String?) ?? '';
        _regionCtrl.text = (facility['region'] as String?) ?? '';
        _cityCtrl.text = (facility['city'] as String?) ?? '';
        _subCityCtrl.text = (facility['subCity'] as String?) ?? '';
        _addressCtrl.text = (facility['address'] as String?) ?? '';
        _hoursCtrl.text = (facility['operatingHours'] as String?) ?? '';
        _phoneCtrl.text = (facility['phone'] as String?) ?? '';
        _emailCtrl.text = (facility['email'] as String?) ?? '';
        _logoUrlCtrl.text = (facility['logoUrl'] as String?) ?? '';
        _servicesCtrl.text = (facility['services'] as String?) ?? '';
        _aboutCtrl.text = (facility['about'] as String?) ?? '';
        _approvalPolicy = (facility['approvalPolicy'] as String?) ?? 'MANUAL';
        _verificationStatus =
            (facility['verificationStatus'] as String?) ?? 'PENDING';
        _isListed =
            (facility['isActive'] as bool? ?? false) &&
            _verificationStatus == 'VERIFIED';
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _feedback = errorMessageOf(error);
        _feedbackSuccess = false;
      });
    }
  }

  Future<void> _saveFacility({bool fromBottom = false}) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final facilityId = _facilityId;
    if (facilityId == null || facilityId.isEmpty || _saving) return;
    setState(() {
      _saving = true;
      _savingFromBottom = fromBottom;
      _feedback = null;
    });
    try {
      final body = <String, dynamic>{
        'name': _nameCtrl.text.trim(),
        'facilityType': _categoryCtrl.text.trim(),
        'region': _regionCtrl.text.trim(),
        'city': _cityCtrl.text.trim(),
        'subCity': _nullable(_subCityCtrl.text),
        'address': _addressCtrl.text.trim(),
        'operatingHours': _nullable(_hoursCtrl.text),
        'phone': _nullable(_phoneCtrl.text),
        'email': _nullable(_emailCtrl.text),
        'logoUrl': _nullable(_logoUrlCtrl.text),
        'services': _nullable(_servicesCtrl.text),
        'about': _nullable(_aboutCtrl.text),
        'approvalPolicy': _approvalPolicy,
      };
      final res = await _http.patch(
        Uri.parse('$_base/facilities/$facilityId'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.accessToken}',
        },
        body: jsonEncode(body),
      );
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception(
          (data['error'] as String?) ?? 'Could not save facility profile.',
        );
      }
      if (!mounted) return;
      setState(() {
        _saving = false;
        _savingFromBottom = false;
        _feedback = 'Facility profile updated.';
        _feedbackSuccess = true;
      });
      await _load(clearFeedback: false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _savingFromBottom = false;
        _feedback = errorMessageOf(error);
        _feedbackSuccess = false;
      });
    }
  }

  String? _nullable(String value) => value.trim().isEmpty ? null : value.trim();

  Widget _field(
    String label, {
    required TextEditingController controller,
    IconData? icon,
    TextInputType? keyboardType,
    int maxLines = 1,
    int? maxLength,
    String? Function(String?)? validator,
    TextCapitalization capitalization = TextCapitalization.none,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textCapitalization: capitalization,
      maxLines: maxLines,
      maxLength: maxLength,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: icon == null ? null : Icon(icon),
        alignLabelWithHint: maxLines > 1,
      ),
    );
  }

  Widget _section(BuildContext context, String title, Widget child) {
    final t = Theme.of(context).textTheme;
    return StitchCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: t.titleMedium),
          const SizedBox(height: Space.s16),
          child,
        ],
      ),
    );
  }

  Widget _profileStatus(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final logoUrl = _logoUrlCtrl.text.trim();
    final verificationLabel = switch (_verificationStatus) {
      'VERIFIED' => 'EFDA verified',
      'PENDING' => 'Verification pending',
      'SUSPENDED' => 'Verification suspended',
      'REJECTED' => 'Verification rejected',
      _ => 'Verification status unavailable',
    };
    return StitchCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: Radii.md,
            child: SizedBox.square(
              dimension: 64,
              child: logoUrl.isEmpty
                  ? ColoredBox(
                      color: c.primaryContainer,
                      child: Icon(
                        Icons.local_hospital_outlined,
                        color: c.brand,
                        size: 30,
                      ),
                    )
                  : Image.network(
                      logoUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => ColoredBox(
                        color: c.primaryContainer,
                        child: Icon(
                          Icons.local_hospital_outlined,
                          color: c.brand,
                          size: 30,
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(width: Space.s16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _nameCtrl.text.isEmpty
                      ? 'Healthcare facility'
                      : _nameCtrl.text,
                  style: t.titleLarge,
                ),
                const SizedBox(height: Space.s4),
                Text(
                  [
                    _subCityCtrl.text,
                    _cityCtrl.text,
                    _regionCtrl.text,
                  ].where((part) => part.trim().isNotEmpty).join(', '),
                  style: t.bodyMedium?.copyWith(color: c.text2),
                ),
                const SizedBox(height: Space.s12),
                Wrap(
                  spacing: Space.s12,
                  runSpacing: Space.s8,
                  children: [
                    _statusInfo(
                      context,
                      _verificationStatus == 'VERIFIED'
                          ? Icons.verified_outlined
                          : Icons.pending_outlined,
                      verificationLabel,
                      _verificationStatus == 'VERIFIED' ? c.success : c.text2,
                    ),
                    _statusInfo(
                      context,
                      _isListed
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      _isListed
                          ? 'Listed in patient search'
                          : 'Not listed in patient search',
                      _isListed ? c.success : c.text2,
                    ),
                    _statusInfo(
                      context,
                      Icons.event_available_outlined,
                      'Approval policy: $_approvalPolicy',
                      c.text2,
                    ),
                  ],
                ),
                if (_facilityId != null) ...[
                  const SizedBox(height: Space.s8),
                  Text(
                    'Facility ID: ${_facilityId!}',
                    style: AppType.mono(context, color: c.text3),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusInfo(
    BuildContext context,
    IconData icon,
    String label,
    Color color,
  ) {
    final t = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: Space.s4),
        Text(label, style: t.bodySmall?.copyWith(color: color)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 960;
        final edge = wide ? Space.s24 : Space.s16;
        final identity = _section(
          context,
          'General and contact information',
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(
                'Facility name',
                controller: _nameCtrl,
                icon: Icons.local_hospital_outlined,
                capitalization: TextCapitalization.words,
                validator: (v) => v == null || v.trim().length < 2
                    ? 'Enter a facility name.'
                    : null,
              ),
              const SizedBox(height: Space.s12),
              _field(
                'Facility category',
                controller: _categoryCtrl,
                icon: Icons.category_outlined,
                capitalization: TextCapitalization.words,
                maxLength: 80,
                validator: (v) => v == null || v.trim().length < 2
                    ? 'Enter a category.'
                    : null,
              ),
              const SizedBox(height: Space.s12),
              if (wide)
                Row(
                  children: [
                    Expanded(
                      child: _field(
                        'Region',
                        controller: _regionCtrl,
                        maxLength: 100,
                        validator: (v) => v == null || v.trim().length < 2
                            ? 'Enter a region.'
                            : null,
                      ),
                    ),
                    const SizedBox(width: Space.s12),
                    Expanded(
                      child: _field(
                        'City',
                        controller: _cityCtrl,
                        maxLength: 100,
                        validator: (v) => v == null || v.trim().length < 2
                            ? 'Enter a city.'
                            : null,
                      ),
                    ),
                  ],
                )
              else ...[
                _field(
                  'Region',
                  controller: _regionCtrl,
                  maxLength: 100,
                  validator: (v) => v == null || v.trim().length < 2
                      ? 'Enter a region.'
                      : null,
                ),
                const SizedBox(height: Space.s12),
                _field(
                  'City',
                  controller: _cityCtrl,
                  maxLength: 100,
                  validator: (v) =>
                      v == null || v.trim().length < 2 ? 'Enter a city.' : null,
                ),
              ],
              const SizedBox(height: Space.s12),
              _field(
                'Sub-city',
                controller: _subCityCtrl,
                icon: Icons.location_city_outlined,
                maxLength: 100,
              ),
              const SizedBox(height: Space.s12),
              _field(
                'Street address',
                controller: _addressCtrl,
                icon: Icons.place_outlined,
                maxLines: 2,
                validator: (v) => v == null || v.trim().length < 3
                    ? 'Enter the facility address.'
                    : null,
              ),
            ],
          ),
        );
        final contact = _section(
          context,
          'Public contact',
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(
                'Primary phone',
                controller: _phoneCtrl,
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                maxLength: 20,
              ),
              const SizedBox(height: Space.s12),
              _field(
                'Official contact email',
                controller: _emailCtrl,
                icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
                validator: (v) =>
                    v != null &&
                        v.trim().isNotEmpty &&
                        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                            .hasMatch(v.trim())
                    ? 'Enter a valid email address.'
                    : null,
              ),
              const SizedBox(height: Space.s12),
              _field(
                'Facility logo URL',
                controller: _logoUrlCtrl,
                icon: Icons.image_outlined,
                keyboardType: TextInputType.url,
                maxLength: 2000,
              ),
              const SizedBox(height: Space.s4),
              Text(
                'Paste a public image URL. The current API does not accept image uploads.',
                style: t.bodySmall?.copyWith(color: c.text2),
              ),
              const SizedBox(height: Space.s16),
              Text('Directory visibility', style: t.titleSmall),
              const SizedBox(height: Space.s4),
              Text(
                _isListed
                    ? 'This facility is currently listed in patient search.'
                    : 'This facility is not currently listed in patient search.',
                style: t.bodySmall?.copyWith(color: c.text2),
              ),
            ],
          ),
        );
        final hours = _section(
          context,
          'Operating hours',
          _field(
            'Hours and emergency coverage',
            controller: _hoursCtrl,
            icon: Icons.schedule_outlined,
            maxLines: 3,
            maxLength: 150,
          ),
        );
        final overview = _section(
          context,
          'Hospital overview and services',
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(
                'Public hospital overview',
                controller: _aboutCtrl,
                maxLines: 4,
                maxLength: 3000,
              ),
              const SizedBox(height: Space.s12),
              _field(
                'Services',
                controller: _servicesCtrl,
                maxLines: 3,
                maxLength: 2000,
              ),
            ],
          ),
        );

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1240),
            child: RefreshIndicator(
              onRefresh: () => _load(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.all(edge),
                children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Facility profile', style: t.headlineSmall),
                          const SizedBox(height: Space.s4),
                          Text(
                            'Update public directory information, contact details, and operating hours.',
                            style: t.bodyMedium?.copyWith(color: c.text2),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: appStringsOf(context).t('Refresh profile'),
                      onPressed: _loading || _saving ? null : _load,
                      icon: const Icon(Icons.refresh_outlined),
                    ),
                    if (wide) ...[
                      const SizedBox(width: Space.s8),
                      FilledButton.icon(
                        onPressed: _saving || _loading
                            ? null
                            : () => _saveFacility(),
                        icon: _saving && !_savingFromBottom
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(
                          _saving && !_savingFromBottom
                              ? 'Saving changes'
                              : 'Save profile changes',
                        ),
                      ),
                    ],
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
                  const StitchSkeletonCard()
                else
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _profileStatus(context),
                        const SizedBox(height: Space.s16),
                        if (wide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: identity),
                              const SizedBox(width: Space.s16),
                              Expanded(child: contact),
                            ],
                          )
                        else ...[
                          identity,
                          const SizedBox(height: Space.s12),
                          contact,
                        ],
                        const SizedBox(height: Space.s12),
                        if (wide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: hours),
                              const SizedBox(width: Space.s16),
                              Expanded(child: overview),
                            ],
                          )
                        else ...[
                          hours,
                          const SizedBox(height: Space.s12),
                          overview,
                        ],
                        const SizedBox(height: Space.s12),
                        _section(
                          context,
                          'Booking approval policy',
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Choose how new appointments are handled.',
                                style: t.bodySmall?.copyWith(color: c.text2),
                              ),
                              const SizedBox(height: Space.s12),
                              DropdownButtonFormField<String>(
                                // ignore: deprecated_member_use
                                value: _approvalPolicy,
                                decoration: const InputDecoration(
                                  labelText: 'Approval policy',
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'MANUAL',
                                    child: Text('Reception review'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'AUTO_CONFIRM',
                                    child: Text('Instant confirmation'),
                                  ),
                                ],
                                onChanged: _saving || _loading
                                    ? null
                                    : (value) {
                                        if (value == null) return;
                                        setState(() => _approvalPolicy = value);
                                      },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: Space.s16),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton.icon(
                            onPressed: _saving || _loading
                                ? null
                                : () => _saveFacility(fromBottom: true),
                            icon: _saving && _savingFromBottom
                                ? const SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.save_outlined),
                            label: Text(
                              _saving && _savingFromBottom
                                  ? 'Saving changes'
                                  : 'Save profile changes',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              ),
            ),
          ),
        );
      },
    );
  }
}
