/// مصروف تشغيلي بتاريخ تسجيله.
class Expense {
  final int? id;
  final String reason;
  final double amount;
  final DateTime date;
  const Expense(
      {this.id,
      required this.reason,
      required this.amount,
      required this.date});
  factory Expense.fromMap(Map<String, Object?> m) => Expense(
      id: m['id'] as int?,
      reason: '${m['reason'] ?? ''}',
      amount: (m['amount'] as num? ?? 0).toDouble(),
      date: DateTime.tryParse('${m['date']}') ?? DateTime.now());
}
