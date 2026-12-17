import 'package:intl/intl.dart';

typedef Rec = Map<String, Object?>;

const sessions = ['morning', 'afternoon', 'evening'];

double dbl(Object? v) => (v as num?)?.toDouble() ?? 0;
String str(Object? v) => v?.toString() ?? '';
double? parseNum(String s) => double.tryParse(s.trim().replaceAll(',', ''));

String ksh(num v) => 'KSh ${NumberFormat('#,##0.##').format(v)}';
String litres(num v) => '${NumberFormat('#,##0.0').format(v)} L';
String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
String prettyDate(String iso) => DateFormat('d MMM yyyy').format(DateTime.parse(iso));
String cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1).replaceAll('_', ' ');
DateTime today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}
