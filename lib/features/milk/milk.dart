import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/format.dart';
import '../../core/repository.dart';
import '../../core/widgets.dart';
import '../cows/cows.dart';

class MilkPage extends StatefulWidget {
  const MilkPage({super.key});
  @override
  State<MilkPage> createState() => _MilkPageState();
}

class _MilkPageState extends State<MilkPage> {
  int _tab = 0;
  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Milk production',
                style: TextStyle(
                    fontSize: 24, fontWeight: FontWeight.w800, color: C.ink)),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 0, label: Text('Record')),
                  ButtonSegment(value: 1, label: Text('History'))
                ],
                selected: {_tab},
                onSelectionChanged: (s) => setState(() => _tab = s.first),
              ),
            ),
          ]),
        ),
        Expanded(child: _tab == 0 ? const _RecordTab() : const _HistoryTab()),
      ]);
}

class _RecordTab extends StatefulWidget {
  const _RecordTab();
  @override
  State<_RecordTab> createState() => _RecordTabState();
}

class _RecordTabState extends State<_RecordTab> {
  DateTime _date = today();
  String _session = sessions.first;
  bool _showAll = false, _loading = true, _saving = false;
  List<Rec> _cows = [];
  Set<String> _withheld = {};
  final Map<String, TextEditingController> _c = {};

  @override
  void initState() {
    super.initState();
    Repo.i.cowRevision.addListener(_load);
    Repo.i.milkRevision.addListener(_load);
    Repo.i.animalRevision.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    Repo.i.cowRevision.removeListener(_load);
    Repo.i.milkRevision.removeListener(_load);
    Repo.i.animalRevision.removeListener(_load);
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final d = isoDate(_date);
    final all = await Repo.i.cows();
    final existing = await Repo.i.milkFor(d, _session);
    final withheld = {
      for (final a in await Repo.i.withdrawalAlerts(d)) str(a['cow_id'])
    };
    for (final c in _c.values) {
      c.dispose();
    }
    _c.clear();
    // Keep a cow visible if it already has a record, even if it is now dry/inactive.
    _cows = all
        .where((c) =>
            _showAll ||
            str(c['status']) != 'inactive' &&
                (str(c['status']) != 'dry' || existing.containsKey(c['id'])))
        .toList();
    for (final c in _cows) {
      final v = existing[str(c['id'])];
      _c[str(c['id'])] = TextEditingController(text: v == null ? '' : _fmt(v))
        ..addListener(() => setState(() {}));
    }
    if (!mounted) return;
    setState(() {
      _withheld = withheld;
      _loading = false;
    });
  }

  String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  double get _total =>
      _c.values.fold(0.0, (a, c) => a + (parseNum(c.text) ?? 0));
  int get _entered => _c.values.where((c) => parseNum(c.text) != null).length;

  Future<void> _save() async {
    final entries = <String, double?>{};
    for (final e in _c.entries) {
      final t = e.value.text.trim();
      if (t.isEmpty) {
        entries[e.key] = null;
        continue;
      }
      final v = parseNum(t);
      if (v == null || v < 0) {
        toast(context, 'Check the amount entered for one of the cows',
            error: true);
        return;
      }
      entries[e.key] = v;
    }
    final big = entries.values.any((v) => v != null && v > 40);
    if (big &&
        !await confirmDialog(context, 'Large amount',
            'One cow has more than 40 L in a single session. Is that correct?',
            ok: 'Yes, save')) return;
    setState(() => _saving = true);
    await Repo.i.saveMilk(isoDate(_date), _session, entries);
    if (!mounted) return;
    setState(() => _saving = false);
    HapticFeedback.mediumImpact();
    toast(context, '${cap(_session)} milk saved · ${litres(_total)}');
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: DateBar(
              date: _date,
              onChanged: (d) {
                _date = d;
                _load();
              }),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                for (final s in sessions)
                  ButtonSegment(value: s, label: Text(cap(s)))
              ],
              selected: {_session},
              onSelectionChanged: (s) {
                _session = s.first;
                _load();
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
                gradient: C.heroGradient,
                borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Expanded(
                  child: Text('${cap(_session)} total',
                      style: const TextStyle(
                          color: Colors.white70, fontWeight: FontWeight.w700))),
              Text(litres(_total),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800)),
              const SizedBox(width: 10),
              Text('$_entered/${_cows.length} cows',
                  style: const TextStyle(color: Colors.white70, fontSize: 11)),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 12, 0),
          child: Row(children: [
            const Expanded(
                child: Text(
                    'Leave blank if not milked. Enter 0 for a real zero.',
                    style: subStyle)),
            Switch(
                value: _showAll,
                onChanged: (v) {
                  _showAll = v;
                  _load();
                }),
            const Text('All', style: subStyle),
          ]),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _cows.isEmpty
                  ? const EmptyState(
                      icon: Icons.pets_rounded,
                      title: 'No cows to milk',
                      message:
                          'Add cows in the Cows tab, then record their milk here.')
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                      itemCount: _cows.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final cow = _cows[i];
                        final id = str(cow['id']);
                        final w = _withheld.contains(id);
                        return Panel(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                          child: Row(children: [
                            cowAvatar(cow, size: 40),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(str(cow['name']),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            color: C.ink)),
                                    Row(children: [
                                      Text(str(cow['code']), style: subStyle),
                                      if (w)
                                        const Padding(
                                            padding: EdgeInsets.only(left: 6),
                                            child:
                                                Pill('Withheld', color: C.red)),
                                    ]),
                                  ]),
                            ),
                            SizedBox(
                              width: 104,
                              child: TextField(
                                controller: _c[id],
                                textAlign: TextAlign.right,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                      RegExp(r'[0-9.]'))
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
              onPressed: _saving || _cows.isEmpty ? null : _save,
              icon: const Icon(Icons.check_rounded),
              label: Text(_saving ? 'Saving…' : 'Save ${_session} milk')),
        ),
      ]);
}

class _HistoryTab extends StatefulWidget {
  const _HistoryTab();
  @override
  State<_HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<_HistoryTab> {
  late Future<List<Rec>> _f = Repo.i.farmHistory();

  @override
  void initState() {
    super.initState();
    Repo.i.milkRevision.addListener(_refresh);
  }

  @override
  void dispose() {
    Repo.i.milkRevision.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => setState(() => _f = Repo.i.farmHistory());

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Rec>>(
        future: _f,
        builder: (context, snap) {
          if (!snap.hasData)
            return const Center(child: CircularProgressIndicator());
          final rows = snap.data!;
          if (rows.isEmpty)
            return const EmptyState(
                icon: Icons.water_drop_outlined,
                title: 'No milk recorded',
                message:
                    'Daily totals will appear here once you start recording.');
          final series = rows.reversed
              .take(14)
              .map((r) =>
                  <String, Object?>{'date': r['d'], 'litres': r['total']})
              .toList();
          return ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: [
                const Heading('Recent days'),
                Panel(child: ProductionBars(series: series)),
                const Heading('Daily totals'),
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Panel(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 11),
                      child: Column(children: [
                        Row(children: [
                          Expanded(
                              child: Text(prettyDate(str(r['d'])),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: C.ink))),
                          Text(litres(dbl(r['total'])),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, color: C.green)),
                        ]),
                        const SizedBox(height: 4),
                        Row(children: [
                          for (final s in sessions)
                            Expanded(
                                child: Text(
                                    '${cap(s)} ${r[s] == null ? '–' : dbl(r[s]).toStringAsFixed(1)}',
                                    style: subStyle)),
                        ]),
                      ]),
                    ),
                  ),
              ]);
        },
      );
}
