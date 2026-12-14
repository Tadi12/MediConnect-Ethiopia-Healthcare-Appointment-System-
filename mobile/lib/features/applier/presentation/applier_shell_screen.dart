import 'package:curved_navigation_bar/curved_navigation_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design/tokens.dart';
import '../../auth/data/user_profile_api_client.dart';
import '../../auth/domain/auth_models.dart';
import '../../facility_registration/data/facility_application_api_client.dart';
import 'applier_apply_screen.dart';
import 'applier_home_screen.dart';
import 'applier_profile_screen.dart';

class ApplierShellScreen extends StatefulWidget {
  const ApplierShellScreen({
    super.key,
    required this.session,
    required this.facilityApplicationGateway,
    required this.userProfileGateway,
  });

  final AuthSession session;
  final FacilityApplicationGateway facilityApplicationGateway;
  final UserProfileGateway userProfileGateway;

  @override
  State<ApplierShellScreen> createState() => _ApplierShellScreenState();
}

class _ApplierShellScreenState extends State<ApplierShellScreen> {
  int _selectedIndex = 0;
  int _homeRevision = 0;
  int _applyRevision = 0;

  void _select(int index) {
    setState(() {
      _selectedIndex = index;
      if (index == 0) _homeRevision++;
      if (index != 1) _applyRevision++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const destinations = [
      (icon: Icon(Icons.home_outlined), label: 'Home'),
      (icon: Icon(Icons.fact_check_outlined), label: 'Apply'),
      (icon: Icon(Icons.person_outline), label: 'Profile'),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          ApplierHomeScreen(
            key: ValueKey('applier-home-$_homeRevision'),
            session: widget.session,
            gateway: widget.facilityApplicationGateway,
            profileGateway: widget.userProfileGateway,
            onStartApplication: () => _select(1),
          ),
          ApplierApplyScreen(
            key: ValueKey('applier-apply-$_applyRevision'),
            session: widget.session,
            gateway: widget.facilityApplicationGateway,
            onSubmitted: () => _select(0),
          ),
          ApplierProfileScreen(
            session: widget.session,
            gateway: widget.facilityApplicationGateway,
            profileGateway: widget.userProfileGateway,
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: CurvedNavigationBar(
          index: _selectedIndex,
          height: 60,
          color: c.surface1,
          buttonBackgroundColor: c.brand,
          backgroundColor: Colors.transparent,
          animationCurve: AppMotion.ease,
          animationDuration: AppMotion.medium,
          items: [
            for (var i = 0; i < destinations.length; i++)
              Semantics(
                label: destinations[i].label,
                button: true,
                child: Tooltip(
                  message: destinations[i].label,
                  child: IconTheme(
                    data: IconThemeData(
                      color: i == _selectedIndex ? c.onBrand : c.text2,
                      size: 24,
                    ),
                    child: destinations[i].icon,
                  ),
                ),
              ),
          ],
          onTap: _select,
        ),
      ),
    );
  }
}
