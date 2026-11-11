/// Thrown by a [SettingsRepository] setter when the new value fails validation.
///
/// Nothing is written to the database when this is thrown. Reading is never
/// allowed to throw: a malformed stored value falls back to that key's default
/// in [AppSettings.fromRows].
class InvalidSettingException implements Exception {
  const InvalidSettingException(this.key, this.message);

  /// The settings row key that was rejected, e.g. `day_start_minutes`.
  final String key;

  /// Why the value was rejected.
  final String message;

  @override
  bool operator ==(Object other) =>
      other is InvalidSettingException &&
      key == other.key &&
      message == other.message;

  @override
  int get hashCode => Object.hash(key, message);

  @override
  String toString() => 'InvalidSettingException($key): $message';
}
