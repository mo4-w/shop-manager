import 'package:flutter/material.dart';
import '../widgets/shared.dart';

/// مخزون الادخار منفصل عن حركة البيع والشراء اليومية.
class SavingsInventoryScreen extends StatelessWidget {
  const SavingsInventoryScreen({super.key});
  static const spec = EntitySpec('savings', 'أصناف الادخار', [
    EntityField('name', 'اسم الصنف', required: true),
    EntityField('qty', 'الكمية', type: TextInputType.number),
    EntityField('unit_price', 'سعر الوحدة', type: TextInputType.number)
  ]);
  @override
  Widget build(BuildContext context) => const EntityList(spec: spec);
}
