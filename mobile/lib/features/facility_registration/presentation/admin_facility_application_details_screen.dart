import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/error_message.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../data/facility_application_api_client.dart';
import '../domain/facility_application.dart';
import 'facility_application_widgets.dart';

class AdminFacilityApplicationDetailsScreen extends StatefulWidget {
  const AdminFacilityApplicationDetailsScreen({
    super.key,
    required this.accessToken,
    required this.gateway,
    required this.applicationId,
  });

  final String accessToken;
  final FacilityApplicationGateway gateway;
  final String applicationId;

  @override
  State<AdminFacilityApplicationDetailsScreen> createState() =>
      _AdminFacilityApplicationDetailsScreenState();
}

class _AdminFacilityApplicationDetailsScreenState
    extends State<AdminFacilityApplicationDetailsScreen> {
  FacilityApplication? _application;
  List<FacilityApplicationDocument> _documents = const [];
  List<FacilityInvitation> _invitations = const [];
  List<FacilityApplicationAuditEntry> _audit = const [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool _isAm() {
    final settings = context.read<AppSettingsCubit>().state;
    return AppStrings(settings.language).isAm;
  }

  Future<T?> _bestEffort<T>(Future<T> Function() call) async {
    try {
      return await call();
    } catch (_) {
      return null;
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final app = await widget.gateway.getForAdmin(
        accessToken: widget.accessToken,
        applicationId: widget.applicationId,
      );
      final docs = await widget.gateway.listDocuments(
        accessToken: widget.accessToken,
        applicationId: widget.applicationId,
        admin: true,
      );
      final invitations =
          await _bestEffort(
            () => widget.gateway.listInvitations(
              accessToken: widget.accessToken,
              applicationId: widget.applicationId,
            ),
          ) ??
          const <FacilityInvitation>[];
      final audit =
          await _bestEffort(
            () => widget.gateway.listAudit(
              accessToken: widget.accessToken,
              applicationId: widget.applicationId,
            ),
          ) ??
          const <FacilityApplicationAuditEntry>[];
      if (!mounted) return;
      setState(() {
        _application = app;
        _documents = docs;
        _invitations = invitations;
        _audit = audit;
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

  Future<void> _run(
    Future<void> Function() action, {
    String? successMessage,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      await _load();
      if (!mounted) return;
      if (successMessage != null) {
        showFacilityApplicationMessage(context, successMessage);
      }
    } catch (e) {
      if (mounted) {
        showFacilityApplicationMessage(context, errorMessageOf(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showTokenDialog(String token, String invitedEmail) async {
    final isAm = _isAm();
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(isAm ? 'የአስተዳዳሪ ግብዣ' : 'Facility administrator invitation'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isAm
                    ? 'ይህ ኮድ አንድ ጊዜ ብቻ ይታያል። ለ$invitedEmail ያጋሩት።'
                    : 'This code is shown only once. Share it with $invitedEmail.',
                style: Theme.of(dialogContext).textTheme.bodyMedium,
              ),
              const SizedBox(height: Space.s12),
              SelectableText(
                token,
                style: Theme.of(dialogContext).textTheme.bodySmall
                    ?.copyWith(fontFeatures: AppType.tabular),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: token));
              if (dialogContext.mounted) {
                showFacilityApplicationMessage(
                  dialogContext,
                  isAm ? 'ኮዱ ተቀድቷል' : 'Invitation code copied.',
                );
              }
            },
            icon: const Icon(Icons.copy_outlined),
            label: Text(isAm ? 'ኮዱን ይቅዱ' : 'Copy code'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(isAm ? 'እሺ' : 'Done'),
          ),
        ],
      ),
    );
  }

  Future<String?> _promptText({
    required String title,
    required String label,
    required String hint,
    int minLength = 1,
    int maxLines = 3,
    String? confirmLabel,
  }) async {
    final controller = TextEditingController();
    final isAm = _isAm();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          maxLines: maxLines,
          decoration: InputDecoration(labelText: label, hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(isAm ? 'ሰርዝ' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.length < minLength) return;
              Navigator.of(dialogContext).pop(value);
            },
            child: Text(confirmLabel ?? (isAm ? 'አስገባ' : 'Submit')),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _verifyDocument(FacilityApplicationDocument document) async {
    final isAm = _isAm();
    var status =
        document.verificationStatus == DocumentVerificationStatus.verified
        ? DocumentVerificationStatus.verified
        : DocumentVerificationStatus.pending;
    final notes = TextEditingController(text: document.verificationNotes ?? '');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(isAm ? 'የሰነድ ማረጋገጫ' : 'Verify document'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  document.fileName,
                  style: Theme.of(dialogContext).textTheme.titleSmall,
                ),
                const SizedBox(height: Space.s12),
                DropdownButtonFormField<DocumentVerificationStatus>(
                  initialValue: status,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: isAm ? 'ውሳኔ' : 'Decision',
                  ),
                  items: [
                    for (final option in DocumentVerificationStatus.values)
                      DropdownMenuItem(
                        value: option,
                        child: Text(
                          documentVerificationStatusLabel(option, isAm),
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => status = value);
                    }
                  },
                ),
                const SizedBox(height: Space.s12),
                TextField(
                  controller: notes,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: isAm ? 'ማስታወሻ (አማራጭ)' : 'Notes (optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(isAm ? 'ሰርዝ' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(isAm ? 'ማረጋገጫን አስቀምጥ' : 'Save verification'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) {
      notes.dispose();
      return;
    }
    final chosen = status;
    final noteText = notes.text.trim();
    notes.dispose();
    await _run(
      () => widget.gateway.verifyDocument(
        accessToken: widget.accessToken,
        applicationId: widget.applicationId,
        documentId: document.documentId,
        status: chosen,
        notes: noteText.isEmpty ? null : noteText,
      ),
      successMessage: isAm
          ? 'የሰነዱ ማረጋገጫ ተቀናብሯል'
          : 'Document verification saved.',
    );
  }

  Future<void> _previewDocument(FacilityApplicationDocument document) async {
    final isAm = _isAm();
    setState(() => _busy = true);
    try {
      final bytes = await widget.gateway.downloadDocument(
        accessToken: widget.accessToken,
        applicationId: widget.applicationId,
        documentId: document.documentId,
        admin: true,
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

  Future<void> _requestInfo() async {
    final isAm = _isAm();
    final selected = <String>{
      for (final doc in _documents)
        if (doc.isCurrent &&
            doc.verificationStatus != DocumentVerificationStatus.verified)
          doc.documentId,
    };
    final messageController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Text(
              isAm ? 'ተጨማሪ መረጃ ይጠይቁ' : 'Request additional information',
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: messageController,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText: isAm ? 'መልእክት' : 'Message to the applicant',
                      hintText: isAm
                          ? 'ምን መታረም ወይም መጫን እንዳለበት ይግለጹ።'
                          : 'Explain what must be corrected or uploaded.',
                    ),
                    onChanged: (_) {},
                  ),
                  const SizedBox(height: Space.s12),
                  Text(
                    isAm ? 'ሰነዶች (አማራጭ)' : 'Documents (optional)',
                    style: Theme.of(dialogContext).textTheme.labelLarge,
                  ),
                  for (final doc in _documents.where((d) => d.isCurrent))
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(doc.fileName),
                      subtitle: Text(
                        facilityDocumentTypeLabel(doc.documentType, isAm),
                      ),
                      value: selected.contains(doc.documentId),
                      onChanged: (value) {
                        setDialogState(() {
                          if (value == true) {
                            selected.add(doc.documentId);
                          } else {
                            selected.remove(doc.documentId);
                          }
                        });
                      },
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(isAm ? 'ሰርዝ' : 'Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (messageController.text.trim().length < 5) return;
                  Navigator.of(dialogContext).pop(true);
                },
                child: Text(isAm ? 'መረጃ ይጠይቁ' : 'Request information'),
              ),
            ],
          );
        },
      ),
    );
    final dialogMessage = messageController.text.trim();
    messageController.dispose();
    if (confirmed != true || !mounted) return;
    final text = dialogMessage;
    if (text.length < 5) return;
    await _run(
      () => widget.gateway.requestInfo(
        accessToken: widget.accessToken,
        applicationId: widget.applicationId,
        message: text,
        documentIds: selected.toList(),
      ),
      successMessage: isAm
          ? 'ተጨማሪ መረጃ ተጠይቋል'
          : 'Additional information requested.',
    );
  }

  Future<void> _reject() async {
    final isAm = _isAm();
    final reason = await _promptText(
      title: isAm ? 'ማመልከቻውን ውድቅ ያድርጉ' : 'Reject application',
      label: isAm ? 'የውድቅ ምክንያት' : 'Rejection reason',
      hint: isAm
          ? 'ለአመልካቹ የሚታየውን ምክንያት ያስገቡ።'
          : 'Enter the reason shown to the applicant.',
      minLength: 5,
      confirmLabel: isAm ? 'ውድቅ ያድርጉ' : 'Reject',
    );
    if (reason == null || !mounted) return;
    await _run(
      () => widget.gateway.reject(
        accessToken: widget.accessToken,
        applicationId: widget.applicationId,
        reason: reason,
      ),
      successMessage: isAm ? 'ማመልከቻው ውድቅ ተደርጓል' : 'Application rejected.',
    );
  }

  Future<void> _approve() async {
    final isAm = _isAm();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isAm ? 'ማመልከቻውን ያጽድቁ' : 'Approve application'),
        content: Text(
          isAm
              ? 'ተቋሙ ይፈጠራል እና ንቁ ይሆናል፣ እና የተወካዩ የአስተዳዳሪ ግብዣ ኮድ ይቀበላል። የሚያስፈልጉ ሰነዶች ከመጽደቁ በፊት የተረጋገጡ መሆን አለባቸው።'
              : 'This creates and activates the facility and issues a facility administrator invitation code to the representative. Required documents must be verified before approval.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(isAm ? 'ሰርዝ' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(isAm ? 'አጽድቅ' : 'Approve'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final result = await widget.gateway.approve(
        accessToken: widget.accessToken,
        applicationId: widget.applicationId,
      );
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      await _showTokenDialog(result.invitationToken, result.invitedEmail);
    } catch (e) {
      if (mounted) {
        showFacilityApplicationMessage(context, errorMessageOf(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resendInvitation() async {
    setState(() => _busy = true);
    try {
      final result = await widget.gateway.resendInvitation(
        accessToken: widget.accessToken,
        applicationId: widget.applicationId,
      );
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      await _showTokenDialog(
        result.invitationToken,
        result.invitation.invitedEmail,
      );
    } catch (e) {
      if (mounted) {
        showFacilityApplicationMessage(context, errorMessageOf(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revokeInvitation(FacilityInvitation invitation) async {
    final isAm = _isAm();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isAm ? 'ግብዣውን ይሰርዙ' : 'Revoke invitation'),
        content: Text(
          isAm ? 'ይህ ግብዣ ወዲያውኑ ይሰረዛል እና መጠቀም አይቻልም።' : 'This invitation will be revoked immediately and can no longer be used.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(isAm ? 'ሰርዝ' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(isAm ? 'ግብዣውን ይሰርዙ' : 'Revoke invitation'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(
      () => widget.gateway.revokeInvitation(
        accessToken: widget.accessToken,
        applicationId: widget.applicationId,
        invitationId: invitation.invitationId,
      ),
      successMessage: isAm ? 'ግብዣው ተሰርዟል' : 'Invitation revoked.',
    );
  }

  Widget _kv(String label, String? value) {
    if (value == null || value.trim().isEmpty) return const SizedBox.shrink();
    return FacilityApplicationKeyValueRow(label: label, value: value);
  }

  Widget _actions(FacilityApplication app, bool isAm) {
    final canReview =
        app.status == FacilityApplicationStatus.submitted ||
        app.status == FacilityApplicationStatus.underReview;
    final canReject =
        canReview ||
        app.status == FacilityApplicationStatus.additionalInfoRequired;
    return Wrap(
      spacing: Space.s8,
      runSpacing: Space.s8,
      children: [
        if (app.status == FacilityApplicationStatus.submitted)
          OutlinedButton.icon(
            onPressed: _busy
                ? null
                : () => _run(
                    () => widget.gateway.startReview(
                      accessToken: widget.accessToken,
                      applicationId: widget.applicationId,
                    ),
                    successMessage: isAm ? 'ግምገማው ጀምሯል' : 'Review started.',
                  ),
            icon: const Icon(Icons.fact_check_outlined),
            label: Text(isAm ? 'ግምገማውን ጀምር' : 'Start review'),
          ),
        if (canReview)
          OutlinedButton.icon(
            onPressed: _busy ? null : _requestInfo,
            icon: const Icon(Icons.help_outline),
            label: Text(
              isAm ? 'ተጨማሪ መረጃ ይጠይቁ' : 'Request additional information',
            ),
          ),
        if (canReject)
          OutlinedButton.icon(
            onPressed: _busy ? null : _reject,
            icon: const Icon(Icons.cancel_outlined),
            label: Text(isAm ? 'ውድቅ ያድርጉ' : 'Reject'),
          ),
        if (canReview)
          FilledButton.icon(
            onPressed: _busy ? null : _approve,
            icon: const Icon(Icons.verified_outlined),
            label: Text(isAm ? 'አጽድቅ' : 'Approve'),
          ),
        if (app.status == FacilityApplicationStatus.approved)
          OutlinedButton.icon(
            onPressed: _busy ? null : _resendInvitation,
            icon: const Icon(Icons.send_outlined),
            label: Text(isAm ? 'ግብዣን እንደገና ላክ' : 'Resend invitation'),
          ),
        if (!canReview &&
            !canReject &&
            app.status != FacilityApplicationStatus.approved)
          Text(
            isAm
                ? 'በዚህ ሁኔታ ምንም እርምጃ አይደገፍም።'
                : 'No review actions are available for this status.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: context.colors.text2),
          ),
      ],
    );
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
            title: isAm ? 'የማመልከቻ ግምገማ' : 'Application review',
            onBack: () => Navigator.of(context).maybePop(),
            trailing: StitchIconButton(
              icon: Icons.refresh_outlined,
              tooltip: isAm ? 'አድስ' : 'Refresh',
              onPressed: _busy ? null : _load,
              onTeal: true,
              visualSize: 38,
              iconSize: 18,
            ),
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
                        facilityApplicationVerificationProgress(app, isAm),
                        style: t.bodySmall?.copyWith(color: c.text3),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.s16),
                  FacilityApplicationSection(
                    title: isAm ? 'የግምገማ እርምጃዎች' : 'Review actions',
                    child: _actions(app, isAm),
                  ),
                  if (app.infoRequestMessage != null) ...[
                    const SizedBox(height: Space.s12),
                    FacilityApplicationSection(
                      title: isAm
                          ? 'የተጠየቀ ተጨማሪ መረጃ'
                          : 'Requested additional information',
                      child: Text(
                        app.infoRequestMessage!,
                        style: t.bodyMedium?.copyWith(color: c.text1),
                      ),
                    ),
                  ],
                  if (app.rejectionReason != null) ...[
                    const SizedBox(height: Space.s12),
                    FacilityApplicationSection(
                      title: isAm ? 'የውድቅ ምክንያት' : 'Rejection reason',
                      child: Text(
                        app.rejectionReason!,
                        style: t.bodyMedium?.copyWith(color: c.text1),
                      ),
                    ),
                  ],
                  const SizedBox(height: Space.s12),
                  FacilityApplicationSection(
                    title: isAm ? 'የተቋም መረጃ' : 'Facility information',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _kv(isAm ? 'አይነት' : 'Facility type', app.facilityType),
                        _kv(isAm ? 'መግለጫ' : 'Description', app.description),
                        _kv(
                          isAm ? 'የምዝገባ ቁጥር' : 'Registration number',
                          app.registrationNumber,
                        ),
                        _kv(
                          isAm ? 'የአሠራር ፈቃድ ቁጥር' : 'License number',
                          app.licenseNumber,
                        ),
                        _kv(
                          isAm ? 'ፈቃድ አውጪ' : 'License issuing authority',
                          app.licenseIssuingAuthority,
                        ),
                        _kv(
                          isAm ? 'ዓመት' : 'Year established',
                          app.yearEstablished?.toString(),
                        ),
                        _kv(
                          isAm ? 'ኢሜይል' : 'Official email',
                          app.officialEmail,
                        ),
                        _kv(isAm ? 'ስልክ' : 'Official phone', app.officialPhone),
                        _kv(
                          isAm ? 'አማራጭ ስልክ' : 'Alternative phone',
                          app.alternatePhone,
                        ),
                        _kv(isAm ? 'ድረ-ገጽ' : 'Website', app.website),
                        _kv(
                          isAm ? 'የተፈጠረ የተቋም መታወቂያ' : 'Created facility ID',
                          app.facilityId,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  FacilityApplicationSection(
                    title: isAm ? 'ቦታ' : 'Location',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _kv(isAm ? 'ክልል' : 'Region', app.region),
                        _kv(isAm ? 'ዞን' : 'Zone', app.zone),
                        _kv(isAm ? 'ከተማ' : 'City', app.city),
                        _kv(isAm ? 'ክፍለ ከተማ' : 'Sub-city', app.subCity),
                        _kv(
                          isAm ? 'አድራሻ' : 'Street address',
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
                    title: isAm ? 'አገልግሎቶች' : 'Healthcare services',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _kv(isAm ? 'አገልግሎቶች' : 'Services', app.services),
                        _kv(isAm ? 'ልዩ ሙያዎች' : 'Specialties', app.specialties),
                        _kv(isAm ? 'ክፍሎች' : 'Departments', app.departments),
                        _kv(
                          isAm ? 'የአሠራር ሰዓታት' : 'Operating hours',
                          app.operatingHours,
                        ),
                        _kv(
                          isAm ? 'የድንገተኛ አገልግሎት' : 'Emergency services',
                          app.emergencyServices
                              ? (isAm ? 'አዎ' : 'Yes')
                              : (isAm ? 'አይደለም' : 'No'),
                        ),
                        _kv(
                          isAm ? 'ቀጠሮ' : 'Appointments',
                          app.appointmentAvailability
                              ? (isAm ? 'አዎ' : 'Yes')
                              : (isAm ? 'አይደለም' : 'No'),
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
                        ),
                        _kv(
                          isAm ? 'ማዕረግ' : 'Job title',
                          app.representativeTitle,
                        ),
                        _kv(isAm ? 'ስልክ' : 'Phone', app.representativePhone),
                        _kv(isAm ? 'ኢሜይል' : 'Email', app.representativeEmail),
                        _kv(
                          isAm ? 'የሥልጣን ማረጋገጫ' : 'Authorization confirmed',
                          app.representativeAuthorizationConfirmed
                              ? (isAm ? 'አዎ' : 'Yes')
                              : (isAm ? 'አይደለም' : 'No'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  FacilityApplicationSection(
                    title: isAm ? 'ሰነዶች' : 'Supporting documents',
                    child: _documents.isEmpty
                        ? Text(
                            isAm ? 'ሰነዶች አልተጫኑም።' : 'No documents uploaded.',
                            style: t.bodySmall?.copyWith(color: c.text2),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final document in _documents) ...[
                                Text(document.fileName, style: t.titleSmall),
                                const SizedBox(height: Space.s2),
                                Text(
                                  '${facilityDocumentTypeLabel(document.documentType, isAm)} · ${facilityDocumentSizeLabel(document.fileSize)}${document.isCurrent ? '' : ' · ${isAm ? 'ቀድሞ የነበረ' : 'superseded'}'}',
                                  style: t.bodySmall?.copyWith(color: c.text2),
                                ),
                                const SizedBox(height: Space.s2),
                                FacilityDocumentStatusText(
                                  status: document.verificationStatus,
                                  isAm: isAm,
                                ),
                                if (document.verificationNotes != null) ...[
                                  const SizedBox(height: Space.s2),
                                  Text(
                                    document.verificationNotes!,
                                    style: t.bodySmall?.copyWith(
                                      color: c.text2,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: Space.s8),
                                Wrap(
                                  spacing: Space.s8,
                                  runSpacing: Space.s8,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: _busy
                                          ? null
                                          : () => _previewDocument(document),
                                      icon: const Icon(
                                        Icons.visibility_outlined,
                                      ),
                                      label: Text(
                                        isAm ? 'ሰነዱን ይመልከቱ' : 'View document',
                                      ),
                                    ),
                                    if (app.status ==
                                            FacilityApplicationStatus
                                                .submitted ||
                                        app.status ==
                                            FacilityApplicationStatus
                                                .underReview)
                                      OutlinedButton.icon(
                                        onPressed: _busy
                                            ? null
                                            : () => _verifyDocument(document),
                                        icon: const Icon(
                                          Icons.fact_check_outlined,
                                        ),
                                        label: Text(
                                          isAm
                                              ? 'ማረጋገጫ ይወስኑ'
                                              : 'Record verification',
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: Space.s16),
                              ],
                            ],
                          ),
                  ),
                  const SizedBox(height: Space.s12),
                  FacilityApplicationSection(
                    title: isAm
                        ? 'የአስተዳዳሪ ግብዣዎች'
                        : 'Facility administrator invitations',
                    child: _invitations.isEmpty
                        ? Text(
                            isAm
                                ? 'እስካሁን ምንም ግብዣ የለም።'
                                : 'No invitations issued yet.',
                            style: t.bodySmall?.copyWith(color: c.text2),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final invitation in _invitations) ...[
                                FacilityApplicationKeyValueRow(
                                  label: isAm ? 'ኢሜይል' : 'Invited email',
                                  value: invitation.invitedEmail,
                                ),
                                FacilityApplicationKeyValueRow(
                                  label: isAm ? 'ሁኔታ' : 'Status',
                                  value: invitation.status,
                                ),
                                FacilityApplicationKeyValueRow(
                                  label: isAm ? 'የሚያበቃበት' : 'Expires',
                                  value: facilityApplicationDateLabel(
                                    invitation.expiresAt,
                                  ),
                                ),
                                if (invitation.status == 'PENDING')
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: OutlinedButton.icon(
                                      onPressed: _busy
                                          ? null
                                          : () => _revokeInvitation(invitation),
                                      icon: const Icon(Icons.block_outlined),
                                      label: Text(
                                        isAm
                                            ? 'ግብዣውን ይሰርዙ'
                                            : 'Revoke invitation',
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: Space.s12),
                              ],
                            ],
                          ),
                  ),
                  const SizedBox(height: Space.s12),
                  FacilityApplicationSection(
                    title: isAm ? 'የኦዲት ታሪክ' : 'Audit trail',
                    child: _audit.isEmpty
                        ? Text(
                            isAm
                                ? 'የኦዲት ምዝግብ የለም።'
                                : 'No audit entries recorded.',
                            style: t.bodySmall?.copyWith(color: c.text2),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final entry in _audit) ...[
                                Text(
                                  entry.action,
                                  style: t.labelLarge?.copyWith(
                                    fontFeatures: AppType.tabular,
                                  ),
                                ),
                                const SizedBox(height: Space.s2),
                                Text(
                                  [
                                    if (entry.previousStatus != null &&
                                        entry.newStatus != null)
                                      '${entry.previousStatus} → ${entry.newStatus}',
                                    if (entry.actorRole != null)
                                      entry.actorRole!,
                                    facilityApplicationDateLabel(
                                      entry.createdAt,
                                    ),
                                  ].join(' · '),
                                  style: t.bodySmall?.copyWith(color: c.text2),
                                ),
                                if (entry.description != null) ...[
                                  const SizedBox(height: Space.s2),
                                  Text(
                                    entry.description!,
                                    style: t.bodySmall?.copyWith(
                                      color: c.text2,
                                    ),
                                  ),
                                ],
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
    );
  }
}
