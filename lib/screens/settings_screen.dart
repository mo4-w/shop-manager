import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';
import '../services/app_preferences.dart';
import '../widgets/shared.dart';
import '../widgets/store_identity.dart';

/// Business identity, permissions, flexible units, and local database backups.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final address = TextEditingController();
  final LocalAuthentication _localAuth = LocalAuthentication();

  bool alerts = true;
  bool editDeleteEnabled = false;
  bool biometricLockEnabled = false;
  bool loading = true;
  String? logoPath;
  List<Map<String, Object?>> units = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    address.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    name.text = prefs.getString('store_name') ?? '';
    phone.text = prefs.getString('store_phone') ?? '';
    address.text = prefs.getString('store_address') ?? '';
    logoPath = prefs.getString('store_logo');
    alerts = prefs.getBool('alerts') ?? true;
    editDeleteEnabled = prefs.getBool(AppPreferences.editDeleteKey) ?? false;
    biometricLockEnabled =
        prefs.getBool(AppPreferences.biometricLockKey) ?? false;
    units = await AppDatabase.instance.rows('units', orderBy: 'pieces ASC');
    if (mounted) setState(() => loading = false);
  }

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _selectLogo() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
      );
      if (picked == null) return;

      final docs = await getApplicationDocumentsDirectory();
      final extension =
          p.extension(picked.path).isEmpty ? '.jpg' : p.extension(picked.path);
      final destination = File(p.join(docs.path,
          'store_logo_${DateTime.now().microsecondsSinceEpoch}$extension'));
      await File(picked.path).copy(destination.path);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('store_logo', destination.path);
      logoPath = destination.path;
      await StoreIdentityService.refresh();
      if (mounted) setState(() {});
    } catch (error) {
      _message('تعذر اختيار الشعار أو حفظه: $error');
    }
  }

  Future<void> _saveIdentity() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('store_name', name.text.trim());
      await prefs.setString('store_phone', phone.text.trim());
      await prefs.setString('store_address', address.text.trim());
      if (logoPath != null) await prefs.setString('store_logo', logoPath!);
      await StoreIdentityService.refresh();
      _message('تم حفظ بيانات المتجر');
    } catch (error) {
      _message('تعذر حفظ بيانات المتجر: $error');
    }
  }

  Future<void> _setEditDelete(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppPreferences.editDeleteKey, value);
    if (mounted) setState(() => editDeleteEnabled = value);
  }

  Future<void> _setBiometricLock(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    if (!value) {
      await prefs.setBool(AppPreferences.biometricLockKey, false);
      if (mounted) setState(() => biometricLockEnabled = false);
      _message('تم إيقاف قفل التطبيق');
      return;
    }

    try {
      if (!await _localAuth.isDeviceSupported()) {
        _message('فعّل بصمة أو قفل شاشة على الجهاز أولاً');
        return;
      }
      final authenticated = await _localAuth.authenticate(
        localizedReason: 'تحقق من هويتك لتفعيل قفل تطبيق إدارة المتجر',
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
      if (!authenticated) {
        _message('لم يتم التحقق؛ لم يتم تفعيل القفل');
        return;
      }
      await prefs.setBool(AppPreferences.biometricLockKey, true);
      if (mounted) setState(() => biometricLockEnabled = true);
      _message('تم تفعيل القفل. سيُطلب التحقق عند فتح التطبيق');
    } catch (error) {
      _message('تعذر تفعيل التحقق على هذا الجهاز: $error');
    }
  }

  Future<void> _unit([Map<String, Object?>? row]) async {
    final isBaseUnit = row?['name'] == 'حبة';
    if (isBaseUnit && row != null) {
      _message('لا يمكن تعديل الوحدة الأساسية «حبة»');
      return;
    }
    final unitName = TextEditingController(text: '${row?['name'] ?? ''}');
    final factor = TextEditingController(text: '${row?['pieces'] ?? 1}');
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(row == null ? 'إضافة وحدة' : 'تعديل وحدة'),
        content: Form(
          key: formKey,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: unitName,
              decoration: const InputDecoration(labelText: 'اسم الوحدة'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'اكتب اسم الوحدة'
                  : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: factor,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration:
                  const InputDecoration(labelText: 'عدد الحبات في الوحدة'),
              validator: (value) {
                final n = double.tryParse(value ?? '');
                return n == null || n <= 0 ? 'أدخل عدداً أكبر من صفر' : null;
              },
            ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (saved == true) {
      try {
        final database = AppDatabase.instance;
        final values = {
          'name': unitName.text.trim(),
          'pieces': double.parse(factor.text),
        };
        if (row == null) {
          await database.insert('units', values);
        } else {
          await database.update('units', row['id'] as int, values);
        }
        units = await database.rows('units', orderBy: 'pieces ASC');
        if (mounted) setState(() {});
      } catch (error) {
        _message('تعذر حفظ الوحدة (قد يكون اسمها مستخدماً): $error');
      }
    }
    unitName.dispose();
    factor.dispose();
  }

  Future<void> _deleteUnit(Map<String, Object?> unit) async {
    if (unit['name'] == 'حبة') {
      _message('لا يمكن حذف الوحدة الأساسية «حبة»');
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد حذف الوحدة'),
        content: Text('هل تريد حذف وحدة «${unit['name']}»؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حذف')),
        ],
      ),
    );
    if (confirm == true) {
      await AppDatabase.instance.delete('units', unit['id'] as int);
      units = await AppDatabase.instance.rows('units', orderBy: 'pieces ASC');
      if (mounted) setState(() {});
    }
  }

  Future<void> _backup() async {
    try {
      final folder = await getDatabasesPath();
      final source = File(p.join(folder, 'shop_manager_ar.db'));
      final destination = await FilePicker.platform
          .saveFile(fileName: 'shop_manager_backup.db');
      if (destination != null) {
        await source.copy(destination);
        _message('تم إنشاء النسخة الاحتياطية');
      }
    } catch (error) {
      _message('تعذر إنشاء النسخة الاحتياطية: $error');
    }
  }

  Future<void> _restore() async {
    try {
      final picked = await FilePicker.platform
          .pickFiles(type: FileType.custom, allowedExtensions: ['db']);
      final source = picked?.files.single.path;
      if (source == null || !mounted) return;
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
                child: const Text('استعادة')),
          ],
        ),
      );
      if (confirm == true) {
        await AppDatabase.instance.restoreFrom(source);
        _message('تمت الاستعادة؛ أعد فتح الشاشة لتحديث البيانات');
      }
    } catch (error) {
      _message('تعذرت استعادة النسخة: $error');
    }
  }

  Widget _logoPreview() {
    final currentPath = logoPath;
    if (currentPath == null || currentPath.isEmpty) {
      return const CircleAvatar(
          radius: 27, child: Icon(Icons.store_mall_directory));
    }
    final file = File(currentPath);
    if (!file.existsSync()) {
      return const CircleAvatar(radius: 27, child: Icon(Icons.broken_image));
    }
    return CircleAvatar(radius: 27, backgroundImage: FileImage(file));
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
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
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
                labelText: 'رقم الهاتف', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        TextField(
            controller: address,
            decoration: const InputDecoration(
                labelText: 'العنوان', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        Row(children: [
          _logoPreview(),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _selectLogo,
              icon: const Icon(Icons.image_outlined),
              label: Text(logoPath == null ? 'اختيار شعار' : 'تغيير الشعار'),
            ),
          ),
        ]),
        FilledButton(
            onPressed: _saveIdentity, child: const Text('حفظ الهوية التجارية')),
        const Divider(height: 32),
        SwitchListTile(
          value: editDeleteEnabled,
          title: const Text('تفعيل صلاحية التعديل والحذف'),
          subtitle:
              const Text('إظهار خيارات التعديل والحذف مع طلب تأكيد قبل الحذف'),
          onChanged: _setEditDelete,
        ),
        SwitchListTile(
          value: biometricLockEnabled,
          title: const Text('قفل التطبيق بالبصمة'),
          subtitle: const Text('يقبل البصمة أو رمز/نمط قفل شاشة الجهاز'),
          onChanged: _setBiometricLock,
        ),
        const Divider(height: 32),
        Row(children: [
          const Expanded(
              child: Text('الوحدات المرنة',
                  style: TextStyle(fontWeight: FontWeight.bold))),
          IconButton(
              tooltip: 'إضافة وحدة',
              onPressed: () => _unit(),
              icon: const Icon(Icons.add_circle, color: emerald)),
        ]),
        ...units.map((unit) {
          final canManage = editDeleteEnabled && unit['name'] != 'حبة';
          return ListTile(
            title: Text('${unit['name']}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${unit['pieces']} حبة'),
                if (canManage)
                  PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'edit') _unit(unit);
                      if (value == 'delete') _deleteUnit(unit);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('تعديل')),
                      PopupMenuItem(value: 'delete', child: Text('حذف')),
                    ],
                  ),
              ],
            ),
          );
        }),
        const Divider(height: 32),
        SwitchListTile(
          value: alerts,
          title: const Text('تفعيل التنبيهات'),
          onChanged: (value) async {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool('alerts', value);
            if (mounted) setState(() => alerts = value);
          },
        ),
        OutlinedButton.icon(
            onPressed: _backup,
            icon: const Icon(Icons.backup),
            label: const Text('تصدير نسخة قاعدة البيانات')),
        OutlinedButton.icon(
            onPressed: _restore,
            icon: const Icon(Icons.restore),
            label: const Text('استعادة نسخة قاعدة البيانات')),
      ],
    );
  }
}
