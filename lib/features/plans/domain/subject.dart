/// A subject inside a [Plan] (functional spec §7.1).
///
/// Immutable. All timestamps are UTC epoch milliseconds per spec A3.
/// [color] is nullable; null means the plan colour should be inherited.
final class Subject {
  const Subject({
    required this.id,
    required this.planId,
    required this.name,
    required this.color,
    required this.isArchived,
    required this.createdAt,
    required this.updatedAt,
  });

  /// UUID v4.
  final String id;

  /// Parent plan id.
  final String planId;

  /// Display name; 1–40 code points after normalisation.
  final String name;

  /// ARGB colour integer, or null to inherit the parent plan colour.
  final int? color;

  final bool isArchived;

  /// UTC epoch ms.
  final int createdAt;

  /// UTC epoch ms.
  final int updatedAt;

  Subject copyWith({
    String? id,
    String? planId,
    String? name,
    Object? color = _unset,
    bool? isArchived,
    int? createdAt,
    int? updatedAt,
  }) {
    return Subject(
      id: id ?? this.id,
      planId: planId ?? this.planId,
      name: name ?? this.name,
      color: identical(color, _unset) ? this.color : color as int?,
      isArchived: isArchived ?? this.isArchived,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static const Object _unset = Object();

  @override
  bool operator ==(Object other) {
    if (other is! Subject) return false;
    if (identical(this, other)) return true;
    if (id != other.id ||
        planId != other.planId ||
        name != other.name ||
        color != other.color ||
        isArchived != other.isArchived ||
        createdAt != other.createdAt ||
        updatedAt != other.updatedAt) {
      return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hash(id, planId, name, color, isArchived, createdAt, updatedAt);

  @override
  String toString() =>
      'Subject($id, planId=$planId, name=$name, color=$color, '
      'isArchived=$isArchived)';
}
