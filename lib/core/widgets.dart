import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'format.dart';

class C {
  static const green = Color(0xFF176B45);
  static const deep = Color(0xFF0F4A30);
  static const light = Color(0xFF238357);
  static const ink = Color(0xFF173D2C);
  static const bg = Color(0xFFF5F7F5);
  static const mint = Color(0xFFDDEFE5);
  static const muted = Color(0xFF52645A);
  static const line = Color(0xFFE9EEE9);
  static const amber = Color(0xFFC58A35);
  static const red = Color(0xFFC0392B);
  static const blue = Color(0xFF4779B8);
  static const purple = Color(0xFF8B65B7);
  static const heroGradient = LinearGradient(
      colors: [deep, light], begin: Alignment.topLeft, end: Alignment.bottomRight);
}

ThemeData buildTheme() {
  OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c, width: w));
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: C.green, surface: Colors.white),
    scaffoldBackgroundColor: C.bg,
    appBarTheme: const AppBarTheme(
        backgroundColor: C.bg, elevation: 0, scrolledUnderElevation: 0, foregroundColor: C.ink,
        titleTextStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: C.ink)),
    inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: Colors.white, border: b(C.line), enabledBorder: b(C.line),
        focusedBorder: b(C.green, 1.6),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14)),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            backgroundColor: C.green, minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(fontWeight: FontWeight.w800))),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            foregroundColor: C.green, minimumSize: const Size.fromHeight(48),
            side: const BorderSide(color: C.line),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))),
    navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white, indicatorColor: C.mint, height: 68),
  );
}

const hStyle = TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: C.ink);
const subStyle = TextStyle(fontSize: 12, color: C.muted);

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.color = Colors.white});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color color;
  @override
  Widget build(BuildContext context) => Material(
        color: color,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            padding: padding,
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18), border: Border.all(color: C.line)),
            child: child,
          ),
        ),
      );
}

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 2, 10),
        child: Row(children: [Expanded(child: Text(text, style: hStyle)), if (trailing != null) trailing!]),
      );
}

class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.icon, required this.label, required this.value, this.foot = '', this.tint = C.mint, this.color = C.green});
  final IconData icon;
  final String label, value, foot;
  final Color tint, color;
  @override
  Widget build(BuildContext context) => Panel(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
              width: 34, height: 34,
              decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(11)),
              child: Icon(icon, size: 18, color: color)),
          const SizedBox(height: 12),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
              child: Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: C.ink))),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: C.muted)),
          if (foot.isNotEmpty) Text(foot, style: TextStyle(fontSize: 10, color: Colors.grey[500])),
        ]),
      );
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.color = C.green});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: color)),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.message, this.actionLabel, this.onAction});
  final IconData icon;
  final String title, message;
  final String? actionLabel;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 70, height: 70,
                decoration: const BoxDecoration(color: C.mint, shape: BoxShape.circle),
                child: Icon(icon, size: 32, color: C.green)),
            const SizedBox(height: 16),
            Text(title, style: hStyle),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center, style: subStyle),
            if (actionLabel != null) ...[
              const SizedBox(height: 18),
              SizedBox(width: 200, child: FilledButton(onPressed: onAction, child: Text(actionLabel!))),
            ],
          ]),
        ),
      );
}

void toast(BuildContext c, String msg, {bool error = false}) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
        content: Text(msg), behavior: SnackBarBehavior.floating,
        backgroundColor: error ? C.red : C.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))));
}

Future<bool> confirmDialog(BuildContext c, String title, String msg, {String ok = 'Confirm', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (_) => AlertDialog(
      title: Text(title), content: Text(msg),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(ok, style: TextStyle(color: danger ? C.red : C.green, fontWeight: FontWeight.w800))),
      ],
    ),
  );
  return r ?? false;
}

Future<T?> showSheet<T>(BuildContext c, WidgetBuilder builder) => showModalBottomSheet<T>(
      context: c, isScrollControlled: true, useSafeArea: true, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _SheetHost(builder),
    );

/// Builds the sheet content exactly once so typed text and selections survive
/// keyboard open/close (which rebuilds the route builder).
class _SheetHost extends StatefulWidget {
  const _SheetHost(this.builder);
  final WidgetBuilder builder;
  @override
  State<_SheetHost> createState() => _SheetHostState();
}

class _SheetHostState extends State<_SheetHost> {
  late final Widget _child = widget.builder(context);
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: SingleChildScrollView(child: _child),
      );
}

Future<DateTime?> pickDate(BuildContext c, DateTime initial, {DateTime? first, DateTime? last}) =>
    showDatePicker(
        context: c, initialDate: initial,
        firstDate: first ?? DateTime(2015), lastDate: last ?? DateTime(2100));

InputDecoration dec(String label, {String? hint, String? suffix, String? prefix, IconData? icon}) =>
    InputDecoration(labelText: label, hintText: hint, suffixText: suffix, prefixText: prefix,
        prefixIcon: icon == null ? null : Icon(icon, size: 20));

/// Tap-to-pick date field that shows prettyDate.
class DateField extends StatelessWidget {
  const DateField({super.key, required this.label, required this.value, required this.onChanged, this.allowClear = false, this.first, this.last});
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final bool allowClear;
  final DateTime? first, last;
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final d = await pickDate(context, value ?? today(), first: first, last: last);
          if (d != null) onChanged(d);
        },
        child: InputDecorator(
          decoration: InputDecoration(
              labelText: label, prefixIcon: const Icon(Icons.event_rounded, size: 20),
              suffixIcon: allowClear && value != null
                  ? IconButton(icon: const Icon(Icons.close_rounded, size: 18), onPressed: () => onChanged(null))
                  : null),
          child: Text(value == null ? 'Not set' : prettyDate(isoDate(value!)),
              style: TextStyle(color: value == null ? Colors.grey : C.ink)),
        ),
      );
}

/// Day stepper that can't go beyond today.
class DateBar extends StatelessWidget {
  const DateBar({super.key, required this.date, required this.onChanged});
  final DateTime date;
  final ValueChanged<DateTime> onChanged;
  @override
  Widget build(BuildContext context) {
    final isToday = date == today();
    DateTime shift(int n) => DateTime(date.year, date.month, date.day + n);
    return Row(children: [
      IconButton(onPressed: () => onChanged(shift(-1)), icon: const Icon(Icons.chevron_left_rounded)),
      Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final d = await pickDate(context, date, last: today());
            if (d != null) onChanged(d);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.line)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.event_rounded, size: 16, color: C.green),
              const SizedBox(width: 8),
              Text(isToday ? 'Today · ${DateFormat('d MMM').format(date)}' : DateFormat('EEE, d MMM yyyy').format(date),
                  style: const TextStyle(fontWeight: FontWeight.w800, color: C.ink, fontSize: 13)),
            ]),
          ),
        ),
      ),
      IconButton(onPressed: isToday ? null : () => onChanged(shift(1)), icon: const Icon(Icons.chevron_right_rounded)),
    ]);
  }
}

/// Simple bar chart for [{date, litres}] series.
class ProductionBars extends StatelessWidget {
  const ProductionBars({super.key, required this.series, this.height = 150, this.color = C.green});
  final List<Rec> series;
  final double height;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final maxV = series.fold<double>(0, (a, e) => dbl(e['litres']) > a ? dbl(e['litres']) : a);
    final step = series.length > 10 ? (series.length / 6).ceil() : 1;
    return SizedBox(
      height: height,
      child: BarChart(BarChartData(
        maxY: maxV == 0 ? 10 : maxV * 1.2,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        alignment: BarChartAlignment.spaceAround,
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true, reservedSize: 22,
              getTitlesWidget: (v, meta) {
                final i = v.toInt();
                if (i < 0 || i >= series.length || i % step != 0) return const SizedBox.shrink();
                final d = DateTime.parse(str(series[i]['date']));
                return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(series.length > 10 ? DateFormat('d/M').format(d) : DateFormat('E').format(d).substring(0, 1),
                        style: const TextStyle(fontSize: 10, color: C.muted)));
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (g, gi, r, ri) => BarTooltipItem(litres(r.toY),
                const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
          ),
        ),
        barGroups: [
          for (var i = 0; i < series.length; i++)
            BarChartGroupData(x: i, barRods: [
              BarChartRodData(
                toY: dbl(series[i]['litres']),
                color: i == series.length - 1 ? color : color.withValues(alpha: .45),
                width: series.length > 10 ? 6 : 16,
                borderRadius: BorderRadius.circular(5),
              ),
            ]),
        ],
      )),
    );
  }
}

/// Horizontal share bars, e.g. expenses by category.
class ShareBars extends StatelessWidget {
  const ShareBars({super.key, required this.items, this.format = ksh});
  final List<MapEntry<String, double>> items;
  final String Function(num) format;
  @override
  Widget build(BuildContext context) {
    final total = items.fold<double>(0, (a, e) => a + e.value);
    return Column(children: [
      for (final e in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 11),
          child: Column(children: [
            Row(children: [
              Expanded(child: Text(cap(e.key), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: C.ink))),
              Text(format(e.value), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: C.ink)),
            ]),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                  value: total == 0 ? 0 : e.value / total, minHeight: 7,
                  backgroundColor: C.mint, color: C.green),
            ),
          ]),
        ),
    ]);
  }
}
