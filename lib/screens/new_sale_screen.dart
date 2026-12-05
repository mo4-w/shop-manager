import 'package:flutter/material.dart';
import 'invoice_entry_screen.dart';

/// واجهة مستقلة لإنشاء فاتورة مبيعات جديدة.
class NewSaleScreen extends StatelessWidget {
  const NewSaleScreen({super.key});
  @override
  Widget build(BuildContext context) => const InvoiceEntryScreen(sale: true);
}
