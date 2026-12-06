import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Local SQLite store. Quantities are always persisted in the base unit (piece).
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();
  Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    final path = p.join(await getDatabasesPath(), 'shop_manager_ar.db');
    _db = await openDatabase(path, version: 1, onCreate: (database, _) async {
      await database.execute(
          '''CREATE TABLE items(id INTEGER PRIMARY KEY, name TEXT NOT NULL, buy_price REAL NOT NULL DEFAULT 0, sell_price REAL NOT NULL DEFAULT 0, min_stock REAL NOT NULL DEFAULT 0, barcode TEXT, stock REAL NOT NULL DEFAULT 0)''');
      await database.execute(
          '''CREATE TABLE customers(id INTEGER PRIMARY KEY, name TEXT NOT NULL, phone TEXT, address TEXT)''');
      await database.execute(
          '''CREATE TABLE suppliers(id INTEGER PRIMARY KEY, name TEXT NOT NULL, phone TEXT, address TEXT)''');
      await database.execute(
          '''CREATE TABLE units(id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE, pieces REAL NOT NULL)''');
      await database.execute(
          '''CREATE TABLE purchase_invoices(id INTEGER PRIMARY KEY, party TEXT, date TEXT NOT NULL, total REAL NOT NULL, paid REAL NOT NULL, kind TEXT NOT NULL)''');
      await database.execute(
          '''CREATE TABLE purchase_lines(id INTEGER PRIMARY KEY, invoice_id INTEGER NOT NULL, item_id INTEGER NOT NULL, qty REAL NOT NULL, unit_factor REAL NOT NULL, price REAL NOT NULL)''');
      await database.execute(
          '''CREATE TABLE sale_invoices(id INTEGER PRIMARY KEY, party TEXT, date TEXT NOT NULL, total REAL NOT NULL, paid REAL NOT NULL, kind TEXT NOT NULL)''');
      await database.execute(
          '''CREATE TABLE sale_lines(id INTEGER PRIMARY KEY, invoice_id INTEGER NOT NULL, item_id INTEGER NOT NULL, qty REAL NOT NULL, unit_factor REAL NOT NULL, price REAL NOT NULL)''');
      await database.execute(
          '''CREATE TABLE expenses(id INTEGER PRIMARY KEY, reason TEXT NOT NULL, amount REAL NOT NULL, date TEXT NOT NULL)''');
      await database.execute(
          '''CREATE TABLE personal_debts(id INTEGER PRIMARY KEY, direction TEXT NOT NULL, name TEXT NOT NULL, phone TEXT, amount REAL NOT NULL, paid REAL NOT NULL DEFAULT 0, date TEXT NOT NULL, due_date TEXT)''');
      await database.execute(
          '''CREATE TABLE savings(id INTEGER PRIMARY KEY, name TEXT NOT NULL, qty REAL NOT NULL DEFAULT 0, unit_price REAL NOT NULL DEFAULT 0)''');
      await database.execute(
          '''CREATE TABLE payments(id INTEGER PRIMARY KEY, debt_id INTEGER NOT NULL, amount REAL NOT NULL, date TEXT NOT NULL)''');
      await database.insert('units', {'name': 'حبة', 'pieces': 1});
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
          .insert(table, values, conflictAlgorithm: ConflictAlgorithm.abort);

  Future<int> update(String table, int id, Map<String, Object?> values) async =>
      (await db).update(table, values, where: 'id=?', whereArgs: [id]);

  Future<int> delete(String table, int id) async {
    final database = await db;
    if (table == 'units') {
      final unit = await database.query('units',
          columns: ['name'], where: 'id=?', whereArgs: [id], limit: 1);
      if (unit.isNotEmpty && unit.first['name'] == 'حبة') {
        throw StateError('لا يمكن حذف الوحدة الأساسية «حبة»');
      }
    }
    if (table == 'items') {
      final sales = await database.query('sale_lines',
          columns: ['id'], where: 'item_id=?', whereArgs: [id], limit: 1);
      final purchases = await database.query('purchase_lines',
          columns: ['id'], where: 'item_id=?', whereArgs: [id], limit: 1);
      if (sales.isNotEmpty || purchases.isNotEmpty) {
        throw StateError('لا يمكن حذف صنف مرتبط بفواتير سابقة');
      }
    }
    if (table == 'personal_debts') {
      return database.transaction((txn) async {
        await txn.delete('payments', where: 'debt_id=?', whereArgs: [id]);
        return txn.delete('personal_debts', where: 'id=?', whereArgs: [id]);
      });
    }
    return database.delete(table, where: 'id=?', whereArgs: [id]);
  }

  /// Commits invoice header, lines and on-hand movement atomically.
  Future<int> saveInvoice(
      {required bool sale,
      required String? party,
      required String kind,
      required double total,
      required double paid,
      required List<Map<String, Object?>> lines}) async {
    if (lines.isEmpty || total < 0 || paid < 0 || paid > total) {
      throw StateError('تحقق من الفاتورة والمبلغ المدفوع');
    }
    final database = await db;
    return database.transaction((txn) async {
      final table = sale ? 'sale_invoices' : 'purchase_invoices';
      final lineTable = sale ? 'sale_lines' : 'purchase_lines';
      final invoiceId = await txn.insert(table, {
        'party': party,
        'date': DateTime.now().toIso8601String(),
        'total': total,
        'paid': paid,
        'kind': kind,
      });
      for (final line in lines) {
        final itemId = line['item_id'] as int;
        final amount = (line['qty'] as num).toDouble() *
            (line['unit_factor'] as num).toDouble();
        if (amount <= 0) throw StateError('كمية الصنف غير صحيحة');
        if (sale) await _ensureStock(txn, itemId, amount);
        await txn.insert(lineTable, {...line, 'invoice_id': invoiceId});
        await txn.rawUpdate('UPDATE items SET stock=stock+? WHERE id=?',
            [amount * (sale ? -1 : 1), itemId]);
      }
      return invoiceId;
    });
  }

  Future<void> updateInvoice({
    required bool sale,
    required int invoiceId,
    required String? party,
    required String kind,
    required double total,
    required double paid,
    required List<Map<String, Object?>> lines,
  }) async {
    if (lines.isEmpty || total < 0 || paid < 0 || paid > total) {
      throw StateError('تحقق من الفاتورة والمبلغ المدفوع');
    }
    final database = await db;
    await database.transaction((txn) async {
      final headerTable = sale ? 'sale_invoices' : 'purchase_invoices';
      final lineTable = sale ? 'sale_lines' : 'purchase_lines';
      final headers = await txn.query(headerTable,
          where: 'id=?', whereArgs: [invoiceId], limit: 1);
      if (headers.isEmpty) throw StateError('الفاتورة غير موجودة');
      final oldLines = await txn
          .query(lineTable, where: 'invoice_id=?', whereArgs: [invoiceId]);

      // Reverse the original stock movement before validating the replacement.
      for (final oldLine in oldLines) {
        final oldAmount = (oldLine['qty'] as num).toDouble() *
            (oldLine['unit_factor'] as num).toDouble();
        await txn.rawUpdate('UPDATE items SET stock=stock+? WHERE id=?', [
          oldAmount * (sale ? 1 : -1),
          oldLine['item_id'],
        ]);
      }
      await txn
          .delete(lineTable, where: 'invoice_id=?', whereArgs: [invoiceId]);

      final touched = <int>{};
      for (final line in lines) {
        final itemId = line['item_id'] as int;
        final amount = (line['qty'] as num).toDouble() *
            (line['unit_factor'] as num).toDouble();
        if (amount <= 0) throw StateError('كمية الصنف غير صحيحة');
        if (sale) await _ensureStock(txn, itemId, amount);
        await txn.insert(lineTable, {...line, 'invoice_id': invoiceId});
        await txn.rawUpdate('UPDATE items SET stock=stock+? WHERE id=?',
            [amount * (sale ? -1 : 1), itemId]);
        touched.add(itemId);
      }
      if (!sale) {
        for (final itemId in touched) {
          final stockRows = await txn.query('items',
              columns: ['stock'], where: 'id=?', whereArgs: [itemId], limit: 1);
          if (stockRows.isEmpty ||
              (stockRows.first['stock'] as num).toDouble() < -0.000001) {
            throw StateError('تعديل الفاتورة يجعل رصيد الصنف سالباً');
          }
        }
      }
      await txn.update(headerTable,
          {'party': party, 'total': total, 'paid': paid, 'kind': kind},
          where: 'id=?', whereArgs: [invoiceId]);
    });
  }

  Future<void> deleteInvoice({
    required bool sale,
    required int invoiceId,
  }) async {
    final database = await db;
    await database.transaction((txn) async {
      final headerTable = sale ? 'sale_invoices' : 'purchase_invoices';
      final lineTable = sale ? 'sale_lines' : 'purchase_lines';
      final headers = await txn.query(headerTable,
          where: 'id=?', whereArgs: [invoiceId], limit: 1);
      if (headers.isEmpty) return;
      final oldLines = await txn
          .query(lineTable, where: 'invoice_id=?', whereArgs: [invoiceId]);
      for (final line in oldLines) {
        final itemId = line['item_id'] as int;
        final amount = (line['qty'] as num).toDouble() *
            (line['unit_factor'] as num).toDouble();
        if (!sale) {
          final stockRows = await txn.query('items',
              columns: ['stock'], where: 'id=?', whereArgs: [itemId], limit: 1);
          if (stockRows.isEmpty ||
              (stockRows.first['stock'] as num).toDouble() + 0.000001 <
                  amount) {
            throw StateError(
                'لا يمكن حذف فاتورة الشراء لأن بعض بضاعتها صُرفت من المخزون');
          }
        }
        // Sales are restored to stock; purchases are removed from stock.
        await txn.rawUpdate('UPDATE items SET stock=stock+? WHERE id=?', [
          amount * (sale ? 1 : -1),
          itemId,
        ]);
      }
      await txn
          .delete(lineTable, where: 'invoice_id=?', whereArgs: [invoiceId]);
      await txn.delete(headerTable, where: 'id=?', whereArgs: [invoiceId]);
    });
  }

  Future<void> _ensureStock(Transaction txn, int itemId, double amount) async {
    final stockRows = await txn.query('items',
        columns: ['stock'], where: 'id=?', whereArgs: [itemId], limit: 1);
    if (stockRows.isEmpty ||
        (stockRows.first['stock'] as num).toDouble() + 0.000001 < amount) {
      throw StateError('الرصيد غير كافٍ لهذا الصنف');
    }
  }

  Future<List<Map<String, Object?>>> personalDebtPayments(int debtId) async =>
      (await db).query('payments',
          where: 'debt_id=?',
          whereArgs: [debtId],
          orderBy: 'date DESC, id DESC');

  Future<void> recordPersonalDebtPayment(int debtId, double amount) async {
    if (amount <= 0) throw StateError('أدخل مبلغ سداد أكبر من صفر');
    final database = await db;
    await database.transaction((txn) async {
      final debts = await txn.query('personal_debts',
          where: 'id=?', whereArgs: [debtId], limit: 1);
      if (debts.isEmpty) throw StateError('الدين غير موجود');
      final debt = debts.first;
      final total = (debt['amount'] as num).toDouble();
      final paid = (debt['paid'] as num).toDouble();
      if (paid + amount > total + 0.000001) {
        throw StateError('مبلغ السداد أكبر من المتبقي');
      }
      await txn.insert('payments', {
        'debt_id': debtId,
        'amount': amount,
        'date': DateTime.now().toIso8601String(),
      });
      await txn.update('personal_debts', {'paid': paid + amount},
          where: 'id=?', whereArgs: [debtId]);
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
    final database = await db;
    Future<double> scalar(String sql) async =>
        ((await database.rawQuery(sql)).first.values.first as num? ?? 0)
            .toDouble();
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
      'capital': stockValue + savingValue + customer - supplier,
    };
  }
}
