import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:file_picker/file_picker.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/error_message.dart';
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

  bool _isAm() {
    final settings = context.read<AppSettingsCubit>().state;
    return AppStrings(settings.language).isAm;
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
        _isAm()
            ? 'ማመልከቻው ${updated.applicationReference} ገብቷል'
            : 'Application ${updated.applicationReference} submitted.',
      );
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      if (mounted) {
        showFacilityApplicationMessage(context, errorMessageOf(e));
      }
    }
  }

  Future<void> _pickAndUpload(FacilityDocumentType type) async {
    final isAm = _isAm();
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

  Future<void> _previewDocument(FacilityApplicationDocument document) async {
    final isAm = _isAm();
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
                    '${facilityDocumentTypeLabel(document.documentType, isAm)} · ${facilityDocumentSizeLabel(document.fileSize)}',
                    style: Theme.of(dialogContext).textTheme.bodyMedium,
                  ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(isAm ? 'እሺ' : 'OK'),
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

  Widget _kv(String label, String? value, bool isAm) {
    if (value == null || value.trim().isEmpty) return const SizedBox.shrink();
    return FacilityApplicationKeyValueRow(label: label, value: value);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final isAm = AppStrings(settings.language).isAm;
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final app = _application;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: isAm ? 'የማመልከቻ ዝርዝር' : 'Application details',
            onBack: () => Navigator.of(context).pop(_changed),
            backTooltip: isAm ? 'ተመለስ' : 'Back',
          ),
          body: _loading
              ? const Padding(
                  padding: EdgeInsets.all(Space.s24),
                  child: Center(child: CircularProgressIndicator()),
                )
              : _error != null || app == null
              ? Padding(
                  padding: const EdgeInsets.all(Space.s24),
                  child: StitchErrorState(
                    title: isAm
                        ? 'ማመልከቻውን መጫን አልተቻለም'
                        : 'Could not load the application',
                    message: _error ?? '',
                    retryLabel: isAm ? 'እንደገና ይሞክሩ' : 'Try again',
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
                        isAm: isAm,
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
                      title: isAm
                          ? 'ተጨማሪ መረጃ ያስፈልጋል'
                          : 'Additional information required',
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
                      title: isAm ? 'የውድቅ ምክንያት' : 'Rejection reason',
                      child: Text(
                        app.rejectionReason!,
                        style: t.bodyMedium?.copyWith(color: c.text1),
                      ),
                    ),
                  ],
                  const SizedBox(height: Space.s16),
                  FacilityApplicationSection(
                    title: isAm ? 'የተቋም መረጃ' : 'Facility information',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _kv(
                          isAm ? 'አይነት' : 'Facility type',
                          app.facilityType,
                          isAm,
                        ),
                        _kv(
                          isAm ? 'መግለጫ' : 'Description',
                          app.description,
                          isAm,
                        ),
                        _kv(
                          isAm ? 'የምዝገባ ቁጥር' : 'Registration number',
                          app.registrationNumber,
                          isAm,
                        ),
                        _kv(
                          isAm ? 'የአሠራር ፈቃድ ቁጥር' : 'License number',
                          app.licenseNumber,
                          isAm,
                        ),
                        _kv(
                          isAm ? 'ፈቃድ አውጪ' : 'License issuing authority',
                          app.licenseIssuingAuthority,
                          isAm,
                        ),
                        _kv(
                          isAm ? 'ዓመት' : 'Year established',
                          app.yearEstablished?.toString(),
                          isAm,
                        ),
                        _kv(
                          isAm ? 'ኢሜይል' : 'Official email',
                          app.officialEmail,
                          isAm,
                        ),
                        _kv(
                          isAm ? 'ስልክ' : 'Official phone',
                          app.officialPhone,
                          isAm,
                        ),
                        _kv(
                          isAm ? 'አማራጭ ስልክ' : 'Alternative phone',
                          app.alternatePhone,
                          isAm,
                        ),
                        _kv(isAm ? 'ድረ-ገጽ' : 'Website', app.website, isAm),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  FacilityApplicationSection(
                    title: isAm ? 'ቦታ' : 'Location',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _kv(isAm ? 'ክልል' : 'Region', app.region, isAm),
                        _kv(isAm ? 'ዞን' : 'Zone', app.zone, isAm),
                        _kv(isAm ? 'ከተማ' : 'City', app.city, isAm),
                        _kv(isAm ? 'ክፍለ ከተማ' : 'Sub-city', app.subCity, isAm),
                        _kv(
                          isAm ? 'አድራሻ' : 'Street address',
                          app.streetAddress,
                          isAm,
                        ),
                        _kv(
                          'GPS',
                          app.latitude == null
                              ? null
                              : '${app.latitude}, ${app.longitude}',
                          isAm,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  FacilityApplicationSection(
                    title: isAm ? 'አገልግሎቶች' : 'Healthcare services',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _kv(isAm ? 'አገልግሎቶች' : 'Services', app.services, isAm),
                        _kv(
                          isAm ? 'ልዩ ሙያዎች' : 'Specialties',
                          app.specialties,
                          isAm,
                        ),
                        _kv(
                          isAm ? 'ክፍሎች' : 'Departments',
                          app.departments,
                          isAm,
                        ),
                        _kv(
                          isAm ? 'የአሠራር ሰዓታት' : 'Operating hours',
                          app.operatingHours,
                          isAm,
                        ),
                        _kv(
                          isAm ? 'የድንገተኛ አገልግሎት' : 'Emergency services',
                          app.emergencyServices
                              ? (isAm ? 'አዎ' : 'Yes')
                              : (isAm ? 'አይደለም' : 'No'),
                          isAm,
                        ),
                        _kv(
                          isAm ? 'ቀጠሮ' : 'Appointments',
                          app.appointmentAvailability
                              ? (isAm ? 'አዎ' : 'Yes')
                              : (isAm ? 'አይደለም' : 'No'),
                          isAm,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  FacilityApplicationSection(
                    title: isAm ? 'ተወካይ' : 'Authorized representative',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _kv(
                          isAm ? 'ስም' : 'Full name',
                          app.representativeFullName,
                          isAm,
                        ),
                        _kv(
                          isAm ? 'ማዕረግ' : 'Job title',
                          app.representativeTitle,
                          isAm,
                        ),
                        _kv(
                          isAm ? 'ስልክ' : 'Phone',
                          app.representativePhone,
                          isAm,
                        ),
                        _kv(
                          isAm ? 'ኢሜይል' : 'Email',
                          app.representativeEmail,
                          isAm,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  FacilityApplicationSection(
                    title: isAm ? 'ሰነዶች' : 'Supporting documents',
                    child: _documents.isEmpty
                        ? Text(
                            isAm
                                ? 'ሰነዶች አልተጫኑም።'
                                : 'No documents uploaded yet.',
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
                                              isAm,
                                            ),
                                            style: t.bodySmall?.copyWith(
                                              color: c.text2,
                                            ),
                                          ),
                                          const SizedBox(height: Space.s2),
                                          FacilityDocumentStatusText(
                                            status: document.verificationStatus,
                                            isAm: isAm,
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
                                      tooltip: isAm ? 'ይመልከቱ' : 'View document',
                                      onPressed: _busy
                                          ? null
                                          : () => _previewDocument(document),
                                      icon: const Icon(
                                        Icons.visibility_outlined,
                                      ),
                                    ),
                                    if (app.isEditable)
                                      IconButton(
                                        tooltip: isAm
                                            ? 'ይቀይሩ'
                                            : 'Replace document',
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
                child: _actions(app, isAm),
              ),
            ),
    );
  }

  Widget _actions(FacilityApplication app, bool isAm) {
    switch (app.status) {
      case FacilityApplicationStatus.draft:
        return Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _busy ? null : _openForm,
                child: Text(isAm ? 'ዝርዝሮችን ያርትዑ' : 'Edit details'),
              ),
            ),
            const SizedBox(width: Space.s12),
            Expanded(
              child: FilledButton(
                onPressed: _busy ? null : () => _submit(resubmit: false),
                child: Text(isAm ? 'ማመልከቻውን ያስገቡ' : 'Submit application'),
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
                child: Text(isAm ? 'ማስተካከያ ያድርጉ' : 'Make corrections'),
              ),
            ),
            const SizedBox(width: Space.s12),
            Expanded(
              child: FilledButton(
                onPressed: _busy ? null : () => _submit(resubmit: true),
                child: Text(isAm ? 'እንደገና ያስገቡ' : 'Resubmit'),
              ),
            ),
          ],
        );
      case FacilityApplicationStatus.approved:
        return Text(
          isAm
              ? 'ይህ የተቋምዎ ${app.facilityName} በMediConnect ላይ ንቁ ነው። የተቋም አስተዳዳሪ ግብዣ ወደ ${app.representativeEmail ?? ''} ተልኳል።'
              : 'Your facility ${app.facilityName} is active on MediConnect. A facility administrator invitation was issued to ${app.representativeEmail ?? ''}.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).textTheme.bodyMedium?.color),
        );
      case FacilityApplicationStatus.submitted:
      case FacilityApplicationStatus.underReview:
        return Text(
          isAm
              ? 'የሥርዓት አስተዳዳሪው ማመልከቻዎን እየመረመረ ነው።'
              : 'A system administrator is reviewing your application.',
          style: Theme.of(context).textTheme.bodyMedium,
        );
      case FacilityApplicationStatus.rejected:
        return Text(
          isAm ? 'ይህ ማመልከቻ ውድቅ ተደርጓል። አዲስ ማመልከቻ መፍጠር ይችላሉ።' : 'This application was rejected. You can create a new application.',
          style: Theme.of(context).textTheme.bodyMedium,
        );
    }
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
