/// وحدة مرنة مع عدد الحبات الثابت بداخلها.
class FlexibleUnit {
  final int? id;
  final String name;
  final double pieces;
  const FlexibleUnit({this.id, required this.name, required this.pieces});
  factory FlexibleUnit.fromMap(Map<String, Object?> m) => FlexibleUnit(
      id: m['id'] as int?,
      name: '${m['name'] ?? ''}',
      pieces: (m['pieces'] as num? ?? 1).toDouble());
}
