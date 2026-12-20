import 'package:material_ui/material_ui.dart';

import 'stitch_widgets.dart';
import 'tokens.dart';

/// Base rectangular skeleton placeholder using theme surface tokens.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = Radii.sm,
  });

  final double? width;
  final double height;
  final BorderRadiusGeometry borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.colors.surface2,
        borderRadius: borderRadius,
      ),
    );
  }
}

/// Circular skeleton placeholder for avatars and icon badges.
class SkeletonCircle extends StatelessWidget {
  const SkeletonCircle({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.colors.surface2,
        shape: BoxShape.circle,
      ),
    );
  }
}

/// Explore / Discovery screen skeleton matching:
/// Next-appointment banner, search bar, filter chips, and facility image cards.
class ExploreScreenSkeleton extends StatelessWidget {
  const ExploreScreenSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        Space.s16,
        Space.s16,
        Space.s16,
        Space.s24,
      ),
      children: [
        // Next appointment summary card
        const StitchCard(
          child: Row(
            children: [
              SkeletonBox(width: 40, height: 40, borderRadius: Radii.md),
              SizedBox(width: Space.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 110, height: 12),
                    SizedBox(height: Space.s8),
                    SkeletonBox(width: 170, height: 16),
                  ],
                ),
              ),
              SkeletonBox(width: 76, height: 26, borderRadius: Radii.full),
            ],
          ),
        ),
        const SizedBox(height: Space.s16),
        // Search + filter button
        const Row(
          children: [
            Expanded(child: SkeletonBox(height: 48, borderRadius: Radii.md)),
            SizedBox(width: Space.s8),
            SkeletonBox(width: 48, height: 48, borderRadius: Radii.md),
          ],
        ),
        const SizedBox(height: Space.s12),
        // Category chips
        const Wrap(
          spacing: Space.s8,
          runSpacing: Space.s8,
          children: [
            SkeletonBox(width: 56, height: 36, borderRadius: Radii.full),
            SkeletonBox(width: 84, height: 36, borderRadius: Radii.full),
            SkeletonBox(width: 72, height: 36, borderRadius: Radii.full),
            SkeletonBox(width: 96, height: 36, borderRadius: Radii.full),
          ],
        ),
        const SizedBox(height: Space.s20),
        // Section header
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            SkeletonBox(width: 140, height: 18),
            SkeletonBox(width: 78, height: 14),
          ],
        ),
        const SizedBox(height: Space.s12),
        for (var i = 0; i < 2; i++) ...[
          if (i > 0) const SizedBox(height: Space.s16),
          const _FacilityCardSkeleton(),
        ],
      ],
    );
  }
}

class _FacilityCardSkeleton extends StatelessWidget {
  const _FacilityCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return StitchCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: const SkeletonBox(
              width: double.infinity,
              height: 156,
              borderRadius: BorderRadius.zero,
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(Space.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: SkeletonBox(height: 18)),
                    SizedBox(width: Space.s16),
                    SkeletonBox(width: 44, height: 16),
                  ],
                ),
                SizedBox(height: Space.s8),
                SkeletonBox(width: 130, height: 14),
                SizedBox(height: Space.s12),
                SkeletonBox(width: 200, height: 12),
                SizedBox(height: Space.s8),
                SkeletonBox(width: 160, height: 12),
                SizedBox(height: Space.s12),
                Wrap(
                  spacing: Space.s8,
                  runSpacing: Space.s8,
                  children: [
                    SkeletonBox(
                      width: 82,
                      height: 26,
                      borderRadius: Radii.full,
                    ),
                    SkeletonBox(
                      width: 94,
                      height: 26,
                      borderRadius: Radii.full,
                    ),
                    SkeletonBox(
                      width: 72,
                      height: 26,
                      borderRadius: Radii.full,
                    ),
                  ],
                ),
                SizedBox(height: Space.s16),
                SkeletonBox(
                  width: double.infinity,
                  height: 44,
                  borderRadius: Radii.md,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Appointments / Bookings screen skeleton matching:
/// Status filter strip + appointment cards with reference ID box & action row.
class BookingsScreenSkeleton extends StatelessWidget {
  const BookingsScreenSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        Space.s16,
        Space.s16,
        Space.s16,
        Space.s24,
      ),
      children: [
        const SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: NeverScrollableScrollPhysics(),
          child: Row(
            children: [
              SkeletonBox(width: 68, height: 36, borderRadius: Radii.full),
              SizedBox(width: Space.s8),
              SkeletonBox(width: 84, height: 36, borderRadius: Radii.full),
              SizedBox(width: Space.s8),
              SkeletonBox(width: 96, height: 36, borderRadius: Radii.full),
              SizedBox(width: Space.s8),
              SkeletonBox(width: 90, height: 36, borderRadius: Radii.full),
            ],
          ),
        ),
        const SizedBox(height: Space.s16),
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(height: Space.s12),
          const _AppointmentCardSkeleton(),
        ],
      ],
    );
  }
}

class _AppointmentCardSkeleton extends StatelessWidget {
  const _AppointmentCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return const StitchCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SkeletonCircle(size: 44),
              SizedBox(width: Space.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 150, height: 16),
                    SizedBox(height: Space.s8),
                    SkeletonBox(width: 110, height: 12),
                  ],
                ),
              ),
              SkeletonBox(width: 82, height: 26, borderRadius: Radii.full),
            ],
          ),
          SizedBox(height: Space.s16),
          SkeletonBox(
            width: double.infinity,
            height: 54,
            borderRadius: Radii.md,
          ),
          SizedBox(height: Space.s12),
          Row(
            children: [
              Expanded(child: SkeletonBox(height: 40, borderRadius: Radii.md)),
              SizedBox(width: Space.s8),
              SkeletonBox(width: 84, height: 40, borderRadius: Radii.md),
            ],
          ),
        ],
      ),
    );
  }
}

/// Profile screen skeleton matching:
/// Avatar, name, email, role pill, personal-info card, and settings rows.
class ProfileScreenSkeleton extends StatelessWidget {
  const ProfileScreenSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        Space.s16,
        Space.s20,
        Space.s16,
        Space.s24,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: SkeletonCircle(size: 92)),
              SizedBox(height: Space.s12),
              Center(child: SkeletonBox(width: 160, height: 20)),
              SizedBox(height: Space.s8),
              Center(child: SkeletonBox(width: 190, height: 14)),
              SizedBox(height: Space.s8),
              Center(
                child: SkeletonBox(
                  width: 96,
                  height: 26,
                  borderRadius: Radii.full,
                ),
              ),
              SizedBox(height: Space.s20),
              StitchCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 72, height: 12),
                    SizedBox(height: Space.s8),
                    SkeletonBox(width: 160, height: 16),
                    SizedBox(height: Space.s16),
                    SkeletonBox(width: 72, height: 12),
                    SizedBox(height: Space.s8),
                    SkeletonBox(width: 210, height: 16),
                    SizedBox(height: Space.s16),
                    SkeletonBox(width: 72, height: 12),
                    SizedBox(height: Space.s8),
                    SkeletonBox(width: 140, height: 16),
                  ],
                ),
              ),
              SizedBox(height: Space.s16),
              StitchCard(
                child: Column(
                  children: [
                    Row(
                      children: [
                        SkeletonBox(
                          width: 36,
                          height: 36,
                          borderRadius: Radii.md,
                        ),
                        SizedBox(width: Space.s12),
                        Expanded(child: SkeletonBox(height: 16)),
                      ],
                    ),
                    SizedBox(height: Space.s16),
                    Row(
                      children: [
                        SkeletonBox(
                          width: 36,
                          height: 36,
                          borderRadius: Radii.md,
                        ),
                        SizedBox(width: Space.s12),
                        Expanded(child: SkeletonBox(height: 16)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Edit profile / form screen skeleton matching avatar + stacked input fields.
class EditProfileScreenSkeleton extends StatelessWidget {
  const EditProfileScreenSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(Space.s16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const StitchCard(
                child: Row(
                  children: [
                    SkeletonCircle(size: 64),
                    SizedBox(width: Space.s16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonBox(width: 140, height: 16),
                          SizedBox(height: Space.s8),
                          SkeletonBox(width: 100, height: 12),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.s16),
              StitchCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < 4; i++) ...[
                      if (i > 0) const SizedBox(height: Space.s16),
                      const SkeletonBox(width: 96, height: 12),
                      const SizedBox(height: Space.s8),
                      const SkeletonBox(
                        width: double.infinity,
                        height: 48,
                        borderRadius: Radii.md,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Doctor dashboard skeleton matching KPI pair, request card, and schedule rows.
class DoctorDashboardSkeleton extends StatelessWidget {
  const DoctorDashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(Space.s20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Expanded(
                child: StitchCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 72, height: 12),
                      SizedBox(height: Space.s8),
                      SkeletonBox(width: 48, height: 24),
                    ],
                  ),
                ),
              ),
              SizedBox(width: Space.s12),
              Expanded(
                child: StitchCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 72, height: 12),
                      SizedBox(height: Space.s8),
                      SkeletonBox(width: 48, height: 24),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s20),
          const SkeletonBox(width: 160, height: 18),
          const SizedBox(height: Space.s12),
          const _AppointmentCardSkeleton(),
          const SizedBox(height: Space.s20),
          const SkeletonBox(width: 140, height: 18),
          const SizedBox(height: Space.s12),
          StitchCard(
            child: Column(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const Divider(height: Space.s24),
                  const Row(
                    children: [
                      SkeletonBox(width: 64, height: 16),
                      SizedBox(width: Space.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SkeletonBox(width: 130, height: 16),
                            SizedBox(height: Space.s8),
                            SkeletonBox(width: 90, height: 12),
                          ],
                        ),
                      ),
                      SkeletonBox(
                        width: 76,
                        height: 24,
                        borderRadius: Radii.full,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Slot booking skeleton matching date strip + slot chip grid.
class SlotBookingSkeleton extends StatelessWidget {
  const SlotBookingSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: Space.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: Space.s8,
            runSpacing: Space.s8,
            children: [
              SkeletonBox(width: 96, height: 42, borderRadius: Radii.md),
              SkeletonBox(width: 96, height: 42, borderRadius: Radii.md),
              SkeletonBox(width: 96, height: 42, borderRadius: Radii.md),
              SkeletonBox(width: 96, height: 42, borderRadius: Radii.md),
              SkeletonBox(width: 96, height: 42, borderRadius: Radii.md),
              SkeletonBox(width: 96, height: 42, borderRadius: Radii.md),
            ],
          ),
        ],
      ),
    );
  }
}

/// Generic structured list skeleton for notifications, applications, doctors,
/// departments, reschedule requests, and approvals.
class StructuredListSkeleton extends StatelessWidget {
  const StructuredListSkeleton({
    super.key,
    this.itemCount = 4,
    this.showFilterBar = false,
    this.showLeadingAvatar = true,
  });

  final int itemCount;
  final bool showFilterBar;
  final bool showLeadingAvatar;

  @override
  Widget build(BuildContext context) {
    return ListView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        Space.s16,
        Space.s16,
        Space.s16,
        Space.s24,
      ),
      children: [
        if (showFilterBar) ...[
          const Row(
            children: [
              SkeletonBox(width: 72, height: 36, borderRadius: Radii.full),
              SizedBox(width: Space.s8),
              SkeletonBox(width: 88, height: 36, borderRadius: Radii.full),
              SizedBox(width: Space.s8),
              SkeletonBox(width: 88, height: 36, borderRadius: Radii.full),
            ],
          ),
          const SizedBox(height: Space.s16),
        ],
        for (var i = 0; i < itemCount; i++) ...[
          if (i > 0) const SizedBox(height: Space.s12),
          StitchCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showLeadingAvatar) ...[
                  const SkeletonCircle(size: 42),
                  const SizedBox(width: Space.s12),
                ],
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 170, height: 16),
                      SizedBox(height: Space.s8),
                      SkeletonBox(width: double.infinity, height: 12),
                      SizedBox(height: Space.s8),
                      SkeletonBox(width: 120, height: 12),
                    ],
                  ),
                ),
                const SizedBox(width: Space.s8),
                const SkeletonBox(
                  width: 68,
                  height: 24,
                  borderRadius: Radii.full,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Detail page skeleton for facility details, application details, and reports.
class DetailSectionsSkeleton extends StatelessWidget {
  const DetailSectionsSkeleton({super.key, this.sectionCount = 3});

  final int sectionCount;

  @override
  Widget build(BuildContext context) {
    return ListView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(Space.s16),
      children: [
        const StitchCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: SkeletonBox(height: 20)),
                  SizedBox(width: Space.s12),
                  SkeletonBox(width: 84, height: 26, borderRadius: Radii.full),
                ],
              ),
              SizedBox(height: Space.s12),
              SkeletonBox(width: 220, height: 14),
            ],
          ),
        ),
        for (var i = 0; i < sectionCount; i++) ...[
          const SizedBox(height: Space.s12),
          const StitchCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 140, height: 16),
                SizedBox(height: Space.s12),
                SkeletonBox(width: double.infinity, height: 12),
                SizedBox(height: Space.s8),
                SkeletonBox(width: 240, height: 12),
                SizedBox(height: Space.s8),
                SkeletonBox(width: 180, height: 12),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
