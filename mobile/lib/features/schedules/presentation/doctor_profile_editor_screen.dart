import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../data/doctor_management_api_client.dart';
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
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Back to Profile',
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back, size: 20),
            ),
            title: const Text('Edit Profile'),
            actions: const [MediConnectThemeToggle()],
          ),
          body: SafeArea(
            child: DoctorProfileEditorScreen(
              accessToken: widget.accessToken,
              email: widget.email,
              api: widget.api,
              onSignOut: widget.onSignOut,
              standalone: true,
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
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final avatarUrl = _avatarController.text.trim();

    if (_loading) {
      return const Center(child: StitchSkeletonCard());
    }
    if (_loadError != null) {
      return ScrollCenter(
        child: StitchErrorState(
          title: 'Could not load your profile',
          message: _loadError!,
          icon: Icons.wifi_off_rounded,
          retryLabel: 'Retry connection',
          onRetry: _load,
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            Space.s16,
            Space.s16,
            Space.s16,
            Space.s32,
          ),
          children: [
            Text('Profile & Settings', style: text.headlineSmall),
            const SizedBox(height: Space.s4),
            Text(
              'Manage your public profile and alerts.',
              style: text.bodyMedium?.copyWith(color: colors.text2),
            ),
            const SizedBox(height: Space.s16),
            _sectionCard(
              child: Row(
                children: [
                  Semantics(
                    label: 'Doctor profile picture',
                    image: true,
                    child: ClipRRect(
                      borderRadius: Radii.full,
                      child: SizedBox.square(
                        dimension: 68,
                        child: _localPreviewBytes != null
                            ? Image.memory(
                                _localPreviewBytes!,
                                fit: BoxFit.cover,
                              )
                            : avatarUrl.isNotEmpty
                            ? Image.network(
                                avatarUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    const Icon(Icons.person_outline),
                              )
                            : StitchAvatar(
                                name: _nameController.text,
                                size: 68,
                              ),
                      ),
                    ),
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
            if (!widget.standalone) ...[
              const SizedBox(height: Space.s12),
              FilledButton.icon(
                onPressed: _openStandaloneEditor,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit Profile'),
              ),
            ],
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
                      decoration: const InputDecoration(labelText: 'Full name'),
                    ),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _qualificationController,
                      enabled: !_saving,
                      decoration: const InputDecoration(
                        labelText: 'Clinical title',
                      ),
                    ),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _yearsController,
                      enabled: !_saving,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Years of experience',
                      ),
                    ),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _languagesController,
                      enabled: !_saving,
                      decoration: const InputDecoration(
                        labelText: 'Spoken languages',
                      ),
                    ),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _feeController,
                      enabled: !_saving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Consultation fee (ETB)',
                      ),
                    ),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _bioController,
                      enabled: !_saving,
                      maxLines: 4,
                      maxLength: 2000,
                      decoration: const InputDecoration(
                        labelText: 'Professional biography',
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
                            : 'Change profile photo',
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
              const SizedBox(height: Space.s20),
              Text('Notifications', style: text.titleMedium),
              const SizedBox(height: Space.s8),
              _sectionCard(
                child: Column(
                  children: [
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('New appointment requests'),
                      subtitle: const Text(
                        'Alert when a patient requests a slot.',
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
                      title: const Text('Patient check-in alerts'),
                      subtitle: const Text(
                        'Alert when reception checks in a patient.',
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
                        padding: EdgeInsets.only(top: Space.s8),
                        child: LinearProgressIndicator(),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: Space.s20),
              Text('Settings', style: text.titleMedium),
              const SizedBox(height: Space.s8),
              _sectionCard(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.settings_outlined),
                  title: const Text('Settings'),
                  subtitle: const Text('Calendar, language, and accessibility'),
                  trailing: const Icon(Icons.chevron_right_outlined),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SettingsScreen(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: Space.s24),
              OutlinedButton.icon(
                onPressed: widget.onSignOut,
                icon: const Icon(Icons.logout_outlined),
                label: const Text('Sign out'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
