import '../core/catalog.dart';
import '../core/design.dart';

/// One saved design of the user's, with the name they know it by.
class Project {
  const Project({
    required this.id,
    required this.name,
    required this.design,
    required this.updatedAt,
    this.unit,
  });

  /// Throws a [FormatException] on anything it cannot read.
  factory Project.fromJson(Map<String, dynamic> j, Catalog catalog) {
    if (j['schema'] != schema) throw FormatException('Unknown project: ${j['schema']}');
    try {
      return Project(
        id: j['id'] as String,
        name: j['name'] as String,
        unit: j['unit'] as int?,
        design: Design.fromJson(j['design'] as Map<String, dynamic>, catalog),
        updatedAt: DateTime.parse(j['updated'] as String),
      );
    } on TypeError catch (e) {
      throw FormatException('Damaged project: $e');
    }
  }

  static const String schema = 'oda-w-sala-project/1';

  final String id, name;

  /// The number of the user's flat, which decided the design's orientation.
  final int? unit;
  final Design design;
  final DateTime updatedAt;

  /// [unit] can be set but not cleared this way; make a new [Project] for that.
  Project copyWith({String? id, String? name, int? unit, Design? design, DateTime? updatedAt}) => Project(
    id: id ?? this.id,
    name: name ?? this.name,
    unit: unit ?? this.unit,
    design: design ?? this.design,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toJson() => {
    'schema': schema,
    'id': id,
    'name': name,
    if (unit != null) 'unit': unit,
    'updated': updatedAt.toUtc().toIso8601String(),
    'design': design.toJson(),
  };
}
