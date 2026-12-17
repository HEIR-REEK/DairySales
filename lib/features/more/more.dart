import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/backup_service.dart';
import '../../core/format.dart';
import '../../core/repository.dart';
import '../../core/security_service.dart';
import '../../core/widgets.dart';
import '../auth/auth.dart';
import '../cows/cows.dart';

// ================================================================= more menu
class MorePage extends StatelessWidget {
  const MorePage({super.key, required this.onLock});
  final VoidCallback onLock;

  @override
  Widget build(BuildContext context) {
    void go(Widget w) =>
        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => w));
    Widget tile(IconData i, String t, String s, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Panel(
            onTap: onTap,
            child: Row(children: [
              Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                      color: C.mint, borderRadius: BorderRadius.circular(13)),
                  child: Icon(i, color: C.green, size: 21)),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(t,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, color: C.ink)),
                    Text(s, style: subStyle),
                  ])),
              const Icon(Icons.chevron_right_rounded, color: C.muted),
            ]),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            tile(
                Icons.notifications_active_outlined,
                'Alerts',
                'Milk withdrawals and calving dates',
                () => go(const AlertsPage())),
            tile(
                Icons.medical_services_outlined,
                'Health records',
                'Treatments, vaccinations and vet visits',
                () => go(const HealthOverviewPage())),
            tile(
                Icons.inventory_2_outlined,
                'Milk stock',
                'Where the milk goes: home, calves, spoilage',
                () => go(const InventoryPage())),
            tile(
                Icons.picture_as_pdf_outlined,
                'Reports',
                'Monthly PDF report to print or share',
                () => go(const ReportsPage())),
            tile(
                Icons.settings_outlined,
                'Settings & backup',
                'PIN, fingerprint, backups, farm profile',
                () => go(SettingsPage(onLock: onLock))),
            const SizedBox(height: 8),
            OutlinedButton.icon(
                onPressed: () {
                  Navigator.popUntil(context, (r) => r.isFirst);
                  onLock();
                },
                icon: const Icon(Icons.lock_outline_rounded),
                label: const Text('Lock app now')),
          ]),
    );
  }
}

// ==================================================================== alerts
class AlertsPage extends StatefulWidget {
  const AlertsPage({super.key});
  @override
  State<AlertsPage> createState() => _AlertsPageState();
}

class _AlertsPageState extends State<AlertsPage> {
  late Future<List<List<Rec>>> _f = _load();

  Future<List<List<Rec>>> _load() async {
    final t = isoDate(today());
    return [
      await Repo.i.withdrawalAlerts(t),
      await Repo.i.upcomingCalvings(
          t, isoDate(DateTime.now().add(const Duration(days: 45)))),
    ];
  }

  @override
  void initState() {
    super.initState();
    Repo.i.animalRevision.addListener(_refresh);
    Repo.i.cowRevision.addListener(_refresh);
  }

  @override
  void dispose() {
    Repo.i.animalRevision.removeListener(_refresh);
    Repo.i.cowRevision.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => setState(() => _f = _load());

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Alerts')),
        body: FutureBuilder<List<List<Rec>>>(
          future: _f,
          builder: (context, snap) {
            if (!snap.hasData)
              return const Center(child: CircularProgressIndicator());
            final w = snap.data![0];
            final c = snap.data![1];
            if (w.isEmpty && c.isEmpty)
              return const EmptyState(
                  icon: Icons.check_circle_outline_rounded,
                  title: 'All clear',
                  message: 'No milk withdrawals or upcoming calvings.');
            return ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                children: [
                  if (w.isNotEmpty) const Heading('Do not sell this milk'),
                  for (final a in w)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Panel(
                          child: Row(children: [
                        const Icon(Icons.medication_rounded, color: C.red),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text('${a['cow_name']} (${a['cow_code']})',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: C.ink)),
                              Text(
                                  '${str(a['medicine']).isEmpty ? cap(str(a['event_type'])) : a['medicine']} · withheld until ${prettyDate(str(a['withdrawal_until']))}',
                                  style: subStyle),
                            ])),
                      ])),
                    ),
                  if (c.isNotEmpty) const Heading('Expected calvings'),
                  for (final b in c)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Panel(
                          child: Row(children: [
                        const Icon(Icons.child_friendly_rounded,
                            color: C.amber),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(str(b['cow_name']),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: C.ink)),
                              Text(
                                  'Due ${prettyDate(str(b['expected_calving']))}',
                                  style: subStyle),
                            ])),
                      ])),
                    ),
                ]);
          },
        ),
      );
}

class HealthOverviewPage extends StatefulWidget {
  const HealthOverviewPage({super.key});
  @override
  State<HealthOverviewPage> createState() => _HealthOverviewPageState();
}

class _HealthOverviewPageState extends State<HealthOverviewPage> {
  late Future<List<Rec>> _f = Repo.i.recentHealth();

  @override
  void initState() {
    super.initState();
    Repo.i.animalRevision.addListener(_refresh);
    Repo.i.cowRevision.addListener(_refresh);
  }

  @override
  void dispose() {
    Repo.i.animalRevision.removeListener(_refresh);
    Repo.i.cowRevision.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => setState(() => _f = Repo.i.recentHealth());

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Health records')),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: C.green,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add record'),
          onPressed: () async {
            await showHealthSheet(context);
            _refresh();
          },
        ),
        body: FutureBuilder<List<Rec>>(
          future: _f,
          builder: (context, snap) {
            if (!snap.hasData)
              return const Center(child: CircularProgressIndicator());
            if (snap.data!.isEmpty)
              return const EmptyState(
                  icon: Icons.medical_services_outlined,
                  title: 'No health records',
                  message: 'Record vaccinations, treatments and vet visits.');
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 90),
              itemCount: snap.data!.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final h = snap.data![i];
                final w = str(h['withdrawal_until']);
                return Panel(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Row(children: [
                        Expanded(
                            child: Text(
                                '${h['cow_name']} · ${cap(str(h['event_type']))}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: C.ink))),
                        Text(prettyDate(str(h['event_date'])), style: subStyle),
                      ]),
                      if (str(h['medicine']).isNotEmpty)
                        Text('Medicine: ${h['medicine']}', style: subStyle),
                      if (str(h['description']).isNotEmpty)
                        Text(str(h['description']), style: subStyle),
                      if (w.isNotEmpty)
                        Text('Milk withheld until ${prettyDate(w)}',
                            style: const TextStyle(
                                fontSize: 12,
                                color: C.red,
                                fontWeight: FontWeight.w800)),
                    ]));
              },
            );
          },
        ),
      );
}

// ================================================================= inventory
const movementTypes = [
  'home_use',
  'calves',
  'cooperative',
  'spoilage',
  'adjustment'
];

class InventoryPage extends StatefulWidget {
  const InventoryPage({super.key});
  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage> {
  late Future<List<Object>> _f = _load();
  Future<List<Object>> _load() async => [
        await Repo.i.stock(),
        await Repo.i.movements(),
        await Repo.i.movementTotals()
      ];
  void _refresh() => setState(() => _f = _load());

  @override
  void initState() {
    super.initState();
    Repo.i.inventoryRevision.addListener(_refresh);
    Repo.i.milkRevision.addListener(_refresh);
    Repo.i.salesRevision.addListener(_refresh);
  }

  @override
  void dispose() {
    Repo.i.inventoryRevision.removeListener(_refresh);
    Repo.i.milkRevision.removeListener(_refresh);
    Repo.i.salesRevision.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _add() => showSheet<void>(context, (ctx) {
        var type = 'home_use';
        var date = today();
        final qty = TextEditingController(), note = TextEditingController();
        return StatefulBuilder(
            builder: (ctx, set) => Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Milk used or lost', style: hStyle),
                      const SizedBox(height: 4),
                      const Text(
                          'Customer sales are deducted automatically. Use this for everything else.',
                          style: subStyle),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                          value: type,
                          decoration: dec('What happened to it?'),
                          items: [
                            for (final t in movementTypes)
                              DropdownMenuItem(value: t, child: Text(cap(t)))
                          ],
                          onChanged: (v) => set(() => type = v!)),
                      const SizedBox(height: 12),
                      TextField(
                          controller: qty,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                          ],
                          decoration: dec('Litres', suffix: 'L')),
                      const SizedBox(height: 12),
                      DateField(
                          label: 'Date',
                          value: date,
                          last: DateTime.now(),
                          onChanged: (d) => set(() => date = d!)),
                      const SizedBox(height: 12),
                      TextField(
                          controller: note, decoration: dec('Note (optional)')),
                      const SizedBox(height: 18),
                      FilledButton(
                          onPressed: () async {
                            final n = parseNum(qty.text);
                            if (n == null || n <= 0) {
                              toast(ctx, 'Enter the litres', error: true);
                              return;
                            }
                            await Repo.i.addMovement(
                                date: isoDate(date),
                                type: type,
                                litres: n,
                                note: note.text.trim());
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                          child: const Text('Save')),
                    ]));
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Milk stock')),
        floatingActionButton: FloatingActionButton.extended(
            backgroundColor: C.green,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.remove_circle_outline_rounded),
            label: const Text('Use / loss'),
            onPressed: () async {
              await _add();
              _refresh();
            }),
        body: FutureBuilder<List<Object>>(
          future: _f,
          builder: (context, snap) {
            if (!snap.hasData)
              return const Center(child: CircularProgressIndicator());
            final s = snap.data![0] as Map<String, double>;
            final moves = snap.data![1] as List<Rec>;
            final totals = snap.data![2] as List<Rec>;
            return ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 90),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                        gradient: C.heroGradient,
                        borderRadius: BorderRadius.circular(22)),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('AVAILABLE STOCK',
                              style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 10,
                                  letterSpacing: 1.1,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Text(litres(s['available']!),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 10),
                          Text(
                              '${litres(s['produced']!)} produced − ${litres(s['withheld']!)} withheld − ${litres(s['out']!)} used/sold',
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 11)),
                        ]),
                  ),
                  if (s['available']! < -0.05)
                    const Padding(
                        padding: EdgeInsets.only(top: 10),
                        child: Panel(
                            child: Text(
                                'Stock is negative: more milk has been sold or used than was recorded as produced. Check milk records and sales.',
                                style: TextStyle(color: C.red, fontSize: 12)))),
                  if (totals.isNotEmpty) ...[
                    const Heading('Where it went'),
                    Panel(
                        child: ShareBars(format: litres, items: [
                      for (final t in totals) MapEntry(str(t['t']), dbl(t['l']))
                    ])),
                  ],
                  const Heading('Movements'),
                  if (moves.isEmpty)
                    const Panel(
                        child: Text('Nothing recorded yet.', style: subStyle)),
                  for (final m in moves)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Panel(
                        padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
                        child: Row(children: [
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(cap(str(m['movement_type'])),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: C.ink)),
                                Text(
                                    '${prettyDate(str(m['movement_date']))}${str(m['note']).isEmpty ? '' : ' · ${m['note']}'}',
                                    style: subStyle),
                              ])),
                          Text('−${litres(dbl(m['litres']))}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, color: C.amber)),
                          if (m['sale_id'] == null)
                            IconButton(
                                icon: const Icon(Icons.delete_outline_rounded,
                                    size: 19, color: C.muted),
                                onPressed: () async {
                                  if (await confirmDialog(
                                      context,
                                      'Delete entry?',
                                      'The litres return to stock.',
                                      ok: 'Delete',
                                      danger: true)) {
                                    await Repo.i.deleteMovement(str(m['id']));
                                    _refresh();
                                  }
                                })
                          else
                            const SizedBox(width: 12),
                        ]),
                      ),
                    ),
                ]);
          },
        ),
      );
}

// =================================================================== reports
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});
  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  DateTime _month = DateTime(today().year, today().month);
  bool _busy = false;

  Future<void> _make() async {
    setState(() => _busy = true);
    try {
      final from = isoDate(_month),
          to = isoDate(DateTime(_month.year, _month.month + 1, 0));
      final r = Repo.i;
      final farm = await r.meta('farm_name') ?? 'DairyTrack';
      final fin = await r.finance(from, to);
      final byCow = await r.productionByCow(from, to);
      final byCust = await r.salesByCustomer(from, to);
      final cats = await r.expenseByCategory(from, to);
      final label = DateFormat('MMMM yyyy').format(_month);
      final totalMilk = byCow.fold<double>(0, (a, e) => a + dbl(e['litres']));
      final doc = pw.Document();
      pw.Widget h(String t) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 18, bottom: 6),
          child: pw.Text(t,
              style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.green900)));
      pw.Widget table(List<String> head, List<List<String>> rows) => rows
              .isEmpty
          ? pw.Text('No records for this month.',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700))
          : pw.TableHelper.fromTextArray(
              headers: head,
              data: rows,
              headerStyle:
                  pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
              cellStyle: const pw.TextStyle(fontSize: 10),
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColors.green50),
              cellAlignment: pw.Alignment.centerLeft);
      doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (_) => [
          pw.Text(farm,
              style: pw.TextStyle(
                  fontSize: 22,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.green900)),
          pw.Text('Monthly report · $label',
              style:
                  const pw.TextStyle(fontSize: 12, color: PdfColors.grey700)),
          h('Summary'),
          table([
            'Item',
            'Amount'
          ], [
            ['Milk produced', litres(totalMilk)],
            ['Milk sold', litres(fin['litresSold']!)],
            ['Sales value', ksh(fin['revenue']!)],
            ['Cash received', ksh(fin['cash']!)],
            ['Expenses', ksh(fin['expenses']!)],
            ['Operating result', ksh(fin['result']!)],
            ['Owed by customers (all time)', ksh(fin['outstanding']!)],
          ]),
          h('Production by cow'),
          table([
            'Cow',
            'Litres',
            'Days recorded',
            'Avg / day'
          ], [
            for (final c in byCow)
              [
                str(c['name']),
                litres(dbl(c['litres'])),
                str(c['days']),
                litres(dbl(c['litres']) /
                    (dbl(c['days']) == 0 ? 1 : dbl(c['days'])))
              ]
          ]),
          h('Sales by customer'),
          table([
            'Customer',
            'Litres',
            'Value'
          ], [
            for (final c in byCust)
              [str(c['name']), litres(dbl(c['litres'])), ksh(dbl(c['total']))]
          ]),
          h('Expenses by category'),
          table([
            'Category',
            'Amount'
          ], [
            for (final c in cats)
              [cap(str(c['category'])), ksh(dbl(c['total']))]
          ]),
          pw.SizedBox(height: 18),
          pw.Text(
              'The operating result is sales minus recorded expenses. It is not a full accounting profit.',
              style:
                  const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600)),
        ],
      ));
      final bytes = await doc.save();
      await Printing.sharePdf(
          bytes: bytes,
          filename: 'dairytrack_${DateFormat('yyyy_MM').format(_month)}.pdf');
    } catch (e) {
      if (mounted) toast(context, 'Could not create report: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Reports')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          const Text('Monthly report', style: hStyle),
          const SizedBox(height: 4),
          const Text(
              'Production by cow, sales by customer, expenses and the month\'s result, as a PDF you can print or share.',
              style: subStyle),
          const SizedBox(height: 18),
          Row(children: [
            IconButton(
                onPressed: () => setState(
                    () => _month = DateTime(_month.year, _month.month - 1)),
                icon: const Icon(Icons.chevron_left_rounded)),
            Expanded(
                child: Center(
                    child: Text(DateFormat('MMMM yyyy').format(_month),
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: C.ink)))),
            IconButton(
                onPressed: _month.year == today().year &&
                        _month.month == today().month
                    ? null
                    : () => setState(
                        () => _month = DateTime(_month.year, _month.month + 1)),
                icon: const Icon(Icons.chevron_right_rounded)),
          ]),
          const SizedBox(height: 14),
          FilledButton.icon(
              onPressed: _busy ? null : _make,
              icon: const Icon(Icons.picture_as_pdf_rounded),
              label: Text(_busy ? 'Creating…' : 'Create PDF report')),
        ]),
      );
}

// ================================================================== settings
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.onLock});
  final VoidCallback onLock;
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _sec = SecurityService.i;
  bool _bio = false, _bioAvail = false;
  List<File> _backups = [];
  String _farm = '', _owner = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final b = await _sec.biometricsEnabled;
    final a = await _sec.bio.canUseBiometrics;
    final files = await BackupService.list();
    final f = await Repo.i.meta('farm_name') ?? '';
    final o = await Repo.i.meta('owner_name') ?? '';
    if (mounted)
      setState(() {
        _bio = b;
        _bioAvail = a;
        _backups = files;
        _farm = f;
        _owner = o;
      });
  }

  Future<void> _toggleBio(bool on) async {
    if (on && !await _sec.bio.authenticate()) return;
    await _sec.setBiometrics(on);
    _load();
  }

  Future<void> _changePin() async {
    final cur = TextEditingController();
    final currentLength = await _sec.savedPinLength;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Current PIN'),
        content: TextField(
            controller: cur,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: currentLength,
            decoration: const InputDecoration(counterText: '')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () async {
                Navigator.pop(ctx, (await _sec.verify(cur.text)).ok);
              },
              child: const Text('Continue')),
        ],
      ),
    );
    if (!mounted) return;
    if (ok != true) {
      if (ok == false) toast(context, 'Wrong PIN', error: true);
      return;
    }
    await Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (c) => PinScreen.create(
                title: 'New PIN', onDone: () => Navigator.pop(c))));
    if (mounted) toast(context, 'PIN updated');
  }

  Future<void> _editFarm() async {
    final f = TextEditingController(text: _farm),
        o = TextEditingController(text: _owner);
    await showSheet<void>(
        context,
        (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
              const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Farm profile', style: hStyle)),
              const SizedBox(height: 16),
              TextField(controller: f, decoration: dec('Farm name')),
              const SizedBox(height: 12),
              TextField(controller: o, decoration: dec('Owner name')),
              const SizedBox(height: 18),
              FilledButton(
                  onPressed: () async {
                    await Repo.i.setMeta('farm_name', f.text.trim());
                    await Repo.i.setMeta('owner_name', o.text.trim());
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('Save')),
            ]));
    _load();
  }

  Future<void> _backup() async {
    final f = await BackupService.backup();
    await _load();
    if (mounted) toast(context, 'Backup saved: ${p.basename(f.path)}');
  }

  Future<void> _restore(File f) async {
    final ok = await confirmDialog(context, 'Restore this backup?',
        'Current data will be replaced by ${p.basename(f.path)}. A safety copy of today\'s data is made first.',
        ok: 'Restore', danger: true);
    if (!ok) return;
    await BackupService.restore(f);
    if (!mounted) return;
    toast(context, 'Backup restored');
    Navigator.popUntil(context, (r) => r.isFirst);
    widget.onLock();
  }

  Widget _tile(IconData i, String t, String s,
          {Widget? trailing, VoidCallback? onTap}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Panel(
          onTap: onTap,
          child: Row(children: [
            Icon(i, color: C.green),
            const SizedBox(width: 14),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(t,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, color: C.ink)),
                  Text(s, style: subStyle)
                ])),
            if (trailing != null) trailing,
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Settings & backup')),
        body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              const Heading('Security'),
              _tile(Icons.pin_outlined, 'Change PIN',
                  'Your ${SecurityService.pinLength}-digit app PIN',
                  onTap: _changePin,
                  trailing:
                      const Icon(Icons.chevron_right_rounded, color: C.muted)),
              _tile(
                  Icons.fingerprint_rounded,
                  'Fingerprint / face unlock',
                  _bioAvail
                      ? 'Unlock faster; PIN always works as backup'
                      : 'Not available on this device',
                  trailing: Switch(
                      value: _bio, onChanged: _bioAvail ? _toggleBio : null)),
              const Heading('Farm'),
              _tile(
                  Icons.home_work_outlined,
                  _farm.isEmpty ? 'Farm profile' : _farm,
                  _owner.isEmpty ? 'Set your farm details' : 'Owner: $_owner',
                  onTap: _editFarm,
                  trailing:
                      const Icon(Icons.chevron_right_rounded, color: C.muted)),
              Heading('Backup',
                  trailing: TextButton.icon(
                      onPressed: _backup,
                      icon: const Icon(Icons.backup_rounded, size: 18),
                      label: const Text('Back up now'))),
              Panel(
                  color: const Color(0xFFFFF8E8),
                  child: const Text(
                      'Backups are saved inside this app\'s folder on the phone and are removed if you uninstall DairyTrack. Copy the latest file to another place (computer, SD card) using a file manager under Android/data → this app → files → backups.',
                      style: TextStyle(
                          fontSize: 12,
                          height: 1.45,
                          color: Color(0xFF6B5320)))),
              const SizedBox(height: 10),
              if (_backups.isEmpty)
                const Panel(child: Text('No backups yet.', style: subStyle)),
              for (final f in _backups.take(8))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Panel(
                    padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
                    child: Row(children: [
                      Expanded(
                          child: Text(p.basename(f.path),
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: C.ink))),
                      TextButton(
                          onPressed: () => _restore(f),
                          child: const Text('Restore')),
                    ]),
                  ),
                ),
              const Heading('About'),
              const Panel(
                  child: Text(
                      'DairyTrack 1.0 · offline-first. All records are stored on this phone. Biometrics are handled by Android; DairyTrack never sees your fingerprint.',
                      style: TextStyle(
                          fontSize: 12, height: 1.45, color: C.muted))),
            ]),
      );
}
