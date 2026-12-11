import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../../design/mediconnect_logo.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../data/doctor_management_api_client.dart';

class DoctorProfileEditorScreen extends StatefulWidget {
  const DoctorProfileEditorScreen({
    super.key,
    required this.accessToken,
    required this.api,
  });

  final String accessToken;
  final DoctorManagementGateway api;

  @override
  State<DoctorProfileEditorScreen> createState() =>
      _DoctorProfileEditorScreenState();
}

class _DoctorProfileEditorScreenState extends State<DoctorProfileEditorScreen> {
  final _nameController = TextEditingController();
  final _qualificationController = TextEditingController();
  final _languagesController = TextEditingController();
  final _feeController = TextEditingController();
  final _bioController = TextEditingController();
  final _avatarController = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  bool _uploadingPhoto = false;
  Uint8List? _localPreviewBytes;
  String? _feedback;
  bool _feedbackSuccess = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _qualificationController.dispose();
    _languagesController.dispose();
    _feeController.dispose();
    _bioController.dispose();
    _avatarController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _feedback = null;
    });
    try {
      final profile =
          await widget.api.getMyProfile(accessToken: widget.accessToken);
      if (!mounted) return;
      _nameController.text = profile.fullName;
      _qualificationController.text = profile.qualification ?? '';
      _languagesController.text = profile.spokenLanguages;
      _feeController.text = profile.consultationFeeEtb.toStringAsFixed(0);
      _bioController.text = profile.bio ?? '';
      _avatarController.text = profile.profilePictureUrl ?? '';
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _feedback = e.toString().replaceFirst('Exception: ', '');
        _feedbackSuccess = false;
      });
    }
  }

  Future<void> _pickAndUploadPhoto() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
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
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _uploadingPhoto = false;
        _feedback = e.toString().replaceFirst('Exception: ', '');
        _feedbackSuccess = false;
      });
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _feedback = null;
    });
    try {
      final fee = double.tryParse(_feeController.text.trim()) ?? 0;
      await widget.api.updateMyProfile(
        accessToken: widget.accessToken,
        fullName: _nameController.text.trim(),
        qualification: _qualificationController.text.trim(),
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
        _feedback = 'Doctor profile updated.';
        _feedbackSuccess = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _feedback = e.toString().replaceFirst('Exception: ', '');
        _feedbackSuccess = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final avatarUrl = _avatarController.text.trim();

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            MediConnectLogo(size: 24),
            SizedBox(width: Space.s8),
            Expanded(child: Text('Edit doctor profile')),
          ],
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
            if (_loading) {
              return const Center(child: CircularProgressIndicator());
            }
            return SingleChildScrollView(
              padding: EdgeInsets.all(edge),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - edge * 2)
                      .clamp(0.0, double.infinity),
                ),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AnimatedSwitcher(
                        duration: AppMotion.fast,
                        switchInCurve: AppMotion.ease,
                        switchOutCurve: AppMotion.ease,
                        child: _feedback != null
                            ? Padding(
                                key: ValueKey(_feedback),
                                padding:
                                    const EdgeInsets.only(bottom: Space.s16),
                                child: AuthFeedbackBanner(
                                  message: _feedback!,
                                  isSuccess: _feedbackSuccess,
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      Row(
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              color: c.surface1,
                              borderRadius: Radii.md,
                              border: Border.all(color: c.borderSubtle),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: _localPreviewBytes != null
                                ? Image.memory(
                                    _localPreviewBytes!,
                                    fit: BoxFit.cover,
                                  )
                                : avatarUrl.isNotEmpty
                                    ? Image.network(
                                        avatarUrl,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => const Icon(
                                          Icons.person_outline,
                                          size: 32,
                                        ),
                                      )
                                    : const Icon(Icons.person_outline, size: 32),
                          ),
                          const SizedBox(width: Space.s16),
                          Expanded(
                            child: TextField(
                              controller: _avatarController,
                              onChanged: (_) => setState(() {
                                _localPreviewBytes = null;
                              }),
                              decoration: const InputDecoration(
                                labelText: 'Profile picture URL',
                                prefixIcon: Icon(Icons.image_outlined),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Space.s12),
                      OutlinedButton.icon(
                        onPressed:
                            _uploadingPhoto ? null : _pickAndUploadPhoto,
                        icon: _uploadingPhoto
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.upload_outlined),
                        label: Text(
                          _uploadingPhoto ? 'Uploading photo...' : 'Upload photo',
                        ),
                      ),
                      const SizedBox(height: Space.s16),
                      TextField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Full name',
                          prefixIcon: Icon(Icons.badge_outlined),
                        ),
                      ),
                      const SizedBox(height: Space.s12),
                      TextField(
                        controller: _qualificationController,
                        decoration: const InputDecoration(
                          labelText: 'Qualification',
                          prefixIcon: Icon(Icons.school_outlined),
                        ),
                      ),
                      const SizedBox(height: Space.s12),
                      TextField(
                        controller: _languagesController,
                        decoration: const InputDecoration(
                          labelText: 'Spoken languages',
                          prefixIcon: Icon(Icons.translate_outlined),
                        ),
                      ),
                      const SizedBox(height: Space.s12),
                      TextField(
                        controller: _feeController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Consultation fee (ETB)',
                          prefixIcon: Icon(Icons.payments_outlined),
                        ),
                      ),
                      const SizedBox(height: Space.s12),
                      TextField(
                        controller: _bioController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Clinical bio',
                        ),
                      ),
                      const SizedBox(height: Space.s24),
                      FilledButton(
                        onPressed: _saving ? null : _save,
                        child: _saving
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: c.onBrand,
                                ),
                              )
                            : Text('Save profile', style: t.labelLarge),
                      ),
                    ],
                  ),
                ),
              );
          },
        ),
      ),
    );
  }
}
