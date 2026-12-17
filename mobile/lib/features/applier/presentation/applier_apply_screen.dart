import 'package:material_ui/material_ui.dart';

import '../../../core/utils/error_message.dart';
import '../../../design/stitch_widgets.dart';
import '../../auth/domain/auth_models.dart';
import '../../facility_registration/data/facility_application_api_client.dart';
import '../../facility_registration/presentation/facility_registration_screen.dart';

class ApplierApplyScreen extends StatefulWidget {
  const ApplierApplyScreen({
    super.key,
    required this.session,
    required this.gateway,
    this.onSubmitted,
  });

  final AuthSession session;
  final FacilityApplicationGateway gateway;
  final VoidCallback? onSubmitted;

  @override
  State<ApplierApplyScreen> createState() => _ApplierApplyScreenState();
}

class _ApplierApplyScreenState extends State<ApplierApplyScreen> {
  String? _applicationId;
  bool _loading = true;
  bool _resolved = false;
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
      final items = await widget.gateway.listMine(
        accessToken: widget.session.accessToken,
      );
      final editable = items.where((app) => app.isEditable).toList()
        ..sort(
          (a, b) => (b.updatedAt ?? b.createdAt ?? DateTime(0)).compareTo(
            a.updatedAt ?? a.createdAt ?? DateTime(0),
          ),
        );
      if (!mounted) return;
      setState(() {
        _applicationId = editable.isEmpty ? null : editable.first.applicationId;
        _resolved = true;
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

  @override
  Widget build(BuildContext context) {
    if (_loading || !_resolved) {
      if (_error != null) {
        return Scaffold(
          body: SafeArea(
            top: false,
            child: MediConnectTealPage(
              header: const MediConnectTealHeader(
                centerTitle: true,
                title: 'Facility registration',
              ),
              body: Padding(
                padding: const EdgeInsets.all(24),
                child: StitchErrorState(
                  title: 'Could not load application',
                  message: _error!,
                  retryLabel: 'Try again',
                  onRetry: _load,
                ),
              ),
            ),
          ),
        );
      }
      return const Scaffold(
        body: SafeArea(
          top: false,
          child: MediConnectTealPage(
            header: MediConnectTealHeader(
              centerTitle: true,
              title: 'Facility registration',
            ),
            body: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
        ),
      );
    }
    return FacilityRegistrationScreen(
      key: ValueKey(_applicationId ?? 'new'),
      accessToken: widget.session.accessToken,
      gateway: widget.gateway,
      applicationId: _applicationId,
      onSubmitted: widget.onSubmitted,
    );
  }
}
