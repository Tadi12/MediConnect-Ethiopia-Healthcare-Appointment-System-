import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:file_picker/file_picker.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/error_message.dart';
import '../../../design/skeletons.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../data/facility_application_api_client.dart';
import '../domain/facility_application.dart';
import 'facility_application_widgets.dart';

const _facilityTypes = [
  'Hospital',
  'Clinic',
  'General Hospital',
  'Specialty Clinic',
  'Primary Health Center',
];

const _regions = [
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

String? _mimeForExtension(String? extension) {
  switch (extension?.toLowerCase()) {
    case 'pdf':
      return 'application/pdf';
    case 'jpg':
    case 'jpeg':
      return 'image/jpeg';
    case 'png':
      return 'image/png';
    case 'webp':
      return 'image/webp';
    default:
      return null;
  }
}

class FacilityRegistrationScreen extends StatefulWidget {
  const FacilityRegistrationScreen({
    super.key,
    required this.accessToken,
    required this.gateway,
    this.applicationId,
    this.onSubmitted,
  });

  final String accessToken;
  final FacilityApplicationGateway gateway;
  final String? applicationId;

  /// When set, the form is embedded (e.g. as a tab body) rather than pushed:
  /// successful submission calls this instead of popping the route.
  final VoidCallback? onSubmitted;

  @override
  State<FacilityRegistrationScreen> createState() =>
      _FacilityRegistrationScreenState();
}

class _FacilityRegistrationScreenState
    extends State<FacilityRegistrationScreen> {
  static const _stepCount = 6;

  int _step = 0;
  String? _applicationId;
  bool _loading = true;
  bool _busy = false;
  bool _changed = false;
  bool _emergencyServices = false;
  bool _appointmentAvailability = true;
  bool _repAuthorized = false;
  bool _submissionConfirmed = false;
  String _facilityType = _facilityTypes.first;
  String _region = _regions.first;
  List<FacilityApplicationDocument> _documents = const [];

  final _facilityName = TextEditingController();
  final _facilityNameAm = TextEditingController();
  final _description = TextEditingController();
  final _registrationNumber = TextEditingController();
  final _licenseNumber = TextEditingController();
  final _licenseAuthority = TextEditingController();
  final _yearEstablished = TextEditingController();
  final _officialEmail = TextEditingController();
  final _officialPhone = TextEditingController();
  final _alternatePhone = TextEditingController();
  final _website = TextEditingController();
  final _zone = TextEditingController();
  final _city = TextEditingController(text: 'Addis Ababa');
  final _subCity = TextEditingController();
  final _streetAddress = TextEditingController();
  final _latitude = TextEditingController();
  final _longitude = TextEditingController();
  final _services = TextEditingController();
  final _specialties = TextEditingController();
  final _departments = TextEditingController();
  final _operatingHours = TextEditingController();
  final _repName = TextEditingController();
  final _repTitle = TextEditingController();
  final _repPhone = TextEditingController();
  final _repEmail = TextEditingController();

  List<TextEditingController> get _controllers => [
    _facilityName,
    _facilityNameAm,
    _description,
    _registrationNumber,
    _licenseNumber,
    _licenseAuthority,
    _yearEstablished,
    _officialEmail,
    _officialPhone,
    _alternatePhone,
    _website,
    _zone,
    _city,
    _subCity,
    _streetAddress,
    _latitude,
    _longitude,
    _services,
    _specialties,
    _departments,
    _operatingHours,
    _repName,
    _repTitle,
    _repPhone,
    _repEmail,
  ];

  @override
  void initState() {
    super.initState();
    _applicationId = widget.applicationId;
    _loadInitial();
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadInitial() async {
    if (_applicationId == null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final app = await widget.gateway.getMine(
        accessToken: widget.accessToken,
        applicationId: _applicationId!,
      );
      if (!mounted) return;
      setState(() {
        _fillFrom(app);
        _loading = false;
      });
      await _refreshDocuments();
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showFacilityApplicationMessage(context, errorMessageOf(e));
    }
  }

  void _fillFrom(FacilityApplication app) {
    void set(TextEditingController c, String? v) => c.text = v ?? '';
    set(_facilityName, app.facilityName);
    set(_facilityNameAm, app.facilityNameAmharic);
    set(_description, app.description);
    set(_registrationNumber, app.registrationNumber);
    set(_licenseNumber, app.licenseNumber);
    set(_licenseAuthority, app.licenseIssuingAuthority);
    set(_yearEstablished, app.yearEstablished?.toString());
    set(_officialEmail, app.officialEmail);
    set(_officialPhone, app.officialPhone);
    set(_alternatePhone, app.alternatePhone);
    set(_website, app.website);
    set(_zone, app.zone);
    set(_city, app.city);
    set(_subCity, app.subCity);
    set(_streetAddress, app.streetAddress);
    set(_latitude, app.latitude?.toString());
    set(_longitude, app.longitude?.toString());
    set(_services, app.services);
    set(_specialties, app.specialties);
    set(_departments, app.departments);
    set(_operatingHours, app.operatingHours);
    set(_repName, app.representativeFullName);
    set(_repTitle, app.representativeTitle);
    set(_repPhone, app.representativePhone);
    set(_repEmail, app.representativeEmail);
    if (_facilityTypes.contains(app.facilityType)) {
      _facilityType = app.facilityType;
    }
    if (_regions.contains(app.region)) _region = app.region;
    _emergencyServices = app.emergencyServices;
    _appointmentAvailability = app.appointmentAvailability;
    _repAuthorized = app.representativeAuthorizationConfirmed;
    _submissionConfirmed = app.submissionConfirmed;
  }

  Map<String, Object?> _collectFields() {
    final fields = <String, Object?>{};
    void put(String key, TextEditingController controller) {
      final value = controller.text.trim();
      if (value.isNotEmpty) fields[key] = value;
    }

    put('facilityName', _facilityName);
    put('facilityNameAmharic', _facilityNameAm);
    put('description', _description);
    put('registrationNumber', _registrationNumber);
    put('licenseNumber', _licenseNumber);
    put('licenseIssuingAuthority', _licenseAuthority);
    put('officialEmail', _officialEmail);
    put('officialPhone', _officialPhone);
    put('alternatePhone', _alternatePhone);
    put('website', _website);
    put('zone', _zone);
    put('city', _city);
    put('subCity', _subCity);
    put('streetAddress', _streetAddress);
    put('services', _services);
    put('specialties', _specialties);
    put('departments', _departments);
    put('operatingHours', _operatingHours);
    put('representativeFullName', _repName);
    put('representativeTitle', _repTitle);
    put('representativePhone', _repPhone);
    put('representativeEmail', _repEmail);
    fields['facilityType'] = _facilityType;
    fields['region'] = _region;
    fields['emergencyServices'] = _emergencyServices;
    fields['appointmentAvailability'] = _appointmentAvailability;
    fields['representativeAuthorizationConfirmed'] = _repAuthorized;
    fields['submissionConfirmed'] = _submissionConfirmed;
    final year = int.tryParse(_yearEstablished.text.trim());
    if (year != null) fields['yearEstablished'] = year;
    final lat = double.tryParse(_latitude.text.trim());
    if (lat != null) fields['latitude'] = lat;
    final lng = double.tryParse(_longitude.text.trim());
    if (lng != null) fields['longitude'] = lng;
    return fields;
  }

  Future<void> _refreshDocuments() async {
    if (_applicationId == null) return;
    try {
      final docs = await widget.gateway.listDocuments(
        accessToken: widget.accessToken,
        applicationId: _applicationId!,
      );
      if (!mounted) return;
      setState(() => _documents = docs);
    } catch (_) {}
  }

  Future<bool> _saveDraft({bool silent = false}) async {
    final isAm = _isAm();
    if (_facilityName.text.trim().isEmpty) {
      showFacilityApplicationMessage(
        context,
        isAm ? 'የተቋሙ ስም ያስፈልጋል' : 'Facility name is required to save a draft.',
      );
      return false;
    }
    setState(() => _busy = true);
    try {
      final fields = _collectFields();
      if (_applicationId == null) {
        final created = await widget.gateway.createApplication(
          accessToken: widget.accessToken,
          input: fields,
        );
        _applicationId = created.applicationId;
      } else {
        await widget.gateway.updateMine(
          accessToken: widget.accessToken,
          applicationId: _applicationId!,
          patch: fields,
        );
      }
      _changed = true;
      if (mounted && !silent) {
        showFacilityApplicationMessage(
          context,
          isAm ? 'ረቂቁ ተቀምጧል' : 'Draft saved.',
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        showFacilityApplicationMessage(context, errorMessageOf(e));
      }
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _isAm() {
    final settings = context.read<AppSettingsCubit>().state;
    return AppStrings(settings.language).isAm;
  }

  bool _validateStep(int step) {
    final isAm = _isAm();
    String? missing;
    switch (step) {
      case 0:
        if (_facilityName.text.trim().isEmpty) {
          missing = isAm ? 'የተቋሙ ስም' : 'facility name';
        } else if (_licenseNumber.text.trim().isEmpty) {
          missing = isAm ? 'የአሠራር ፈቃድ ቁጥር' : 'operating license number';
        } else if (_officialEmail.text.trim().isEmpty) {
          missing = isAm ? 'ኦፊሴላዊ ኢሜይል' : 'official email';
        } else if (_officialPhone.text.trim().isEmpty) {
          missing = isAm ? 'ኦፊሴላዊ ስልክ' : 'official phone';
        }
      case 1:
        if (_city.text.trim().isEmpty) {
          missing = isAm ? 'ከተማ' : 'city';
        } else if (_streetAddress.text.trim().isEmpty) {
          missing = isAm ? 'የጎዳና አድራሻ' : 'street address';
        }
      case 3:
        if (_repName.text.trim().isEmpty) {
          missing = isAm ? 'የወኪሉ ሙሉ ስም' : 'representative full name';
        } else if (_repPhone.text.trim().isEmpty) {
          missing = isAm ? 'የወኪሉ ስልክ' : 'representative phone';
        } else if (_repEmail.text.trim().isEmpty) {
          missing = isAm ? 'የወኪሉ ኢሜይል' : 'representative email';
        } else if (!_repAuthorized) {
          missing = isAm
              ? 'የሥልጣን ማረጋገጫ'
              : 'representative authorization confirmation';
        }
      case 5:
        if (!_submissionConfirmed) {
          missing = isAm ? 'የማስገባት ማረጋገጫ' : 'submission confirmation';
        }
    }
    if (missing != null) {
      showFacilityApplicationMessage(
        context,
        isAm ? '$missing ያስፈልጋል።' : 'Please provide: $missing.',
      );
      return false;
    }
    return true;
  }

  Future<void> _continue() async {
    if (!_validateStep(_step)) return;
    if (_step == _stepCount - 1) {
      await _submit();
      return;
    }
    await _saveDraft(silent: true);
    if (!mounted) return;
    setState(() => _step += 1);
  }

  Future<void> _submit() async {
    final isAm = _isAm();
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (!await _saveDraft(silent: true)) return;
      final submitted = await widget.gateway.submit(
        accessToken: widget.accessToken,
        applicationId: _applicationId!,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text(isAm ? 'ማመልከቻው ገብቷል' : 'Application submitted'),
          content: Text(
            isAm
                ? 'የማመልከቻ ቁጥርዎ ${submitted.applicationReference} ነው። የሥርዓት አስተዳዳሪው ሰነዶቹን ይመረምራል።'
                : 'Your application reference is ${submitted.applicationReference}. A system administrator will review your documents.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(isAm ? 'እሺ' : 'OK'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (widget.onSubmitted != null) {
        widget.onSubmitted!();
      } else if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        showFacilityApplicationMessage(context, errorMessageOf(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickAndUpload(FacilityDocumentType type) async {
    final isAm = _isAm();
    if (_applicationId == null) {
      final saved = await _saveDraft(silent: true);
      if (!saved || !mounted) return;
    }
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
      withData: true,
      allowMultiple: false,
    );
    final file = result?.files.firstOrNull;
    if (file == null || !mounted) return;
    final bytes = file.bytes;
    if (bytes == null) {
      showFacilityApplicationMessage(
        context,
        isAm ? 'የፋይሉን ይዘት መጫን አልተቻለም።' : 'Could not read the selected file.',
      );
      return;
    }
    final mime = _mimeForExtension(file.extension);
    if (mime == null) {
      showFacilityApplicationMessage(
        context,
        isAm
            ? 'PDF ወይም ምስል (JPG፣ PNG፣ WebP) ይምረጡ።'
            : 'Please choose a PDF or image (JPG, PNG, WebP).',
      );
      return;
    }
    if (bytes.length > 8 * 1024 * 1024) {
      showFacilityApplicationMessage(
        context,
        isAm ? 'ሰነዱ ከ8 MB መብጠት የለበትም።' : 'Document must be 8 MB or smaller.',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.gateway.uploadDocument(
        accessToken: widget.accessToken,
        applicationId: _applicationId!,
        documentType: type,
        fileName: file.name,
        mimeType: mime,
        bytes: bytes,
      );
      await _refreshDocuments();
      if (mounted) {
        showFacilityApplicationMessage(
          context,
          isAm ? 'ሰነዱ ተጭኗል' : 'Document uploaded.',
        );
      }
    } catch (e) {
      if (mounted) {
        showFacilityApplicationMessage(context, errorMessageOf(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s12),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        decoration: InputDecoration(labelText: required ? '$label *' : label),
      ),
    );
  }

  Widget _dropdown({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s12),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final option in options)
            DropdownMenuItem(value: option, child: Text(option)),
        ],
        onChanged: (next) {
          if (next != null) onChanged(next);
        },
      ),
    );
  }

  List<String> _stepTitles(bool isAm) => [
    isAm ? 'የተቋም መረጃ' : 'Facility information',
    isAm ? 'ቦታ' : 'Location',
    isAm ? 'አገልግሎቶች' : 'Healthcare services',
    isAm ? 'ተወካይ' : 'Authorized representative',
    isAm ? 'ሰነዶች' : 'Supporting documents',
    isAm ? 'ግምገማ እና ማስገባት' : 'Review and submit',
  ];

  Widget _buildStep(bool isAm) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    switch (_step) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field(
              _facilityName,
              isAm ? 'የተቋሙ ስም' : 'Facility name',
              required: true,
            ),
            _field(
              _facilityNameAm,
              isAm ? 'ስም በአማርኛ' : 'Facility name (Amharic)',
            ),
            _dropdown(
              label: isAm ? 'የተቋም አይነት' : 'Facility type',
              value: _facilityType,
              options: _facilityTypes,
              onChanged: (v) => setState(() => _facilityType = v),
            ),
            _field(_description, isAm ? 'መግለጫ' : 'Description', maxLines: 3),
            _field(
              _registrationNumber,
              isAm ? 'የምዝገባ ቁጥር' : 'Official registration number',
            ),
            _field(
              _licenseNumber,
              isAm ? 'የአሠራር ፈቃድ ቁጥር' : 'Operating license number',
              required: true,
            ),
            _field(
              _licenseAuthority,
              isAm ? 'ፈቃድ አውጪ ባለስልጣን' : 'License issuing authority',
            ),
            _field(
              _yearEstablished,
              isAm ? 'የተቋቋመበት ዓመት' : 'Year established',
              keyboardType: TextInputType.number,
            ),
            _field(
              _officialEmail,
              isAm ? 'ኦፊሴላዊ ኢሜይል' : 'Official contact email',
              required: true,
              keyboardType: TextInputType.emailAddress,
            ),
            _field(
              _officialPhone,
              isAm ? 'ኦፊሴላዊ ስልክ' : 'Official phone number',
              required: true,
              keyboardType: TextInputType.phone,
            ),
            _field(
              _alternatePhone,
              isAm ? 'አማራጭ ስልክ' : 'Alternative phone number',
              keyboardType: TextInputType.phone,
            ),
            _field(
              _website,
              isAm ? 'ድረ-ገጽ (አማራጭ)' : 'Official website (optional)',
              keyboardType: TextInputType.url,
            ),
          ],
        );
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _dropdown(
              label: isAm ? 'ክልል' : 'Region',
              value: _region,
              options: _regions,
              onChanged: (v) => setState(() => _region = v),
            ),
            _field(_zone, isAm ? 'ዞን (አማራጭ)' : 'Zone (optional)'),
            _field(_city, isAm ? 'ከተማ / ከተማ' : 'City or town', required: true),
            _field(_subCity, isAm ? 'ክፍለ ከተማ / ወረዳ' : 'Sub-city or woreda'),
            _field(
              _streetAddress,
              isAm ? 'የጎዳና አድራሻ' : 'Street address',
              required: true,
              maxLines: 2,
            ),
            _field(
              _latitude,
              isAm ? 'GPS Latitude (optional)' : 'GPS latitude (optional)',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
            ),
            _field(
              _longitude,
              isAm ? 'GPS Longitude (optional)' : 'GPS longitude (optional)',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
            ),
          ],
        );
      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field(
              _services,
              isAm ? 'የጤና አገልግሎቶች' : 'Healthcare services',
              maxLines: 3,
            ),
            _field(
              _specialties,
              isAm
                  ? 'ልዩ ሙያዎች (በኮማ ይለዩ)'
                  : 'Medical specialties (comma-separated)',
              maxLines: 2,
            ),
            _field(
              _departments,
              isAm ? 'ክፍሎች (በኮማ ይለዩ)' : 'Departments (comma-separated)',
              maxLines: 2,
            ),
            _field(_operatingHours, isAm ? 'የአሠራር ሰዓታት' : 'Operating hours'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                isAm ? 'የድንገተኛ አገልግሎት' : 'Emergency services available',
              ),
              value: _emergencyServices,
              onChanged: (v) => setState(() => _emergencyServices = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                isAm ? 'የቀጠሮ አገልግሎት' : 'Appointment booking available',
              ),
              value: _appointmentAvailability,
              onChanged: (v) => setState(() => _appointmentAvailability = v),
            ),
          ],
        );
      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field(_repName, isAm ? 'ሙሉ ስም' : 'Full name', required: true),
            _field(_repTitle, isAm ? 'የሥራ ማዕረግ' : 'Job title'),
            _field(
              _repPhone,
              isAm ? 'ስልክ ቁጥር' : 'Phone number',
              required: true,
              keyboardType: TextInputType.phone,
            ),
            _field(
              _repEmail,
              isAm ? 'ኢሜይል አድራሻ' : 'Email address',
              required: true,
              keyboardType: TextInputType.emailAddress,
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                isAm ? 'ይህን ድርጅት ወክዬ ማመልከት የተፈቀደልኝ መሆኑን አረጋግጣለሁ።' : 'I confirm I am authorized to submit this application on behalf of the healthcare organization.',
              ),
              value: _repAuthorized,
              onChanged: (v) => setState(() => _repAuthorized = v ?? false),
            ),
          ],
        );
      case 4:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isAm
                  ? 'የአሠራር ፈቃዱ እና የምዝገባ ሰርተፊኬቱ ያስፈልጋሉ። ሰነዶችዎ በሜጆሮቹ ይረጋገጣሉ፤ መጫኑ ማለት መረጋገጡ አይደለም።'
                  : 'The operating license and registration certificate are required. Documents are verified manually by a system administrator; uploading does not mean verified.',
              style: t.bodySmall?.copyWith(color: c.text2),
            ),
            const SizedBox(height: Space.s12),
            for (final type in FacilityDocumentType.values) ...[
              _documentRow(type, isAm),
              const SizedBox(height: Space.s8),
            ],
          ],
        );
      default:
        final docs = _documents;
        final missingDocs =
            [
              FacilityDocumentType.operatingLicense,
              FacilityDocumentType.registrationCertificate,
            ].where(
              (type) => !docs.any((d) => d.documentType == type && d.isCurrent),
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FacilityApplicationKeyValueRow(
              label: isAm ? 'የተቋሙ ስም' : 'Facility name',
              value: _facilityName.text.trim(),
            ),
            FacilityApplicationKeyValueRow(
              label: isAm ? 'አይነት' : 'Type',
              value: _facilityType,
            ),
            FacilityApplicationKeyValueRow(
              label: isAm ? 'የአሠራር ፈቃድ ቁጥር' : 'License number',
              value: _licenseNumber.text.trim(),
            ),
            FacilityApplicationKeyValueRow(
              label: isAm ? 'ከተማ' : 'City',
              value: '$_region · ${_city.text.trim()}',
            ),
            FacilityApplicationKeyValueRow(
              label: isAm ? 'ወኪል' : 'Representative',
              value: '${_repName.text.trim()} · ${_repEmail.text.trim()}',
            ),
            FacilityApplicationKeyValueRow(
              label: isAm ? 'ሰነዶች' : 'Documents',
              value:
                  '${docs.where((d) => d.isCurrent).length} ${isAm ? 'ተጭነዋል' : 'uploaded'}',
            ),
            if (missingDocs.isNotEmpty) ...[
              const SizedBox(height: Space.s8),
              Text(
                isAm
                    ? 'ያልተጫኑ የሚያስፈልጉ ሰነዶች፡ ${missingDocs.map((d) => facilityDocumentTypeLabel(d, isAm)).join(', ')}'
                    : 'Missing required documents: ${missingDocs.map((d) => facilityDocumentTypeLabel(d, isAm)).join(', ')}',
                style: t.bodySmall?.copyWith(color: c.text2),
              ),
            ],
            const SizedBox(height: Space.s12),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                isAm
                    ? 'የሰጠኋቸው መረጃዎች ትክክል ናቸው ብዬ አረጋግጣለሁ።'
                    : 'I confirm the information provided is accurate.',
              ),
              value: _submissionConfirmed,
              onChanged: (v) =>
                  setState(() => _submissionConfirmed = v ?? false),
            ),
          ],
        );
    }
  }

  Widget _documentRow(FacilityDocumentType type, bool isAm) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final required =
        type == FacilityDocumentType.operatingLicense ||
        type == FacilityDocumentType.registrationCertificate;
    final current = _documents
        .where((d) => d.documentType == type && d.isCurrent)
        .firstOrNull;
    return StitchCard(
      padding: const EdgeInsets.all(Space.s12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${facilityDocumentTypeLabel(type, isAm)}${required ? ' *' : ''}',
                  style: t.titleSmall,
                ),
                const SizedBox(height: Space.s4),
                Text(
                  current == null
                      ? (isAm ? 'አልተጫነም' : 'Not uploaded')
                      : '${current.fileName} · ${facilityDocumentSizeLabel(current.fileSize)}',
                  style: t.bodySmall?.copyWith(color: c.text2),
                ),
                if (current != null) ...[
                  const SizedBox(height: Space.s2),
                  FacilityDocumentStatusText(
                    status: current.verificationStatus,
                    isAm: isAm,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: Space.s8),
          OutlinedButton(
            onPressed: _busy ? null : () => _pickAndUpload(type),
            child: Text(
              current == null
                  ? (isAm ? 'ይጫኑ' : 'Upload')
                  : (isAm ? 'ይቀይሩ' : 'Replace'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final isAm = AppStrings(settings.language).isAm;
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final titles = _stepTitles(isAm);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final headerBg = isDark ? c.brandNavy : c.brand;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: ColoredBox(
          color: headerBg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MediConnectTealHeader(
                centerTitle: true,
                title: isAm ? 'የተቋም ምዝገባ' : 'Facility registration',
              ),
              Expanded(
                child: MediConnectCurvedBody(
                  child: _loading
                      ? const SingleChildScrollView(
                          child: DetailSectionsSkeleton(sectionCount: 3),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Space.s16,
                      Space.s12,
                      Space.s16,
                      Space.s8,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAm
                              ? 'ደረጃ ${_step + 1} ከ$_stepCount · ${titles[_step]}'
                              : 'Step ${_step + 1} of $_stepCount · ${titles[_step]}',
                          style: t.labelLarge?.copyWith(
                            color: c.text1,
                            fontFeatures: AppType.tabular,
                          ),
                        ),
                        const SizedBox(height: Space.s8),
                        LinearProgressIndicator(
                          value: (_step + 1) / _stepCount,
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(Space.s16),
                      children: [_buildStep(isAm)],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Space.s16,
                      Space.s8,
                      Space.s16,
                      Space.s16,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _busy
                                ? null
                                : () {
                                    if (_step == 0) {
                                      _saveDraft();
                                    } else {
                                      setState(() => _step -= 1);
                                    }
                                  },
                            child: Text(
                              _step == 0
                                  ? (isAm ? 'ረቂቅ አስቀምጥ' : 'Save draft')
                                  : (isAm ? 'ተመለስ' : 'Back'),
                            ),
                          ),
                        ),
                        const SizedBox(width: Space.s12),
                        Expanded(
                          child: FilledButton(
                            onPressed: _busy ? null : _continue,
                            child: Text(
                              _busy
                                  ? (isAm ? 'እንጠብቃለን…' : 'Please wait…')
                                  : _step == _stepCount - 1
                                  ? (isAm
                                        ? 'ማመልከቻውን ያስገቡ'
                                        : 'Submit application')
                                  : (isAm ? 'ቀጥል' : 'Continue'),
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
            ],
          ),
        ),
      ),
    );
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
