import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'dart:io';

/// Local SQLite store. Quantities are always persisted in the base unit (piece).
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();
  Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    final path = p.join(await getDatabasesPath(), 'shop_manager_ar.db');
    _db = await openDatabase(path, version: 1, onCreate: (d, _) async {
      await d.execute(
          '''CREATE TABLE items(id INTEGER PRIMARY KEY, name TEXT NOT NULL, buy_price REAL NOT NULL DEFAULT 0, sell_price REAL NOT NULL DEFAULT 0, min_stock REAL NOT NULL DEFAULT 0, barcode TEXT, stock REAL NOT NULL DEFAULT 0)''');
      await d.execute(
          '''CREATE TABLE customers(id INTEGER PRIMARY KEY, name TEXT NOT NULL, phone TEXT, address TEXT)''');
      await d.execute(
          '''CREATE TABLE suppliers(id INTEGER PRIMARY KEY, name TEXT NOT NULL, phone TEXT, address TEXT)''');
      await d.execute(
          '''CREATE TABLE units(id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE, pieces REAL NOT NULL)''');
      await d.execute(
          '''CREATE TABLE purchase_invoices(id INTEGER PRIMARY KEY, party TEXT, date TEXT NOT NULL, total REAL NOT NULL, paid REAL NOT NULL, kind TEXT NOT NULL)''');
      await d.execute(
          '''CREATE TABLE purchase_lines(id INTEGER PRIMARY KEY, invoice_id INTEGER NOT NULL, item_id INTEGER NOT NULL, qty REAL NOT NULL, unit_factor REAL NOT NULL, price REAL NOT NULL)''');
      await d.execute(
          '''CREATE TABLE sale_invoices(id INTEGER PRIMARY KEY, party TEXT, date TEXT NOT NULL, total REAL NOT NULL, paid REAL NOT NULL, kind TEXT NOT NULL)''');
      await d.execute(
          '''CREATE TABLE sale_lines(id INTEGER PRIMARY KEY, invoice_id INTEGER NOT NULL, item_id INTEGER NOT NULL, qty REAL NOT NULL, unit_factor REAL NOT NULL, price REAL NOT NULL)''');
      await d.execute(
          '''CREATE TABLE expenses(id INTEGER PRIMARY KEY, reason TEXT NOT NULL, amount REAL NOT NULL, date TEXT NOT NULL)''');
      await d.execute(
          '''CREATE TABLE personal_debts(id INTEGER PRIMARY KEY, direction TEXT NOT NULL, name TEXT NOT NULL, phone TEXT, amount REAL NOT NULL, paid REAL NOT NULL DEFAULT 0, date TEXT NOT NULL, due_date TEXT)''');
      await d.execute(
          '''CREATE TABLE savings(id INTEGER PRIMARY KEY, name TEXT NOT NULL, qty REAL NOT NULL DEFAULT 0, unit_price REAL NOT NULL DEFAULT 0)''');
      await d.execute(
          '''CREATE TABLE payments(id INTEGER PRIMARY KEY, debt_id INTEGER NOT NULL, amount REAL NOT NULL, date TEXT NOT NULL)''');
      await d.insert('units', {'name': 'حبة', 'pieces': 1});
    });
    return _db!;
  }

  Future<List<Map<String, Object?>>> rows(String table,
          {String? where,
          List<Object?>? args,
          String orderBy = 'id DESC'}) async =>
      (await db).query(table, where: where, whereArgs: args, orderBy: orderBy);
  Future<int> insert(String table, Map<String, Object?> values) async =>
      (await db)
          .insert(table, values, conflictAlgorithm: ConflictAlgorithm.replace);
  Future<int> update(String table, int id, Map<String, Object?> values) async =>
      (await db).update(table, values, where: 'id=?', whereArgs: [id]);
  Future<int> delete(String table, int id) async =>
      (await db).delete(table, where: 'id=?', whereArgs: [id]);

  /// Commits invoice header, lines and on-hand movement atomically.
  Future<int> saveInvoice(
      {required bool sale,
      required String? party,
      required String kind,
      required double total,
      required double paid,
      required List<Map<String, Object?>> lines}) async {
    final database = await db;
    return database.transaction((txn) async {
      final table = sale ? 'sale_invoices' : 'purchase_invoices';
      final lineTable = sale ? 'sale_lines' : 'purchase_lines';
      final invoiceId = await txn.insert(table, {
        'party': party,
        'date': DateTime.now().toIso8601String(),
        'total': total,
        'paid': paid,
        'kind': kind
      });
      for (final line in lines) {
        final itemId = line['item_id'] as int;
        final amount = (line['qty'] as num).toDouble() *
            (line['unit_factor'] as num).toDouble();
        if (sale) {
          final stockRows = await txn.query('items',
              columns: ['stock'], where: 'id=?', whereArgs: [itemId]);
          if (stockRows.isEmpty ||
              (stockRows.first['stock'] as num).toDouble() < amount) {
            throw StateError('الرصيد غير كافٍ لهذا الصنف');
          }
        }
        await txn.insert(lineTable, {...line, 'invoice_id': invoiceId});
        await txn.rawUpdate('UPDATE items SET stock=stock+? WHERE id=?',
            [amount * (sale ? -1 : 1), itemId]);
      }
      return invoiceId;
    });
  }

  /// Replace the current database with a user-selected .db backup.
  Future<void> restoreFrom(String sourcePath) async {
    final path = p.join(await getDatabasesPath(), 'shop_manager_ar.db');
    await _db?.close();
    _db = null;
    await File(sourcePath).copy(path);
    await db;
  }

  Future<Map<String, double>> totals() async {
    final d = await db;
    Future<double> scalar(String sql) async =>
        ((await d.rawQuery(sql)).first.values.first as num? ?? 0).toDouble();
    final stockValue =
        await scalar('SELECT COALESCE(SUM(stock*buy_price),0) FROM items');
    final savingValue =
        await scalar('SELECT COALESCE(SUM(qty*unit_price),0) FROM savings');
    final customer =
        await scalar('SELECT COALESCE(SUM(total-paid),0) FROM sale_invoices');
    final supplier = await scalar(
        'SELECT COALESCE(SUM(total-paid),0) FROM purchase_invoices');
    return {
      'stock': stockValue,
      'savings': savingValue,
      'customerDebt': customer,
      'supplierDebt': supplier,
      'capital': stockValue + savingValue + customer - supplier
    };
  }
}
