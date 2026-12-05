import 'package:flutter/material.dart';
import '../widgets/shared.dart';

/// تسجيل الديون الشخصية والسلف؛ الاتجاه: لي أو عليّ.
class PersonalDebtsScreen extends StatelessWidget {
  const PersonalDebtsScreen({super.key});
  static const spec = EntitySpec(
      'personal_debts',
      'الديون الشخصية',
      [
        EntityField('name', 'الاسم', required: true),
        EntityField('direction', 'الاتجاه: لي / عليّ'),
        EntityField('phone', 'رقم الهاتف', type: TextInputType.phone),
        EntityField('amount', 'المبلغ', type: TextInputType.number),
        EntityField('paid', 'المدفوع', type: TextInputType.number),
        EntityField('date', 'التاريخ'),
        EntityField('due_date', 'تاريخ الاستحقاق')
      ],
      subtitleKey: 'amount');
  @override
  Widget build(BuildContext context) => const EntityList(spec: spec);
}
