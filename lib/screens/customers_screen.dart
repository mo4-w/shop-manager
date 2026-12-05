import 'package:flutter/material.dart';
import '../widgets/shared.dart';

/// تعريف العملاء وبيانات التواصل.
class CustomersScreen extends StatelessWidget {
  const CustomersScreen({super.key});
  static const spec = EntitySpec(
      'customers',
      'العملاء',
      [
        EntityField('name', 'اسم العميل', required: true),
        EntityField('phone', 'رقم الهاتف', type: TextInputType.phone),
        EntityField('address', 'العنوان')
      ],
      subtitleKey: 'phone');
  @override
  Widget build(BuildContext context) => const EntityList(spec: spec);
}
