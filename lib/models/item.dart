/// صنف المخزون وأسعاره وحد التنبيه ورصيده بالحبة.
class Item {
  final int? id;
  final String name;
  final double buyPrice, sellPrice, minStock, stock;
  final String? barcode;
  const Item(
      {this.id,
      required this.name,
      this.buyPrice = 0,
      this.sellPrice = 0,
      this.minStock = 0,
      this.stock = 0,
      this.barcode});
  factory Item.fromMap(Map<String, Object?> m) => Item(
      id: m['id'] as int?,
      name: '${m['name'] ?? ''}',
      buyPrice: (m['buy_price'] as num? ?? 0).toDouble(),
      sellPrice: (m['sell_price'] as num? ?? 0).toDouble(),
      minStock: (m['min_stock'] as num? ?? 0).toDouble(),
      stock: (m['stock'] as num? ?? 0).toDouble(),
      barcode: m['barcode'] as String?);
  Map<String, Object?> toMap() => {
        'name': name,
        'buy_price': buyPrice,
        'sell_price': sellPrice,
        'min_stock': minStock,
        'stock': stock,
        'barcode': barcode
      };
}
