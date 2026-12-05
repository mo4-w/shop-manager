/// بيانات العميل المخزنة محلياً.
class Customer {
  final int? id;
  final String name;
  final String? phone, address;
  const Customer({this.id, required this.name, this.phone, this.address});
  factory Customer.fromMap(Map<String, Object?> m) => Customer(
      id: m['id'] as int?,
      name: '${m['name'] ?? ''}',
      phone: m['phone'] as String?,
      address: m['address'] as String?);
  Map<String, Object?> toMap() =>
      {'name': name, 'phone': phone, 'address': address};
}
