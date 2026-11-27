@Timeout(Duration(seconds: 20))
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:studymates/features/settings/presentation/providers/package_info_provider.dart';

void main() {
  test('reads the overridden PackageInfo', () async {
    final PackageInfo info = PackageInfo(
      appName: 'StudyMates',
      packageName: 'com.example.studymates',
      version: '1.2.3',
      buildNumber: '45',
    );

    final ProviderContainer container = ProviderContainer(
      overrides: [packageInfoProvider.overrideWithValue(AsyncData(info))],
    );
    addTearDown(container.dispose);

    final AsyncValue<PackageInfo> async = container.read(packageInfoProvider);
    expect(async, isA<AsyncData<PackageInfo>>());
    expect(async.requireValue.version, '1.2.3');
    expect(async.requireValue.buildNumber, '45');
    expect(async.requireValue.appName, 'StudyMates');

    final PackageInfo read = await container.read(packageInfoProvider.future);
    expect(read.version, '1.2.3');
    expect(read.buildNumber, '45');
  });

  test('can be overridden with a future that is still loading', () async {
    final PackageInfo info = PackageInfo(
      appName: 'StudyMates',
      packageName: 'com.example.studymates',
      version: '9.9.9',
      buildNumber: '7',
    );

    final ProviderContainer container = ProviderContainer(
      overrides: [packageInfoProvider.overrideWith((ref) async => info)],
    );
    addTearDown(container.dispose);

    expect(container.read(packageInfoProvider).isLoading, isTrue);
    final PackageInfo read = await container.read(packageInfoProvider.future);
    expect(read.version, '9.9.9');
    expect(read.buildNumber, '7');
  });
}
