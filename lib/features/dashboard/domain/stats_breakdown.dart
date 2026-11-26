import '../../plans/domain/subject_color.dart';
import 'stats_result.dart';

/// Localized name of the bucket that holds sessions with no subject (A8).
const String kNoSubjectLabel = 'No subject';

/// One ranked row in the Stats breakdown: a plan, or a subject inside one.
final class BreakdownRow {
  /// Creates a row.
  const BreakdownRow({
    required this.id,
    required this.name,
    required this.colorValue,
    required this.duration,
    required this.fraction,
    required this.percent,
    required this.isNoSubject,
  });

  /// Stable id (plan id, subject id, or a plan-scoped id for No subject).
  final String id;

  /// Display name; [kNoSubjectLabel] for the No subject bucket.
  final String name;

  /// Display colour as an ARGB int (use `Color(value)` in widgets only).
  final int colorValue;

  /// Studied time in the row.
  final Duration duration;

  /// Exact share used to fill the bar: plan total / range total for plans,
  /// subject total / plan total for subjects (A9).
  final double fraction;

  /// Whole-number percentage from [allocatePercents] (A10).
  final int percent;

  /// True for the bucket that holds sessions without a subject.
  final bool isNoSubject;

  /// The percentage as shown on screen, for example `62%`.
  String get percentLabel => '$percent%';

  @override
  bool operator ==(Object other) =>
      other is BreakdownRow &&
      id == other.id &&
      name == other.name &&
      colorValue == other.colorValue &&
      duration == other.duration &&
      fraction == other.fraction &&
      percent == other.percent &&
      isNoSubject == other.isNoSubject;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    colorValue,
    duration,
    fraction,
    percent,
    isNoSubject,
  );

  @override
  String toString() => 'BreakdownRow($name, $duration, $percentLabel)';
}

/// A plan row together with its expandable subject rows.
final class PlanBreakdown {
  /// Creates a plan breakdown; [subjects] is copied into an unmodifiable
  /// list.
  PlanBreakdown({required this.row, required List<BreakdownRow> subjects})
    : subjects = List<BreakdownRow>.unmodifiable(subjects);

  /// The plan row.
  final BreakdownRow row;

  /// Subjects ranked by time, with No subject always last (A8).
  final List<BreakdownRow> subjects;

  @override
  bool operator ==(Object other) {
    if (other is! PlanBreakdown) return false;
    if (identical(this, other)) return true;
    if (row != other.row || subjects.length != other.subjects.length) {
      return false;
    }
    for (int i = 0; i < subjects.length; i++) {
      if (subjects[i] != other.subjects[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(row, Object.hashAll(subjects));
}

/// Builds the ranked plan-then-subject breakdown for [result] (A8-A10).
///
/// Plans are ranked by time descending, then name A to Z. Inside a plan,
/// subjects follow the same rule except that No subject always comes last.
/// Percentages are whole numbers allocated per group so each group sums to
/// exactly 100; bar fractions stay exact.
List<PlanBreakdown> buildStatsBreakdown(StatsResult result) {
  if (result.totalMs <= 0 || result.plans.isEmpty) {
    return const <PlanBreakdown>[];
  }

  final List<PlanTotal> plans = List<PlanTotal>.of(result.plans)
    ..sort(
      (PlanTotal a, PlanTotal b) => _compareRanked(
        a.totalMs,
        a.planName,
        a.planId,
        b.totalMs,
        b.planName,
        b.planId,
      ),
    );

  final List<int> planPercents = allocatePercents([
    for (final PlanTotal plan in plans) Duration(milliseconds: plan.totalMs),
  ]);

  final List<PlanBreakdown> rows = <PlanBreakdown>[];
  for (int i = 0; i < plans.length; i++) {
    final PlanTotal plan = plans[i];
    final List<SubjectTotal> subjects = List<SubjectTotal>.of(plan.subjects)
      ..sort(_compareSubjects);
    final List<int> subjectPercents = allocatePercents([
      for (final SubjectTotal subject in subjects)
        Duration(milliseconds: subject.totalMs),
    ]);

    rows.add(
      PlanBreakdown(
        row: BreakdownRow(
          id: plan.planId,
          name: plan.planName,
          colorValue: plan.planColor,
          duration: Duration(milliseconds: plan.totalMs),
          fraction: result.totalMs <= 0 ? 0 : plan.totalMs / result.totalMs,
          percent: planPercents[i],
          isNoSubject: false,
        ),
        subjects: <BreakdownRow>[
          for (int j = 0; j < subjects.length; j++)
            BreakdownRow(
              id: subjects[j].subjectId ?? '${plan.planId}:no-subject',
              name: subjects[j].subjectName ?? kNoSubjectLabel,
              colorValue: subjectDisplayColor(
                plan.planColor,
                subjects[j].subjectColor,
              ),
              duration: Duration(milliseconds: subjects[j].totalMs),
              fraction: plan.totalMs <= 0
                  ? 0
                  : subjects[j].totalMs / plan.totalMs,
              percent: subjectPercents[j],
              isNoSubject: subjects[j].subjectId == null,
            ),
        ],
      ),
    );
  }
  return List<PlanBreakdown>.unmodifiable(rows);
}

/// Whole-number percentages that sum to exactly 100 using the
/// largest-remainder method (A10).
///
/// Ties are broken by the earlier index, so three equal durations become
/// `34, 33, 33`. An empty list or a zero total returns zeros.
List<int> allocatePercents(List<Duration> durations) {
  if (durations.isEmpty) return const <int>[];
  final List<int> ms = [for (final Duration d in durations) d.inMilliseconds];
  final int total = ms.fold<int>(0, (int sum, int value) => sum + value);
  if (total <= 0) return List<int>.filled(ms.length, 0);

  final List<int> percents = <int>[];
  final List<int> remainders = <int>[];
  for (final int value in ms) {
    percents.add((value * 100) ~/ total);
    remainders.add((value * 100) % total);
  }

  final int assigned = percents.fold<int>(0, (int sum, int p) => sum + p);
  final List<int> order = List<int>.generate(ms.length, (int i) => i)
    ..sort((int a, int b) {
      final int byRemainder = remainders[b].compareTo(remainders[a]);
      return byRemainder != 0 ? byRemainder : a.compareTo(b);
    });

  for (int i = 0; i < 100 - assigned; i++) {
    percents[order[i]]++;
  }
  return percents;
}

int _compareRanked(
  int totalA,
  String nameA,
  String idA,
  int totalB,
  String nameB,
  String idB,
) {
  final int byTotal = totalB.compareTo(totalA);
  if (byTotal != 0) return byTotal;
  final int byName = nameA.toLowerCase().compareTo(nameB.toLowerCase());
  if (byName != 0) return byName;
  return idA.compareTo(idB);
}

int _compareSubjects(SubjectTotal a, SubjectTotal b) {
  final bool aNoSubject = a.subjectId == null;
  final bool bNoSubject = b.subjectId == null;
  if (aNoSubject != bNoSubject) return aNoSubject ? 1 : -1;
  return _compareRanked(
    a.totalMs,
    a.subjectName ?? kNoSubjectLabel,
    a.subjectId ?? '',
    b.totalMs,
    b.subjectName ?? kNoSubjectLabel,
    b.subjectId ?? '',
  );
}
