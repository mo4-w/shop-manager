/// رأس فاتورة بيع أو شراء.
class Invoice {
  final int? id;
  final String? party;
  final DateTime date;
  final double total, paid;
  final String kind;
  const Invoice(
      {this.id,
      this.party,
      required this.date,
      required this.total,
      required this.paid,
      required this.kind});
  double get remaining => total - paid;
  factory Invoice.fromMap(Map<String, Object?> m) => Invoice(
      id: m['id'] as int?,
      party: m['party'] as String?,
      date: DateTime.tryParse('${m['date']}') ?? DateTime.now(),
      total: (m['total'] as num? ?? 0).toDouble(),
      paid: (m['paid'] as num? ?? 0).toDouble(),
      kind: '${m['kind'] ?? 'نقدي'}');
}
