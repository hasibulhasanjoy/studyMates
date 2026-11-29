# studymate

A local-first, offline Android study-time tracker. Track sessions as Plan > Subject, keep every session editable, and see your day, week and month at a glance.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Testing

### Configuration

Test timeouts are defined in `dart_test.yaml` at the project root:

- **Individual test timeout** (`timeout: 60s`): Each test gets a 60-second inactivity timeout. If a test does not make progress for 60 seconds, it is considered failed.
- **Suite load timeout** (`suite_load_timeout: 2m`): Each test suite must load within 2 minutes. If loading takes longer, the suite is reported as failed.

### Running Tests

Use the recommended command:

```bash
flutter test --fail-fast --reporter expanded
```

- `--fail-fast` stops executing subsequent tests after the first failure, so you don't wait for the entire suite when one test fails.
- `--reporter expanded` shows test execution progress clearly, making it easier to identify which test is stuck or failing.

On Windows, you can also use the wrapper script `run_tests.ps1`, which applies an external 5-minute overall execution limit:

```powershell
.\run_tests.ps1
```

### Process Timeout Protection

Dart test timeouts only protect tests inside the test runner. The `run_tests.ps1` script adds an external process timeout (5 minutes) that terminates the entire `flutter test` process if it exceeds the limit, guarding against hangs during compilation, startup, or outside the test runner. Test failures are propagated normally — the script exits non-zero on failure or timeout.
