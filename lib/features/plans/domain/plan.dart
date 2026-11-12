/// A study plan (functional spec §7.1).
///
/// Immutable. All timestamps are UTC epoch milliseconds per spec A3.
final class Plan {
  const Plan({
    required this.id,
    required this.name,
    required this.color,
    required this.icon,
    required this.isArchived,
    required this.isDefault,
    required this.createdAt,
    required this.updatedAt,
  });

  /// UUID v4.
  final String id;

  /// Display name; 1–40 code points after normalisation.
  final String name;

  /// ARGB colour integer (no Flutter Color import in domain).
  final int color;

  /// Icon key string.
  final String icon;

  final bool isArchived;
  final bool isDefault;

  /// UTC epoch ms.
  final int createdAt;

  /// UTC epoch ms.
  final int updatedAt;

  Plan copyWith({
    String? id,
    String? name,
    int? color,
    String? icon,
    bool? isArchived,
    bool? isDefault,
    int? createdAt,
    int? updatedAt,
  }) {
    return Plan(
      id: id ?? this.id,
      name: name ?? this.name,
      color: color ?? this.color,
      icon: icon ?? this.icon,
      isArchived: isArchived ?? this.isArchived,
      isDefault: isDefault ?? this.isDefault,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! Plan) return false;
    if (identical(this, other)) return true;
    if (id != other.id ||
        name != other.name ||
        color != other.color ||
        icon != other.icon ||
        isArchived != other.isArchived ||
        isDefault != other.isDefault ||
        createdAt != other.createdAt ||
        updatedAt != other.updatedAt) {
      return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    color,
    icon,
    isArchived,
    isDefault,
    createdAt,
    updatedAt,
  );

  @override
  String toString() =>
      'Plan($id, name=$name, isArchived=$isArchived, isDefault=$isDefault)';
}
