import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../database/app_database.dart';
import '../widgets/shared.dart';

/// هوية المتجر وإدارة الوحدات والتنبيهات والنسخ الاحتياطي.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final name = TextEditingController(),
      phone = TextEditingController(),
      address = TextEditingController();
  bool alerts = true;
  String? logoPath;
  List<Map<String, Object?>> units = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    name.text = prefs.getString('store_name') ?? '';
    phone.text = prefs.getString('store_phone') ?? '';
    address.text = prefs.getString('store_address') ?? '';
    logoPath = prefs.getString('store_logo');
    alerts = prefs.getBool('alerts') ?? true;
    units = await AppDatabase.instance.rows('units', orderBy: 'pieces ASC');
    if (mounted) setState(() {});
  }

  Future<void> _selectLogo() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.image);
    if (picked?.files.single.path == null) return;
    logoPath = picked!.files.single.path;
    if (mounted) setState(() {});
  }

  Future<void> _unit() async {
    final n = TextEditingController(),
        factor = TextEditingController(text: '1');
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text('إضافة وحدة'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(
                    controller: n,
                    decoration: const InputDecoration(labelText: 'اسم الوحدة')),
                TextField(
                    controller: factor,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'عدد الحبات في الوحدة')),
              ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('إلغاء')),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('حفظ'))
              ],
            ));
    final count = double.tryParse(factor.text) ?? 0;
    if (ok == true && n.text.trim().isNotEmpty && count > 0) {
      await AppDatabase.instance
          .insert('units', {'name': n.text.trim(), 'pieces': count});
      units = await AppDatabase.instance.rows('units', orderBy: 'pieces ASC');
      if (mounted) setState(() {});
    }
  }

  Future<void> _saveIdentity() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('store_name', name.text);
    await prefs.setString('store_phone', phone.text);
    await prefs.setString('store_address', address.text);
    if (logoPath != null) await prefs.setString('store_logo', logoPath!);
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تم حفظ بيانات المتجر')));
  }

  Future<void> _backup() async {
    final folder = await getDatabasesPath();
    final source = File(p.join(folder, 'shop_manager_ar.db'));
    final dest =
        await FilePicker.platform.saveFile(fileName: 'shop_manager_backup.db');
    if (dest != null) {
      await source.copy(dest);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم إنشاء النسخة الاحتياطية')));
    }
  }

  Future<void> _restore() async {
    final picked = await FilePicker.platform
        .pickFiles(type: FileType.custom, allowedExtensions: ['db']);
    final path = picked?.files.single.path;
    if (path == null) return;
    if (!mounted) return;
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text('استعادة نسخة احتياطية؟'),
              content: const Text(
                  'سيتم استبدال قاعدة البيانات الحالية بملف النسخة الاحتياطية.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('إلغاء')),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('استعادة'))
              ],
            ));
    if (confirm == true) {
      await AppDatabase.instance.restoreFrom(path);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('تمت الاستعادة؛ أعد فتح الشاشة لتحديث البيانات')));
    }
  }

  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(16), children: [
        const Text('إعدادات المتجر',
            style: TextStyle(
                fontSize: 20, fontWeight: FontWeight.bold, color: ink)),
        const SizedBox(height: 12),
        TextField(
            controller: name,
            decoration: const InputDecoration(
                labelText: 'الاسم التجاري', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        TextField(
            controller: phone,
            decoration: const InputDecoration(
                labelText: 'رقم الهاتف', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        TextField(
            controller: address,
            decoration: const InputDecoration(
                labelText: 'العنوان', border: OutlineInputBorder())),
        OutlinedButton.icon(
            onPressed: _selectLogo,
            icon: const Icon(Icons.image_outlined),
            label: Text(logoPath == null ? 'اختيار شعار' : 'تغيير الشعار')),
        FilledButton(
            onPressed: _saveIdentity, child: const Text('حفظ الهوية التجارية')),
        const Divider(height: 32),
        Row(children: [
          const Expanded(
              child: Text('الوحدات المرنة',
                  style: TextStyle(fontWeight: FontWeight.bold))),
          IconButton(
              onPressed: _unit,
              icon: const Icon(Icons.add_circle, color: emerald))
        ]),
        ...units.map((u) => ListTile(
            title: Text('${u['name']}'), trailing: Text('${u['pieces']} حبة'))),
        const Divider(height: 32),
        SwitchListTile(
            value: alerts,
            title: const Text('تفعيل التنبيهات'),
            onChanged: (v) async {
              setState(() => alerts = v);
              (await SharedPreferences.getInstance()).setBool('alerts', v);
            }),
        OutlinedButton.icon(
            onPressed: _backup,
            icon: const Icon(Icons.backup),
            label: const Text('تصدير نسخة قاعدة البيانات')),
        OutlinedButton.icon(
            onPressed: _restore,
            icon: const Icon(Icons.restore),
            label: const Text('استعادة نسخة قاعدة البيانات')),
      ]);
}
