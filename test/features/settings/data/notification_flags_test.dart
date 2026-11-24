import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:drift/native.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/settings/data/notification_flag_reader.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/settings/domain/setting_keys.dart';

AppDatabase _freshDb() {
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  return db;
}

void main() {
  group('notification_permission_asked', () {
    test('default false on fresh db', () async {
      final db = _freshDb();
      await db.doWhenOpened((_) async {});
      expect(await readNotificationPermissionAskedOnce(db), isFalse);
    });

    test('update persists', () async {
      final db = _freshDb();
      await db.doWhenOpened((_) async {});
      final repo = SettingsRepositoryImpl(db);
      await repo.setNotificationPermissionAsked(true);
      expect(await repo.getNotificationPermissionAsked(), isTrue);
      expect(await readNotificationPermissionAskedOnce(db), isTrue);
    });

    test('stream emits on change', () async {
      final db = _freshDb();
      await db.doWhenOpened((_) async {});
      final repo = SettingsRepositoryImpl(db);
      final emissions = <bool>[];
      final sub = repo
          .watchGenericBool(SettingKeys.notificationPermissionAsked)
          .listen(emissions.add);
      await Future<void>.delayed(Duration.zero);
      await repo.setNotificationPermissionAsked(true);
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      expect(emissions, contains(true));
    });

    test(
      'one-shot read works with a second AppDatabase on the same file',
      () async {
        final dir = await Directory.systemTemp.createTemp('notif_flags');
        addTearDown(() => dir.delete(recursive: true));
        final file = File('${dir.path}/studymates.db');
        final db1 = AppDatabase(NativeDatabase(file));
        final db2 = AppDatabase(NativeDatabase(file));
        await db1.doWhenOpened((_) async {});
        await db2.doWhenOpened((_) async {});
        final repo1 = SettingsRepositoryImpl(db1);
        await repo1.setNotificationPermissionAsked(true);
        // Give WAL time to checkpoint so db2 sees it.
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(await readNotificationPermissionAskedOnce(db2), isTrue);
        await db1.close();
        await db2.close();
      },
    );
  });

  group('notification_hint_dismissed', () {
    test('default false on fresh db', () async {
      final db = _freshDb();
      await db.doWhenOpened((_) async {});
      expect(await readNotificationHintDismissedOnce(db), isFalse);
    });

    test('update persists', () async {
      final db = _freshDb();
      await db.doWhenOpened((_) async {});
      final repo = SettingsRepositoryImpl(db);
      await repo.setNotificationHintDismissed(true);
      expect(await repo.getNotificationHintDismissed(), isTrue);
      expect(await readNotificationHintDismissedOnce(db), isTrue);
    });

    test('stream emits on change', () async {
      final db = _freshDb();
      await db.doWhenOpened((_) async {});
      final repo = SettingsRepositoryImpl(db);
      final emissions = <bool>[];
      final sub = repo
          .watchGenericBool(SettingKeys.notificationHintDismissed)
          .listen(emissions.add);
      await Future<void>.delayed(Duration.zero);
      await repo.setNotificationHintDismissed(true);
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      expect(emissions, contains(true));
    });
  });
}
