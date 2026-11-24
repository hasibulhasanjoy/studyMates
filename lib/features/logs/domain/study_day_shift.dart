import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/study_day.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';

/// The new study date of a draft whose first segment moved across the
/// `day_start_minutes` boundary, or null when the study day is unchanged
/// (decision D13).
///
/// Both instants are attributed with the current [dayStartMinutes] setting
/// and [zone]. The result is a UTC carrier holding the new calendar date at
/// midnight (only the date fields are meant; format it with `intl`).
DateTime? studyDayShift({
  required int originalFirstStartMs,
  required int draftFirstStartMs,
  required int dayStartMinutes,
  required ZoneRules zone,
}) {
  final DateOnly original = StudyDay.studyDayOf(
    originalFirstStartMs,
    dayStartMinutes,
    zone,
  );
  final DateOnly draft = StudyDay.studyDayOf(
    draftFirstStartMs,
    dayStartMinutes,
    zone,
  );
  if (original == draft) return null;
  return DateTime.utc(draft.year, draft.month, draft.day);
}
