import 'package:flutter/material.dart';
import 'invoice_entry_screen.dart';

/// واجهة مستقلة لإنشاء فاتورة مشتريات جديدة.
class NewPurchaseScreen extends StatelessWidget {
  const NewPurchaseScreen({super.key});
  @override
  Widget build(BuildContext context) => const InvoiceEntryScreen(sale: false);
}
