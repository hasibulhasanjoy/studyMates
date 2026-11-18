/// Deterministic clock for tests.
class FakeClock {
  FakeClock(this.now);

  int now;

  int call() => now;

  void advance(Duration d) {
    now += d.inMilliseconds;
  }
}
