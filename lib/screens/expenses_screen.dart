import 'package:flutter/material.dart';
import '../widgets/shared.dart';

/// تسجيل المصروفات التشغيلية.
class ExpensesScreen extends StatelessWidget {
  const ExpensesScreen({super.key});
  static const spec = EntitySpec(
      'expenses',
      'المصروفات',
      [
        EntityField('reason', 'البيان / السبب', required: true),
        EntityField('amount', 'المبلغ', type: TextInputType.number),
        EntityField('date', 'التاريخ (YYYY-MM-DD)')
      ],
      subtitleKey: 'amount');
  @override
  Widget build(BuildContext context) => const EntityList(spec: spec);
}
