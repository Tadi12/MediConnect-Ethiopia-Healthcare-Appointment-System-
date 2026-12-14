import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/error_message.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../data/user_profile_api_client.dart';
import '../domain/auth_models.dart';
import '../domain/user_profile.dart';

/// Role-specific Edit Profile form backed by `/auth/me/profile`.
///
/// Patient accounts additionally edit gender, date of birth, address,
/// emergency contacts, and preferred language. Facility staff and system
/// admins edit their job title; a linked facility is shown read-only.
/// Doctor profiles keep using the existing doctor editor and endpoints.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({
    super.key,
    required this.accessToken,
    required this.role,
    required this.gateway,
  });

  final String accessToken;
  final UserRole role;
  final UserProfileGateway gateway;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  final _emergencyNameController = TextEditingController();
  final _emergencyPhoneController = TextEditingController();
  final _jobTitleController = TextEditingController();
  final _dobController = TextEditingController();

  UserProfile? _profile;
  Map<String, Object?> _initial = const {};
  bool _loading = true;
  bool _saving = false;
  String? _loadError;
  String? _error;
  String? _gender;
  DateTime? _dateOfBirth;
  String _language = 'en';
  Uint8List? _pickedBytes;
  String? _pickedMimeType;
  bool _removePhoto = false;

  bool get _isPatient => widget.role == UserRole.patient;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _emergencyNameController.dispose();
    _emergencyPhoneController.dispose();
    _jobTitleController.dispose();
    _dobController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      if (widget.role == UserRole.doctor) {
        throw Exception('Doctor profiles are edited from the Profile tab.');
      }
      final profile = await widget.gateway.getMyProfile(
        accessToken: widget.accessToken,
      );
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _firstNameController.text = profile.firstName;
        _lastNameController.text = profile.lastName;
        _phoneController.text = profile.phoneE164 ?? '';
        _emailController.text = profile.email;
        _addressController.text = profile.address ?? '';
        _emergencyNameController.text = profile.emergencyContactName ?? '';
        _emergencyPhoneController.text = profile.emergencyContactPhone ?? '';
        _jobTitleController.text = profile.jobTitle ?? '';
        _gender = profile.gender;
        _dateOfBirth = _parseDate(profile.dateOfBirth);
        _dobController.text = _formatDate(_dateOfBirth);
        _language = profile.preferredLang;
        _pickedBytes = null;
        _pickedMimeType = null;
        _removePhoto = false;
        _error = null;
        _initial = _snapshot();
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

  DateTime? _parseDate(String? raw) {
    if (raw == null) return null;
    return DateTime.tryParse(raw);
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '';
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }

  Map<String, Object?> _snapshot() => {
    'firstName': _firstNameController.text.trim(),
    'lastName': _lastNameController.text.trim(),
    'phone': _phoneController.text.trim(),
    'email': _emailController.text.trim(),
    'address': _addressController.text.trim(),
    'emergencyName': _emergencyNameController.text.trim(),
    'emergencyPhone': _emergencyPhoneController.text.trim(),
    'jobTitle': _jobTitleController.text.trim(),
    'gender': _gender,
    'dateOfBirth': _formatDate(_dateOfBirth),
    'language': _language,
    'photoChanged': _pickedBytes != null || _removePhoto,
  };

  bool get _isDirty {
    final current = _snapshot();
    for (final entry in current.entries) {
      if (entry.value != _initial[entry.key]) return true;
    }
    return false;
  }

  Future<void> _attemptLeave() async {
    if (!_isDirty) {
      Navigator.of(context).pop();
      return;
    }
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text(
          'You have unsaved changes. Leaving now will lose them.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  bool get _hasPhoto =>
      _pickedBytes != null ||
      (!_removePhoto && (_profile?.profilePictureUrl?.isNotEmpty ?? false));

  Future<void> _pickPhoto() async {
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
      final lower = picked.name.toLowerCase();
      setState(() {
        _pickedBytes = bytes;
        _pickedMimeType = lower.endsWith('.png')
            ? 'image/png'
            : lower.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg';
        _removePhoto = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = errorMessageOf(error));
    }
  }

  String? _validatePhone(String? value) {
    final cleaned = (value ?? '').replaceAll(RegExp(r'[\s\-()]'), '');
    if (!RegExp(r'^(\+251|251|0)[79]\d{8}$').hasMatch(cleaned)) {
      return 'Enter a valid Ethiopian phone number';
    }
    return null;
  }

  String? _validateOptionalPhone(String? value) {
    if ((value ?? '').trim().isEmpty) return null;
    return _validatePhone(value);
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final profile = _profile;
    if (profile == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      UserProfile result = profile;
      if (_pickedBytes != null) {
        result = await widget.gateway.uploadMyAvatar(
          accessToken: widget.accessToken,
          mimeType: _pickedMimeType ?? 'image/jpeg',
          bytes: _pickedBytes!,
        );
        if (!mounted) return;
      }

      final patch = <String, Object?>{};
      final fullName =
          '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}'
              .trim();
      if (fullName != profile.fullName) patch['fullName'] = fullName;
      final phone = _phoneController.text.trim();
      if (phone.isNotEmpty && phone != profile.phoneE164) {
        patch['phone'] = phone;
      }
      final email = _emailController.text.trim();
      if (email.toLowerCase() != profile.email.toLowerCase()) {
        patch['email'] = email;
      }

      if (_isPatient) {
        if (_gender != profile.gender) patch['gender'] = _gender;
        final dob = _formatDate(_dateOfBirth);
        if (dob != (profile.dateOfBirth ?? '')) {
          patch['dateOfBirth'] = dob.isEmpty ? null : dob;
        }
        final address = _addressController.text.trim();
        if ((address.isEmpty ? null : address) != profile.address) {
          patch['address'] = address.isEmpty ? null : address;
        }
        final emergencyName = _emergencyNameController.text.trim();
        if ((emergencyName.isEmpty ? null : emergencyName) !=
            profile.emergencyContactName) {
          patch['emergencyContactName'] = emergencyName.isEmpty
              ? null
              : emergencyName;
        }
        final emergencyPhone = _emergencyPhoneController.text.trim();
        if ((emergencyPhone.isEmpty ? null : emergencyPhone) !=
            profile.emergencyContactPhone) {
          patch['emergencyContactPhone'] = emergencyPhone.isEmpty
              ? null
              : emergencyPhone;
        }
        if (_language != profile.preferredLang) {
          patch['preferredLang'] = _language;
        }
      } else {
        final jobTitle = _jobTitleController.text.trim();
        if ((jobTitle.isEmpty ? null : jobTitle) != profile.jobTitle) {
          patch['jobTitle'] = jobTitle.isEmpty ? null : jobTitle;
        }
      }

      if (_removePhoto) patch['profilePictureUrl'] = null;

      if (patch.isNotEmpty) {
        result = await widget.gateway.updateMyProfile(
          accessToken: widget.accessToken,
          patch: patch,
        );
        if (!mounted) return;
      }

      // Keep the in-app language switch in step with the saved preference.
      if (result.preferredLang != profile.preferredLang) {
        final cubit = context.read<AppSettingsCubit>();
        if (cubit.state.language.name != result.preferredLang) {
          cubit.toggleLanguage();
        }
      }
      Navigator.of(context).pop(result);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = errorMessageOf(error);
      });
    }
  }

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateOfBirth ?? DateTime(2000),
      firstDate: DateTime(1920),
      lastDate: now,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dateOfBirth = picked;
      _dobController.text = _formatDate(picked);
    });
  }

  Widget _photoPreview() {
    final url = _removePhoto ? null : _profile?.profilePictureUrl;
    return ClipOval(
      child: SizedBox.square(
        dimension: 72,
        child: _pickedBytes != null
            ? Image.memory(_pickedBytes!, fit: BoxFit.cover)
            : (url != null && url.isNotEmpty)
            ? Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    StitchAvatar(name: _profile?.fullName ?? '', size: 72),
              )
            : StitchAvatar(name: _profile?.fullName ?? '', size: 72),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final profile = _profile;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _attemptLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Back to Profile',
            onPressed: _attemptLeave,
            icon: const Icon(Icons.arrow_back, size: 20),
          ),
          title: const Text('Edit Profile'),
          actions: const [MediConnectThemeToggle()],
        ),
        body: SafeArea(
          top: false,
          child: _loading
              ? const Center(child: StitchSkeletonCard())
              : _loadError != null
              ? ScrollCenter(
                  child: StitchErrorState(
                    title: 'Could not load your profile',
                    message: _loadError!,
                    icon: Icons.wifi_off_rounded,
                    retryLabel: 'Retry connection',
                    onRetry: _load,
                  ),
                )
              : Center(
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
                        Row(
                          children: [
                            _photoPreview(),
                            const SizedBox(width: Space.s16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    profile?.fullName ?? '',
                                    style: t.titleMedium,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: Space.s4),
                                  Text(
                                    profile?.phoneE164 ?? '',
                                    style: t.bodyMedium?.copyWith(
                                      color: c.text2,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: Space.s12),
                        Wrap(
                          spacing: Space.s8,
                          runSpacing: Space.s8,
                          children: [
                            OutlinedButton(
                              onPressed: _saving ? null : _pickPhoto,
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.photo_camera_outlined, size: 18),
                                  SizedBox(width: Space.s8),
                                  Flexible(child: FitText('Change photo')),
                                ],
                              ),
                            ),
                            if (_hasPhoto)
                              TextButton(
                                onPressed: _saving
                                    ? null
                                    : () => setState(() {
                                        _pickedBytes = null;
                                        _pickedMimeType = null;
                                        _removePhoto = true;
                                      }),
                                child: const Text('Remove photo'),
                              ),
                          ],
                        ),
                        const SizedBox(height: Space.s20),
                        Form(
                          key: _formKey,
                          child: StitchCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextFormField(
                                  controller: _firstNameController,
                                  enabled: !_saving,
                                  keyboardType: TextInputType.name,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'First name',
                                  ),
                                  validator: (value) =>
                                      (value ?? '').trim().length < 2
                                      ? 'Enter your first name'
                                      : null,
                                ),
                                const SizedBox(height: Space.s12),
                                TextFormField(
                                  controller: _lastNameController,
                                  enabled: !_saving,
                                  keyboardType: TextInputType.name,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'Last name',
                                  ),
                                ),
                                const SizedBox(height: Space.s12),
                                TextFormField(
                                  controller: _phoneController,
                                  enabled: !_saving,
                                  keyboardType: TextInputType.phone,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'Phone number',
                                  ),
                                  validator: (value) =>
                                      (_profile?.phoneE164 == null &&
                                          (value ?? '').trim().isEmpty)
                                      ? null
                                      : _validatePhone(value),
                                ),
                                const SizedBox(height: Space.s12),
                                TextFormField(
                                  controller: _emailController,
                                  enabled: !_saving,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'Email',
                                  ),
                                  validator: (value) {
                                    final v = (value ?? '').trim();
                                    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                            .hasMatch(v)
                                        ? null
                                        : 'Enter a valid email address';
                                  },
                                ),
                                if (_isPatient) ...[
                                  const SizedBox(height: Space.s12),
                                  DropdownButtonFormField<String?>(
                                    initialValue: _gender,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Gender',
                                    ),
                                    items: [
                                      const DropdownMenuItem<String?>(
                                        value: null,
                                        child: Text('Not specified'),
                                      ),
                                      for (final g in _genderOptions())
                                        DropdownMenuItem<String?>(
                                          value: g,
                                          child: Text(g),
                                        ),
                                    ],
                                    onChanged: _saving
                                        ? null
                                        : (value) =>
                                              setState(() => _gender = value),
                                  ),
                                  const SizedBox(height: Space.s12),
                                  TextFormField(
                                    controller: _dobController,
                                    enabled: !_saving,
                                    readOnly: true,
                                    onTap: _saving ? null : _pickDateOfBirth,
                                    decoration: InputDecoration(
                                      labelText: 'Date of birth',
                                      suffixIcon: _dateOfBirth == null
                                          ? const Icon(
                                              Icons.calendar_today_outlined,
                                            )
                                          : IconButton(
                                              tooltip: 'Clear date of birth',
                                              onPressed: _saving
                                                  ? null
                                                  : () => setState(() {
                                                      _dateOfBirth = null;
                                                      _dobController.clear();
                                                    }),
                                              icon: const Icon(Icons.close),
                                            ),
                                    ),
                                  ),
                                  const SizedBox(height: Space.s12),
                                  TextFormField(
                                    controller: _addressController,
                                    enabled: !_saving,
                                    keyboardType: TextInputType.multiline,
                                    minLines: 2,
                                    maxLines: 4,
                                    textInputAction: TextInputAction.newline,
                                    decoration: const InputDecoration(
                                      labelText: 'Address',
                                    ),
                                  ),
                                  const SizedBox(height: Space.s12),
                                  TextFormField(
                                    controller: _emergencyNameController,
                                    enabled: !_saving,
                                    keyboardType: TextInputType.name,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'Emergency contact name',
                                    ),
                                  ),
                                  const SizedBox(height: Space.s12),
                                  TextFormField(
                                    controller: _emergencyPhoneController,
                                    enabled: !_saving,
                                    keyboardType: TextInputType.phone,
                                    textInputAction: TextInputAction.done,
                                    decoration: const InputDecoration(
                                      labelText: 'Emergency contact phone',
                                    ),
                                    validator: _validateOptionalPhone,
                                  ),
                                  const SizedBox(height: Space.s12),
                                  DropdownButtonFormField<String>(
                                    initialValue: _language,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Preferred language',
                                    ),
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'en',
                                        child: Text('English'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'am',
                                        child: Text('አማርኛ'),
                                      ),
                                    ],
                                    onChanged: _saving
                                        ? null
                                        : (value) {
                                            if (value != null) {
                                              setState(() => _language = value);
                                            }
                                          },
                                  ),
                                ] else ...[
                                  const SizedBox(height: Space.s12),
                                  TextFormField(
                                    controller: _jobTitleController,
                                    enabled: !_saving,
                                    keyboardType: TextInputType.name,
                                    textInputAction: TextInputAction.done,
                                    decoration: const InputDecoration(
                                      labelText: 'Job title',
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (profile?.facilityName != null) ...[
                          const SizedBox(height: Space.s20),
                          Text('Facility', style: t.titleMedium),
                          const SizedBox(height: Space.s8),
                          StitchCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  profile!.facilityName!,
                                  style: t.titleSmall,
                                ),
                                if (profile.facilityType != null) ...[
                                  const SizedBox(height: Space.s4),
                                  Text(
                                    profile.facilityType!,
                                    style: t.bodyMedium?.copyWith(
                                      color: c.text2,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: Space.s16),
                          Text(
                            _error!,
                            style: t.bodyMedium?.copyWith(color: c.danger),
                          ),
                        ],
                        const SizedBox(height: Space.s24),
                        FilledButton(
                          onPressed: _saving ? null : _save,
                          child: _saving
                              ? const SizedBox.square(
                                  dimension: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Save Changes'),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  List<String> _genderOptions() {
    final options = ['Male', 'Female', 'Other'];
    final current = _gender;
    if (current != null && !options.contains(current)) {
      return [current, ...options];
    }
    return options;
  }
}
