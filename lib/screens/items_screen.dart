import 'package:flutter/material.dart';
import '../widgets/shared.dart';

/// تعريف الأصناف وأسعارها وحد التنبيه.
class ItemsScreen extends StatelessWidget {
  const ItemsScreen({super.key});
  static const spec = EntitySpec(
      'items',
      'الأصناف',
      [
        EntityField('name', 'اسم الصنف', required: true),
        EntityField('buy_price', 'سعر الشراء', type: TextInputType.number),
        EntityField('sell_price', 'سعر البيع', type: TextInputType.number),
        EntityField('min_stock', 'حد التنبيه', type: TextInputType.number),
        EntityField('barcode', 'الباركود')
      ],
      subtitleKey: 'sell_price');
  @override
  Widget build(BuildContext context) => const EntityList(spec: spec);
}
