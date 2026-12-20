import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../design/skeletons.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../data/doctor_management_api_client.dart';
import '../../auth/presentation/change_password_screen.dart';
import '../../auth/presentation/settings_screen.dart';
import '../../../../core/utils/error_message.dart';

class DoctorProfileEditorScreen extends StatefulWidget {
  const DoctorProfileEditorScreen({
    super.key,
    required this.accessToken,
    required this.email,
    required this.api,
    required this.onSignOut,
    this.standalone = false,
    this.onProfileChanged,
    this.onBack,
  });

  final String accessToken;
  final String email;
  final DoctorManagementGateway api;
  final VoidCallback onSignOut;

  /// True when pushed as the standalone Edit Profile route (from the
  /// Profile tab's Edit Profile button): saving pops back to the tab.
  final bool standalone;

  /// Called after a standalone save returns, so the embedded tab editor
  /// reloads from the backend.
  final VoidCallback? onProfileChanged;
  final VoidCallback? onBack;

  @override
  State<DoctorProfileEditorScreen> createState() =>
      _DoctorProfileEditorScreenState();
}

class _DoctorProfileEditorScreenState extends State<DoctorProfileEditorScreen> {
  final _nameController = TextEditingController();
  final _qualificationController = TextEditingController();
  final _yearsController = TextEditingController();
  final _languagesController = TextEditingController();
  final _feeController = TextEditingController();
  final _bioController = TextEditingController();
  final _avatarController = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  bool _savingPreferences = false;
  bool _uploadingPhoto = false;
  bool _appointmentRequests = true;
  bool _checkInAlerts = true;
  Uint8List? _localPreviewBytes;
  String? _feedback;
  bool _feedbackSuccess = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _qualificationController.dispose();
    _yearsController.dispose();
    _languagesController.dispose();
    _feeController.dispose();
    _bioController.dispose();
    _avatarController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final profile = await widget.api.getMyProfile(
        accessToken: widget.accessToken,
      );
      if (!mounted) return;
      _nameController.text = profile.fullName;
      _qualificationController.text = profile.qualification ?? '';
      _yearsController.text = profile.yearsExperience.toString();
      _languagesController.text = profile.spokenLanguages;
      _feeController.text = profile.consultationFeeEtb.toStringAsFixed(0);
      _bioController.text = profile.bio ?? '';
      _avatarController.text = profile.profilePictureUrl ?? '';
      setState(() {
        _appointmentRequests =
            profile.notificationPreferences.appointmentRequests;
        _checkInAlerts = profile.notificationPreferences.patientCheckinAlerts;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = errorMessageOf(error);
      });
    }
  }

  Future<void> _pickAndUploadPhoto() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _uploadingPhoto = true;
        _localPreviewBytes = bytes;
        _feedback = null;
      });
      final lower = picked.name.toLowerCase();
      final mimeType = lower.endsWith('.png')
          ? 'image/png'
          : lower.endsWith('.webp')
          ? 'image/webp'
          : 'image/jpeg';
      final updated = await widget.api.uploadMyAvatar(
        accessToken: widget.accessToken,
        mimeType: mimeType,
        bytes: bytes,
      );
      if (!mounted) return;
      _avatarController.text = updated.profilePictureUrl ?? '';
      setState(() {
        _uploadingPhoto = false;
        _feedback = 'Profile picture uploaded.';
        _feedbackSuccess = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _uploadingPhoto = false;
        _localPreviewBytes = null;
        _feedback = errorMessageOf(error);
        _feedbackSuccess = false;
      });
    }
  }

  Future<void> _saveProfile() async {
    final years = int.tryParse(_yearsController.text.trim());
    final fee = double.tryParse(_feeController.text.trim());
    if (_nameController.text.trim().length < 2 ||
        years == null ||
        years < 0 ||
        years > 80 ||
        fee == null ||
        fee < 0) {
      setState(() {
        _feedback = 'Check the name, experience, and consultation fee fields.';
        _feedbackSuccess = false;
      });
      return;
    }
    setState(() {
      _saving = true;
      _feedback = null;
    });
    try {
      final updated = await widget.api.updateMyProfile(
        accessToken: widget.accessToken,
        fullName: _nameController.text.trim(),
        qualification: _qualificationController.text.trim(),
        yearsExperience: years,
        spokenLanguages: _languagesController.text.trim(),
        consultationFeeEtb: fee,
        bio: _bioController.text.trim(),
        profilePictureUrl: _avatarController.text.trim().isEmpty
            ? null
            : _avatarController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _nameController.text = updated.fullName;
        _yearsController.text = updated.yearsExperience.toString();
        _feedback = 'Profile changes saved.';
        _feedbackSuccess = true;
      });
      if (widget.standalone) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _feedback = errorMessageOf(error);
        _feedbackSuccess = false;
      });
    }
  }

  Future<void> _openStandaloneEditor() async {
    final s = AppStrings(context.read<AppSettingsCubit>().state.language);
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => Scaffold(
          body: SafeArea(
            top: false,
            child: MediConnectTealPage(
              header: MediConnectTealHeader(
                centerTitle: true,
                title: s.t('Edit Profile'),
                onBack: () => Navigator.of(context).maybePop(),
                backTooltip: s.t('Back to Profile'),
              ),
              body: DoctorProfileEditorScreen(
                accessToken: widget.accessToken,
                email: widget.email,
                api: widget.api,
                onSignOut: widget.onSignOut,
                standalone: true,
              ),
            ),
          ),
        ),
      ),
    );
    if (changed == true && mounted) {
      widget.onProfileChanged?.call();
    }
  }

  Future<void> _savePreferences({
    required bool appointmentRequests,
    required bool value,
  }) async {
    final previousAppointments = _appointmentRequests;
    final previousCheckIns = _checkInAlerts;
    setState(() {
      _savingPreferences = true;
      if (appointmentRequests) {
        _appointmentRequests = value;
      } else {
        _checkInAlerts = value;
      }
      _feedback = null;
    });
    try {
      await widget.api.updateMyProfile(
        accessToken: widget.accessToken,
        notificationPreferences: DoctorNotificationPreferences(
          appointmentRequests: _appointmentRequests,
          patientCheckinAlerts: _checkInAlerts,
        ),
      );
      if (!mounted) return;
      setState(() {
        _savingPreferences = false;
        _feedback = 'Notification preferences saved.';
        _feedbackSuccess = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _savingPreferences = false;
        _appointmentRequests = previousAppointments;
        _checkInAlerts = previousCheckIns;
        _feedback = errorMessageOf(error);
        _feedbackSuccess = false;
      });
    }
  }

  Widget _sectionCard({required Widget child}) {
    final colors = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface1,
        border: Border.all(color: colors.borderSubtle),
        borderRadius: Radii.lg,
      ),
      // Transparent Material so tile ink splashes (switch tiles, Settings
      // tile) render above this card's decorated background.
      child: Padding(
        padding: const EdgeInsets.all(Space.s16),
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(context.watch<AppSettingsCubit>().state.language);
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final avatarUrl = _avatarController.text.trim();

    if (_loading) {
      return const ProfileScreenSkeleton();
    }
    if (_loadError != null) {
      return ScrollCenter(
        child: StitchErrorState(
          title: s.pick(
            en: 'Could not load your profile',
            am: 'መገለጫዎን መጫን አልተቻለም',
            om: 'Profaayilii keessan fe\'uun hin danda\'amne',
            ti: 'መገለጺኹም ምጽዓን ኣይተኻእለን',
          ),
          message: _loadError!,
          icon: Icons.wifi_off_rounded,
          retryLabel: s.t('Retry connection'),
          onRetry: _load,
        ),
      );
    }

    Widget infoField(String label, String value, {bool tabular = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s16,
          vertical: Space.s12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: text.bodySmall?.copyWith(color: colors.text3)),
            const SizedBox(height: Space.s4),
            Text(
              value.trim().isNotEmpty ? value.trim() : 'Not set',
              style: text.titleSmall?.copyWith(
                color: colors.text1,
                fontFeatures: tabular ? AppType.tabular : null,
              ),
            ),
          ],
        ),
      );
    }

    final avatarSize = widget.standalone ? 68.0 : 88.0;
    final avatarWidget = ClipOval(
      child: SizedBox.square(
        dimension: avatarSize,
        child: _localPreviewBytes != null
            ? Image.memory(_localPreviewBytes!, fit: BoxFit.cover)
            : avatarUrl.isNotEmpty
            ? Image.network(
                avatarUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    StitchAvatar(name: _nameController.text, size: avatarSize),
              )
            : StitchAvatar(name: _nameController.text, size: avatarSize),
      ),
    );

    final content = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.s16,
            Space.s24,
            Space.s16,
            Space.s32,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            if (!widget.standalone) ...[
              Center(
                child: Semantics(
                  button: true,
                  label: s.t('Change profile photo'),
                  child: InkWell(
                    onTap: _openStandaloneEditor,
                    borderRadius: Radii.full,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        avatarWidget,
                        Positioned.fill(
                          child: Align(
                            alignment: Alignment.bottomRight,
                            child: SizedBox.square(
                              dimension: 32,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: colors.brand,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: colors.surface1,
                                    width: 2,
                                  ),
                                ),
                                child: Icon(
                                  Icons.camera_alt_outlined,
                                  size: 16,
                                  color: colors.onBrand,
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
              const SizedBox(height: Space.s16),
              Text(
                _nameController.text.trim().isNotEmpty
                    ? _nameController.text.trim()
                    : widget.email,
                style: text.titleLarge?.copyWith(color: colors.text1),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: Space.s4),
              Text(
                allowBreaks(widget.email),
                style: text.bodyMedium?.copyWith(color: colors.text2),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: Space.s8),
              Center(
                child: StitchStatusBadge(
                  label: s.t('Doctor'),
                  tone: StitchBadgeTone.info,
                ),
              ),
              const SizedBox(height: Space.s24),
              Container(
                decoration: BoxDecoration(
                  color: colors.bg,
                  borderRadius: Radii.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    infoField('Clinical title', _qualificationController.text),
                    const Divider(height: 1),
                    infoField(
                      'Experience',
                      _yearsController.text.trim().isNotEmpty
                          ? '${_yearsController.text.trim()} years'
                          : '',
                      tabular: true,
                    ),
                    const Divider(height: 1),
                    infoField(
                      'Consultation fee',
                      _feeController.text.trim().isNotEmpty
                          ? '${_feeController.text.trim()} ETB'
                          : '',
                      tabular: true,
                    ),
                    const Divider(height: 1),
                    infoField('Languages', _languagesController.text),
                    const Divider(height: 1),
                    infoField('Email', allowBreaks(widget.email)),
                  ],
                ),
              ),
            ] else
            _sectionCard(
              child: Row(
                children: [
                  Semantics(
                    label: s.t('Doctor profile picture'),
                    image: true,
                    child: avatarWidget,
                  ),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_nameController.text, style: text.titleMedium),
                        const SizedBox(height: Space.s4),
                        Text(
                          _qualificationController.text,
                          style: text.bodyMedium?.copyWith(color: colors.text2),
                        ),
                        const SizedBox(height: Space.s4),
                        Text(
                          widget.email,
                          style: text.bodySmall?.copyWith(color: colors.text2),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (widget.standalone) ...[
              const SizedBox(height: Space.s20),
              Text('Public doctor profile', style: text.titleMedium),
              const SizedBox(height: Space.s8),
              _sectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _nameController,
                      enabled: !_saving,
                      decoration: InputDecoration(labelText: s.t('Full name')),
                    ),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _qualificationController,
                      enabled: !_saving,
                      decoration: InputDecoration(
                        labelText: s.t('Clinical title'),
                      ),
                    ),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _yearsController,
                      enabled: !_saving,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: s.t('Years of experience'),
                      ),
                    ),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _languagesController,
                      enabled: !_saving,
                      decoration: InputDecoration(
                        labelText: s.t('Spoken languages'),
                      ),
                    ),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _feeController,
                      enabled: !_saving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: s.t('Consultation fee (ETB)'),
                      ),
                    ),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _bioController,
                      enabled: !_saving,
                      maxLines: 4,
                      maxLength: 2000,
                      decoration: InputDecoration(
                        labelText: s.t('Professional biography'),
                      ),
                    ),
                    const SizedBox(height: Space.s8),
                    OutlinedButton.icon(
                      onPressed: _uploadingPhoto ? null : _pickAndUploadPhoto,
                      icon: _uploadingPhoto
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.photo_camera_outlined),
                      label: Text(
                        _uploadingPhoto
                            ? 'Uploading photo…'
                            : s.t('Change profile photo'),
                      ),
                    ),
                    const SizedBox(height: Space.s12),
                    FilledButton(
                      onPressed: _saving ? null : _saveProfile,
                      child: _saving
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Save Profile Changes'),
                    ),
                  ],
                ),
              ),
            ],
            if (_feedback != null) ...[
              const SizedBox(height: Space.s12),
              Row(
                children: [
                  Icon(
                    _feedbackSuccess
                        ? Icons.check_circle_outline
                        : Icons.info_outline,
                    color: _feedbackSuccess ? colors.success : colors.danger,
                    size: 20,
                  ),
                  const SizedBox(width: Space.s8),
                  Expanded(
                    child: Text(
                      _feedback!,
                      style: text.bodySmall?.copyWith(
                        color: _feedbackSuccess
                            ? colors.success
                            : colors.danger,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (!widget.standalone) ...[
              const SizedBox(height: Space.s16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.s16,
                  vertical: Space.s4,
                ),
                decoration: BoxDecoration(
                  color: colors.bg,
                  borderRadius: Radii.lg,
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                  children: [
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        s.pick(
                          en: 'New appointment requests',
                          am: 'አዲስ የቀጠሮ ጥያቄዎች',
                          om: 'Gaaffilee beellamaa haaraa',
                          ti: 'ሓደሽቲ ሕቶታት ቆጸራ',
                        ),
                      ),
                      subtitle: Text(
                        s.pick(
                          en: 'Alert when a patient requests a slot.',
                          am: 'ታካሚ ሰዓት ሲጠይቅ ማሳወቂያ ይላክ።',
                          om: 'Yeroo dhukkubsataan sa\'aatii gaafatu beeksisi.',
                          ti: 'ሕሙም ሰዓት ምስ ዝሓትት ኣፍልጥ።',
                        ),
                      ),
                      value: _appointmentRequests,
                      onChanged: _savingPreferences
                          ? null
                          : (value) => _savePreferences(
                              appointmentRequests: true,
                              value: value,
                            ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        s.pick(
                          en: 'Patient check-in alerts',
                          am: 'የታካሚ መድረስ ማሳወቂያ',
                          om: 'Beeksisa dhufaatii dhukkubsataa',
                          ti: 'ምልክታ ምብጻሕ ሕሙም',
                        ),
                      ),
                      subtitle: Text(
                        s.pick(
                          en: 'Alert when reception checks in a patient.',
                          am: 'አቀባበል ታካሚን ሲያስገባ ማሳወቂያ ይላክ።',
                          om: 'Yeroo simannaan dhukkubsataa galchu beeksisi.',
                          ti: 'ኣቀባበላ ሕሙም ምስ ዝምዝግብ ኣፍልጥ።',
                        ),
                      ),
                      value: _checkInAlerts,
                      onChanged: _savingPreferences
                          ? null
                          : (value) => _savePreferences(
                              appointmentRequests: false,
                              value: value,
                            ),
                    ),
                    if (_savingPreferences)
                      const Padding(
                        padding: EdgeInsets.only(bottom: Space.s8),
                        child: LinearProgressIndicator(),
                      ),
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.settings_outlined,
                        size: 20,
                        color: colors.brand,
                      ),
                      title: Text(s.t('Settings')),
                      subtitle: Text(
                        s.t('Calendar, language, theme, and accessibility'),
                      ),
                      trailing: const Icon(Icons.chevron_right_outlined),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SettingsScreen(),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.lock_outline,
                        size: 20,
                        color: colors.brand,
                      ),
                      title: Text(s.t('Change password')),
                      trailing: const Icon(Icons.chevron_right_outlined),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ChangePasswordScreen(
                            accessToken: widget.accessToken,
                          ),
                        ),
                      ),
                    ),
                  ],
                  ),
                ),
              ),
              const SizedBox(height: Space.s24),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: colors.errorContainer,
                  foregroundColor: colors.danger,
                  elevation: 0,
                ),
                onPressed: widget.onSignOut,
                icon: const Icon(Icons.logout_outlined, size: 20),
                label: Text(s.t('Sign out')),
              ),
            ],
          ],
        ),
      ),
    ),
    );
    if (widget.standalone) {
      return SingleChildScrollView(child: content);
    }
    return MediConnectTealPage(
      header: MediConnectTealHeader(
        centerTitle: true,
        title: s.t('Profile'),
        onBack: widget.onBack,
        trailing: StitchIconButton(
          icon: Icons.edit_outlined,
          tooltip: s.t('Edit Profile'),
          onPressed: _openStandaloneEditor,
          filledWhite: true,
          visualSize: 40,
          iconSize: 20,
        ),
      ),
      bodyBackgroundColor: colors.surface1,
      body: content,
    );
  }
}
