import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../database/app_database.dart';
import '../services/app_preferences.dart';
import '../services/whatsapp_service.dart';
import '../widgets/shared.dart';

class PersonalDebtsScreen extends StatefulWidget {
  const PersonalDebtsScreen({super.key});

  @override
  State<PersonalDebtsScreen> createState() => _PersonalDebtsScreenState();
}

class _PersonalDebtsScreenState extends State<PersonalDebtsScreen> {
  static const _filters = [
    'الكل',
    'غير مسدد',
    'مسدد بالكامل',
    'متأخر عن الموعد'
  ];
  final _search = TextEditingController();
  final _money = NumberFormat('#,##0.##', 'ar');

  List<Map<String, Object?>> _debts = [];
  String _filter = _filters.first;
  bool _canEditDelete = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  double _number(Object? value) => value is num ? value.toDouble() : 0;
  double _remaining(Map<String, Object?> debt) =>
      (_number(debt['amount']) - _number(debt['paid']))
          .clamp(0, double.infinity);
  String _currency(double value) => '${_money.format(value)} د.ع';

  bool _isOverdue(Map<String, Object?> debt) {
    if (_remaining(debt) <= 0) return false;
    final rawDate = '${debt['due_date'] ?? ''}'.trim();
    if (rawDate.isEmpty) return false;
    final due = DateTime.tryParse(rawDate);
    if (due == null) return false;
    final today = DateTime.now();
    return DateTime(due.year, due.month, due.day)
        .isBefore(DateTime(today.year, today.month, today.day));
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    final values =
        await AppDatabase.instance.rows('personal_debts', orderBy: 'id DESC');
    final permission = await AppPreferences.editDeleteEnabled;
    if (mounted) {
      setState(() {
        _debts = values;
        _canEditDelete = permission;
        _loading = false;
      });
    }
  }

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  List<Map<String, Object?>> get _visibleDebts {
    final query = _search.text.trim().toLowerCase();
    return _debts.where((debt) {
      final name = '${debt['name'] ?? ''}'.toLowerCase();
      final phone = '${debt['phone'] ?? ''}'.toLowerCase();
      if (query.isNotEmpty && !name.contains(query) && !phone.contains(query)) {
        return false;
      }
      final remaining = _remaining(debt);
      switch (_filter) {
        case 'غير مسدد':
          return remaining > 0;
        case 'مسدد بالكامل':
          return remaining <= 0;
        case 'متأخر عن الموعد':
          return _isOverdue(debt);
        default:
          return true;
      }
    }).toList();
  }

  Future<void> _editDebt([Map<String, Object?>? debt]) async {
    if (debt != null && !_canEditDelete) return;
    final name = TextEditingController(text: '${debt?['name'] ?? ''}');
    final phone = TextEditingController(text: '${debt?['phone'] ?? ''}');
    final amount = TextEditingController(text: '${debt?['amount'] ?? ''}');
    final date = TextEditingController(
        text:
            '${debt?['date'] ?? DateTime.now().toIso8601String().substring(0, 10)}');
    final dueDate = TextEditingController(text: '${debt?['due_date'] ?? ''}');
    final formKey = GlobalKey<FormState>();
    var direction = '${debt?['direction'] ?? 'لي'}';

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(debt == null ? 'إضافة دين أو سلفة' : 'تعديل الدين'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'اسم الشخص'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'الاسم مطلوب'
                      : null,
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: direction,
                  decoration: const InputDecoration(labelText: 'الاتجاه'),
                  items: const [
                    DropdownMenuItem(value: 'لي', child: Text('لي — مستحق لي')),
                    DropdownMenuItem(
                        value: 'عليّ', child: Text('عليّ — مستحق عليّ')),
                  ],
                  onChanged: (value) =>
                      setDialogState(() => direction = value ?? direction),
                ),
                TextFormField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'رقم الهاتف'),
                ),
                TextFormField(
                  controller: amount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'إجمالي المبلغ'),
                  validator: (value) {
                    final n = double.tryParse(value ?? '');
                    return n == null || n <= 0 ? 'أدخل مبلغاً صحيحاً' : null;
                  },
                ),
                TextFormField(
                  controller: date,
                  decoration: const InputDecoration(labelText: 'التاريخ'),
                ),
                TextFormField(
                  controller: dueDate,
                  decoration: const InputDecoration(
                      labelText: 'تاريخ الاستحقاق (اختياري: YYYY-MM-DD)'),
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      final values = <String, Object?>{
        'direction': direction,
        'name': name.text.trim(),
        'phone': phone.text.trim(),
        'amount': double.parse(amount.text),
        'date': date.text.trim(),
        'due_date': dueDate.text.trim(),
      };
      try {
        if (debt == null) {
          await AppDatabase.instance
              .insert('personal_debts', {...values, 'paid': 0.0});
        } else {
          await AppDatabase.instance
              .update('personal_debts', debt['id'] as int, values);
        }
        await _load();
      } catch (error) {
        _message('تعذر حفظ الدين: $error');
      }
    }
    name.dispose();
    phone.dispose();
    amount.dispose();
    date.dispose();
    dueDate.dispose();
  }

  Future<void> _deleteDebt(Map<String, Object?> debt) async {
    if (!_canEditDelete) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تأكيد حذف الدين'),
        content:
            Text('سيتم حذف دين ${debt['name']} وسجل دفعاته. هل تريد المتابعة؟'),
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
      await AppDatabase.instance.delete('personal_debts', debt['id'] as int);
      await _load();
    } catch (error) {
      _message('تعذر حذف الدين: $error');
    }
  }

  Future<void> _recordPayment(Map<String, Object?> debt) async {
    final remaining = _remaining(debt);
    if (remaining <= 0) {
      _message('تم سداد هذا الدين بالكامل');
      return;
    }
    final amount = TextEditingController(text: remaining.toStringAsFixed(2));
    final formKey = GlobalKey<FormState>();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('تسجيل دفعة — ${debt['name']}'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
                labelText: 'مبلغ السداد (المتبقي ${_currency(remaining)})'),
            validator: (value) {
              final n = double.tryParse(value ?? '');
              return n == null || n <= 0 || n > remaining
                  ? 'أدخل مبلغاً بين صفر والمتبقي'
                  : null;
            },
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('تسجيل الدفعة'),
          ),
        ],
      ),
    );
    if (accepted == true) {
      try {
        await AppDatabase.instance.recordPersonalDebtPayment(
            debt['id'] as int, double.parse(amount.text));
        await _load();
        _message('تم تسجيل الدفعة');
      } catch (error) {
        _message('تعذر تسجيل الدفعة: $error');
      }
    }
    amount.dispose();
  }

  Future<void> _showPaymentHistory(Map<String, Object?> debt) async {
    final history =
        AppDatabase.instance.personalDebtPayments(debt['id'] as int);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('سجل دفعات ${debt['name']}'),
        content: SizedBox(
          width: 380,
          child: FutureBuilder<List<Map<String, Object?>>>(
            future: history,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SizedBox(
                    height: 80,
                    child: Center(child: CircularProgressIndicator()));
              }
              final payments = snapshot.data ?? [];
              if (payments.isEmpty) {
                return const Text('لا توجد دفعات مسجلة لهذا الدين.');
              }
              return SizedBox(
                height: 280,
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: payments.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final payment = payments[index];
                    return ListTile(
                      leading:
                          const Icon(Icons.payments_outlined, color: emerald),
                      title: Text(_currency(_number(payment['amount']))),
                      subtitle: Text('${payment['date']}'),
                    );
                  },
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إغلاق')),
        ],
      ),
    );
  }

  Future<void> _remind(Map<String, Object?> debt) async {
    final name = '${debt['name'] ?? ''}';
    final total = _number(debt['amount']);
    final paid = _number(debt['paid']);
    final remaining = _remaining(debt);
    final text = 'السلام عليكم $name، هذا تذكير ودي بخصوص الدين المسجل.\n'
        'إجمالي الدين: ${_currency(total)}\n'
        'المدفوع: ${_currency(paid)}\n'
        'المتبقي: ${_currency(remaining)}';
    final sent = await WhatsAppService.sendText(
        phone: '${debt['phone'] ?? ''}', text: text);
    if (!sent) _message('أضف رقم هاتف صالحاً لفتح تذكير واتساب');
  }

  Widget _summary(String title, double value, IconData icon, Color color) =>
      Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Column(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(height: 5),
                Text(title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style:
                        const TextStyle(fontSize: 11, color: Colors.black54)),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(_currency(value),
                      style: TextStyle(
                          color: color,
                          fontSize: 13,
                          fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final toMe = _debts
        .where((debt) => debt['direction'] == 'لي')
        .fold<double>(0, (sum, debt) => sum + _remaining(debt));
    final owedByMe = _debts
        .where((debt) => debt['direction'] == 'عليّ')
        .fold<double>(0, (sum, debt) => sum + _remaining(debt));
    final visible = _visibleDebts;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Column(
            children: [
              Row(
                children: [
                  _summary(
                      'المبالغ التي لي', toMe, Icons.call_received, emerald),
                  _summary('المبالغ التي عليّ', owedByMe, Icons.call_made,
                      Colors.redAccent),
                  _summary('الصافي', toMe - owedByMe,
                      Icons.account_balance_wallet_outlined, ink),
                ],
              ),
              TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'بحث بالاسم أو رقم الهاتف',
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _search.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close)),
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 2,
                children: _filters
                    .map((filter) => ChoiceChip(
                          label: Text(filter),
                          selected: _filter == filter,
                          onSelected: (_) => setState(() => _filter = filter),
                        ))
                    .toList(),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.icon(
                  onPressed: () => _editDebt(),
                  icon: const Icon(Icons.add),
                  label: const Text('إضافة دين / سلفة'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : visible.isEmpty
                  ? const Center(child: Text('لا توجد ديون مطابقة للبحث'))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                        itemCount: visible.length,
                        itemBuilder: (context, index) {
                          final debt = visible[index];
                          final remaining = _remaining(debt);
                          final amount = _number(debt['amount']);
                          final paid = _number(debt['paid']);
                          final isOverdue = _isOverdue(debt);
                          final isOwedToMe = debt['direction'] == 'لي';
                          final progress = amount <= 0
                              ? 0.0
                              : (paid / amount).clamp(0.0, 1.0);
                          return Card(
                            margin: const EdgeInsets.only(bottom: 9),
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        backgroundColor: isOwedToMe
                                            ? emerald.withValues(alpha: .1)
                                            : Colors.redAccent
                                                .withValues(alpha: .1),
                                        child: Icon(
                                          isOwedToMe
                                              ? Icons.call_received
                                              : Icons.call_made,
                                          color: isOwedToMe
                                              ? emerald
                                              : Colors.redAccent,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text('${debt['name']}',
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 16)),
                                            Text(
                                                '${isOwedToMe ? 'مستحق لي' : 'مستحق عليّ'} • ${debt['phone'] ?? ''}',
                                                style: const TextStyle(
                                                    color: Colors.black54,
                                                    fontSize: 12)),
                                          ],
                                        ),
                                      ),
                                      if (isOverdue)
                                        const Chip(
                                          visualDensity: VisualDensity.compact,
                                          label: Text('متأخر',
                                              style: TextStyle(fontSize: 11)),
                                          backgroundColor: Color(0xFFFFE5E2),
                                        ),
                                      if (_canEditDelete)
                                        PopupMenuButton<String>(
                                          onSelected: (value) {
                                            if (value == 'edit') {
                                              _editDebt(debt);
                                            }
                                            if (value == 'delete') {
                                              _deleteDebt(debt);
                                            }
                                          },
                                          itemBuilder: (_) => const [
                                            PopupMenuItem(
                                                value: 'edit',
                                                child: Text('تعديل')),
                                            PopupMenuItem(
                                                value: 'delete',
                                                child: Text('حذف')),
                                          ],
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  LinearProgressIndicator(
                                    value: progress,
                                    minHeight: 7,
                                    borderRadius: BorderRadius.circular(6),
                                    color: remaining <= 0 ? emerald : ink,
                                    backgroundColor: canvas,
                                  ),
                                  const SizedBox(height: 7),
                                  Text(
                                      'الإجمالي ${_currency(amount)}  •  المدفوع ${_currency(paid)}  •  المتبقي ${_currency(remaining)}'),
                                  if ('${debt['due_date'] ?? ''}'.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                          'الاستحقاق: ${debt['due_date']}',
                                          style: TextStyle(
                                              color: isOverdue
                                                  ? Colors.redAccent
                                                  : Colors.black54,
                                              fontSize: 12)),
                                    ),
                                  const SizedBox(height: 5),
                                  Wrap(
                                    spacing: 4,
                                    children: [
                                      if (remaining > 0)
                                        TextButton.icon(
                                          onPressed: () => _recordPayment(debt),
                                          icon: const Icon(
                                              Icons.payments_outlined),
                                          label: const Text('إضافة دفعة'),
                                        ),
                                      TextButton.icon(
                                        onPressed: () =>
                                            _showPaymentHistory(debt),
                                        icon: const Icon(Icons.history),
                                        label: const Text('سجل الدفعات'),
                                      ),
                                      IconButton(
                                        tooltip: 'تذكير عبر واتساب',
                                        onPressed: () => _remind(debt),
                                        icon: const Icon(Icons.chat_outlined,
                                            color: emerald),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}
