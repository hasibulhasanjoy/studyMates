import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// The app's package metadata (name, version, build number) for the About
/// row of the Settings screen (T-34).
///
/// Calls `PackageInfo.fromPlatform()`, which caches its result. Tests
/// override this provider with a fixed [PackageInfo]; the About row must
/// render nothing broken while the future is loading or after it fails.
final packageInfoProvider = FutureProvider<PackageInfo>((ref) {
  return PackageInfo.fromPlatform();
});
