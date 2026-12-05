/// بيانات التاجر أو المورد المخزنة محلياً.
class Supplier {
  final int? id;
  final String name;
  final String? phone, address;
  const Supplier({this.id, required this.name, this.phone, this.address});
  factory Supplier.fromMap(Map<String, Object?> m) => Supplier(
      id: m['id'] as int?,
      name: '${m['name'] ?? ''}',
      phone: m['phone'] as String?,
      address: m['address'] as String?);
  Map<String, Object?> toMap() =>
      {'name': name, 'phone': phone, 'address': address};
}
