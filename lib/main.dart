import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'database/app_database.dart';
import 'screens/home_screen.dart';
import 'screens/items_screen.dart';
import 'screens/customers_screen.dart';
import 'screens/suppliers_screen.dart';
import 'screens/new_purchase_screen.dart';
import 'screens/purchase_invoices_screen.dart';
import 'screens/supplier_debts_screen.dart';
import 'screens/new_sale_screen.dart';
import 'screens/sale_invoices_screen.dart';
import 'screens/customer_debts_screen.dart';
import 'screens/inventory_screen.dart';
import 'screens/savings_inventory_screen.dart';
import 'screens/stocktaking_screen.dart';
import 'screens/expenses_screen.dart';
import 'screens/profits_screen.dart';
import 'screens/personal_debts_screen.dart';
import 'screens/settings_screen.dart';
import 'widgets/app_lock_gate.dart';
import 'widgets/shared.dart';
import 'widgets/store_identity.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppDatabase.instance.db;
  await StoreIdentityService.refresh();
  runApp(const ShopManagerApp());
}

class ShopManagerApp extends StatelessWidget {
  const ShopManagerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'إدارة المتجر',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: canvas,
          colorScheme: ColorScheme.fromSeed(
              seedColor: ink,
              primary: ink,
              secondary: emerald,
              surface: Colors.white),
          appBarTheme: const AppBarTheme(
              backgroundColor: Colors.white,
              foregroundColor: ink,
              centerTitle: false),
          cardTheme: CardThemeData(
              color: Colors.white,
              elevation: 1.2,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16))),
          inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: Colors.white,
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
        ),
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: AppLockGate(child: AppShell()),
        ),
      );
}

class _Destination {
  final String title;
  final IconData icon;
  final Widget Function() page;
  const _Destination(this.title, this.icon, this.page);
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  _Destination selected =
      const _Destination('الرئيسية', Icons.dashboard_outlined, HomeScreen.new);

  final definitions = [
    _Destination('تعريف الأصناف', Icons.category_outlined, ItemsScreen.new),
    _Destination('تعريف العملاء', Icons.people_outline, CustomersScreen.new),
    _Destination(
        'تعريف التجار والموردين', Icons.store_outlined, SuppliersScreen.new),
  ];
  final purchases = [
    _Destination(
        'فاتورة شراء جديدة', Icons.add_shopping_cart, NewPurchaseScreen.new),
    _Destination(
        'فواتير المشتريات', Icons.receipt_long, PurchaseInvoicesScreen.new),
    _Destination(
        'آجل التجار', Icons.account_balance_outlined, SupplierDebtsScreen.new),
  ];
  final sales = [
    _Destination('فاتورة بيع جديدة', Icons.point_of_sale, NewSaleScreen.new),
    _Destination('فواتير المبيعات', Icons.receipt, SaleInvoicesScreen.new),
    _Destination(
        'آجل العملاء', Icons.request_quote_outlined, CustomerDebtsScreen.new),
  ];
  final inventory = [
    _Destination(
        'المخزون الرئيسي', Icons.inventory_2_outlined, InventoryScreen.new),
    _Destination('الادخار', Icons.savings_outlined, SavingsInventoryScreen.new),
    _Destination(
        'الجرد الفعلي', Icons.fact_check_outlined, StocktakingScreen.new),
  ];
  final finance = [
    _Destination('المصروفات', Icons.money_off, ExpensesScreen.new),
    _Destination('حساب الأرباح', Icons.trending_up, ProfitsScreen.new),
    _Destination(
        'الديون الشخصية والسلف', Icons.compare_arrows, PersonalDebtsScreen.new),
  ];

  void _go(_Destination destination) {
    setState(() => selected = destination);
    Navigator.pop(context);
  }

  Widget _link(_Destination destination) => ListTile(
        leading: Icon(destination.icon, size: 20),
        title: Text(destination.title),
        selected: selected.title == destination.title,
        onTap: () => _go(destination),
        dense: true,
      );

  Widget _group(String title, IconData icon, List<_Destination> destinations) =>
      ExpansionTile(
        leading: Icon(icon),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        children: destinations.map(_link).toList(),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(selected.title,
              style: const TextStyle(fontWeight: FontWeight.bold)),
          // AppBar supplies exactly one implicit drawer button. In RTL it is
          // placed on the right-hand side; do not add a duplicate in actions.
        ),
        drawer: Drawer(
          child: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                        color: ink,
                        child: const StoreIdentityHeader(
                            dark: true, compact: true),
                      ),
                      _link(const _Destination('الرئيسية',
                          Icons.dashboard_outlined, HomeScreen.new)),
                      _group('التعريفات', Icons.settings_suggest_outlined,
                          definitions),
                      _group(
                          'المشتريات', Icons.shopping_bag_outlined, purchases),
                      _group('المبيعات', Icons.point_of_sale, sales),
                      _group('المخزون والجرد', Icons.inventory_2_outlined,
                          inventory),
                      _group('المالية والديون',
                          Icons.account_balance_wallet_outlined, finance),
                      _link(const _Destination('الإعدادات',
                          Icons.settings_outlined, SettingsScreen.new)),
                    ],
                  ),
                ),
                const Divider(height: 1),
                const DeveloperFooter(),
              ],
            ),
          ),
        ),
        body: SafeArea(child: selected.page()),
      );
}
