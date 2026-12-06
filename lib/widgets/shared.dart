import 'package:flutter/material.dart';

import '../database/app_database.dart';
import '../services/app_preferences.dart';

const Color ink = Color(0xFF12304A);
const Color canvas = Color(0xFFF5F7FA);
const Color emerald = Color(0xFF16876A);

class EntityField {
  final String keyName;
  final String label;
  final TextInputType type;
  final bool required;

  const EntityField(this.keyName, this.label,
      {this.type = TextInputType.text, this.required = false});
}

class EntitySpec {
  final String table;
  final String title;
  final List<EntityField> fields;
  final String subtitleKey;

  const EntitySpec(this.table, this.title, this.fields,
      {this.subtitleKey = ''});
}

/// Common compact CRUD surface used by definition, finance, and stock screens.
class EntityList extends StatefulWidget {
  final EntitySpec spec;
  const EntityList({super.key, required this.spec});

  @override
  State<EntityList> createState() => _EntityListState();
}

class _EntityListState extends State<EntityList> {
  List<Map<String, Object?>> rows = [];
  bool loading = true;
  bool editDeleteEnabled = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => loading = true);
    try {
      final permission = await AppPreferences.editDeleteEnabled;
      final records = await AppDatabase.instance.rows(widget.spec.table);
      if (mounted) {
        setState(() {
          editDeleteEnabled = permission;
          rows = records;
          loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          rows = [];
          loading = false;
        });
        _message('تعذر تحميل البيانات: $error');
      }
    }
  }

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _edit([Map<String, Object?>? row]) async {
    if (row != null && !editDeleteEnabled) return;
    final controllers = <String, TextEditingController>{};
    for (final field in widget.spec.fields) {
      controllers[field.keyName] =
          TextEditingController(text: '${row?[field.keyName] ?? ''}');
    }
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(row == null
            ? 'إضافة ${widget.spec.title}'
            : 'تعديل ${widget.spec.title}'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: widget.spec.fields
                  .map((field) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: TextFormField(
                          controller: controllers[field.keyName],
                          keyboardType: field.type,
                          validator: field.required
                              ? (value) => value == null || value.trim().isEmpty
                                  ? 'هذا الحقل مطلوب'
                                  : null
                              : null,
                          decoration: InputDecoration(
                            labelText: field.label,
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ))
                  .toList(),
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final values = <String, Object?>{};
              for (final field in widget.spec.fields) {
                final value = controllers[field.keyName]!.text.trim();
                values[field.keyName] = field.type == TextInputType.number
                    ? (double.tryParse(value) ?? 0)
                    : value;
              }
              try {
                final database = AppDatabase.instance;
                if (row == null) {
                  await database.insert(widget.spec.table, values);
                } else {
                  await database.update(
                      widget.spec.table, row['id'] as int, values);
                }
                if (dialogContext.mounted) Navigator.pop(dialogContext, true);
              } catch (error) {
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                      SnackBar(content: Text('تعذر الحفظ: $error')));
                }
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    for (final controller in controllers.values) {
      controller.dispose();
    }
    if (saved == true) await _load();
  }

  Future<void> _delete(Map<String, Object?> row) async {
    if (!editDeleteEnabled) return;
    final label = '${row[widget.spec.fields.first.keyName] ?? ''}';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: Text('هل تريد حذف «$label» من ${widget.spec.title}؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('حذف')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await AppDatabase.instance.delete(widget.spec.table, row['id'] as int);
      await _load();
    } catch (error) {
      _message('تعذر الحذف: $error');
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text('إدارة ${widget.spec.title}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: ink,
                          fontSize: 18)),
                ),
                FilledButton.icon(
                    onPressed: () => _edit(),
                    icon: const Icon(Icons.add),
                    label: const Text('إضافة')),
              ],
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : rows.isEmpty
                    ? Center(
                        child: Text(
                            'لا توجد بيانات بعد — أضف ${widget.spec.title}',
                            style: const TextStyle(color: Colors.black54)))
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: rows.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            final title =
                                '${row[widget.spec.fields.first.keyName] ?? '—'}';
                            final subtitle = widget.spec.subtitleKey.isEmpty
                                ? ''
                                : '${row[widget.spec.subtitleKey] ?? ''}';
                            return Card(
                              child: ListTile(
                                title: Text(title,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600)),
                                subtitle:
                                    subtitle.isEmpty ? null : Text(subtitle),
                                trailing: editDeleteEnabled
                                    ? PopupMenuButton<String>(
                                        tooltip: 'إجراءات',
                                        onSelected: (value) {
                                          if (value == 'edit') _edit(row);
                                          if (value == 'delete') _delete(row);
                                        },
                                        itemBuilder: (_) => const [
                                          PopupMenuItem(
                                              value: 'edit',
                                              child: Text('تعديل')),
                                          PopupMenuItem(
                                              value: 'delete',
                                              child: Text('حذف')),
                                        ],
                                      )
                                    : null,
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      );
}

class SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const SummaryCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.color = ink,
  });

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                  backgroundColor: color.withValues(alpha: .1),
                  child: Icon(icon, color: color)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            color: Colors.black54, fontSize: 12)),
                    const SizedBox(height: 5),
                    Text(value,
                        style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.bold,
                            fontSize: 18)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
