/// بند الفاتورة؛ qty × unitFactor يحول الكمية إلى حبات.
class InvoiceLine {
  final int? id;
  final int itemId;
  final double qty, unitFactor, price;
  const InvoiceLine(
      {this.id,
      required this.itemId,
      required this.qty,
      required this.unitFactor,
      required this.price});
  double get pieces => qty * unitFactor;
  double get total => qty * price;
  Map<String, Object?> toMap() => {
        'item_id': itemId,
        'qty': qty,
        'unit_factor': unitFactor,
        'price': price
      };
}
