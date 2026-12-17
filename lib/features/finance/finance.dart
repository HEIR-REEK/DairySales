import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/format.dart';
import '../../core/repository.dart';
import '../../core/widgets.dart';
import '../sales/sales.dart';

const expenseCategories = [
  'feeds',
  'veterinary',
  'medicine',
  'labour',
  'transport',
  'breeding',
  'utilities',
  'maintenance',
  'other'
];

class FinancePage extends StatefulWidget {
  const FinancePage({super.key});
  @override
  State<FinancePage> createState() => _FinancePageState();
}

class _FinancePageState extends State<FinancePage> {
  DateTime _month = DateTime(today().year, today().month);
  late Future<List<Object>> _f = _load();

  @override
  void initState() {
    super.initState();
    Repo.i.financeRevision.addListener(_onFinanceChange);
    Repo.i.salesRevision.addListener(_onFinanceChange);
    Repo.i.customerRevision.addListener(_onFinanceChange);
  }

  @override
  void dispose() {
    Repo.i.financeRevision.removeListener(_onFinanceChange);
    Repo.i.salesRevision.removeListener(_onFinanceChange);
    Repo.i.customerRevision.removeListener(_onFinanceChange);
    super.dispose();
  }

  void _onFinanceChange() {
    if (mounted) _refresh();
  }

  String get _from => isoDate(_month);
  String get _to => isoDate(DateTime(_month.year, _month.month + 1, 0));

  Future<List<Object>> _load() async => [
        await Repo.i.finance(_from, _to),
        await Repo.i.expenseByCategory(_from, _to),
        await Repo.i.expenses(from: _from, to: _to),
        await Repo.i.payments(from: _from, to: _to),
      ];
  void _refresh() => setState(() => _f = _load());
  void _shift(int n) {
    _month = DateTime(_month.year, _month.month + n);
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final isNow = _month.year == today().year && _month.month == today().month;
    return FutureBuilder<List<Object>>(
      future: _f,
      builder: (context, snap) {
        if (!snap.hasData)
          return const Center(child: CircularProgressIndicator());
        final fin = snap.data![0] as Map<String, double>;
        final cats = snap.data![1] as List<Rec>;
        final exps = snap.data![2] as List<Rec>;
        final pays = snap.data![3] as List<Rec>;
        final result = fin['result']!;
        return ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            children: [
              const Text('Finance',
                  style: TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w800, color: C.ink)),
              const SizedBox(height: 10),
              Row(children: [
                IconButton(
                    onPressed: () => _shift(-1),
                    icon: const Icon(Icons.chevron_left_rounded)),
                Expanded(
                    child: Center(
                        child: Text(DateFormat('MMMM yyyy').format(_month),
                            style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: C.ink,
                                fontSize: 15)))),
                IconButton(
                    onPressed: isNow ? null : () => _shift(1),
                    icon: const Icon(Icons.chevron_right_rounded)),
              ]),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                    gradient: C.heroGradient,
                    borderRadius: BorderRadius.circular(22)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('OPERATING RESULT',
                          style: TextStyle(
                              color: Colors.white70,
                              fontSize: 10,
                              letterSpacing: 1.1,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text('${result < 0 ? '-' : ''}${ksh(result.abs())}',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 32,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      const Text('Sales minus recorded expenses',
                          style:
                              TextStyle(color: Colors.white70, fontSize: 11)),
                    ]),
              ),
              const SizedBox(height: 11),
              Row(children: [
                Expanded(
                    child: StatCard(
                        icon: Icons.trending_up_rounded,
                        label: 'Sales value',
                        value: ksh(fin['revenue']!),
                        foot: litres(fin['litresSold']!))),
                const SizedBox(width: 11),
                Expanded(
                    child: StatCard(
                        icon: Icons.account_balance_rounded,
                        label: 'Cash received',
                        value: ksh(fin['cash']!),
                        foot: 'Payments collected',
                        tint: const Color(0xFFE8F1FF),
                        color: C.blue)),
              ]),
              const SizedBox(height: 11),
              Row(children: [
                Expanded(
                    child: StatCard(
                        icon: Icons.shopping_bag_rounded,
                        label: 'Expenses',
                        value: ksh(fin['expenses']!),
                        tint: const Color(0xFFFFF1DE),
                        color: C.amber)),
                const SizedBox(width: 11),
                Expanded(
                    child: StatCard(
                        icon: Icons.hourglass_bottom_rounded,
                        label: 'Owed to you',
                        value: ksh(fin['outstanding']!),
                        foot: 'All time',
                        tint: const Color(0xFFF3EAFE),
                        color: C.purple)),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                    child: FilledButton.icon(
                        onPressed: () async {
                          await _addExpense();
                          _refresh();
                        },
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Expense'))),
                const SizedBox(width: 10),
                Expanded(
                    child: OutlinedButton.icon(
                        onPressed: () async {
                          await showPaymentSheet(context);
                          _refresh();
                        },
                        icon: const Icon(Icons.payments_rounded, size: 18),
                        label: const Text('Payment'))),
              ]),
              if (cats.isNotEmpty) ...[
                const Heading('Where the money went'),
                Panel(
                    child: ShareBars(items: [
                  for (final c in cats)
                    MapEntry(str(c['category']), dbl(c['total']))
                ])),
              ],
              const Heading('Expenses'),
              if (exps.isEmpty)
                const Panel(
                    child: Text('No expenses this month.', style: subStyle)),
              for (final e in exps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Panel(
                    padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                    child: Row(children: [
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(cap(str(e['category'])),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, color: C.ink)),
                            Text(
                                '${prettyDate(str(e['spent_on']))}${str(e['description']).isEmpty ? '' : ' · ${e['description']}'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: subStyle),
                          ])),
                      Text(ksh(dbl(e['amount'])),
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, color: C.red)),
                      IconButton(
                          icon: const Icon(Icons.delete_outline_rounded,
                              size: 19, color: C.muted),
                          onPressed: () async {
                            if (await confirmDialog(context, 'Delete expense?',
                                'This cannot be undone.',
                                ok: 'Delete', danger: true)) {
                              await Repo.i.deleteExpense(str(e['id']));
                              _refresh();
                            }
                          }),
                    ]),
                  ),
                ),
              const Heading('Payments received'),
              if (pays.isEmpty)
                const Panel(
                    child: Text('No payments this month.', style: subStyle)),
              for (final p in pays)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Panel(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    child: Row(children: [
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(str(p['customer_name']),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, color: C.ink)),
                            Text(
                                '${prettyDate(str(p['paid_on']))} · ${methodLabel(str(p['method']))}',
                                style: subStyle),
                          ])),
                      Text(ksh(dbl(p['amount'])),
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, color: C.green)),
                    ]),
                  ),
                ),
            ]);
      },
    );
  }

  Future<void> _addExpense() => showSheet<void>(context, (ctx) {
        var cat = 'feeds';
        var date = today();
        var method = 'cash';
        final amount = TextEditingController(), desc = TextEditingController();
        return StatefulBuilder(
            builder: (ctx, set) => Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Add expense', style: hStyle),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                          value: cat,
                          decoration: dec('Category'),
                          items: [
                            for (final c in expenseCategories)
                              DropdownMenuItem(value: c, child: Text(cap(c)))
                          ],
                          onChanged: (v) => set(() => cat = v!)),
                      const SizedBox(height: 12),
                      TextField(
                          controller: amount,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                          ],
                          decoration: dec('Amount', prefix: 'KSh ')),
                      const SizedBox(height: 12),
                      TextField(
                          controller: desc,
                          decoration: dec('Description (optional)',
                              hint: 'e.g. 10 bags dairy meal')),
                      const SizedBox(height: 12),
                      DateField(
                          label: 'Date',
                          value: date,
                          last: DateTime.now(),
                          onChanged: (d) => set(() => date = d!)),
                      const SizedBox(height: 12),
                      SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: [
                            for (final m in payMethods)
                              ButtonSegment(
                                  value: m, label: Text(methodLabel(m)))
                          ],
                          selected: {method},
                          onSelectionChanged: (s) =>
                              set(() => method = s.first)),
                      const SizedBox(height: 18),
                      FilledButton(
                          onPressed: () async {
                            final n = parseNum(amount.text);
                            if (n == null || n <= 0) {
                              toast(ctx, 'Enter the amount', error: true);
                              return;
                            }
                            await Repo.i.addExpense(
                                category: cat,
                                amount: n,
                                date: isoDate(date),
                                description: desc.text.trim(),
                                method: method);
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                          child: const Text('Save expense')),
                    ]));
      });
}
