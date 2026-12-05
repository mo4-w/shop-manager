import 'package:flutter/material.dart';
import 'ledger_screens.dart';

/// سجل فواتير المبيعات المحفوظ محلياً.
class SaleInvoicesScreen extends StatelessWidget {
  const SaleInvoicesScreen({super.key});
  @override
  Widget build(BuildContext context) => const InvoiceHistory(sale: true);
}
