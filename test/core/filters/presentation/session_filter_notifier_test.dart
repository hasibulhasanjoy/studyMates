@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/filters/domain/session_filter.dart';
import 'package:studymates/core/filters/presentation/session_filter_notifier.dart';

DateTime date(int year, int month, int day) => DateTime(year, month, day);

void main() {
  group('T-33 SessionFilterNotifier', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
      addTearDown(container.dispose);
    });

    SessionFilter read(FilterTarget target) {
      return container.read(filterProviderFor(target));
    }

    SessionFilterNotifier notifier(FilterTarget target) {
      return container.read(filterProviderFor(target).notifier);
    }

    test('starts empty', () {
      expect(read(FilterTarget.log), SessionFilter());
      expect(read(FilterTarget.stats), SessionFilter());
      expect(read(FilterTarget.log).isEmpty, isTrue);
    });

    test('selecting a plan, then a subject, replaces the scope', () {
      notifier(FilterTarget.log).selectPlan('bcs');
      expect(read(FilterTarget.log).planId, 'bcs');

      notifier(FilterTarget.log).selectSubject('english');
      expect(read(FilterTarget.log).planId, isNull);
      expect(read(FilterTarget.log).subjectId, 'english');

      notifier(FilterTarget.log).selectPlan('ielts');
      expect(read(FilterTarget.log).subjectId, isNull);
      expect(read(FilterTarget.log).planId, 'ielts');
    });

    test('clearScope keeps the date range', () {
      notifier(FilterTarget.log)
        ..setDateRange(date(2026, 11, 10), date(2026, 11, 11))
        ..selectPlan('bcs');

      notifier(FilterTarget.log).clearScope();

      expect(read(FilterTarget.log).hasScope, isFalse);
      expect(read(FilterTarget.log).fromDay, date(2026, 11, 10));
      expect(read(FilterTarget.log).toDay, date(2026, 11, 11));
    });

    test('date range setters keep the scope', () {
      notifier(FilterTarget.stats).selectSubject('english');
      notifier(FilterTarget.stats).setDateRange(
        date(2026, 11, 6),
        date(2026, 11, 12),
      );

      expect(read(FilterTarget.stats).subjectId, 'english');
      expect(read(FilterTarget.stats).hasDateRange, isTrue);

      notifier(FilterTarget.stats).clearDateRange();
      expect(read(FilterTarget.stats).subjectId, 'english');
      expect(read(FilterTarget.stats).hasDateRange, isFalse);
    });

    test('clearAll removes scope and dates together', () {
      notifier(FilterTarget.log)
        ..selectPlan('bcs')
        ..setDateRange(date(2026, 11, 10), date(2026, 11, 10));

      notifier(FilterTarget.log).clearAll();

      expect(read(FilterTarget.log), SessionFilter());
      expect(read(FilterTarget.log).isEmpty, isTrue);
    });

    test('a new notifier instance starts empty (no persistence)', () {
      notifier(FilterTarget.log).selectPlan('bcs');
      expect(read(FilterTarget.log).planId, 'bcs');

      final ProviderContainer second = ProviderContainer();
      addTearDown(second.dispose);
      expect(second.read(logFilterProvider).isEmpty, isTrue);
    });
  });

  group('T-33 FilterTarget independence (D13)', () {
    test('Log and Stats filters do not affect each other', () {
      final ProviderContainer container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(logFilterProvider.notifier).selectPlan('bcs');
      container.read(logFilterProvider.notifier).setDateRange(
        date(2026, 11, 10),
        date(2026, 11, 11),
      );

      expect(container.read(statsFilterProvider).isEmpty, isTrue);

      container.read(statsFilterProvider.notifier).selectSubject('english');
      expect(container.read(logFilterProvider).planId, 'bcs');
      expect(container.read(logFilterProvider).hasDateRange, isTrue);
      expect(container.read(statsFilterProvider).planId, isNull);
      expect(container.read(statsFilterProvider).subjectId, 'english');
      expect(container.read(statsFilterProvider).hasDateRange, isFalse);

      container.read(statsFilterProvider.notifier).clearAll();
      expect(container.read(logFilterProvider).planId, 'bcs');
    });
  });
}
