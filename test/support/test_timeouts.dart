/// Shared timeout helpers for tests (ticket T-19, timeout protocol).
library;

import 'dart:async';

/// Default per-await timeout used by [within].
const Duration kTestAwaitTimeout = Duration(seconds: 5);

/// Awaits [future] but fails with a [TimeoutException] after [d].
///
/// Every await in a test that depends on a stream or an event must go
/// through this helper so a missed emission can never hang the suite.
Future<T> within<T>(Future<T> future, {Duration d = kTestAwaitTimeout}) {
  return future.timeout(
    d,
    onTimeout: () => throw TimeoutException('await exceeded $d', d),
  );
}

/// Advances [iterator] until it yields a value matching [matches].
///
/// Throws a [StateError] when the stream ends first, so a missing emission
/// fails the test instead of hanging it.
Future<T> nextWhere<T>(
  StreamIterator<T> iterator,
  bool Function(T value) matches, {
  Duration d = kTestAwaitTimeout,
}) async {
  while (await within(iterator.moveNext(), d: d)) {
    final T value = iterator.current;
    if (matches(value)) return value;
  }
  throw StateError('The stream ended before a matching value was emitted.');
}
