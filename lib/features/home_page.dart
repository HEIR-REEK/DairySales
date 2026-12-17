import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/format.dart';
import '../core/repository.dart';
import '../core/widgets.dart';
import 'cows/cows.dart';
import 'more/more.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.onNavigate, required this.onLock});
  final ValueChanged<int> onNavigate;
  final VoidCallback onLock;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<Map<String, Object?>> _f = _load();

  @override
  void initState() {
    super.initState();
    Repo.i.cowRevision.addListener(_onDataChange);
    Repo.i.milkRevision.addListener(_onDataChange);
    Repo.i.salesRevision.addListener(_onDataChange);
    Repo.i.customerRevision.addListener(_onDataChange);
    Repo.i.financeRevision.addListener(_onDataChange);
    Repo.i.animalRevision.addListener(_onDataChange);
    Repo.i.inventoryRevision.addListener(_onDataChange);
    Repo.i.farmRevision.addListener(_onDataChange);
  }

  @override
  void dispose() {
    Repo.i.cowRevision.removeListener(_onDataChange);
    Repo.i.milkRevision.removeListener(_onDataChange);
    Repo.i.salesRevision.removeListener(_onDataChange);
    Repo.i.customerRevision.removeListener(_onDataChange);
    Repo.i.financeRevision.removeListener(_onDataChange);
    Repo.i.animalRevision.removeListener(_onDataChange);
    Repo.i.inventoryRevision.removeListener(_onDataChange);
    Repo.i.farmRevision.removeListener(_onDataChange);
    super.dispose();
  }

  void _onDataChange() {
    if (mounted) _refresh();
  }

  Future<Map<String, Object?>> _load() async {
    final r = Repo.i;
    final t = isoDate(today());
    final month = isoDate(DateTime(today().year, today().month, 1));
    final res = await Future.wait<Object?>([
      r.meta('farm_name'),
      r.meta('owner_name'),
      r.dayTotals(t),
      r.activeCowCount(),
      r.finance(t, t),
      r.productionSeries(7),
      r.stock(),
      r.withdrawalAlerts(t),
      r.upcomingCalvings(
          t, isoDate(DateTime.now().add(const Duration(days: 30)))),
      r.finance(month, t),
    ]);
    return {
      'farm': res[0],
      'owner': res[1],
      'day': res[2],
      'cows': res[3],
      'fin': res[4],
      'series': res[5],
      'stock': res[6],
      'alerts': res[7],
      'calvings': res[8],
      'month': res[9],
    };
  }

  void _refresh() => setState(() => _f = _load());

  Future<void> _push(Widget page) async {
    await Navigator.push(
        context, MaterialPageRoute<void>(builder: (_) => page));
    _refresh();
  }

  String get _greeting {
    final h = DateTime.now().hour;
    return h < 12
        ? 'Good morning'
        : h < 17
            ? 'Good afternoon'
            : 'Good evening';
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, Object?>>(
        future: _f,
        builder: (context, snap) {
          if (!snap.hasData)
            return const Center(child: CircularProgressIndicator());
          final d = snap.data!;
          final day = d['day'] as Map<String, double>;
          final fin = d['fin'] as Map<String, double>;
          final month = d['month'] as Map<String, double>;
          final stock = d['stock'] as Map<String, double>;
          final alerts = d['alerts'] as List<Rec>;
          final calvings = d['calvings'] as List<Rec>;
          final owner = str(d['owner']).split(' ').first;
          return RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                children: [
                  Row(children: [
                    Container(
                        width: 44,
                        height: 44,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                            color: C.mint,
                            borderRadius: BorderRadius.circular(14)),
                        child: Image.asset('assets/images/dairy_mark.png',
                            fit: BoxFit.contain)),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                str(d['farm']).isEmpty
                                    ? 'DairyTrack'
                                    : str(d['farm']),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: C.ink)),
                            Text('YOUR FARM, IN CONTROL',
                                style: TextStyle(
                                    fontSize: 9,
                                    letterSpacing: 1.3,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.grey[600])),
                          ]),
                    ),
                    IconButton(
                        onPressed: () => _push(const AlertsPage()),
                        icon: Badge(
                            isLabelVisible:
                                alerts.isNotEmpty || calvings.isNotEmpty,
                            child:
                                const Icon(Icons.notifications_none_rounded))),
                    InkWell(
                      onTap: () => _push(MorePage(onLock: widget.onLock)),
                      customBorder: const CircleBorder(),
                      child: const CircleAvatar(
                          backgroundColor: C.mint,
                          child: Icon(Icons.person_outline_rounded,
                              color: C.green)),
                    ),
                  ]),
                  const SizedBox(height: 24),
                  Text('$_greeting${owner.isEmpty ? '' : ', $owner'} 👋',
                      style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: C.ink)),
                  const SizedBox(height: 3),
                  Text(DateFormat('EEEE, d MMMM yyyy').format(DateTime.now()),
                      style: subStyle),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                        gradient: C.heroGradient,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                              color: C.green.withValues(alpha: .18),
                              blurRadius: 20,
                              offset: const Offset(0, 9))
                        ]),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(children: [
                            Icon(Icons.water_drop_rounded,
                                color: Colors.white70, size: 17),
                            SizedBox(width: 7),
                            Text("TODAY'S MILK PRODUCTION",
                                style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10,
                                    letterSpacing: 1.1,
                                    fontWeight: FontWeight.w700)),
                          ]),
                          const SizedBox(height: 9),
                          Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                    NumberFormat('#,##0.0')
                                        .format(day['total']),
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 42,
                                        fontWeight: FontWeight.w800,
                                        height: 1)),
                                const SizedBox(width: 8),
                                const Padding(
                                    padding: EdgeInsets.only(bottom: 5),
                                    child: Text('litres',
                                        style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 14))),
                              ]),
                          const SizedBox(height: 16),
                          Container(height: 1, color: Colors.white24),
                          const SizedBox(height: 13),
                          Row(children: [
                            for (final s in sessions)
                              Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(cap(s),
                                          style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 10)),
                                      const SizedBox(height: 3),
                                      Text(day[s]! > 0 ? litres(day[s]!) : '—',
                                          style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 15)),
                                    ]),
                              ),
                          ]),
                        ]),
                  ),
                  const Heading('Quick actions'),
                  Row(children: [
                    Expanded(
                        child: _Quick(Icons.add_circle_outline_rounded,
                            'Record milk', () => widget.onNavigate(2))),
                    const SizedBox(width: 10),
                    Expanded(
                        child: _Quick(Icons.receipt_long_rounded, 'Daily sales',
                            () => widget.onNavigate(3))),
                    const SizedBox(width: 10),
                    Expanded(
                        child: _Quick(Icons.pets_rounded, 'Add cow',
                            () => _push(const CowFormPage()))),
                  ]),
                  const Heading('Today'),
                  Row(children: [
                    Expanded(
                        child: StatCard(
                            icon: Icons.pets_rounded,
                            label: 'Active cows',
                            value: '${d['cows']}',
                            foot: 'In your herd',
                            tint: const Color(0xFFE8F1FF),
                            color: C.blue)),
                    const SizedBox(width: 11),
                    Expanded(
                        child: StatCard(
                            icon: Icons.local_drink_rounded,
                            label: 'Milk sold',
                            value: litres(fin['litresSold']!),
                            foot: 'Today',
                            tint: const Color(0xFFFFF1DE),
                            color: C.amber)),
                  ]),
                  const SizedBox(height: 11),
                  Row(children: [
                    Expanded(
                        child: StatCard(
                            icon: Icons.payments_rounded,
                            label: 'Sales value',
                            value: ksh(fin['revenue']!),
                            foot: 'Today',
                            tint: C.mint,
                            color: C.light)),
                    const SizedBox(width: 11),
                    Expanded(
                        child: StatCard(
                            icon: Icons.account_balance_wallet_rounded,
                            label: 'Outstanding',
                            value: ksh(fin['outstanding']!),
                            foot: 'Owed by customers',
                            tint: const Color(0xFFF3EAFE),
                            color: C.purple)),
                  ]),
                  Heading('Last 7 days',
                      trailing: Text(
                          litres((d['series'] as List<Rec>)
                              .fold<double>(0, (a, e) => a + dbl(e['litres']))),
                          style: subStyle)),
                  Panel(
                      child: ProductionBars(series: d['series'] as List<Rec>)),
                  const Heading('Milk in stock'),
                  Panel(
                    onTap: () => _push(const InventoryPage()),
                    child: Row(children: [
                      Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                              color: C.mint,
                              borderRadius: BorderRadius.circular(12)),
                          child: const Icon(Icons.inventory_2_rounded,
                              color: C.green)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(litres(stock['available']!),
                                  style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: C.ink)),
                              Text(
                                  stock['withheld']! > 0
                                      ? '${litres(stock['withheld']!)} withheld (medication)'
                                      : 'Available to sell or use',
                                  style: subStyle),
                            ]),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: C.muted),
                    ]),
                  ),
                  Heading('This month'),
                  Panel(
                    child: Column(children: [
                      _Line('Sales', ksh(month['revenue']!)),
                      _Line('Cash received', ksh(month['cash']!)),
                      _Line('Expenses', ksh(month['expenses']!)),
                      const Divider(height: 22),
                      _Line('Operating result', ksh(month['result']!),
                          bold: true,
                          color: month['result']! >= 0 ? C.green : C.red),
                    ]),
                  ),
                  if (alerts.isNotEmpty || calvings.isNotEmpty) ...[
                    const Heading('Needs attention'),
                    for (final a in alerts)
                      _Alert(
                          Icons.medication_rounded,
                          '${a['cow_name']}: milk withheld',
                          'Until ${prettyDate(str(a['withdrawal_until']))}',
                          C.red),
                    for (final c in calvings)
                      _Alert(
                          Icons.child_friendly_rounded,
                          '${c['cow_name']} due to calve',
                          prettyDate(str(c['expected_calving'])),
                          C.amber),
                  ],
                  const SizedBox(height: 18),
                  Panel(
                    child: Row(children: [
                      Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                              color: C.mint,
                              borderRadius: BorderRadius.circular(12)),
                          child: const Icon(Icons.offline_bolt_rounded,
                              color: C.green)),
                      const SizedBox(width: 12),
                      const Expanded(
                          child: Text(
                              'Your farm data stays on this phone. DairyTrack works fully offline.',
                              style: TextStyle(
                                  fontSize: 11, height: 1.4, color: C.muted))),
                    ]),
                  ),
                ]),
          );
        },
      );
}

class _Quick extends StatelessWidget {
  const _Quick(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Panel(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
        child: Column(children: [
          Icon(icon, color: C.green, size: 24),
          const SizedBox(height: 8),
          Text(label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF355444))),
        ]),
      );
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.bold = false, this.color = C.ink});
  final String label, value;
  final bool bold;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontSize: 13,
                      color: C.muted,
                      fontWeight: bold ? FontWeight.w800 : FontWeight.w500))),
          Text(value,
              style: TextStyle(
                  fontSize: bold ? 16 : 13,
                  fontWeight: FontWeight.w800,
                  color: color)),
        ]),
      );
}

class _Alert extends StatelessWidget {
  const _Alert(this.icon, this.title, this.sub, this.color);
  final IconData icon;
  final String title, sub;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Panel(
          child: Row(children: [
            Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                    color: color.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: color, size: 20)),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: C.ink)),
                  Text(sub, style: subStyle),
                ])),
          ]),
        ),
      );
}
