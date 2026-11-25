import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../../timer/presentation/providers/today_providers.dart';
import '../pending_banner_text.dart';
import '../providers/pending_session_providers.dart';

/// Trailing action label of the pending-session banner (D6).
const String kPendingBannerActionLabel = 'Set end time';

/// Warning banner for an unfinished RUNNING or PAUSED session (T-24, D5-D6).
///
/// Pure presentational: the title and tap callback come from the caller. The
/// whole banner is one button in the semantics tree; the trailing label and
/// chevron are its affordance.
class PendingSessionBanner extends StatelessWidget {
  const PendingSessionBanner({
    super.key,
    required this.title,
    required this.onTap,
  });

  /// Banner copy, e.g. `Unfinished session from Tue 10 Nov, 8:00 PM`.
  final String title;

  /// Opens the Set end time flow.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color warning = context.appColors.warning;

    return Semantics(
      container: true,
      button: true,
      label: '$title $kPendingBannerActionLabel',
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: warning.withValues(
            alpha: kPendingBannerBackgroundAlpha / 255,
          ),
          borderRadius: BorderRadius.circular(kRadiusButton),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: kPendingBannerMinHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: kSpace16,
                  vertical: kSpace12,
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Symbols.warning,
                      size: kPendingBannerIconSize,
                      color: warning,
                    ),
                    const SizedBox(width: kSpace12),
                    Expanded(
                      child: Text(
                        title,
                        style: AppTextStyles.body.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: kSpace8),
                    Text(
                      kPendingBannerActionLabel,
                      style: AppTextStyles.label.copyWith(color: warning),
                    ),
                    const SizedBox(width: kSpace4),
                    Icon(
                      Symbols.chevron_right,
                      size: kPendingBannerIconSize,
                      color: warning,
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

/// Shows [PendingSessionBanner] when [pendingSessionProvider] finds one, and
/// nothing otherwise (D8). Drop it at the top of Today and Stats.
class PendingSessionBannerSlot extends ConsumerWidget {
  const PendingSessionBannerSlot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PendingSessionInfo? pending = ref.watch(pendingSessionProvider);
    if (pending == null) return const SizedBox.shrink();

    final zone = ref.watch(zoneRulesProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: kSpace16),
      child: PendingSessionBanner(
        title: pendingBannerTitle(pending.startedAtMs, zone),
        onTap: () => context.push(AppRoutes.setEndTimePath(pending.sessionId)),
      ),
    );
  }
}
