import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/error_message.dart';
import '../../../design/skeletons.dart';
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

  AppStrings _strings() {
    final settings = context.read<AppSettingsCubit>().state;
    return AppStrings(settings.language);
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
    final s = _strings();
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          s.pick(
            en: 'Facility administrator invitation',
            am: 'የአስተዳዳሪ ግብዣ',
            om: 'Affeerraa bulchaa dhaabbataa',
            ti: 'ዕድመ ኣመሓዳሪ ትካል',
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.pick(
                  en: 'This code is shown only once. Share it with $invitedEmail.',
                  am: 'ይህ ኮድ አንድ ጊዜ ብቻ ይታያል። ለ$invitedEmail ያጋሩት።',
                  om: 'Koodiin kun yeroo tokko qofa mul\'ata. $invitedEmail waliin qooddadhaa.',
                  ti: 'እዚ ኮድ ሓንሳብ ጥራይ ይርአ። ን$invitedEmail ኣካፍልዎ።',
                ),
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
                  s.pick(
                    en: 'Invitation code copied.',
                    am: 'ኮዱ ተቀድቷል',
                    om: 'Koodiin affeerraa waraabameera.',
                    ti: 'ኮድ ዕድመ ተቐዲሑ።',
                  ),
                );
              }
            },
            icon: const Icon(Icons.copy_outlined),
            label: Text(
              s.pick(en: 'Copy code', am: 'ኮዱን ይቅዱ', om: 'Koodii waraabi', ti: 'ኮድ ቅዳሕ'),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(s.t('Done')),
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
    final s = _strings();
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
            child: Text(s.t('Cancel')),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.length < minLength) return;
              Navigator.of(dialogContext).pop(value);
            },
            child: Text(confirmLabel ?? s.t('Submit')),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _verifyDocument(FacilityApplicationDocument document) async {
    final s = _strings();
    var status =
        document.verificationStatus == DocumentVerificationStatus.verified
        ? DocumentVerificationStatus.verified
        : DocumentVerificationStatus.pending;
    final notes = TextEditingController(text: document.verificationNotes ?? '');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(
            s.pick(
              en: 'Verify document',
              am: 'የሰነድ ማረጋገጫ',
              om: 'Sanada mirkaneessi',
              ti: 'ሰነድ ኣረጋግጽ',
            ),
          ),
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
                    labelText: s.pick(en: 'Decision', am: 'ውሳኔ', om: 'Murtoo', ti: 'ውሳነ'),
                  ),
                  items: [
                    for (final option in DocumentVerificationStatus.values)
                      DropdownMenuItem(
                        value: option,
                        child: Text(
                          documentVerificationStatusLabel(option, s),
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
                    labelText: s.pick(
                      en: 'Notes (optional)',
                      am: 'ማስታወሻ (አማራጭ)',
                      om: 'Yaadannoo (dirqama miti)',
                      ti: 'መዘኻኸሪ (ኣማራጺ)',
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(s.t('Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                s.pick(
                  en: 'Save verification',
                  am: 'ማረጋገጫን አስቀምጥ',
                  om: 'Mirkaneessa olkaa\'i',
                  ti: 'ምርግጋጽ ዓቅብ',
                ),
              ),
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
      successMessage: s.pick(
        en: 'Document verification saved.',
        am: 'የሰነዱ ማረጋገጫ ተቀናብሯል',
        om: 'Mirkaneessi sanadaa olkaa\'ameera.',
        ti: 'ምርግጋጽ ሰነድ ተዓቂቡ።',
      ),
    );
  }

  Future<void> _previewDocument(FacilityApplicationDocument document) async {
    final s = _strings();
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

  Future<void> _requestInfo() async {
    final s = _strings();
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
              s.pick(
                en: 'Request additional information',
                am: 'ተጨማሪ መረጃ ይጠይቁ',
                om: 'Odeeffannoo dabalataa gaafadhu',
                ti: 'ተወሳኺ ሓበሬታ ሕተቱ',
              ),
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
                      labelText: s.pick(
                        en: 'Message to the applicant',
                        am: 'መልእክት',
                        om: 'Ergaa iyyataaf',
                        ti: 'መልእኽቲ ንኣመልካቲ',
                      ),
                      hintText: s.pick(
                        en: 'Explain what must be corrected or uploaded.',
                        am: 'ምን መታረም ወይም መጫን እንዳለበት ይግለጹ።',
                        om: 'Waan sirreeffamuu ykn olkaa\'amuu qabu ibsaa.',
                        ti: 'እንታይ ክስተኻኸል ወይ ክጸዓን ከምዘለዎ ግለጹ።',
                      ),
                    ),
                    onChanged: (_) {},
                  ),
                  const SizedBox(height: Space.s12),
                  Text(
                    s.pick(
                      en: 'Documents (optional)',
                      am: 'ሰነዶች (አማራጭ)',
                      om: 'Sanadoota (dirqama miti)',
                      ti: 'ሰነዳት (ኣማራጺ)',
                    ),
                    style: Theme.of(dialogContext).textTheme.labelLarge,
                  ),
                  for (final doc in _documents.where((d) => d.isCurrent))
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(doc.fileName),
                      subtitle: Text(
                        facilityDocumentTypeLabel(doc.documentType, s),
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
                child: Text(s.t('Cancel')),
              ),
              FilledButton(
                onPressed: () {
                  if (messageController.text.trim().length < 5) return;
                  Navigator.of(dialogContext).pop(true);
                },
                child: Text(
                  s.pick(
                    en: 'Request information',
                    am: 'መረጃ ይጠይቁ',
                    om: 'Odeeffannoo gaafadhu',
                    ti: 'ሓበሬታ ሕተቱ',
                  ),
                ),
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
      successMessage: s.pick(
        en: 'Additional information requested.',
        am: 'ተጨማሪ መረጃ ተጠይቋል',
        om: 'Odeeffannoon dabalataa gaafatameera.',
        ti: 'ተወሳኺ ሓበሬታ ተሓቲቱ።',
      ),
    );
  }

  Future<void> _reject() async {
    final s = _strings();
    final reason = await _promptText(
      title: s.pick(
        en: 'Reject application',
        am: 'ማመልከቻውን ውድቅ ያድርጉ',
        om: 'Iyyannoo kufi',
        ti: 'መመልከቻ ንጸግ',
      ),
      label: s.pick(
        en: 'Rejection reason',
        am: 'የውድቅ ምክንያት',
        om: 'Sababa kufaatii',
        ti: 'ምኽንያት ምንጻግ',
      ),
      hint: s.pick(
        en: 'Enter the reason shown to the applicant.',
        am: 'ለአመልካቹ የሚታየውን ምክንያት ያስገቡ።',
        om: 'Sababa iyyataaf mul\'atu galchaa.',
        ti: 'ንኣመልካቲ ዝርአ ምኽንያት ኣእትዉ።',
      ),
      minLength: 5,
      confirmLabel: s.t('Reject'),
    );
    if (reason == null || !mounted) return;
    await _run(
      () => widget.gateway.reject(
        accessToken: widget.accessToken,
        applicationId: widget.applicationId,
        reason: reason,
      ),
      successMessage: s.pick(
        en: 'Application rejected.',
        am: 'ማመልከቻው ውድቅ ተደርጓል',
        om: 'Iyyannoon kufameera.',
        ti: 'መመልከቻ ተነጺጉ።',
      ),
    );
  }

  Future<void> _approve() async {
    final s = _strings();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          s.pick(
            en: 'Approve application',
            am: 'ማመልከቻውን ያጽድቁ',
            om: 'Iyyannoo mirkaneessi',
            ti: 'መመልከቻ ኣጽድቕ',
          ),
        ),
        content: Text(
          s.pick(
            en: 'This creates and activates the facility and issues a facility administrator invitation code to the representative. Required documents must be verified before approval.',
            am: 'ተቋሙ ይፈጠራል እና ንቁ ይሆናል፣ እና የተወካዩ የአስተዳዳሪ ግብዣ ኮድ ይቀበላል። የሚያስፈልጉ ሰነዶች ከመጽደቁ በፊት የተረጋገጡ መሆን አለባቸው።',
            om: 'Kun dhaabbata uumee hojii eegalchiisa, akkasumas koodii affeerraa bulchaa bakka bu\'aaf kenna. Sanadoonni barbaachisan mirkanaa\'uu qabu.',
            ti: 'እዚ ትካል ፈጢሩ ንጡፍ ይገብር፣ ንወኪል ድማ ኮድ ዕድመ ኣመሓዳሪ ይልእኽ። ዘድልዩ ሰነዳት ቅድሚ ምጽዳቕ ክረጋገጹ ኣለዎም።',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(s.t('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(s.t('Approve')),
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
    final s = _strings();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          s.pick(
            en: 'Revoke invitation',
            am: 'ግብዣውን ይሰርዙ',
            om: 'Affeerraa haqi',
            ti: 'ዕድመ ሰርዝ',
          ),
        ),
        content: Text(
          s.pick(
            en: 'This invitation will be revoked immediately and can no longer be used.',
            am: 'ይህ ግብዣ ወዲያውኑ ይሰረዛል እና መጠቀም አይቻልም።',
            om: 'Affeerraan kun battalumatti ni haqama; kana booda itti fayyadamuun hin danda\'amu.',
            ti: 'እዚ ዕድመ ብቕጽበት ክስረዝ እዩ፣ ድሕሪኡ ክጥቀመሉ ኣይከኣልን።',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(s.t('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              s.pick(
                en: 'Revoke invitation',
                am: 'ግብዣውን ይሰርዙ',
                om: 'Affeerraa haqi',
                ti: 'ዕድመ ሰርዝ',
              ),
            ),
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
      successMessage: s.pick(
        en: 'Invitation revoked.',
        am: 'ግብዣው ተሰርዟል',
        om: 'Affeerraan haqameera.',
        ti: 'ዕድመ ተሰሪዙ።',
      ),
    );
  }

  Widget _kv(String label, String? value) {
    if (value == null || value.trim().isEmpty) return const SizedBox.shrink();
    return FacilityApplicationKeyValueRow(label: label, value: value);
  }

  Widget _actions(FacilityApplication app, AppStrings s) {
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
                    successMessage: s.pick(
                      en: 'Review started.',
                      am: 'ግምገማው ጀምሯል',
                      om: 'Gamaaggamni jalqabameera.',
                      ti: 'ግምገማ ተጀሚሩ።',
                    ),
                  ),
            icon: const Icon(Icons.fact_check_outlined),
            label: Text(
              s.pick(
                en: 'Start review',
                am: 'ግምገማውን ጀምር',
                om: 'Gamaaggama jalqabi',
                ti: 'ግምገማ ጀምር',
              ),
            ),
          ),
        if (canReview)
          OutlinedButton.icon(
            onPressed: _busy ? null : _requestInfo,
            icon: const Icon(Icons.help_outline),
            label: Text(
              s.pick(
                en: 'Request additional information',
                am: 'ተጨማሪ መረጃ ይጠይቁ',
                om: 'Odeeffannoo dabalataa gaafadhu',
                ti: 'ተወሳኺ ሓበሬታ ሕተቱ',
              ),
            ),
          ),
        if (canReject)
          OutlinedButton.icon(
            onPressed: _busy ? null : _reject,
            icon: const Icon(Icons.cancel_outlined),
            label: Text(s.t('Reject')),
          ),
        if (canReview)
          FilledButton.icon(
            onPressed: _busy ? null : _approve,
            icon: const Icon(Icons.verified_outlined),
            label: Text(s.t('Approve')),
          ),
        if (app.status == FacilityApplicationStatus.approved)
          OutlinedButton.icon(
            onPressed: _busy ? null : _resendInvitation,
            icon: const Icon(Icons.send_outlined),
            label: Text(
              s.pick(
                en: 'Resend invitation',
                am: 'ግብዣን እንደገና ላክ',
                om: 'Affeerraa irra deebi\'ii ergi',
                ti: 'ዕድመ ደጊምካ ልኣኽ',
              ),
            ),
          ),
        if (!canReview &&
            !canReject &&
            app.status != FacilityApplicationStatus.approved)
          Text(
            s.pick(
              en: 'No review actions are available for this status.',
              am: 'በዚህ ሁኔታ ምንም እርምጃ አይደገፍም።',
              om: 'Haala kanaaf tarkaanfiin gamaaggamaa hin jiru.',
              ti: 'ንዚ ኩነታት ዝኾነ ስጉምቲ የለን።',
            ),
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: context.colors.text2),
          ),
      ],
    );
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
              en: 'Application review',
              am: 'የማመልከቻ ግምገማ',
              om: 'Gamaaggama iyyannoo',
              ti: 'ግምገማ መመልከቻ',
            ),
            onBack: () => Navigator.of(context).maybePop(),
            trailing: StitchIconButton(
              icon: Icons.refresh_outlined,
              tooltip: s.t('Refresh'),
              onPressed: _busy ? null : _load,
              onTeal: true,
              visualSize: 38,
              iconSize: 18,
            ),
          ),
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
                        facilityApplicationVerificationProgress(app, s),
                        style: t.bodySmall?.copyWith(color: c.text3),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.s16),
                  FacilityApplicationSection(
                    title: s.pick(
                      en: 'Review actions',
                      am: 'የግምገማ እርምጃዎች',
                      om: 'Tarkaanfii gamaaggamaa',
                      ti: 'ስጉምትታት ግምገማ',
                    ),
                    child: _actions(app, s),
                  ),
                  if (app.infoRequestMessage != null) ...[
                    const SizedBox(height: Space.s12),
                    FacilityApplicationSection(
                      title: s.pick(
                        en: 'Requested additional information',
                        am: 'የተጠየቀ ተጨማሪ መረጃ',
                        om: 'Odeeffannoo dabalataa gaafatame',
                        ti: 'ዝተሓተተ ተወሳኺ ሓበሬታ',
                      ),
                      child: Text(
                        app.infoRequestMessage!,
                        style: t.bodyMedium?.copyWith(color: c.text1),
                      ),
                    ),
                  ],
                  if (app.rejectionReason != null) ...[
                    const SizedBox(height: Space.s12),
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
                  const SizedBox(height: Space.s12),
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
                        _kv(s.pick(en: 'Facility type', am: 'አይነት', om: 'Gosa', ti: 'ዓይነት'), app.facilityType),
                        _kv(s.pick(en: 'Description', am: 'መግለጫ', om: 'Ibsa', ti: 'መግለጺ'), app.description),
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
                        _kv(s.pick(en: 'Official phone', am: 'ስልክ', om: 'Bilbila waajjiraa', ti: 'ወግዓዊ ስልኪ'), app.officialPhone),
                        _kv(
                          s.pick(en: 'Alternative phone', am: 'አማራጭ ስልክ', om: 'Bilbila biraa', ti: 'ተወሳኺ ስልኪ'),
                          app.alternatePhone,
                        ),
                        _kv(s.pick(en: 'Website', am: 'ድረ-ገጽ', om: 'Weebsaayitii', ti: 'መርበብ ሓበሬታ'), app.website),
                        _kv(
                          s.pick(en: 'Created facility ID', am: 'የተፈጠረ የተቋም መታወቂያ', om: 'Eenyummaa dhaabbataa uumame', ti: 'ዝተፈጥረ መለለዪ ትካል'),
                          app.facilityId,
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
                        _kv(s.pick(en: 'Specialties', am: 'ልዩ ሙያዎች', om: 'Ogummaa addaa', ti: 'ፍሉያት ክእለታት'), app.specialties),
                        _kv(s.pick(en: 'Departments', am: 'ክፍሎች', om: 'Kutaalee', ti: 'ክፍልታት'), app.departments),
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
                        _kv(
                          s.t('Full name'),
                          app.representativeFullName,
                        ),
                        _kv(
                          s.pick(en: 'Job title', am: 'ማዕረግ', om: 'Gahee hojii', ti: 'መዓርግ ስራሕ'),
                          app.representativeTitle,
                        ),
                        _kv(s.t('Phone'), app.representativePhone),
                        _kv(s.t('Email'), app.representativeEmail),
                        _kv(
                          s.pick(en: 'Authorization confirmed', am: 'የሥልጣን ማረጋገጫ', om: 'Aangoon mirkanaa\'eera', ti: 'ስልጣን ተረጋጊጹ'),
                          app.representativeAuthorizationConfirmed ? s.t('Yes') : s.t('No'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  FacilityApplicationSection(
                    title: s.pick(en: 'Supporting documents', am: 'ሰነዶች', om: 'Sanadoota deeggarsaa', ti: 'ደገፍቲ ሰነዳት'),
                    child: _documents.isEmpty
                        ? Text(
                            s.pick(en: 'No documents uploaded.', am: 'ሰነዶች አልተጫኑም።', om: 'Sanadni olkaa\'ame hin jiru.', ti: 'ሰነድ ኣይተጻዕነን።'),
                            style: t.bodySmall?.copyWith(color: c.text2),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final document in _documents) ...[
                                Text(document.fileName, style: t.titleSmall),
                                const SizedBox(height: Space.s2),
                                Text(
                                  '${facilityDocumentTypeLabel(document.documentType, s)} · ${facilityDocumentSizeLabel(document.fileSize)}${document.isCurrent ? '' : ' · ${s.pick(en: 'superseded', am: 'ቀድሞ የነበረ', om: 'kan bakka bu\'ame', ti: 'ዝተተክአ')}'}',
                                  style: t.bodySmall?.copyWith(color: c.text2),
                                ),
                                const SizedBox(height: Space.s2),
                                FacilityDocumentStatusText(
                                  status: document.verificationStatus,
                                  lang: s.lang,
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
                                        s.pick(
                                          en: 'View document',
                                          am: 'ሰነዱን ይመልከቱ',
                                          om: 'Sanada ilaali',
                                          ti: 'ሰነድ ርኣዩ',
                                        ),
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
                                          s.pick(
                                            en: 'Record verification',
                                            am: 'ማረጋገጫ ይወስኑ',
                                            om: 'Mirkaneessa galmeessi',
                                            ti: 'ምርግጋጽ መዝግብ',
                                          ),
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
                    title: s.pick(
                      en: 'Facility administrator invitations',
                      am: 'የአስተዳዳሪ ግብዣዎች',
                      om: 'Affeerraawwan bulchaa dhaabbataa',
                      ti: 'ዕድመታት ኣመሓዳሪ ትካል',
                    ),
                    child: _invitations.isEmpty
                        ? Text(
                            s.pick(
                              en: 'No invitations issued yet.',
                              am: 'እስካሁን ምንም ግብዣ የለም።',
                              om: 'Hanga ammaatti affeerraan hin ergamne.',
                              ti: 'ክሳብ ሕጂ ዕድመ ኣይተላእከን።',
                            ),
                            style: t.bodySmall?.copyWith(color: c.text2),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final invitation in _invitations) ...[
                                FacilityApplicationKeyValueRow(
                                  label: s.t('Invited email'),
                                  value: invitation.invitedEmail,
                                ),
                                FacilityApplicationKeyValueRow(
                                  label: s.t('Status'),
                                  value: invitation.status,
                                ),
                                FacilityApplicationKeyValueRow(
                                  label: s.t('Expires'),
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
                                        s.pick(
                                          en: 'Revoke invitation',
                                          am: 'ግብዣውን ይሰርዙ',
                                          om: 'Affeerraa haqi',
                                          ti: 'ዕድመ ሰርዝ',
                                        ),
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
                    title: s.pick(
                      en: 'Audit trail',
                      am: 'የኦዲት ታሪክ',
                      om: 'Seenaa odiitii',
                      ti: 'ታሪኽ ኦዲት',
                    ),
                    child: _audit.isEmpty
                        ? Text(
                            s.pick(
                              en: 'No audit entries recorded.',
                              am: 'የኦዲት ምዝግብ የለም።',
                              om: 'Galmeen odiitii hin jiru.',
                              ti: 'ዝተመዝገበ ታሪኽ ኦዲት የለን።',
                            ),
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
