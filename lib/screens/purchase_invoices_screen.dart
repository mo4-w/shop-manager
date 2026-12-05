import 'package:flutter/material.dart';
import 'ledger_screens.dart';

/// سجل فواتير المشتريات المحفوظ محلياً.
class PurchaseInvoicesScreen extends StatelessWidget {
  const PurchaseInvoicesScreen({super.key});
  @override
  Widget build(BuildContext context) => const InvoiceHistory(sale: false);
}
