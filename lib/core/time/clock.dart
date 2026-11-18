/// Current UTC epoch milliseconds.
typedef Clock = int Function();

/// System clock returning current UTC epoch milliseconds.
int systemClock() => DateTime.now().toUtc().millisecondsSinceEpoch;
