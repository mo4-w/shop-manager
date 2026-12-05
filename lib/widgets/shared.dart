import 'package:flutter/material.dart';
import '../database/app_database.dart';

const Color ink = Color(0xFF12304A);
const Color canvas = Color(0xFFF5F7FA);
const Color emerald = Color(0xFF16876A);

class EntityField {
  final String keyName, label;
  final TextInputType type;
  final bool required;
  const EntityField(this.keyName, this.label,
      {this.type = TextInputType.text, this.required = false});
}

class EntitySpec {
  final String table, title;
  final List<EntityField> fields;
  final String subtitleKey;
  const EntitySpec(this.table, this.title, this.fields,
      {this.subtitleKey = ''});
}

/// Common compact CRUD surface used by the definition, finance and stock screens.
class EntityList extends StatefulWidget {
  final EntitySpec spec;
  const EntityList({super.key, required this.spec});
  @override
  State<EntityList> createState() => _EntityListState();
}

class _EntityListState extends State<EntityList> {
  List<Map<String, Object?>> rows = [];
  bool loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      rows = await AppDatabase.instance.rows(widget.spec.table);
    } catch (_) {
      rows = [];
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _edit([Map<String, Object?>? row]) async {
    final ctrls = <String, TextEditingController>{};
    for (final f in widget.spec.fields) {
      ctrls[f.keyName] =
          TextEditingController(text: '${row?[f.keyName] ?? ''}');
    }
    final form = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text(row == null
                  ? 'إضافة ${widget.spec.title}'
                  : 'تعديل ${widget.spec.title}'),
              content: Form(
                  key: form,
                  child: SingleChildScrollView(
                      child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: widget.spec.fields
                              .map((f) => Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: TextFormField(
                                        controller: ctrls[f.keyName],
                                        keyboardType: f.type,
                                        validator: f.required
                                            ? (v) =>
                                                v == null || v.trim().isEmpty
                                                    ? 'هذا الحقل مطلوب'
                                                    : null
                                            : null,
                                        decoration: InputDecoration(
                                            labelText: f.label,
                                            border: const OutlineInputBorder(),
                                            isDense: true)),
                                  ))
                              .toList()))),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('إلغاء')),
                FilledButton(
                    onPressed: () async {
                      if (!form.currentState!.validate()) return;
                      final values = <String, Object?>{};
                      for (final f in widget.spec.fields) {
                        final t = ctrls[f.keyName]!.text.trim();
                        values[f.keyName] = f.type == TextInputType.number
                            ? (double.tryParse(t) ?? 0)
                            : t;
                      }
                      final db = AppDatabase.instance;
                      if (row == null) {
                        await db.insert(widget.spec.table, values);
                      } else {
                        await db.update(
                            widget.spec.table, row['id'] as int, values);
                      }
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    },
                    child: const Text('حفظ'))
              ],
            ));
    for (final c in ctrls.values) {
      c.dispose();
    }
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(children: [
              Expanded(
                  child: Text('إدارة ${widget.spec.title}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: ink,
                          fontSize: 18))),
              FilledButton.icon(
                  onPressed: () => _edit(),
                  icon: const Icon(Icons.add),
                  label: const Text('إضافة'))
            ])),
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
                            itemBuilder: (ctx, i) {
                              final r = rows[i];
                              final title =
                                  '${r[widget.spec.fields.first.keyName] ?? '—'}';
                              final subtitle = widget.spec.subtitleKey.isEmpty
                                  ? ''
                                  : '${r[widget.spec.subtitleKey] ?? ''}';
                              return Card(
                                  child: ListTile(
                                      title: Text(title,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w600)),
                                      subtitle: subtitle.isEmpty
                                          ? null
                                          : Text(subtitle),
                                      trailing: PopupMenuButton<String>(
                                          onSelected: (v) async {
                                            if (v == 'edit') _edit(r);
                                            if (v == 'delete') {
                                              await AppDatabase.instance.delete(
                                                  widget.spec.table,
                                                  r['id'] as int);
                                              _load();
                                            }
                                          },
                                          itemBuilder: (_) => const [
                                                PopupMenuItem(
                                                    value: 'edit',
                                                    child: Text('تعديل')),
                                                PopupMenuItem(
                                                    value: 'delete',
                                                    child: Text('حذف'))
                                              ])));
                            })))
      ]);
}

class SummaryCard extends StatelessWidget {
  final String title, value;
  final IconData icon;
  final Color color;
  const SummaryCard(
      {super.key,
      required this.title,
      required this.value,
      required this.icon,
      this.color = ink});
  @override
  Widget build(BuildContext context) => Card(
      child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            CircleAvatar(
                backgroundColor: color.withOpacity(.1),
                child: Icon(icon, color: color)),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title,
                      style:
                          const TextStyle(color: Colors.black54, fontSize: 12)),
                  const SizedBox(height: 5),
                  Text(value,
                      style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.bold,
                          fontSize: 18))
                ]))
          ])));
}
