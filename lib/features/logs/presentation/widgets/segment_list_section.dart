import 'package:flutter/material.dart';

import '../../../../core/domain/time/duration_format.dart';
import '../../../../core/domain/time/zone_rules.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/draft_validation.dart';
import '../../domain/session_draft.dart';
import '../session_detail_formatters.dart';

/// Label of the add-segment action.
const String kAddSegmentLabel = 'Add segment';

/// Helper shown when only one segment is left (decision D6).
const String kLastSegmentHelper =
    'To remove the last segment, delete the session.';

/// Prefix of the pause row between two segments (decision D7).
const String kPausedGapLabel = 'Paused';

/// The action that closes a pause gap in the draft.
const String kRemovePauseLabel = 'Remove pause';

/// The segment list with its collapsed summary, pause rows and actions.
///
/// Purely presentational: the caller owns the draft and handles edits,
/// deletes, merges and the sheet navigation. Two or more segments start
/// collapsed into `3 segments \u00B7 8:00 \u2013 10:15`; a single segment
/// is always expanded (decision D15).
class SegmentListSection extends StatefulWidget {
  /// Creates the section.
  const SegmentListSection({
    super.key,
    required this.segments,
    required this.zone,
    required this.issues,
    this.readOnly = false,
    this.singleSegmentMode = false,
    this.onEdit,
    this.onDelete,
    this.onMerge,
    this.onAdd,
  });

  /// The segments, already sorted by start time.
  final List<DraftSegment> segments;

  /// Zone used to render wall-clock times.
  final ZoneRules zone;

  /// Validation issues; segment issues render under their row and the
  /// session-level ones render in the error card above the list (D9).
  final List<DraftIssue> issues;

  /// When true, every action is hidden (an active session).
  final bool readOnly;

  /// When true, hides Add segment, delete, merge and the last-segment helper.
  ///
  /// Used by the manual Add session form, which always has exactly one
  /// segment (ticket T-22); edit mode leaves this false.
  final bool singleSegmentMode;

  /// Opens the editor for the tapped segment.
  final ValueChanged<DraftSegment>? onEdit;

  /// Removes the segment with the given key.
  final ValueChanged<String>? onDelete;

  /// Merges the segment and its following pause into the next segment.
  final ValueChanged<String>? onMerge;

  /// Appends a new segment.
  final VoidCallback? onAdd;

  @override
  State<SegmentListSection> createState() => _SegmentListSectionState();
}

class _SegmentListSectionState extends State<SegmentListSection> {
  bool _expanded = false;

  List<DraftIssue> get _sessionIssues => widget.issues
      .where((DraftIssue issue) => issue.isSessionLevel)
      .toList(growable: false);

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<DraftSegment> segments = widget.segments;
    final bool alwaysExpanded = segments.isEmpty || segments.length == 1;
    final bool showRows = alwaysExpanded || _expanded;
    final DateTime firstDate = segments.isEmpty
        ? DateTime.utc(2000)
        : widget.zone.toWallClock(segments.first.startMs);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_sessionIssues.isNotEmpty) ...<Widget>[
          _SessionIssuesCard(issues: _sessionIssues),
          const SizedBox(height: kSpace8),
        ],
        if (segments.length > 1) ...<Widget>[
          _SummaryBar(
            summary: formatSegmentsSummary(
              count: segments.length,
              startMs: segments.first.startMs,
              endMs: segments.last.endMs,
              zone: widget.zone,
            ),
            expanded: _expanded,
            onTap: () => setState(() => _expanded = !_expanded),
          ),
          const SizedBox(height: kSpace8),
        ],
        if (showRows) ...<Widget>[
          for (int index = 0; index < segments.length; index++) ...<Widget>[
            _SegmentRow(
              segment: segments[index],
              label: formatSegmentRow(
                startMs: segments[index].startMs,
                endMs: segments[index].endMs,
                zone: widget.zone,
                firstDate: firstDate,
              ),
              issues: widget.issues
                  .where(
                    (DraftIssue issue) =>
                        issue.segmentKey == segments[index].key,
                  )
                  .toList(growable: false),
              readOnly: widget.readOnly,
              canDelete:
                  segments.length > 1 && !widget.singleSegmentMode,
              onEdit: widget.onEdit,
              onDelete: widget.onDelete,
            ),
            if (_gapAfter(segments, index) > 0)
              _PauseRow(
                durationMs: _gapAfter(segments, index),
                readOnly: widget.readOnly,
                onRemove: widget.onMerge == null
                    ? null
                    : () => widget.onMerge!(segments[index].key),
              ),
          ],
        ],
        if (!widget.readOnly &&
            !widget.singleSegmentMode &&
            segments.length == 1) ...<Widget>[
          const SizedBox(height: kSpace8),
          Text(
            kLastSegmentHelper,
            style: AppTextStyles.label.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (!widget.readOnly && !widget.singleSegmentMode) ...<Widget>[
          const SizedBox(height: kSpace8),
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: kSessionInlineActionMinHeight,
              ),
              child: TextButton.icon(
                onPressed: widget.onAdd,
                icon: const Icon(Icons.add),
                label: const Text(kAddSegmentLabel),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

int _gapAfter(List<DraftSegment> segments, int index) {
  if (index < 0 || index >= segments.length - 1) return 0;
  final int gap = segments[index + 1].startMs - segments[index].endMs;
  return gap > 0 ? gap : 0;
}

class _SummaryBar extends StatelessWidget {
  const _SummaryBar({
    required this.summary,
    required this.expanded,
    required this.onTap,
  });

  final String summary;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(kRadiusCard),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kMinTouchTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: kSpace16,
              vertical: kSpace8,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.body.copyWith(
                      color: theme.colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(
                  expanded ? Icons.expand_less : Icons.expand_more,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SegmentRow extends StatelessWidget {
  const _SegmentRow({
    required this.segment,
    required this.label,
    required this.issues,
    required this.readOnly,
    required this.canDelete,
    required this.onEdit,
    required this.onDelete,
  });

  final DraftSegment segment;
  final String label;
  final List<DraftIssue> issues;
  final bool readOnly;
  final bool canDelete;
  final ValueChanged<DraftSegment>? onEdit;
  final ValueChanged<String>? onDelete;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Widget card = Padding(
      padding: const EdgeInsets.symmetric(vertical: kSpace4),
      child: Material(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(kRadiusCard),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: readOnly || onEdit == null
              ? null
              : () => onEdit!(segment),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: kSegmentRowMinHeight,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: kSpace16,
                vertical: kSpace8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          label,
                          style: AppTextStyles.body.copyWith(
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                      if (!readOnly && canDelete)
                        IconButton(
                          onPressed: onDelete == null
                              ? null
                              : () => onDelete!(segment.key),
                          tooltip: 'Delete segment',
                          icon: const Icon(Icons.delete_outline),
                        ),
                    ],
                  ),
                  for (final DraftIssue issue in issues)
                    Padding(
                      padding: const EdgeInsets.only(top: kSpace4),
                      child: Text(
                        issue.message,
                        style: AppTextStyles.label.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (readOnly || !canDelete) return card;

    return Dismissible(
      key: ValueKey<String>('dismiss-${segment.key}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete?.call(segment.key),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: kSpace24),
        decoration: BoxDecoration(
          color: theme.colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(kRadiusCard),
        ),
        child: Icon(
          Icons.delete_outline,
          color: theme.colorScheme.onErrorContainer,
        ),
      ),
      child: card,
    );
  }
}

class _PauseRow extends StatelessWidget {
  const _PauseRow({
    required this.durationMs,
    required this.readOnly,
    required this.onRemove,
  });

  final int durationMs;
  final bool readOnly;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String label =
        '$kPausedGapLabel ${formatDurationShort(Duration(milliseconds: durationMs))}';

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: kSpace16,
        vertical: kSpace4,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.label.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          if (!readOnly)
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: kSessionInlineActionMinHeight,
              ),
              child: TextButton(
                onPressed: onRemove,
                child: const Text(kRemovePauseLabel),
              ),
            ),
        ],
      ),
    );
  }
}

class _SessionIssuesCard extends StatelessWidget {
  const _SessionIssuesCard({required this.issues});

  final List<DraftIssue> issues;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color error = theme.colorScheme.error;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: theme.colorScheme.errorContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kRadiusCard),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final DraftIssue issue in issues)
              Padding(
                padding: const EdgeInsets.only(bottom: kSpace4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.error_outline, size: kSpace16, color: error),
                    const SizedBox(width: kSpace8),
                    Expanded(
                      child: Text(
                        issue.message,
                        style: AppTextStyles.label.copyWith(
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
