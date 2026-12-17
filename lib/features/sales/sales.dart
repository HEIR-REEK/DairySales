import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/format.dart';
import '../../core/repository.dart';
import '../../core/widgets.dart';

const customerTypes = [
  'Milk industry',
  'Cooperative',
  'Local shop',
  'Supermarket',
  'Hotel / restaurant',
  'Individual',
  'Milk vendor'
];
const payMethods = ['cash', 'mpesa', 'bank'];

String methodLabel(String m) => m == 'mpesa' ? 'M-Pesa' : cap(m);

// ===================================================================== page
class SalesPage extends StatefulWidget {
  const SalesPage({super.key});
  @override
  State<SalesPage> createState() => _SalesPageState();
}

class _SalesPageState extends State<SalesPage> {
  int _tab = 0;
  int _tick = 0;
  void bump() => setState(() => _tick++);

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Sales',
                style: TextStyle(
                    fontSize: 24, fontWeight: FontWeight.w800, color: C.ink)),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 0, label: Text('Daily')),
                  ButtonSegment(value: 1, label: Text('Customers')),
                  ButtonSegment(value: 2, label: Text('History')),
                ],
                selected: {_tab},
                onSelectionChanged: (s) => setState(() => _tab = s.first),
              ),
            ),
          ]),
        ),
        Expanded(
          child: switch (_tab) {
            0 => _DailyTab(key: ValueKey('d$_tick'), onSaved: bump),
            1 => _CustomersTab(key: ValueKey('c$_tick')),
            _ => _HistoryTab(key: ValueKey('h$_tick')),
          },
        ),
      ]);
}

// ============================================================ daily entry
class _DailyTab extends StatefulWidget {
  const _DailyTab({super.key, required this.onSaved});
  final VoidCallback onSaved;
  @override
  State<_DailyTab> createState() => _DailyTabState();
}

class _DailyTabState extends State<_DailyTab> {
  DateTime _date = today();
  bool _loading = true, _saving = false;
  List<Rec> _customers = [];
  Map<String, double> _sold = {};
  double _available = 0;
  final Map<String, TextEditingController> _c = {};
  final Map<String, double?> _price = {};

  @override
  void initState() {
    super.initState();
    Repo.i.cowRevision.addListener(_load);
    Repo.i.milkRevision.addListener(_load);
    Repo.i.customerRevision.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    Repo.i.cowRevision.removeListener(_load);
    Repo.i.milkRevision.removeListener(_load);
    Repo.i.customerRevision.removeListener(_load);
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final d = isoDate(_date);
    final cs = await Repo.i.customers(onlyActive: true);
    _sold = await Repo.i.soldOn(d);
    _available = (await Repo.i.stock())['available']!;
    for (final c in _c.values) {
      c.dispose();
    }
    _c.clear();
    _price.clear();
    for (final c in cs) {
      final id = str(c['id']);
      _price[id] = await Repo.i.priceOn(id, d);
      _c[id] = TextEditingController()..addListener(() => setState(() {}));
    }
    if (!mounted) return;
    setState(() {
      _customers = cs;
      _loading = false;
    });
  }

  double _litres(String id) => parseNum(_c[id]?.text ?? '') ?? 0;
  double get _totalL => _c.keys.fold(0.0, (a, id) => a + _litres(id));
  double get _totalK =>
      _c.keys.fold(0.0, (a, id) => a + _litres(id) * (_price[id] ?? 0));

  Future<void> _save() async {
    final todo = [
      for (final id in _c.keys)
        if (_litres(id) > 0) id
    ];
    if (todo.isEmpty) {
      toast(context, 'Enter litres for at least one customer', error: true);
      return;
    }
    if (_totalL > _available &&
        !await confirmDialog(context, 'More than stock',
            'You are selling ${litres(_totalL)} but only ${litres(_available < 0 ? 0 : _available)} is recorded in stock. Save anyway?',
            ok: 'Save anyway')) {
      return;
    }
    setState(() => _saving = true);
    for (final id in todo) {
      await Repo.i
          .addSale(customerId: id, date: isoDate(_date), litres: _litres(id));
    }
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    toast(context,
        'Saved ${todo.length} sale${todo.length == 1 ? '' : 's'} · ${ksh(_totalK)}');
    widget.onSaved();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return Column(children: [
      Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: DateBar(
              date: _date,
              onChanged: (d) {
                _date = d;
                _load();
              })),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
              gradient: C.heroGradient,
              borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  const Text('Selling now',
                      style: TextStyle(color: Colors.white70, fontSize: 11)),
                  Text('${litres(_totalL)} · ${ksh(_totalK)}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800)),
                ])),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              const Text('In stock',
                  style: TextStyle(color: Colors.white70, fontSize: 11)),
              Text(litres(_available),
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w800)),
            ]),
          ]),
        ),
      ),
      Expanded(
        child: _customers.isEmpty
            ? const EmptyState(
                icon: Icons.storefront_rounded,
                title: 'No customers yet',
                message:
                    'Add a customer with their price in the Customers tab, then enter daily litres here.')
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                itemCount: _customers.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final cust = _customers[i];
                  final id = str(cust['id']);
                  final price = _price[id];
                  final already = _sold[id] ?? 0;
                  return Panel(
                    padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                    child: Row(children: [
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(str(cust['name']),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: C.ink)),
                              Text(
                                  price == null
                                      ? 'No price set'
                                      : '${ksh(price)}/L',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: price == null ? C.red : C.muted,
                                      fontWeight: FontWeight.w700)),
                              if (already > 0)
                                Text('Already sold ${litres(already)}',
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: C.amber,
                                        fontWeight: FontWeight.w700)),
                              if (_litres(id) > 0 && price != null)
                                Text('= ${ksh(_litres(id) * price)}',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: C.green,
                                        fontWeight: FontWeight.w800)),
                            ]),
                      ),
                      SizedBox(
                        width: 104,
                        child: TextField(
                          controller: _c[id],
                          enabled: price != null,
                          textAlign: TextAlign.right,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                          ],
                          decoration: const InputDecoration(
                              suffixText: 'L', isDense: true),
                        ),
                      ),
                    ]),
                  );
                },
              ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
        child: FilledButton.icon(
            onPressed: _saving || _customers.isEmpty ? null : _save,
            icon: const Icon(Icons.check_rounded),
            label: Text(_saving ? 'Saving…' : 'Save sales')),
      ),
    ]);
  }
}

// ============================================================== customers
class _CustomersTab extends StatefulWidget {
  const _CustomersTab({super.key});
  @override
  State<_CustomersTab> createState() => _CustomersTabState();
}

class _CustomersTabState extends State<_CustomersTab> {
  late Future<List<Rec>> _f = Repo.i.customers();
  void _refresh() => setState(() => _f = Repo.i.customers());

  @override
  void initState() {
    super.initState();
    Repo.i.customerRevision.addListener(_refresh);
    Repo.i.salesRevision.addListener(_refresh);
    Repo.i.financeRevision.addListener(_refresh);
  }

  @override
  void dispose() {
    Repo.i.customerRevision.removeListener(_refresh);
    Repo.i.salesRevision.removeListener(_refresh);
    Repo.i.financeRevision.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _open(Widget page) async {
    await Navigator.push(
        context, MaterialPageRoute<void>(builder: (_) => page));
    _refresh();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Rec>>(
        future: _f,
        builder: (context, snap) {
          if (!snap.hasData)
            return const Center(child: CircularProgressIndicator());
          final rows = snap.data!;
          return ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: [
                FilledButton.icon(
                    onPressed: () => _open(const CustomerFormPage()),
                    icon: const Icon(Icons.person_add_alt_1_rounded),
                    label: const Text('Add customer')),
                const SizedBox(height: 12),
                if (rows.isEmpty)
                  const Panel(
                      child: Text(
                          'No customers yet. Add one with their agreed price per litre.',
                          style: subStyle)),
                for (final c in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Panel(
                      onTap: () =>
                          _open(CustomerDetailPage(customerId: str(c['id']))),
                      child: Row(children: [
                        Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                                color: C.mint,
                                borderRadius: BorderRadius.circular(13)),
                            child: const Icon(Icons.storefront_rounded,
                                color: C.green, size: 21)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(str(c['name']),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: C.ink)),
                                Text(
                                    '${c['type']} · ${c['price'] == null ? 'no price' : '${ksh(dbl(c['price']))}/L'}',
                                    style: subStyle),
                              ]),
                        ),
                        Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(ksh(dbl(c['sales']) - dbl(c['paid'])),
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: dbl(c['sales']) - dbl(c['paid']) >
                                              0.005
                                          ? C.red
                                          : C.green)),
                              const Text('owes', style: subStyle),
                            ]),
                      ]),
                    ),
                  ),
              ]);
        },
      );
}

class _HistoryTab extends StatefulWidget {
  const _HistoryTab({super.key});
  @override
  State<_HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<_HistoryTab> {
  late Future<List<Rec>> _f = Repo.i.sales();

  @override
  void initState() {
    super.initState();
    Repo.i.salesRevision.addListener(_refresh);
  }

  @override
  void dispose() {
    Repo.i.salesRevision.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => setState(() => _f = Repo.i.sales());

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Rec>>(
        future: _f,
        builder: (context, snap) {
          if (!snap.hasData)
            return const Center(child: CircularProgressIndicator());
          final rows = snap.data!;
          if (rows.isEmpty)
            return const EmptyState(
                icon: Icons.receipt_long_rounded,
                title: 'No sales yet',
                message: 'Sales you record will be listed here.');
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            itemCount: rows.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) => SaleTile(
                sale: rows[i],
                showCustomer: true,
                onDeleted: () => setState(() => _f = Repo.i.sales())),
          );
        },
      );
}

class SaleTile extends StatelessWidget {
  const SaleTile(
      {super.key,
      required this.sale,
      required this.onDeleted,
      this.showCustomer = false});
  final Rec sale;
  final VoidCallback onDeleted;
  final bool showCustomer;
  @override
  Widget build(BuildContext context) => Panel(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  showCustomer
                      ? str(sale['customer_name'])
                      : prettyDate(str(sale['sold_on'])),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, color: C.ink)),
              Text(
                  '${showCustomer ? '${prettyDate(str(sale['sold_on']))} · ' : ''}${litres(dbl(sale['litres']))} × ${ksh(dbl(sale['price_per_litre']))}',
                  style: subStyle),
            ]),
          ),
          Text(ksh(dbl(sale['total_amount'])),
              style:
                  const TextStyle(fontWeight: FontWeight.w800, color: C.green)),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded,
                size: 19, color: C.muted),
            onPressed: () async {
              if (await confirmDialog(context, 'Delete this sale?',
                  'The litres return to stock and the customer balance is reduced.',
                  ok: 'Delete', danger: true)) {
                await Repo.i.deleteSale(str(sale['id']));
                onDeleted();
              }
            },
          ),
        ]),
      );
}

// ========================================================== customer form
class CustomerFormPage extends StatefulWidget {
  const CustomerFormPage({super.key, this.customer});
  final Rec? customer;
  @override
  State<CustomerFormPage> createState() => _CustomerFormPageState();
}

class _CustomerFormPageState extends State<CustomerFormPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _phone = TextEditingController(),
      _loc = TextEditingController(),
      _terms = TextEditingController(),
      _price = TextEditingController();
  String _type = customerTypes.first;
  bool _active = true;

  @override
  void initState() {
    super.initState();
    final c = widget.customer;
    if (c != null) {
      _name.text = str(c['name']);
      _phone.text = str(c['phone']);
      _loc.text = str(c['location']);
      _terms.text = str(c['payment_terms']);
      _type = customerTypes.contains(c['type'])
          ? str(c['type'])
          : customerTypes.first;
      _active = c['is_active'] == 1;
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final v = <String, Object?>{
      if (widget.customer != null) 'id': widget.customer!['id'],
      'name': _name.text.trim(),
      'type': _type,
      'phone': _phone.text.trim(),
      'location': _loc.text.trim(),
      'payment_terms': _terms.text.trim(),
      'is_active': _active ? 1 : 0,
    };
    await Repo.i.saveCustomer(v,
        price: widget.customer == null ? parseNum(_price.text) : null);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(
                widget.customer == null ? 'Add customer' : 'Edit customer')),
        body: Form(
          key: _form,
          child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: [
                TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: dec('Customer name'),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Enter a name' : null),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                    value: _type,
                    decoration: dec('Customer type'),
                    items: [
                      for (final t in customerTypes)
                        DropdownMenuItem(value: t, child: Text(t))
                    ],
                    onChanged: (v) => setState(() => _type = v!)),
                const SizedBox(height: 14),
                if (widget.customer == null) ...[
                  TextFormField(
                      controller: _price,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: dec('Agreed price per litre', prefix: 'KSh '),
                      validator: (v) {
                        final n = parseNum(v ?? '');
                        return n == null || n <= 0
                            ? 'Enter the price per litre'
                            : null;
                      }),
                  const Padding(
                      padding: EdgeInsets.fromLTRB(4, 6, 4, 0),
                      child: Text(
                          'This price is used for every sale until you change it. Past sales keep their old price.',
                          style: subStyle)),
                  const SizedBox(height: 14),
                ],
                TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: dec('Phone number')),
                const SizedBox(height: 14),
                TextFormField(controller: _loc, decoration: dec('Location')),
                const SizedBox(height: 14),
                TextFormField(
                    controller: _terms,
                    decoration: dec('Payment arrangement',
                        hint: 'e.g. Weekly, monthly, on delivery')),
                if (widget.customer != null)
                  SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Active customer'),
                      value: _active,
                      onChanged: (v) => setState(() => _active = v)),
                const SizedBox(height: 22),
                FilledButton(
                    onPressed: _save, child: const Text('Save customer')),
              ]),
        ),
      );
}

// ======================================================== customer detail
class CustomerDetailPage extends StatefulWidget {
  const CustomerDetailPage({super.key, required this.customerId});
  final String customerId;
  @override
  State<CustomerDetailPage> createState() => _CustomerDetailPageState();
}

class _CustomerDetailPageState extends State<CustomerDetailPage> {
  late Future<List<Object?>> _f = _load();
  Future<List<Object?>> _load() async => [
        await Repo.i.customer(widget.customerId),
        await Repo.i.sales(customerId: widget.customerId),
        await Repo.i.payments(customerId: widget.customerId),
        await Repo.i.priceHistory(widget.customerId),
      ];
  void _refresh() => setState(() => _f = _load());

  @override
  void initState() {
    super.initState();
    Repo.i.customerRevision.addListener(_refresh);
    Repo.i.salesRevision.addListener(_refresh);
    Repo.i.financeRevision.addListener(_refresh);
  }

  @override
  void dispose() {
    Repo.i.customerRevision.removeListener(_refresh);
    Repo.i.salesRevision.removeListener(_refresh);
    Repo.i.financeRevision.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _changePrice(Rec c) async {
    await showSheet<void>(context, (ctx) {
      final price = TextEditingController();
      var from = today();
      return StatefulBuilder(
          builder: (ctx, set) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Change price', style: hStyle),
                    const SizedBox(height: 4),
                    Text(
                        'Current: ${c['price'] == null ? 'none' : '${ksh(dbl(c['price']))}/L'}',
                        style: subStyle),
                    const SizedBox(height: 16),
                    TextField(
                        controller: price,
                        autofocus: true,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: dec('New price per litre', prefix: 'KSh ')),
                    const SizedBox(height: 12),
                    DateField(
                        label: 'Effective from',
                        value: from,
                        onChanged: (d) => set(() => from = d!)),
                    const Padding(
                        padding: EdgeInsets.fromLTRB(4, 6, 4, 0),
                        child: Text(
                            'Sales already recorded keep the price they were made at.',
                            style: subStyle)),
                    const SizedBox(height: 18),
                    FilledButton(
                        onPressed: () async {
                          final n = parseNum(price.text);
                          if (n == null || n <= 0) {
                            toast(ctx, 'Enter a valid price', error: true);
                            return;
                          }
                          try {
                            await Repo.i
                                .setPrice(widget.customerId, n, isoDate(from));
                            if (ctx.mounted) Navigator.pop(ctx);
                          } on ArgumentError catch (e) {
                            toast(ctx, e.message.toString(), error: true);
                          }
                        },
                        child: const Text('Update price')),
                  ]));
    });
    _refresh();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Object?>>(
        future: _f,
        builder: (context, snap) {
          if (!snap.hasData)
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          final c = snap.data![0] as Rec?;
          if (c == null)
            return const Scaffold(
                body: Center(child: Text('Customer not found')));
          final sales = snap.data![1] as List<Rec>;
          final pays = snap.data![2] as List<Rec>;
          final prices = snap.data![3] as List<Rec>;
          final owed = dbl(c['sales']) - dbl(c['paid']);
          return Scaffold(
            appBar: AppBar(title: Text(str(c['name'])), actions: [
              IconButton(
                  icon: const Icon(Icons.edit_rounded),
                  onPressed: () async {
                    await Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                            builder: (_) => CustomerFormPage(customer: c)));
                    _refresh();
                  }),
            ]),
            body: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                        gradient: C.heroGradient,
                        borderRadius: BorderRadius.circular(22)),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('OUTSTANDING BALANCE',
                              style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 10,
                                  letterSpacing: 1.1,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Text(ksh(owed < 0.005 ? 0 : owed),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 14),
                          Row(children: [
                            for (final e in [
                              ['Supplied', litres(dbl(c['litres']))],
                              ['Sales', ksh(dbl(c['sales']))],
                              ['Paid', ksh(dbl(c['paid']))]
                            ])
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text(e[0],
                                        style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 10)),
                                    Text(e[1],
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13)),
                                  ])),
                          ]),
                        ]),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                        child: FilledButton.icon(
                            onPressed: () async {
                              await showPaymentSheet(context,
                                  customerId: widget.customerId);
                              _refresh();
                            },
                            icon: const Icon(Icons.payments_rounded, size: 18),
                            label: const Text('Payment'))),
                    const SizedBox(width: 10),
                    Expanded(
                        child: OutlinedButton.icon(
                            onPressed: () async {
                              await _recordSale(c);
                              _refresh();
                            },
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Sale'))),
                  ]),
                  Heading('Price per litre',
                      trailing: TextButton(
                          onPressed: () => _changePrice(c),
                          child: const Text('Change'))),
                  Panel(
                    child: Column(children: [
                      Row(children: [
                        const Expanded(
                            child: Text('Current price', style: subStyle)),
                        Text(
                            c['price'] == null
                                ? 'Not set'
                                : '${ksh(dbl(c['price']))}/L',
                            style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: C.green)),
                      ]),
                      if (prices.length > 1) const Divider(height: 22),
                      if (prices.length > 1)
                        for (final p in prices)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(children: [
                              Expanded(
                                  child: Text(
                                      '${prettyDate(str(p['effective_from']))} → ${p['effective_to'] == null ? 'now' : prettyDate(str(p['effective_to']))}',
                                      style: subStyle)),
                              Text('${ksh(dbl(p['price_per_litre']))}/L',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.5,
                                      color: C.ink)),
                            ]),
                          ),
                    ]),
                  ),
                  const Heading('Sales'),
                  if (sales.isEmpty)
                    const Panel(child: Text('No sales yet.', style: subStyle)),
                  for (final s in sales)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SaleTile(sale: s, onDeleted: _refresh)),
                  const Heading('Payments'),
                  if (pays.isEmpty)
                    const Panel(
                        child: Text('No payments yet.', style: subStyle)),
                  for (final p in pays)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Panel(
                        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                        child: Row(children: [
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(prettyDate(str(p['paid_on'])),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: C.ink)),
                                Text(
                                    '${methodLabel(str(p['method']))}${str(p['reference']).isEmpty ? '' : ' · ${p['reference']}'}',
                                    style: subStyle),
                              ])),
                          Text(ksh(dbl(p['amount'])),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, color: C.green)),
                          IconButton(
                              icon: const Icon(Icons.delete_outline_rounded,
                                  size: 19, color: C.muted),
                              onPressed: () async {
                                if (await confirmDialog(
                                    context,
                                    'Delete payment?',
                                    'The customer balance will increase.',
                                    ok: 'Delete',
                                    danger: true)) {
                                  await Repo.i.deletePayment(str(p['id']));
                                  _refresh();
                                }
                              }),
                        ]),
                      ),
                    ),
                ]),
          );
        },
      );

  Future<void> _recordSale(Rec c) => showSheet<void>(context, (ctx) {
        final qty = TextEditingController();
        var date = today();
        double? price;
        Future<void> load(void Function(void Function()) set) async {
          final p = await Repo.i.priceOn(widget.customerId, isoDate(date));
          set(() => price = p);
        }

        var started = false;
        return StatefulBuilder(builder: (ctx, set) {
          if (!started) {
            started = true;
            load(set);
          }
          final q = parseNum(qty.text) ?? 0;
          return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Record sale', style: hStyle),
                const SizedBox(height: 16),
                DateField(
                    label: 'Date',
                    value: date,
                    last: DateTime.now(),
                    onChanged: (d) {
                      date = d!;
                      load(set);
                    }),
                const SizedBox(height: 12),
                TextField(
                    controller: qty,
                    autofocus: true,
                    onChanged: (_) => set(() {}),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                    ],
                    decoration: dec('Litres sold', suffix: 'L')),
                const SizedBox(height: 12),
                Panel(
                    color: C.mint,
                    child: Row(children: [
                      Expanded(
                          child: Text(
                              price == null
                                  ? 'No price for this date'
                                  : '${ksh(price!)}/L',
                              style: subStyle)),
                      Text(price == null ? '—' : ksh(q * price!),
                          style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: C.green)),
                    ])),
                const SizedBox(height: 16),
                FilledButton(
                    onPressed: price == null || q <= 0
                        ? null
                        : () async {
                            final stock = (await Repo.i.stock())['available']!;
                            if (q > stock &&
                                ctx.mounted &&
                                !await confirmDialog(ctx, 'More than stock',
                                    'Only ${litres(stock < 0 ? 0 : stock)} is recorded in stock. Save anyway?',
                                    ok: 'Save anyway')) return;
                            await Repo.i.addSale(
                                customerId: widget.customerId,
                                date: isoDate(date),
                                litres: q);
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                    child: const Text('Save sale')),
              ]);
        });
      });
}

// ================================================================ payments
Future<void> showPaymentSheet(BuildContext context,
    {String? customerId}) async {
  final customers = await Repo.i.customers();
  if (!context.mounted) return;
  return showSheet<void>(context, (ctx) {
    String? cust = customerId;
    var date = today();
    var method = 'mpesa';
    final amount = TextEditingController(), ref = TextEditingController();
    return StatefulBuilder(builder: (ctx, set) {
      final owed = cust == null
          ? 0.0
          : () {
              final c = customers.firstWhere((x) => x['id'] == cust);
              return dbl(c['sales']) - dbl(c['paid']);
            }();
      return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Record payment', style: hStyle),
            const SizedBox(height: 16),
            if (customerId == null) ...[
              DropdownButtonFormField<String>(
                  value: cust,
                  decoration: dec('Customer'),
                  items: [
                    for (final c in customers)
                      DropdownMenuItem(
                          value: str(c['id']), child: Text(str(c['name'])))
                  ],
                  onChanged: (v) => set(() => cust = v)),
              const SizedBox(height: 12),
            ],
            if (cust != null)
              Padding(
                  padding: const EdgeInsets.only(bottom: 10, left: 2),
                  child: Text('Outstanding: ${ksh(owed < 0 ? 0 : owed)}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: C.red,
                          fontSize: 13))),
            TextField(
                controller: amount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                ],
                decoration: dec('Amount received', prefix: 'KSh ')),
            const SizedBox(height: 12),
            SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  for (final m in payMethods)
                    ButtonSegment(value: m, label: Text(methodLabel(m)))
                ],
                selected: {method},
                onSelectionChanged: (s) => set(() => method = s.first)),
            const SizedBox(height: 12),
            if (method != 'cash') ...[
              TextField(
                  controller: ref,
                  textCapitalization: TextCapitalization.characters,
                  decoration: dec('Reference (e.g. M-Pesa code)')),
              const SizedBox(height: 12)
            ],
            DateField(
                label: 'Date',
                value: date,
                last: DateTime.now(),
                onChanged: (d) => set(() => date = d!)),
            const SizedBox(height: 18),
            FilledButton(
                onPressed: () async {
                  final n = parseNum(amount.text);
                  if (cust == null) {
                    toast(ctx, 'Choose a customer', error: true);
                    return;
                  }
                  if (n == null || n <= 0) {
                    toast(ctx, 'Enter the amount', error: true);
                    return;
                  }
                  if (n > owed + 0.005 &&
                      !await confirmDialog(ctx, 'More than owed',
                          'This is ${ksh(n - (owed < 0 ? 0 : owed))} more than the customer owes. Record it as an advance payment?',
                          ok: 'Record')) return;
                  await Repo.i.addPayment(
                      customerId: cust!,
                      amount: n,
                      date: isoDate(date),
                      method: method,
                      reference: ref.text.trim());
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Save payment')),
          ]);
    });
  });
}
