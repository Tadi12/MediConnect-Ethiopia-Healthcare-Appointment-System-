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
import 'facility_registration_screen.dart';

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

class ApplicantApplicationDetailsScreen extends StatefulWidget {
  const ApplicantApplicationDetailsScreen({
    super.key,
    required this.accessToken,
    required this.gateway,
    required this.applicationId,
  });

  final String accessToken;
  final FacilityApplicationGateway gateway;
  final String applicationId;

  @override
  State<ApplicantApplicationDetailsScreen> createState() =>
      _ApplicantApplicationDetailsScreenState();
}

class _ApplicantApplicationDetailsScreenState
    extends State<ApplicantApplicationDetailsScreen> {
  FacilityApplication? _application;
  List<FacilityApplicationDocument> _documents = const [];
  bool _loading = true;
  bool _busy = false;
  bool _changed = false;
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
      final app = await widget.gateway.getMine(
        accessToken: widget.accessToken,
        applicationId: widget.applicationId,
      );
      final docs = await widget.gateway.listDocuments(
        accessToken: widget.accessToken,
        applicationId: widget.applicationId,
      );
      if (!mounted) return;
      setState(() {
        _application = app;
        _documents = docs;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorMessageOf(e);
        _loading = false;
      });
    }
  }

  AppStrings _strings() {
    final settings = context.read<AppSettingsCubit>().state;
    return AppStrings(settings.language);
  }

  Future<void> _openForm() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => FacilityRegistrationScreen(
          accessToken: widget.accessToken,
          gateway: widget.gateway,
          applicationId: widget.applicationId,
        ),
      ),
    );
    _changed = true;
    await _load();
  }

  Future<void> _submit({required bool resubmit}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final updated = await widget.gateway.submit(
        accessToken: widget.accessToken,
        applicationId: widget.applicationId,
        resubmit: resubmit,
      );
      _changed = true;
      if (!mounted) return;
      setState(() {
        _application = updated;
        _busy = false;
      });
      showFacilityApplicationMessage(
        context,
        _strings().pick(
          en: 'Application ${updated.applicationReference} submitted.',
          am: 'ማመልከቻው ${updated.applicationReference} ገብቷል',
          om: 'Iyyannoon ${updated.applicationReference} galmeeffameera.',
          ti: 'መመልከቻ ${updated.applicationReference} ተላኢኹ።',
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      if (mounted) {
        showFacilityApplicationMessage(context, errorMessageOf(e));
      }
    }
  }

  Future<void> _pickAndUpload(FacilityDocumentType type) async {
    final s = _strings();
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
      withData: true,
      allowMultiple: false,
    );
    final file = result?.files.firstOrNull;
    if (file == null || !mounted) return;
    final bytes = file.bytes;
    final mime = _mimeForExtension(file.extension);
    if (bytes == null || mime == null) {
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
    setState(() => _busy = true);
    try {
      await widget.gateway.uploadDocument(
        accessToken: widget.accessToken,
        applicationId: widget.applicationId,
        documentType: type,
        fileName: file.name,
        mimeType: mime,
        bytes: bytes,
      );
      _changed = true;
      await _load();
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
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _previewDocument(FacilityApplicationDocument document) async {
    final s = _strings();
    setState(() => _busy = true);
    try {
      final bytes = await widget.gateway.downloadDocument(
        accessToken: widget.accessToken,
        applicationId: widget.applicationId,
        documentId: document.documentId,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(document.fileName),
          content: SingleChildScrollView(
            child: document.mimeType.startsWith('image/')
                ? Image.memory(bytes)
                : Text(
                    '${facilityDocumentTypeLabel(document.documentType, s)} · ${facilityDocumentSizeLabel(document.fileSize)}',
                    style: Theme.of(dialogContext).textTheme.bodyMedium,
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
    } catch (e) {
      if (mounted) {
        showFacilityApplicationMessage(context, errorMessageOf(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _kv(String label, String? value) {
    if (value == null || value.trim().isEmpty) return const SizedBox.shrink();
    return FacilityApplicationKeyValueRow(label: label, value: value);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final s = AppStrings(settings.language);
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final app = _application;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: s.pick(
              en: 'Application details',
              am: 'የማመልከቻ ዝርዝር',
              om: 'Bal\'ina iyyannoo',
              ti: 'ዝርዝር መመልከቻ',
            ),
            onBack: () => Navigator.of(context).pop(_changed),
            backTooltip: s.t('Back'),
          ),
          onRefresh: _load,
          body: _loading
              ? const DetailSectionsSkeleton(sectionCount: 3)
              : _error != null || app == null
              ? Padding(
                  padding: const EdgeInsets.all(Space.s24),
                  child: StitchErrorState(
                    title: s.pick(
                      en: 'Could not load the application',
                      am: 'ማመልከቻውን መጫን አልተቻለም',
                      om: 'Iyyannoo fe\'uun hin danda\'amne',
                      ti: 'መመልከቻ ምጽዓን ኣይተኻእለን',
                    ),
                    message: _error ?? '',
                    retryLabel: s.t('Try again'),
                    onRetry: _load,
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Padding(
                      padding: const EdgeInsets.all(Space.s16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                  Text(app.facilityName, style: t.headlineSmall),
                  const SizedBox(height: Space.s4),
                  Text(
                    app.applicationReference,
                    style: t.labelMedium?.copyWith(
                      color: c.text2,
                      fontFeatures: AppType.tabular,
                    ),
                  ),
                  const SizedBox(height: Space.s4),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FacilityApplicationStatusText(
                        status: app.status,
                        lang: s.lang,
                      ),
                      const SizedBox(height: Space.s2),
                      Text(
                        facilityApplicationDateLabel(
                          app.submittedAt ?? app.createdAt,
                        ),
                        style: t.bodySmall?.copyWith(
                          color: c.text3,
                          fontFeatures: AppType.tabular,
                        ),
                      ),
                    ],
                  ),
                  if (app.status ==
                          FacilityApplicationStatus.additionalInfoRequired &&
                      app.infoRequestMessage != null) ...[
                    const SizedBox(height: Space.s16),
                    FacilityApplicationSection(
                      title: s.pick(
                        en: 'Additional information required',
                        am: 'ተጨማሪ መረጃ ያስፈልጋል',
                        om: 'Odeeffannoon dabalataa barbaachisa',
                        ti: 'ተወሳኺ ሓበሬታ የድሊ',
                      ),
                      child: Text(
                        app.infoRequestMessage!,
                        style: t.bodyMedium?.copyWith(color: c.text1),
                      ),
                    ),
                  ],
                  if (app.status == FacilityApplicationStatus.rejected &&
                      app.rejectionReason != null) ...[
                    const SizedBox(height: Space.s16),
                    FacilityApplicationSection(
                      title: s.pick(
                        en: 'Rejection reason',
                        am: 'የውድቅ ምክንያት',
                        om: 'Sababa kufaatii',
                        ti: 'ምኽንያት ምንጻግ',
                      ),
                      child: Text(
                        app.rejectionReason!,
                        style: t.bodyMedium?.copyWith(color: c.text1),
                      ),
                    ),
                  ],
                  const SizedBox(height: Space.s16),
                  FacilityApplicationSection(
                    title: s.pick(
                      en: 'Facility information',
                      am: 'የተቋም መረጃ',
                      om: 'Odeeffannoo dhaabbataa',
                      ti: 'ሓበሬታ ትካል',
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _kv(
                          s.pick(en: 'Facility type', am: 'አይነት', om: 'Gosa', ti: 'ዓይነት'),
                          app.facilityType,
                        ),
                        _kv(
                          s.pick(en: 'Description', am: 'መግለጫ', om: 'Ibsa', ti: 'መግለጺ'),
                          app.description,
                        ),
                        _kv(
                          s.pick(en: 'Registration number', am: 'የምዝገባ ቁጥር', om: 'Lakkoofsa galmee', ti: 'ቁጽሪ ምዝገባ'),
                          app.registrationNumber,
                        ),
                        _kv(
                          s.pick(en: 'License number', am: 'የአሠራር ፈቃድ ቁጥር', om: 'Lakkoofsa hayyamaa', ti: 'ቁጽሪ ፍቓድ'),
                          app.licenseNumber,
                        ),
                        _kv(
                          s.pick(en: 'License issuing authority', am: 'ፈቃድ አውጪ', om: 'Qaama hayyama kenne', ti: 'ፍቓድ ዝሃበ ኣካል'),
                          app.licenseIssuingAuthority,
                        ),
                        _kv(
                          s.pick(en: 'Year established', am: 'ዓመት', om: 'Bara hundeeffame', ti: 'ዝተመስረተሉ ዓመት'),
                          app.yearEstablished?.toString(),
                        ),
                        _kv(
                          s.pick(en: 'Official email', am: 'ኢሜይል', om: 'Imeelii waajjiraa', ti: 'ወግዓዊ ኢመይል'),
                          app.officialEmail,
                        ),
                        _kv(
                          s.pick(en: 'Official phone', am: 'ስልክ', om: 'Bilbila waajjiraa', ti: 'ወግዓዊ ስልኪ'),
                          app.officialPhone,
                        ),
                        _kv(
                          s.pick(en: 'Alternative phone', am: 'አማራጭ ስልክ', om: 'Bilbila biraa', ti: 'ተወሳኺ ስልኪ'),
                          app.alternatePhone,
                        ),
                        _kv(
                          s.pick(en: 'Website', am: 'ድረ-ገጽ', om: 'Weebsaayitii', ti: 'መርበብ ሓበሬታ'),
                          app.website,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  FacilityApplicationSection(
                    title: s.pick(en: 'Location', am: 'ቦታ', om: 'Bakka', ti: 'ቦታ'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _kv(s.pick(en: 'Region', am: 'ክልል', om: 'Naannoo', ti: 'ክልል'), app.region),
                        _kv(s.pick(en: 'Zone', am: 'ዞን', om: 'Godina', ti: 'ዞባ'), app.zone),
                        _kv(s.pick(en: 'City', am: 'ከተማ', om: 'Magaalaa', ti: 'ከተማ'), app.city),
                        _kv(s.pick(en: 'Sub-city', am: 'ክፍለ ከተማ', om: 'Kutaa magaalaa', ti: 'ክፍለ ከተማ'), app.subCity),
                        _kv(
                          s.pick(en: 'Street address', am: 'አድራሻ', om: 'Teessoo daandii', ti: 'ኣድራሻ'),
                          app.streetAddress,
                        ),
                        _kv(
                          'GPS',
                          app.latitude == null
                              ? null
                              : '${app.latitude}, ${app.longitude}',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  FacilityApplicationSection(
                    title: s.pick(en: 'Healthcare services', am: 'አገልግሎቶች', om: 'Tajaajiloota fayyaa', ti: 'ኣገልግሎታት ጥዕና'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _kv(s.pick(en: 'Services', am: 'አገልግሎቶች', om: 'Tajaajiloota', ti: 'ኣገልግሎታት'), app.services),
                        _kv(
                          s.pick(en: 'Specialties', am: 'ልዩ ሙያዎች', om: 'Ogummaa addaa', ti: 'ፍሉያት ክእለታት'),
                          app.specialties,
                        ),
                        _kv(
                          s.pick(en: 'Departments', am: 'ክፍሎች', om: 'Kutaalee', ti: 'ክፍልታት'),
                          app.departments,
                        ),
                        _kv(
                          s.pick(en: 'Operating hours', am: 'የአሠራር ሰዓታት', om: 'Sa\'aatii hojii', ti: 'ሰዓታት ስራሕ'),
                          app.operatingHours,
                        ),
                        _kv(
                          s.pick(en: 'Emergency services', am: 'የድንገተኛ አገልግሎት', om: 'Tajaajila hatattamaa', ti: 'ህጹጽ ረድኤት'),
                          app.emergencyServices ? s.t('Yes') : s.t('No'),
                        ),
                        _kv(
                          s.pick(en: 'Appointments', am: 'ቀጠሮ', om: 'Beellamoota', ti: 'ቆጸራታት'),
                          app.appointmentAvailability ? s.t('Yes') : s.t('No'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  FacilityApplicationSection(
                    title: s.pick(en: 'Authorized representative', am: 'ተወካይ', om: 'Bakka bu\'aa hayyamame', ti: 'ዝተፈቕደ ወኪል'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _kv(s.t('Full name'), app.representativeFullName),
                        _kv(
                          s.pick(en: 'Job title', am: 'ማዕረግ', om: 'Gahee hojii', ti: 'መዓርግ ስራሕ'),
                          app.representativeTitle,
                        ),
                        _kv(s.t('Phone'), app.representativePhone),
                        _kv(s.t('Email'), app.representativeEmail),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  FacilityApplicationSection(
                    title: s.pick(en: 'Supporting documents', am: 'ሰነዶች', om: 'Sanadoota deeggarsaa', ti: 'ደገፍቲ ሰነዳት'),
                    child: _documents.isEmpty
                        ? Text(
                            s.pick(
                              en: 'No documents uploaded yet.',
                              am: 'ሰነዶች አልተጫኑም።',
                              om: 'Hanga ammaatti sanadni olkaa\'ame hin jiru.',
                              ti: 'ክሳብ ሕጂ ሰነድ ኣይተጻዕነን።',
                            ),
                            style: t.bodySmall?.copyWith(color: c.text2),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final document in _documents) ...[
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            document.fileName,
                                            style: t.titleSmall,
                                          ),
                                          const SizedBox(height: Space.s2),
                                          Text(
                                            facilityDocumentTypeLabel(
                                              document.documentType,
                                              s,
                                            ),
                                            style: t.bodySmall?.copyWith(
                                              color: c.text2,
                                            ),
                                          ),
                                          const SizedBox(height: Space.s2),
                                          FacilityDocumentStatusText(
                                            status: document.verificationStatus,
                                            lang: s.lang,
                                          ),
                                          if (document.verificationNotes !=
                                              null) ...[
                                            const SizedBox(height: Space.s2),
                                            Text(
                                              document.verificationNotes!,
                                              style: t.bodySmall?.copyWith(
                                                color: c.text2,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: s.pick(
                                        en: 'View document',
                                        am: 'ይመልከቱ',
                                        om: 'Sanada ilaali',
                                        ti: 'ሰነድ ርኣዩ',
                                      ),
                                      onPressed: _busy
                                          ? null
                                          : () => _previewDocument(document),
                                      icon: const Icon(
                                        Icons.visibility_outlined,
                                      ),
                                    ),
                                    if (app.isEditable)
                                      IconButton(
                                        tooltip: s.pick(
                                          en: 'Replace document',
                                          am: 'ይቀይሩ',
                                          om: 'Sanada jijjiiri',
                                          ti: 'ሰነድ ቀይር',
                                        ),
                                        onPressed: _busy
                                            ? null
                                            : () => _pickAndUpload(
                                                document.documentType,
                                              ),
                                        icon: const Icon(Icons.upload_outlined),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: Space.s12),
                              ],
                            ],
                          ),
                  ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      ),
      bottomNavigationBar: app == null || _loading
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.s16,
                  Space.s8,
                  Space.s16,
                  Space.s16,
                ),
                child: _actions(app, s),
              ),
            ),
    );
  }

  Widget _actions(FacilityApplication app, AppStrings s) {
    switch (app.status) {
      case FacilityApplicationStatus.draft:
        return Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _busy ? null : _openForm,
                child: Text(
                  s.pick(
                    en: 'Edit details',
                    am: 'ዝርዝሮችን ያርትዑ',
                    om: 'Bal\'ina gulaali',
                    ti: 'ዝርዝር ኣርም',
                  ),
                ),
              ),
            ),
            const SizedBox(width: Space.s12),
            Expanded(
              child: FilledButton(
                onPressed: _busy ? null : () => _submit(resubmit: false),
                child: Text(
                  s.pick(
                    en: 'Submit application',
                    am: 'ማመልከቻውን ያስገቡ',
                    om: 'Iyyannoo galchi',
                    ti: 'መመልከቻ ኣእቱ',
                  ),
                ),
              ),
            ),
          ],
        );
      case FacilityApplicationStatus.additionalInfoRequired:
        return Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _busy ? null : _openForm,
                child: Text(
                  s.pick(
                    en: 'Make corrections',
                    am: 'ማስተካከያ ያድርጉ',
                    om: 'Sirreeffama godhi',
                    ti: 'ምስትኽኻል ግበሩ',
                  ),
                ),
              ),
            ),
            const SizedBox(width: Space.s12),
            Expanded(
              child: FilledButton(
                onPressed: _busy ? null : () => _submit(resubmit: true),
                child: Text(
                  s.pick(
                    en: 'Resubmit',
                    am: 'እንደገና ያስገቡ',
                    om: 'Irra deebi\'ii galchi',
                    ti: 'ደጊምካ ኣእቱ',
                  ),
                ),
              ),
            ),
          ],
        );
      case FacilityApplicationStatus.approved:
        return Text(
          s.pick(
            en: 'Your facility ${app.facilityName} is active on MediConnect. A facility administrator invitation was issued to ${app.representativeEmail ?? ''}.',
            am: 'ይህ የተቋምዎ ${app.facilityName} በMediConnect ላይ ንቁ ነው። የተቋም አስተዳዳሪ ግብዣ ወደ ${app.representativeEmail ?? ''} ተልኳል።',
            om: 'Dhaabbanni keessan ${app.facilityName} MediConnect irratti hojii eegaleera. Affeerraan bulchaa dhaabbataa gara ${app.representativeEmail ?? ''} ergameera.',
            ti: 'ትካልኩም ${app.facilityName} ኣብ MediConnect ንጡፍ እዩ። ዕድመ ኣመሓዳሪ ትካል ናብ ${app.representativeEmail ?? ''} ተላኢኹ ኣሎ።',
          ),
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).textTheme.bodyMedium?.color),
        );
      case FacilityApplicationStatus.submitted:
      case FacilityApplicationStatus.underReview:
        return Text(
          s.pick(
            en: 'A system administrator is reviewing your application.',
            am: 'የሥርዓት አስተዳዳሪው ማመልከቻዎን እየመረመረ ነው።',
            om: 'Bulchaan sirnaa iyyannoo keessan gamaaggamaa jira.',
            ti: 'ኣመሓዳሪ ስርዓት መመልከቻኹም ይግምግም ኣሎ።',
          ),
          style: Theme.of(context).textTheme.bodyMedium,
        );
      case FacilityApplicationStatus.rejected:
        return Text(
          s.pick(
            en: 'This application was rejected. You can create a new application.',
            am: 'ይህ ማመልከቻ ውድቅ ተደርጓል። አዲስ ማመልከቻ መፍጠር ይችላሉ።',
            om: 'Iyyannoon kun kufameera. Iyyannoo haaraa uumuu dandeessu.',
            ti: 'እዚ መመልከቻ ተነጺጉ እዩ። ሓድሽ መመልከቻ ክትፈጥሩ ትኽእሉ።',
          ),
          style: Theme.of(context).textTheme.bodyMedium,
        );
    }
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
