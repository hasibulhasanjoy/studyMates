@Timeout(Duration(seconds: 20))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/settings/domain/app_theme_mode.dart';
import 'package:studymates/features/settings/domain/settings_options.dart';

void main() {
  group('formatMinutesOfDay', () {
    test('midnight is 12:00 AM', () {
      expect(formatMinutesOfDay(0), '12:00 AM');
    });

    test('morning times use AM and a two-digit minute', () {
      expect(formatMinutesOfDay(60), '1:00 AM');
      expect(formatMinutesOfDay(270), '4:30 AM');
    });

    test('noon is 12:00 PM and afternoon times use PM', () {
      expect(formatMinutesOfDay(720), '12:00 PM');
      expect(formatMinutesOfDay(780), '1:00 PM');
    });

    test('last minute of the day is 11:59 PM', () {
      expect(formatMinutesOfDay(1439), '11:59 PM');
    });
  });

  group('minutesFromHourMinute', () {
    test('turns 4:30 into 270 minutes', () {
      expect(minutesFromHourMinute(4, 30), 270);
    });

    test('covers the whole 0..1439 range', () {
      expect(minutesFromHourMinute(0, 0), 0);
      expect(minutesFromHourMinute(23, 59), 1439);
    });
  });

  group('formatHours', () {
    test('uses the singular for one hour', () {
      expect(formatHours(1), '1 hour');
    });

    test('uses the plural for several hours', () {
      expect(formatHours(8), '8 hours');
    });

    test('shows zero as Off for auto-stop', () {
      expect(formatHours(0), 'Off');
    });
  });

  group('formatSeconds', () {
    test('shows zero as Off', () {
      expect(formatSeconds(0), 'Off');
    });

    test('shows seconds below a minute', () {
      expect(formatSeconds(30), '30 seconds');
    });

    test('shows whole minutes from 60 seconds up', () {
      expect(formatSeconds(60), '1 minute');
      expect(formatSeconds(120), '2 minutes');
      expect(formatSeconds(300), '5 minutes');
      expect(formatSeconds(600), '10 minutes');
    });

    test('keeps a non-whole-minute value in seconds', () {
      expect(formatSeconds(90), '90 seconds');
    });
  });

  group('formatOnOff', () {
    test('uses On and Off', () {
      expect(formatOnOff(true), 'On');
      expect(formatOnOff(false), 'Off');
    });
  });

  group('formatThemeMode', () {
    test('uses the Settings labels', () {
      expect(formatThemeMode(AppThemeMode.system), 'System');
      expect(formatThemeMode(AppThemeMode.light), 'Light');
      expect(formatThemeMode(AppThemeMode.dark), 'Dark');
    });
  });

  group('formatSecondsExact', () {
    test('keeps the seconds unit for the restore list', () {
      expect(formatSecondsExact(60), '60 seconds');
      expect(formatSecondsExact(1), '1 second');
      expect(formatSecondsExact(0), 'Off');
    });
  });
  group('buildOptionList', () {
    test('adds a missing current value and sorts the result', () {
      expect(buildOptionList(<int>[1, 2, 4], 3), <int>[1, 2, 3, 4]);
    });

    test('does not duplicate a current value that is a preset', () {
      expect(buildOptionList(<int>[1, 2, 4], 2), <int>[1, 2, 4]);
    });

    test('returns an unmodifiable sorted copy', () {
      final List<int> options = buildOptionList(<int>[8, 0, 4], 6);
      expect(options, <int>[0, 4, 6, 8]);
      expect(() => options.add(9), throwsUnsupportedError);
    });
  });

  group('preset lists', () {
    test('match the ticket and pass the repository bounds', () {
      expect(kUnfinishedThresholdHourPresets.first, 1);
      expect(kAutoStopHourPresets, contains(0));
      expect(kMinSessionSecondPresets, contains(0));
      for (final int hours in kUnfinishedThresholdHourPresets) {
        expect(hours, greaterThanOrEqualTo(1));
      }
      for (final int hours in kAutoStopHourPresets) {
        expect(hours, greaterThanOrEqualTo(0));
      }
      for (final int seconds in kMinSessionSecondPresets) {
        expect(seconds, greaterThanOrEqualTo(0));
      }
    });
  });
}
