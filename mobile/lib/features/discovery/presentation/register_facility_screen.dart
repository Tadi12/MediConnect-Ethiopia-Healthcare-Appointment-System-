import 'dart:convert';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../../../core/utils/error_message.dart';

class RegisterFacilityScreen extends StatefulWidget {
  const RegisterFacilityScreen({
    super.key,
    required this.accessToken,
    this.baseUrl,
    this.client,
  });

  final String accessToken;
  final String? baseUrl;
  final http.Client? client;

  @override
  State<RegisterFacilityScreen> createState() => _RegisterFacilityScreenState();
}

class _RegisterFacilityScreenState extends State<RegisterFacilityScreen> {
  static const _steps = [
    'Basic Info',
    'Location',
    'Facility Admin',
    'Departments',
    'Review & Activate',
  ];
  static const _types = [
    'General Hospital',
    'Specialized Referral Hospital',
    'Specialty Clinic',
    'Primary Health Center',
  ];
  static const _regions = [
    'Addis Ababa',
    'Afar',
    'Amhara',
    'Benishangul-Gumuz',
    'Central Ethiopia',
    'Dire Dawa',
    'Gambela',
    'Harari',
    'Oromia',
    'Sidama',
    'Somali',
    'South Ethiopia',
    'South West Ethiopia',
    'Tigray',
  ];
  static const _departmentOptions = [
    'Internal Medicine',
    'Pediatrics',
    'OB-GYN',
    'Cardiology',
    'General Surgery',
    '24/7 Emergency',
  ];

  final _formKey = GlobalKey<FormState>();
  late final http.Client _ownedClient = http.Client();
  int _step = 0;
  bool _submitting = false;
  String? _error;
  String _facilityType = _types.first;
  String _region = 'Addis Ababa';
  final Set<String> _departments = {};
  Uint8List? _coverImageBytes;
  String? _coverImageMime;
  String? _coverImageName;
  final _name = TextEditingController();
  final _nameAm = TextEditingController();
  final _license = TextEditingController();
  final _facilityEmail = TextEditingController();
  final _facilityPhone = TextEditingController();
  final _city = TextEditingController();
  final _subCity = TextEditingController();
  final _address = TextEditingController();
  final _adminName = TextEditingController();
  final _adminTitle = TextEditingController();
  final _adminEmail = TextEditingController();
  final _adminPhone = TextEditingController();
  final _adminPassword = TextEditingController();
  final _hours = TextEditingController(text: 'Mon-Sat 08:00-17:00');

  String get _baseUrl => widget.baseUrl ?? ApiConfig.baseUrl;
  http.Client get _client => widget.client ?? _ownedClient;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _nameAm,
      _license,
      _facilityEmail,
      _facilityPhone,
      _city,
      _subCity,
      _address,
      _adminName,
      _adminTitle,
      _adminEmail,
      _adminPhone,
      _adminPassword,
      _hours,
    ]) {
      controller.dispose();
    }
    if (widget.client == null) _ownedClient.close();
    super.dispose();
  }

  String? _required(String? value, String label, {int min = 2}) {
    if (value == null || value.trim().length < min) {
      return '$label is required.';
    }
    return null;
  }

  String? _emailValidator(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  String? _phoneValidator(String? value) {
    final phone = value?.replaceAll(RegExp(r'[^0-9]'), '') ?? '';
    if (phone.length < 9 || phone.length > 12) {
      return 'Enter a valid Ethiopian phone number.';
    }
    return null;
  }

  Future<void> _pickCoverImage() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    if (bytes.isEmpty || bytes.length > 3 * 1024 * 1024) {
      setState(() => _error = 'Facility image must be 3 MB or smaller.');
      return;
    }
    final lower = picked.name.toLowerCase();
    final mime = lower.endsWith('.png')
        ? 'image/png'
        : lower.endsWith('.webp')
        ? 'image/webp'
        : 'image/jpeg';
    setState(() {
      _coverImageBytes = bytes;
      _coverImageMime = mime;
      _coverImageName = picked.name;
      _error = null;
    });
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    bool obscure = false,
    int maxLines = 1,
    String? hint,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: Space.s16),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscure,
      maxLines: maxLines,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: const OutlineInputBorder(),
      ),
    ),
  );

  Widget _stepFields(BuildContext context) {
    switch (_step) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Facility Identity & EFDA License',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: Space.s4),
            Text(
              'Enter the official facility identity and regulatory registration number.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: context.colors.text2),
            ),
            const SizedBox(height: Space.s20),
            _field(
              _name,
              'Facility name (English)',
              validator: (value) => _required(value, 'Facility name'),
            ),
            _field(_nameAm, 'Facility name (Amharic)', hint: 'የጤና ተቋሙ ስም'),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _facilityType,
              decoration: InputDecoration(
                labelText: appStringsOf(context).t('Facility type'),
                border: OutlineInputBorder(),
              ),
              items: _types
                  .map(
                    (type) => DropdownMenuItem(value: type, child: Text(type)),
                  )
                  .toList(),
              onChanged: (value) =>
                  setState(() => _facilityType = value ?? _types.first),
            ),
            const SizedBox(height: Space.s16),
            _field(
              _license,
              'EFDA accreditation license no.',
              validator: (value) => _required(value, 'EFDA license'),
            ),
            _field(
              _facilityEmail,
              'Official contact email',
              validator: _emailValidator,
              keyboardType: TextInputType.emailAddress,
            ),
            _field(
              _facilityPhone,
              'Primary phone (+251)',
              validator: _phoneValidator,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: Space.s4),
            Text(
              'Facility image (optional)',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: Space.s8),
            Container(
              padding: const EdgeInsets.all(Space.s12),
              decoration: BoxDecoration(
                color: context.colors.surface1,
                borderRadius: Radii.md,
                border: Border.all(color: context.colors.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_coverImageBytes != null) ...[
                    ClipRRect(
                      borderRadius: Radii.sm,
                      child: Image.memory(
                        _coverImageBytes!,
                        height: 140,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(height: Space.s8),
                    Text(
                      _coverImageName ?? 'Selected image',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: context.colors.text2,
                      ),
                    ),
                    const SizedBox(height: Space.s8),
                  ],
                  Wrap(
                    spacing: Space.s8,
                    runSpacing: Space.s8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _submitting ? null : _pickCoverImage,
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: Text(
                          _coverImageBytes == null
                              ? 'Upload facility image'
                              : 'Change image',
                        ),
                      ),
                      if (_coverImageBytes != null)
                        TextButton(
                          onPressed: _submitting
                              ? null
                              : () => setState(() {
                                  _coverImageBytes = null;
                                  _coverImageMime = null;
                                  _coverImageName = null;
                                }),
                          child: const Text('Remove'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Geographic Location & Address',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: Space.s4),
            Text(
              'Add the facility location patients will use to find you.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: context.colors.text2),
            ),
            const SizedBox(height: Space.s20),
            DropdownButtonFormField<String>(
              initialValue: _region,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: appStringsOf(context).t('Region / city administration'),
                border: OutlineInputBorder(),
              ),
              items: _regions
                  .map(
                    (region) =>
                        DropdownMenuItem(value: region, child: Text(region)),
                  )
                  .toList(),
              onChanged: (value) =>
                  setState(() => _region = value ?? _regions.first),
            ),
            const SizedBox(height: Space.s16),
            _field(
              _city,
              'City',
              validator: (value) => _required(value, 'City'),
            ),
            _field(_subCity, 'Sub-city / district'),
            _field(
              _address,
              'Street address & landmark',
              validator: (value) => _required(value, 'Street address', min: 3),
              maxLines: 3,
            ),
          ],
        );
      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Assign Primary Facility Admin',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: Space.s4),
            Text(
              'Create the account that will manage facility staff and appointments.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: context.colors.text2),
            ),
            const SizedBox(height: Space.s20),
            _field(
              _adminName,
              'Administrator full name',
              validator: (value) => _required(value, 'Administrator name'),
            ),
            _field(_adminTitle, 'Title / role', hint: 'Hospital Director'),
            _field(
              _adminEmail,
              'Admin email (login)',
              validator: _emailValidator,
              keyboardType: TextInputType.emailAddress,
            ),
            _field(
              _adminPhone,
              'Admin phone (+251)',
              validator: _phoneValidator,
              keyboardType: TextInputType.phone,
            ),
            _field(
              _adminPassword,
              'Temporary password (min. 8 characters)',
              validator: (value) =>
                  _required(value, 'Temporary password', min: 8),
              obscure: true,
            ),
          ],
        );
      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Initial Departments & Hours',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: Space.s4),
            Text(
              'Choose the clinical departments enabled for online booking at launch.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: context.colors.text2),
            ),
            const SizedBox(height: Space.s12),
            for (final department in _departmentOptions)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _departments.contains(department),
                title: Text(department),
                onChanged: (checked) => setState(() {
                  if (checked == true) {
                    _departments.add(department);
                  } else {
                    _departments.remove(department);
                  }
                }),
              ),
            if (_departments.isEmpty)
              Text(
                'Select at least one department.',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: context.colors.text2),
              ),
            const SizedBox(height: Space.s16),
            _field(
              _hours,
              'Operating hours',
              validator: (value) => _required(value, 'Operating hours'),
            ),
          ],
        );
      default:
        return _review(context);
    }
  }

  Widget _review(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Review & Publish Facility',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: Space.s4),
      Text(
        'Confirm the details before activating the facility.',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: context.colors.text2),
      ),
      const SizedBox(height: Space.s20),
      _reviewSection(context, 'Facility identity', [
        ('Facility name', _name.text),
        ('Amharic name', _nameAm.text),
        ('Facility type', _facilityType),
        ('EFDA license', _license.text),
        ('Official email', _facilityEmail.text),
        ('Primary phone', _facilityPhone.text),
      ]),
      _reviewSection(context, 'Location', [
        ('City / region', '${_city.text.trim()} · $_region'),
        ('Sub-city', _subCity.text),
        ('Street address', _address.text),
      ]),
      _reviewSection(context, 'Facility administrator', [
        ('Administrator', _adminName.text),
        ('Title', _adminTitle.text),
        ('Login email', _adminEmail.text),
        ('Phone', _adminPhone.text),
      ]),
      _reviewSection(context, 'Departments & hours', [
        ('Departments', _departments.join(', ')),
        ('Operating hours', _hours.text),
        ('Facility image', _coverImageName ?? 'Not selected'),
      ]),
      const SizedBox(height: Space.s8),
      Text(
        'Publishing activates the facility listing and creates the administrator account.',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: context.colors.text2),
      ),
    ],
  );

  Widget _reviewSection(
    BuildContext context,
    String title,
    List<(String, String)> rows,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: Space.s12),
    child: StitchCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: Space.s8),
          for (final (label, value) in rows.where(
            (row) => row.$2.trim().isNotEmpty,
          ))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.s4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 140,
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: context.colors.text2),
                    ),
                  ),
                  Expanded(child: Text(value)),
                ],
              ),
            ),
        ],
      ),
    ),
  );

  bool _validateStep() {
    if (_step == 3) {
      if (_departments.isEmpty) {
        setState(() => _error = 'Select at least one department to continue.');
        return false;
      }
      return true;
    }
    if (_step == 4) return true;
    return _formKey.currentState?.validate() ?? false;
  }

  Future<void> _submit() async {
    if (!_validateStep() || _submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      String? coverImageUrl;
      if (_coverImageBytes != null && _coverImageMime != null) {
        final uploadRes = await _client.post(
          Uri.parse('$_baseUrl/facilities/upload-image'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${widget.accessToken}',
          },
          body: jsonEncode({
            'mimeType': _coverImageMime,
            'dataBase64': base64Encode(_coverImageBytes!),
          }),
        );
        if (uploadRes.statusCode < 200 || uploadRes.statusCode >= 300) {
          final uploadBody = jsonDecode(uploadRes.body) as Map<String, dynamic>;
          throw Exception(
            (uploadBody['error'] as String?) ??
                'Could not upload facility image.',
          );
        }
        final uploadData = jsonDecode(uploadRes.body) as Map<String, dynamic>;
        coverImageUrl = uploadData['url'] as String?;
      }
      final response = await _client.post(
        Uri.parse('$_baseUrl/facilities'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.accessToken}',
        },
        body: jsonEncode({
          'name': _name.text.trim(),
          if (_nameAm.text.trim().isNotEmpty)
            'nameAmharic': _nameAm.text.trim(),
          'efdaLicenseNumber': _license.text.trim(),
          'facilityType': _facilityType,
          'region': _region,
          'city': _city.text.trim(),
          if (_subCity.text.trim().isNotEmpty) 'subCity': _subCity.text.trim(),
          'address': _address.text.trim(),
          'phone': _facilityPhone.text.trim(),
          'email': _facilityEmail.text.trim(),
          'operatingHours': _hours.text.trim(),
          if (coverImageUrl != null && coverImageUrl.isNotEmpty)
            'coverImageUrl': coverImageUrl,
          'departments': _departments.map((name) => {'name': name}).toList(),
          'admin': {
            'fullName': _adminName.text.trim(),
            if (_adminTitle.text.trim().isNotEmpty)
              'title': _adminTitle.text.trim(),
            'email': _adminEmail.text.trim(),
            'phone': _adminPhone.text.trim(),
            'password': _adminPassword.text,
          },
        }),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        throw Exception(
          (body['error'] as String?) ?? 'Could not register facility.',
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = errorMessageOf(error);
      });
    }
  }

  void _continue() {
    if (!_validateStep()) return;
    if (_step == 4) {
      _submit();
    } else {
      setState(() => _step++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: 'Register New Facility',
            subtitle:
                'Complete all 5 onboarding steps to register and publish a facility.',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Padding(
                padding: EdgeInsets.all(wide ? Space.s24 : Space.s16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (wide)
                      Row(
                        children: [
                          for (var i = 0; i < _steps.length; i++)
                            Expanded(child: _stepIndicator(context, i)),
                        ],
                      )
                    else
                      Column(
                        children: [
                          ClipRRect(
                            borderRadius: Radii.full,
                            child: LinearProgressIndicator(
                              value: (_step + 1) / _steps.length,
                              minHeight: 6,
                            ),
                          ),
                          const SizedBox(height: Space.s8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Step ${_step + 1} of ${_steps.length} · ${_steps[_step]}',
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: Space.s16),
                    Form(
                      key: _formKey,
                      child: StitchCard(
                        padding: EdgeInsets.all(wide ? Space.s24 : Space.s16),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: wide ? 760 : 640,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_error != null) ...[
                                  AuthFeedbackBanner(message: _error!),
                                  const SizedBox(height: Space.s16),
                                ],
                                _stepFields(context),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(Space.s16),
          child: Row(
            children: [
              if (_step > 0)
                OutlinedButton.icon(
                  onPressed: _submitting
                      ? null
                      : () => setState(() {
                          _step--;
                          _error = null;
                        }),
                  icon: const Icon(Icons.arrow_back, size: 20),
                  label: const Text('Previous'),
                )
              else
                TextButton(
                  onPressed: () => Navigator.maybePop(context),
                  child: const Text('Cancel'),
                ),
              const Spacer(),
              FilledButton.icon(
                onPressed: _submitting ? null : _continue,
                icon: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        _step == 4
                            ? Icons.publish_outlined
                            : Icons.arrow_forward,
                      ),
                label: Text(
                  _submitting
                      ? 'Publishing…'
                      : _step == 4
                      ? (wide
                            ? 'Activate & Publish Facility'
                            : 'Publish facility')
                      : (wide ? 'Continue to ${_steps[_step + 1]}' : 'Continue'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stepIndicator(BuildContext context, int index) {
    final active = index == _step;
    final complete = index < _step;
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.s4),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 2,
                  color: index == 0
                      ? Colors.transparent
                      : (complete ? c.brand : c.borderSubtle),
                ),
              ),
              CircleAvatar(
                radius: 15,
                backgroundColor: active || complete ? c.brand : c.surface2,
                child: complete
                    ? Icon(Icons.check, size: 16, color: c.onBrand)
                    : Text(
                        '${index + 1}',
                        style: TextStyle(color: active ? c.onBrand : c.text2),
                      ),
              ),
              Expanded(
                child: Container(
                  height: 2,
                  color: index == _steps.length - 1
                      ? Colors.transparent
                      : (complete ? c.brand : c.borderSubtle),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s8),
          Text(
            _steps[index],
            textAlign: TextAlign.center,
            maxLines: 2,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: active ? c.brand : c.text2),
          ),
        ],
      ),
    );
  }
}
