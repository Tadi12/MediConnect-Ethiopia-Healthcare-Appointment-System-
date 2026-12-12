import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import 'sync_cubit.dart';

class SyncStatusBanner extends StatelessWidget {
  const SyncStatusBanner({
    super.key,
    required this.onSyncNow,
    this.compact = false,
  });

  final VoidCallback onSyncNow;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SyncCubit>().state;
    final c = context.colors;
    final t = Theme.of(context).textTheme;

    if (state.isOnline &&
        state.pendingCount == 0 &&
        state.conflictMessages.isEmpty &&
        !state.isSyncing) {
      return const SizedBox.shrink();
    }

    final dotColor = state.isOnline ? c.success : c.warning;
    final statusLabel = state.isSyncing
        ? 'Syncing offline changes'
        : (!state.isOnline
              ? 'Offline mode · ${state.pendingCount} queued'
              : '${state.pendingCount} pending sync');
    final conflict = state.conflictMessages.isEmpty
        ? null
        : state.conflictMessages.first;

    if (compact) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(Space.s16, Space.s8, Space.s16, 0),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s12,
            vertical: Space.s4,
          ),
          decoration: BoxDecoration(
            color: c.surface1,
            borderRadius: Radii.md,
            border: Border.all(color: c.borderSubtle),
          ),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: Space.s8),
              Expanded(
                child: Text(
                  statusLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  semanticsLabel: conflict == null
                      ? statusLabel
                      : '$statusLabel. $conflict',
                  style: t.bodySmall?.copyWith(
                    color: c.text2,
                    fontFeatures: AppType.tabular,
                  ),
                ),
              ),
              if (conflict != null)
                Tooltip(
                  message: conflict,
                  child: Icon(Icons.info_outline, size: 20, color: c.warning),
                )
              else if (state.isOnline && !state.isSyncing)
                TextButton(onPressed: onSyncNow, child: const Text('Sync')),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.s16, Space.s8, Space.s16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.s12,
              vertical: Space.s8,
            ),
            decoration: BoxDecoration(
              color: c.surface1,
              borderRadius: Radii.md,
              border: Border.all(color: c.borderSubtle),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: Space.s8),
                Expanded(
                  child: Text(
                    statusLabel,
                    style: t.bodySmall?.copyWith(
                      color: c.text2,
                      fontFeatures: AppType.tabular,
                    ),
                  ),
                ),
                if (state.isOnline && !state.isSyncing)
                  TextButton(
                    onPressed: onSyncNow,
                    child: const Text('Sync now'),
                  ),
              ],
            ),
          ),
          if (state.conflictMessages.isNotEmpty) ...[
            const SizedBox(height: Space.s8),
            AuthFeedbackBanner(message: state.conflictMessages.first),
          ],
        ],
      ),
    );
  }
}
