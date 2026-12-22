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
  FacilityDocumentType? _uploadingType;
  bool get _anyBusy => _busy || _uploadingType != null;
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
    final s = _strings();
    if (_facilityName.text.trim().isEmpty) {
      showFacilityApplicationMessage(
        context,
        s.pick(
          en: 'Facility name is required to save a draft.',
          am: 'የተቋሙ ስም ያስፈልጋል',
          om: 'Wixinee olkaa\'uuf maqaan dhaabbataa barbaachisa.',
          ti: 'ረቂቕ ንምዕቃብ ስም ትካል የድሊ።',
        ),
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
      if (mounted && !silent) {
        showFacilityApplicationMessage(
          context,
          s.pick(
            en: 'Draft saved.',
            am: 'ረቂቁ ተቀምጧል',
            om: 'Wixineen olkaa\'ameera.',
            ti: 'ረቂቕ ተዓቂቡ።',
          ),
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

  AppStrings _strings() {
    final settings = context.read<AppSettingsCubit>().state;
    return AppStrings(settings.language);
  }

  bool _validateStep(int step) {
    final s = _strings();
    String? missing;
    switch (step) {
      case 0:
        if (_facilityName.text.trim().isEmpty) {
          missing = s.pick(
            en: 'facility name',
            am: 'የተቋሙ ስም',
            om: 'maqaa dhaabbataa',
            ti: 'ስም ትካል',
          );
        } else if (_licenseNumber.text.trim().isEmpty) {
          missing = s.pick(
            en: 'operating license number',
            am: 'የአሠራር ፈቃድ ቁጥር',
            om: 'lakkoofsa hayyama hojii',
            ti: 'ቁጽሪ ፍቓድ ስራሕ',
          );
        } else if (_officialEmail.text.trim().isEmpty) {
          missing = s.pick(
            en: 'official email',
            am: 'ኦፊሴላዊ ኢሜይል',
            om: 'imeelii waajjiraa',
            ti: 'ወግዓዊ ኢመይል',
          );
        } else if (_officialPhone.text.trim().isEmpty) {
          missing = s.pick(
            en: 'official phone',
            am: 'ኦፊሴላዊ ስልክ',
            om: 'bilbila waajjiraa',
            ti: 'ወግዓዊ ስልኪ',
          );
        }
      case 1:
        if (_city.text.trim().isEmpty) {
          missing = s.pick(en: 'city', am: 'ከተማ', om: 'magaalaa', ti: 'ከተማ');
        } else if (_streetAddress.text.trim().isEmpty) {
          missing = s.pick(
            en: 'street address',
            am: 'የጎዳና አድራሻ',
            om: 'teessoo daandii',
            ti: 'ኣድራሻ ጎደና',
          );
        }
      case 3:
        if (_repName.text.trim().isEmpty) {
          missing = s.pick(
            en: 'representative full name',
            am: 'የወኪሉ ሙሉ ስም',
            om: 'maqaa guutuu bakka bu\'aa',
            ti: 'ምሉእ ስም ወኪል',
          );
        } else if (_repPhone.text.trim().isEmpty) {
          missing = s.pick(
            en: 'representative phone',
            am: 'የወኪሉ ስልክ',
            om: 'bilbila bakka bu\'aa',
            ti: 'ስልኪ ወኪል',
          );
        } else if (_repEmail.text.trim().isEmpty) {
          missing = s.pick(
            en: 'representative email',
            am: 'የወኪሉ ኢሜይል',
            om: 'imeelii bakka bu\'aa',
            ti: 'ኢመይል ወኪል',
          );
        } else if (!_repAuthorized) {
          missing = s.pick(
            en: 'representative authorization confirmation',
            am: 'የሥልጣን ማረጋገጫ',
            om: 'mirkaneessa aangoo bakka bu\'aa',
            ti: 'ምርግጋጽ ስልጣን ወኪል',
          );
        }
      case 5:
        if (!_submissionConfirmed) {
          missing = s.pick(
            en: 'submission confirmation',
            am: 'የማስገባት ማረጋገጫ',
            om: 'mirkaneessa galchuu',
            ti: 'ምርግጋጽ ምእታው',
          );
        }
    }
    if (missing != null) {
      showFacilityApplicationMessage(
        context,
        s.pick(
          en: 'Please provide: $missing.',
          am: '$missing ያስፈልጋል።',
          om: 'Maaloo galchaa: $missing.',
          ti: 'በጃኹም ኣእትዉ: $missing።',
        ),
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
    final s = _strings();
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
          title: Text(
            s.pick(
              en: 'Application submitted',
              am: 'ማመልከቻው ገብቷል',
              om: 'Iyyannoon galmeeffameera',
              ti: 'መመልከቻ ተላኢኹ',
            ),
          ),
          content: Text(
            s.pick(
              en: 'Your application reference is ${submitted.applicationReference}. A system administrator will review your documents.',
              am: 'የማመልከቻ ቁጥርዎ ${submitted.applicationReference} ነው። የሥርዓት አስተዳዳሪው ሰነዶቹን ይመረምራል።',
              om: 'Lakkoofsi wabii iyyannoo keessanii ${submitted.applicationReference} dha. Bulchaan sirnaa sanadoota keessan ni gamaaggama.',
              ti: 'ቁጽሪ መወከሲ መመልከቻኹም ${submitted.applicationReference} እዩ። ኣመሓዳሪ ስርዓት ሰነዳትኩም ክግምግም እዩ።',
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(s.t('OK')),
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
    if (_anyBusy) return;
    final s = _strings();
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
        s.pick(
          en: 'Could not read the selected file.',
          am: 'የፋይሉን ይዘት መጫን አልተቻለም።',
          om: 'Faayilii filatame dubbisuun hin danda\'amne.',
          ti: 'ዝተመርጸ ፋይል ምንባብ ኣይተኻእለን።',
        ),
      );
      return;
    }
    final mime = _mimeForExtension(file.extension);
    if (mime == null) {
      showFacilityApplicationMessage(
        context,
        s.pick(
          en: 'Please choose a PDF or image (JPG, PNG, WebP).',
          am: 'PDF ወይም ምስል (JPG፣ PNG፣ WebP) ይምረጡ።',
          om: 'Maaloo PDF ykn suuraa (JPG, PNG, WebP) filadhaa.',
          ti: 'በጃኹም PDF ወይ ስእሊ (JPG, PNG, WebP) ምረጹ።',
        ),
      );
      return;
    }
    if (bytes.length > 8 * 1024 * 1024) {
      showFacilityApplicationMessage(
        context,
        s.pick(
          en: 'Document must be 8 MB or smaller.',
          am: 'ሰነዱ ከ8 MB መብጠት የለበትም።',
          om: 'Sanadni 8 MB ykn isaa gadi ta\'uu qaba.',
          ti: 'ሰነድ 8 MB ወይ ካብኡ ዝንእስ ክኸውን ኣለዎ።',
        ),
      );
      return;
    }
    setState(() => _uploadingType = type);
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
          s.pick(
            en: 'Document uploaded.',
            am: 'ሰነዱ ተጭኗል',
            om: 'Sanadni olkaa\'ameera.',
            ti: 'ሰነድ ተጻዒኑ።',
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        showFacilityApplicationMessage(context, errorMessageOf(e));
      }
    } finally {
      if (mounted) setState(() => _uploadingType = null);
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

  List<String> _stepTitles(AppStrings s) => [
    s.pick(
      en: 'Facility information',
      am: 'የተቋም መረጃ',
      om: 'Odeeffannoo dhaabbataa',
      ti: 'ሓበሬታ ትካል',
    ),
    s.pick(en: 'Location', am: 'ቦታ', om: 'Bakka', ti: 'ቦታ'),
    s.pick(
      en: 'Healthcare services',
      am: 'አገልግሎቶች',
      om: 'Tajaajiloota fayyaa',
      ti: 'ኣገልግሎታት ጥዕና',
    ),
    s.pick(
      en: 'Authorized representative',
      am: 'ተወካይ',
      om: 'Bakka bu\'aa hayyamame',
      ti: 'ዝተፈቕደ ወኪል',
    ),
    s.pick(
      en: 'Supporting documents',
      am: 'ሰነዶች',
      om: 'Sanadoota deeggarsaa',
      ti: 'ደገፍቲ ሰነዳት',
    ),
    s.pick(
      en: 'Review and submit',
      am: 'ግምገማ እና ማስገባት',
      om: 'Gamaaggamaatii galchi',
      ti: 'ገምግምን ኣእቱን',
    ),
  ];

  Widget _buildStep(AppStrings s) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    switch (_step) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field(
              _facilityName,
              s.pick(
                en: 'Facility name',
                am: 'የተቋሙ ስም',
                om: 'Maqaa dhaabbataa',
                ti: 'ስም ትካል',
              ),
              required: true,
            ),
            _field(
              _facilityNameAm,
              s.pick(
                en: 'Facility name (Amharic)',
                am: 'ስም በአማርኛ',
                om: 'Maqaa dhaabbataa (Amaariffa)',
                ti: 'ስም ትካል (ኣምሓርኛ)',
              ),
            ),
            _dropdown(
              label: s.pick(
                en: 'Facility type',
                am: 'የተቋም አይነት',
                om: 'Gosa dhaabbataa',
                ti: 'ዓይነት ትካል',
              ),
              value: _facilityType,
              options: _facilityTypes,
              onChanged: (v) => setState(() => _facilityType = v),
            ),
            _field(
              _description,
              s.pick(en: 'Description', am: 'መግለጫ', om: 'Ibsa', ti: 'መግለጺ'),
              maxLines: 3,
            ),
            _field(
              _registrationNumber,
              s.pick(
                en: 'Official registration number',
                am: 'የምዝገባ ቁጥር',
                om: 'Lakkoofsa galmee waajjiraa',
                ti: 'ወግዓዊ ቁጽሪ ምዝገባ',
              ),
            ),
            _field(
              _licenseNumber,
              s.pick(
                en: 'Operating license number',
                am: 'የአሠራር ፈቃድ ቁጥር',
                om: 'Lakkoofsa hayyama hojii',
                ti: 'ቁጽሪ ፍቓድ ስራሕ',
              ),
              required: true,
            ),
            _field(
              _licenseAuthority,
              s.pick(
                en: 'License issuing authority',
                am: 'ፈቃድ አውጪ ባለስልጣን',
                om: 'Qaama hayyama kenne',
                ti: 'ፍቓድ ዝሃበ ኣካል',
              ),
            ),
            _field(
              _yearEstablished,
              s.pick(
                en: 'Year established',
                am: 'የተቋቋመበት ዓመት',
                om: 'Bara hundeeffame',
                ti: 'ዝተመስረተሉ ዓመት',
              ),
              keyboardType: TextInputType.number,
            ),
            _field(
              _officialEmail,
              s.pick(
                en: 'Official contact email',
                am: 'ኦፊሴላዊ ኢሜይል',
                om: 'Imeelii quunnamtii waajjiraa',
                ti: 'ወግዓዊ ኢመይል',
              ),
              required: true,
              keyboardType: TextInputType.emailAddress,
            ),
            _field(
              _officialPhone,
              s.pick(
                en: 'Official phone number',
                am: 'ኦፊሴላዊ ስልክ',
                om: 'Bilbila waajjiraa',
                ti: 'ወግዓዊ ስልኪ',
              ),
              required: true,
              keyboardType: TextInputType.phone,
            ),
            _field(
              _alternatePhone,
              s.pick(
                en: 'Alternative phone number',
                am: 'አማራጭ ስልክ',
                om: 'Bilbila biraa',
                ti: 'ተወሳኺ ስልኪ',
              ),
              keyboardType: TextInputType.phone,
            ),
            _field(
              _website,
              s.pick(
                en: 'Official website (optional)',
                am: 'ድረ-ገጽ (አማራጭ)',
                om: 'Weebsaayitii (dirqama miti)',
                ti: 'መርበብ ሓበሬታ (ኣማራጺ)',
              ),
              keyboardType: TextInputType.url,
            ),
          ],
        );
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _dropdown(
              label: s.pick(en: 'Region', am: 'ክልል', om: 'Naannoo', ti: 'ክልል'),
              value: _region,
              options: _regions,
              onChanged: (v) => setState(() => _region = v),
            ),
            _field(
              _zone,
              s.pick(
                en: 'Zone (optional)',
                am: 'ዞን (አማራጭ)',
                om: 'Godina (dirqama miti)',
                ti: 'ዞባ (ኣማራጺ)',
              ),
            ),
            _field(
              _city,
              s.pick(
                en: 'City or town',
                am: 'ከተማ / ከተማ',
                om: 'Magaalaa',
                ti: 'ከተማ',
              ),
              required: true,
            ),
            _field(
              _subCity,
              s.pick(
                en: 'Sub-city or woreda',
                am: 'ክፍለ ከተማ / ወረዳ',
                om: 'Kutaa magaalaa / aanaa',
                ti: 'ክፍለ ከተማ / ወረዳ',
              ),
            ),
            _field(
              _streetAddress,
              s.pick(
                en: 'Street address',
                am: 'የጎዳና አድራሻ',
                om: 'Teessoo daandii',
                ti: 'ኣድራሻ ጎደና',
              ),
              required: true,
              maxLines: 2,
            ),
            _field(
              _latitude,
              'GPS latitude',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
            ),
            _field(
              _longitude,
              'GPS longitude',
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
              s.pick(
                en: 'Healthcare services',
                am: 'የጤና አገልግሎቶች',
                om: 'Tajaajiloota fayyaa',
                ti: 'ኣገልግሎታት ጥዕና',
              ),
              maxLines: 3,
            ),
            _field(
              _specialties,
              s.pick(
                en: 'Medical specialties (comma-separated)',
                am: 'ልዩ ሙያዎች (በኮማ ይለዩ)',
                om: 'Ogummaa yaalaa addaa (qoodduudhaan adda baasi)',
                ti: 'ፍሉያት ሕክምናዊ ክእለታት (ብኮማ ዝተፈለየ)',
              ),
              maxLines: 2,
            ),
            _field(
              _departments,
              s.pick(
                en: 'Departments (comma-separated)',
                am: 'ክፍሎች (በኮማ ይለዩ)',
                om: 'Kutaalee (qoodduudhaan adda baasi)',
                ti: 'ክፍልታት (ብኮማ ዝተፈለየ)',
              ),
              maxLines: 2,
            ),
            _field(
              _operatingHours,
              s.pick(
                en: 'Operating hours',
                am: 'የአሠራር ሰዓታት',
                om: 'Sa\'aatii hojii',
                ti: 'ሰዓታት ስራሕ',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                s.pick(
                  en: 'Emergency services available',
                  am: 'የድንገተኛ አገልግሎት',
                  om: 'Tajaajilli hatattamaa ni jira',
                  ti: 'ህጹጽ ረድኤት ኣሎ',
                ),
              ),
              value: _emergencyServices,
              onChanged: (v) => setState(() => _emergencyServices = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                s.pick(
                  en: 'Appointment booking available',
                  am: 'የቀጠሮ አገልግሎት',
                  om: 'Beellama qabachuun ni danda\'ama',
                  ti: 'ቆጸራ ምሓዝ ይከኣል',
                ),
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
            _field(_repName, s.t('Full name'), required: true),
            _field(
              _repTitle,
              s.pick(
                en: 'Job title',
                am: 'የሥራ ማዕረግ',
                om: 'Gahee hojii',
                ti: 'መዓርግ ስራሕ',
              ),
            ),
            _field(
              _repPhone,
              s.t('Phone number'),
              required: true,
              keyboardType: TextInputType.phone,
            ),
            _field(
              _repEmail,
              s.t('Email address'),
              required: true,
              keyboardType: TextInputType.emailAddress,
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                s.pick(
                  en: 'I confirm I am authorized to submit this application on behalf of the healthcare organization.',
                  am: 'ይህን ድርጅት ወክዬ ማመልከት የተፈቀደልኝ መሆኑን አረጋግጣለሁ።',
                  om: 'Maqaa dhaabbata fayyaatiin iyyannoo kana galchuuf aangoo qabaachuu koo nan mirkaneessa.',
                  ti: 'ብስም እዚ ትካል ጥዕና ነዚ መመልከቻ ከእቱ ፍቓድ ከምዘለኒ አረጋግጽ።',
                ),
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
              s.pick(
                en: 'The operating license and registration certificate are required. Documents are verified manually by a system administrator; uploading does not mean verified.',
                am: 'የአሠራር ፈቃዱ እና የምዝገባ ሰርተፊኬቱ ያስፈልጋሉ። ሰነዶችዎ በሜጆሮቹ ይረጋገጣሉ፤ መጫኑ ማለት መረጋገጡ አይደለም።',
                om: 'Hayyamni hojii fi waraqaan ragaa galmee barbaachisoodha. Sanadoonni bulchaa sirnaatiin ni mirkanaa\'u; olkaa\'uun mirkanaa\'e jechuu miti.',
                ti: 'ፍቓድ ስራሕን ምስክር ወረቐት ምዝገባን የድልዩ። ሰነዳት ብኣመሓዳሪ ስርዓት ይረጋገጹ፤ ምጽዓን ማለት ተረጋጊጹ ማለት ኣይኮነን።',
              ),
              style: t.bodySmall?.copyWith(color: c.text2),
            ),
            const SizedBox(height: Space.s12),
            for (final type in FacilityDocumentType.values) ...[
              _documentRow(type, s),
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
              label: s.pick(
                en: 'Facility name',
                am: 'የተቋሙ ስም',
                om: 'Maqaa dhaabbataa',
                ti: 'ስም ትካል',
              ),
              value: _facilityName.text.trim(),
            ),
            FacilityApplicationKeyValueRow(
              label: s.pick(en: 'Type', am: 'አይነት', om: 'Gosa', ti: 'ዓይነት'),
              value: _facilityType,
            ),
            FacilityApplicationKeyValueRow(
              label: s.pick(
                en: 'License number',
                am: 'የአሠራር ፈቃድ ቁጥር',
                om: 'Lakkoofsa hayyamaa',
                ti: 'ቁጽሪ ፍቓድ',
              ),
              value: _licenseNumber.text.trim(),
            ),
            FacilityApplicationKeyValueRow(
              label: s.pick(en: 'City', am: 'ከተማ', om: 'Magaalaa', ti: 'ከተማ'),
              value: '$_region · ${_city.text.trim()}',
            ),
            FacilityApplicationKeyValueRow(
              label: s.pick(
                en: 'Representative',
                am: 'ወኪል',
                om: 'Bakka bu\'aa',
                ti: 'ወኪል',
              ),
              value: '${_repName.text.trim()} · ${_repEmail.text.trim()}',
            ),
            FacilityApplicationKeyValueRow(
              label: s.pick(
                en: 'Documents',
                am: 'ሰነዶች',
                om: 'Sanadoota',
                ti: 'ሰነዳት',
              ),
              value:
                  '${docs.where((d) => d.isCurrent).length} ${s.pick(en: 'uploaded', am: 'ተጭነዋል', om: 'olkaa\'aman', ti: 'ተጻዒኖም')}',
            ),
            if (missingDocs.isNotEmpty) ...[
              const SizedBox(height: Space.s8),
              Text(
                s.pick(
                  en: 'Missing required documents: ${missingDocs.map((d) => facilityDocumentTypeLabel(d, s)).join(', ')}',
                  am: 'ያልተጫኑ የሚያስፈልጉ ሰነዶች፡ ${missingDocs.map((d) => facilityDocumentTypeLabel(d, s)).join(', ')}',
                  om: 'Sanadoota barbaachisan hir\'atan: ${missingDocs.map((d) => facilityDocumentTypeLabel(d, s)).join(', ')}',
                  ti: 'ዝጎደሉ ዘድልዩ ሰነዳት፡ ${missingDocs.map((d) => facilityDocumentTypeLabel(d, s)).join(', ')}',
                ),
                style: t.bodySmall?.copyWith(color: c.text2),
              ),
            ],
            const SizedBox(height: Space.s12),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                s.pick(
                  en: 'I confirm the information provided is accurate.',
                  am: 'የሰጠኋቸው መረጃዎች ትክክል ናቸው ብዬ አረጋግጣለሁ።',
                  om: 'Odeeffannoon kenname sirrii ta\'uu isaa nan mirkaneessa.',
                  ti: 'ዝተዋህበ ሓበሬታ ትኽክል ምዃኑ አረጋግጽ።',
                ),
              ),
              value: _submissionConfirmed,
              onChanged: (v) =>
                  setState(() => _submissionConfirmed = v ?? false),
            ),
          ],
        );
    }
  }

  Widget _documentRow(FacilityDocumentType type, AppStrings s) {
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
                  '${facilityDocumentTypeLabel(type, s)}${required ? ' *' : ''}',
                  style: t.titleSmall,
                ),
                const SizedBox(height: Space.s4),
                Text(
                  current == null
                      ? s.pick(
                          en: 'Not uploaded',
                          am: 'አልተጫነም',
                          om: 'Hin olkaa\'amne',
                          ti: 'ኣይተጻዕነን',
                        )
                      : '${current.fileName} · ${facilityDocumentSizeLabel(current.fileSize)}',
                  style: t.bodySmall?.copyWith(color: c.text2),
                ),
                if (current != null) ...[
                  const SizedBox(height: Space.s2),
                  FacilityDocumentStatusText(
                    status: current.verificationStatus,
                    lang: s.lang,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: Space.s8),
          OutlinedButton(
            onPressed: _anyBusy ? null : () => _pickAndUpload(type),
            child: _uploadingType == type
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    current == null
                        ? s.pick(
                            en: 'Upload',
                            am: 'ይጫኑ',
                            om: 'Olkaa\'i',
                            ti: 'ጽዓን',
                          )
                        : s.pick(
                            en: 'Replace',
                            am: 'ይቀይሩ',
                            om: 'Jijjiiri',
                            ti: 'ቀይር',
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final s = AppStrings(settings.language);
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final titles = _stepTitles(s);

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
                title: s.pick(
                  en: 'Facility registration',
                  am: 'የተቋም ምዝገባ',
                  om: 'Galmee dhaabbataa',
                  ti: 'ምዝገባ ትካል',
                ),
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
                                    s.pick(
                                      en: 'Step ${_step + 1} of $_stepCount · ${titles[_step]}',
                                      am: 'ደረጃ ${_step + 1} ከ$_stepCount · ${titles[_step]}',
                                      om: 'Tarkaanfii ${_step + 1} / $_stepCount · ${titles[_step]}',
                                      ti: 'ደረጃ ${_step + 1} ካብ $_stepCount · ${titles[_step]}',
                                    ),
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
                                children: [_buildStep(s)],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                Space.s16,
                                Space.s8,
                                Space.s16,
                                0,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: _anyBusy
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
                                            ? s.pick(
                                                en: 'Save draft',
                                                am: 'ረቂቅ አስቀምጥ',
                                                om: 'Wixinee olkaa\'i',
                                                ti: 'ረቂቕ ዓቅብ',
                                              )
                                            : s.t('Back'),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: Space.s12),
                                  Expanded(
                                    child: FilledButton(
                                      onPressed: _anyBusy ? null : _continue,
                                      child: Text(
                                        _busy
                                            ? s.pick(
                                                en: 'Please wait…',
                                                am: 'እንጠብቃለን…',
                                                om: 'Maaloo eegaa…',
                                                ti: 'በጃኹም ተጸበዩ…',
                                              )
                                            : _step == _stepCount - 1
                                            ? s.pick(
                                                en: 'Submit application',
                                                am: 'ማመልከቻውን ያስገቡ',
                                                om: 'Iyyannoo galchi',
                                                ti: 'መመልከቻ ኣእቱ',
                                              )
                                            : s.t('Continue'),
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
