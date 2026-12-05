import 'package:flutter/material.dart';
import '../widgets/shared.dart';

/// تعريف التجار والموردين.
class SuppliersScreen extends StatelessWidget {
  const SuppliersScreen({super.key});
  static const spec = EntitySpec(
      'suppliers',
      'التجار والموردون',
      [
        EntityField('name', 'اسم التاجر', required: true),
        EntityField('phone', 'رقم الهاتف', type: TextInputType.phone),
        EntityField('address', 'العنوان')
      ],
      subtitleKey: 'phone');
  @override
  Widget build(BuildContext context) => const EntityList(spec: spec);
}
