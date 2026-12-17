import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import 'format.dart';
import 'local_database.dart';

const _uuid = Uuid();
String _now() => DateTime.now().toIso8601String();

/// All reads/writes go through here so business rules live in one place.
class Repo {
  Repo._();
  static final Repo i = Repo._();
  final cowRevision = ValueNotifier<int>(0);
  final milkRevision = ValueNotifier<int>(0);
  final salesRevision = ValueNotifier<int>(0);
  final customerRevision = ValueNotifier<int>(0);
  final financeRevision = ValueNotifier<int>(0);
  final animalRevision = ValueNotifier<int>(0);
  final inventoryRevision = ValueNotifier<int>(0);
  final farmRevision = ValueNotifier<int>(0);
  Future<Database> get _db => LocalDatabase.instance.database;

  // ---------------------------------------------------------------- meta
  Future<String?> meta(String key) async {
    final r =
        await (await _db).query('app_meta', where: 'key=?', whereArgs: [key]);
    return r.isEmpty ? null : str(r.first['value']);
  }

  Future<void> setMeta(String key, String value) async {
    await (await _db).insert('app_meta', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
    farmRevision.value++;
  }

  // ---------------------------------------------------------------- cows
  Future<List<Rec>> cows({bool archived = false}) async =>
      (await _db).query('cows',
          where: 'is_archived=?',
          whereArgs: [archived ? 1 : 0],
          orderBy: 'name COLLATE NOCASE');

  Future<Rec?> cow(String id) async {
    final r = await (await _db).query('cows', where: 'id=?', whereArgs: [id]);
    return r.isEmpty ? null : r.first;
  }

  Future<String> nextCowCode() async {
    final r = await (await _db).query('cows', columns: ['code']);
    var max = 0;
    for (final x in r) {
      final m = RegExp(r'(\d+)$').firstMatch(str(x['code']));
      if (m != null)
        max = max < int.parse(m.group(1)!) ? int.parse(m.group(1)!) : max;
    }
    return 'COW-${(max + 1).toString().padLeft(3, '0')}';
  }

  Future<String> saveCow(Rec v) async {
    final db = await _db;
    final now = _now();
    final id = v['id'] as String?;
    if (id == null) {
      final nid = _uuid.v4();
      await db.insert(
          'cows', {...v, 'id': nid, 'created_at': now, 'updated_at': now});
      cowRevision.value++;
      return nid;
    }
    await db.update('cows', {...v, 'updated_at': now},
        where: 'id=?', whereArgs: [id]);
    cowRevision.value++;
    return id;
  }

  Future<void> setArchived(String id, bool archived) async {
    await (await _db).update(
        'cows', {'is_archived': archived ? 1 : 0, 'updated_at': _now()},
        where: 'id=?', whereArgs: [id]);
    cowRevision.value++;
  }

  // ---------------------------------------------------------------- milk
  /// cowId -> litres for one date + session. A missing cow means "not recorded".
  Future<Map<String, double>> milkFor(String date, String session) async {
    final r = await (await _db).query('milk_records',
        where: 'recorded_on=? AND session=?', whereArgs: [date, session]);
    return {for (final x in r) str(x['cow_id']): dbl(x['litres'])};
  }

  /// null value = remove the record (not recorded); 0 = a real zero.
  Future<void> saveMilk(
      String date, String session, Map<String, double?> entries) async {
    final db = await _db;
    final now = _now();
    await db.transaction((t) async {
      final ex = await t.query('milk_records',
          where: 'recorded_on=? AND session=?', whereArgs: [date, session]);
      final ids = {for (final x in ex) str(x['cow_id']): str(x['id'])};
      for (final e in entries.entries) {
        final id = ids[e.key];
        if (e.value == null) {
          if (id != null)
            await t.delete('milk_records', where: 'id=?', whereArgs: [id]);
        } else if (id != null) {
          await t.update('milk_records', {'litres': e.value, 'updated_at': now},
              where: 'id=?', whereArgs: [id]);
        } else {
          await t.insert('milk_records', {
            'id': _uuid.v4(),
            'cow_id': e.key,
            'recorded_on': date,
            'session': session,
            'litres': e.value,
            'created_at': now,
            'updated_at': now,
          });
        }
      }
    });
    milkRevision.value++;
  }

  Future<Map<String, double>> dayTotals(String date) async {
    final r = await (await _db).rawQuery(
        'SELECT session, SUM(litres) AS l FROM milk_records WHERE recorded_on=? GROUP BY session',
        [date]);
    final m = <String, double>{for (final s in sessions) s: 0.0};
    for (final x in r) {
      m[str(x['session'])] = dbl(x['l']);
    }
    m['total'] = sessions.fold(0.0, (a, s) => a + m[s]!);
    return m;
  }

  Future<Map<String, double>> cowDayTotals(String date) async {
    final r = await (await _db).rawQuery(
        'SELECT cow_id, SUM(litres) AS l FROM milk_records WHERE recorded_on=? GROUP BY cow_id',
        [date]);
    return {for (final x in r) str(x['cow_id']): dbl(x['l'])};
  }

  Future<List<Rec>> _series(int days, {String? cowId}) async {
    final end = today();
    final start = DateTime(end.year, end.month, end.day - (days - 1));
    final r = await (await _db).rawQuery(
        'SELECT recorded_on AS d, SUM(litres) AS l FROM milk_records '
        'WHERE recorded_on>=? ${cowId == null ? '' : 'AND cow_id=?'} GROUP BY recorded_on',
        [isoDate(start), if (cowId != null) cowId]);
    final m = {for (final x in r) str(x['d']): dbl(x['l'])};
    return [
      for (var k = 0; k < days; k++)
        () {
          final d = isoDate(DateTime(start.year, start.month, start.day + k));
          return <String, Object?>{'date': d, 'litres': m[d] ?? 0.0};
        }()
    ];
  }

  Future<List<Rec>> productionSeries(int days) => _series(days);
  Future<List<Rec>> cowSeries(String cowId, int days) =>
      _series(days, cowId: cowId);

  Future<List<Rec>> cowHistory(String cowId, {int limit = 60}) async =>
      (await _db).rawQuery(
          'SELECT recorded_on AS d, '
          "SUM(CASE WHEN session='morning' THEN litres END) AS morning, "
          "SUM(CASE WHEN session='afternoon' THEN litres END) AS afternoon, "
          "SUM(CASE WHEN session='evening' THEN litres END) AS evening, "
          'SUM(litres) AS total FROM milk_records WHERE cow_id=? '
          'GROUP BY recorded_on ORDER BY recorded_on DESC LIMIT ?',
          [cowId, limit]);

  Future<List<Rec>> farmHistory({int limit = 30}) async => (await _db).rawQuery(
      'SELECT recorded_on AS d, '
      "SUM(CASE WHEN session='morning' THEN litres END) AS morning, "
      "SUM(CASE WHEN session='afternoon' THEN litres END) AS afternoon, "
      "SUM(CASE WHEN session='evening' THEN litres END) AS evening, "
      'SUM(litres) AS total, COUNT(DISTINCT cow_id) AS cows FROM milk_records '
      'GROUP BY recorded_on ORDER BY recorded_on DESC LIMIT ?',
      [limit]);

  // ----------------------------------------------------------- customers
  Future<List<Rec>> customers({bool onlyActive = false}) async {
    final t = isoDate(today());
    return (await _db).rawQuery(
        'SELECT c.*, '
        'COALESCE((SELECT SUM(total_amount) FROM milk_sales WHERE customer_id=c.id),0) AS sales, '
        'COALESCE((SELECT SUM(amount) FROM payments WHERE customer_id=c.id),0) AS paid, '
        'COALESCE((SELECT SUM(litres) FROM milk_sales WHERE customer_id=c.id),0) AS litres, '
        '(SELECT price_per_litre FROM customer_prices p WHERE p.customer_id=c.id '
        ' AND p.effective_from<=? AND (p.effective_to IS NULL OR p.effective_to>=?) '
        ' ORDER BY p.effective_from DESC LIMIT 1) AS price '
        'FROM customers c ${onlyActive ? 'WHERE c.is_active=1' : ''} ORDER BY c.name COLLATE NOCASE',
        [t, t]);
  }

  Future<Rec?> customer(String id) async {
    final all = await customers();
    for (final c in all) {
      if (c['id'] == id) return c;
    }
    return null;
  }

  Future<String> saveCustomer(Rec v,
      {double? price, String? effectiveFrom}) async {
    final db = await _db;
    final id = v['id'] as String?;
    if (id != null) {
      await db.update('customers', v, where: 'id=?', whereArgs: [id]);
      customerRevision.value++;
      return id;
    }
    final nid = _uuid.v4();
    await db.transaction((t) async {
      await t.insert('customers', {...v, 'id': nid, 'created_at': _now()});
      if (price != null) {
        await t.insert('customer_prices', {
          'id': _uuid.v4(),
          'customer_id': nid,
          'price_per_litre': price,
          'effective_from': effectiveFrom ?? isoDate(today()),
        });
      }
    });
    customerRevision.value++;
    return nid;
  }

  Future<double?> priceOn(String customerId, String date) async {
    final r = await (await _db).rawQuery(
        'SELECT price_per_litre AS p FROM customer_prices WHERE customer_id=? '
        'AND effective_from<=? AND (effective_to IS NULL OR effective_to>=?) '
        'ORDER BY effective_from DESC LIMIT 1',
        [customerId, date, date]);
    return r.isEmpty ? null : dbl(r.first['p']);
  }

  /// Adds a new price period. Old sales keep their own price snapshot.
  Future<void> setPrice(String customerId, double price, String from) async {
    final db = await _db;
    await db.transaction((t) async {
      final latest = await t.rawQuery(
          'SELECT MAX(effective_from) AS m FROM customer_prices WHERE customer_id=?',
          [customerId]);
      final m = latest.first['m'] as String?;
      if (m != null && from.compareTo(m) < 0) {
        throw ArgumentError(
            'New price must start on or after ${prettyDate(m)}');
      }
      final start = DateTime.parse(from);
      final closeOn = isoDate(DateTime(start.year, start.month, start.day - 1));
      // Same-day correction replaces that day's price instead of stacking.
      await t.delete('customer_prices',
          where: 'customer_id=? AND effective_from=?',
          whereArgs: [customerId, from]);
      await t.update('customer_prices', {'effective_to': closeOn},
          where: 'customer_id=? AND effective_to IS NULL',
          whereArgs: [customerId]);
      await t.insert('customer_prices', {
        'id': _uuid.v4(),
        'customer_id': customerId,
        'price_per_litre': price,
        'effective_from': from,
      });
    });
    customerRevision.value++;
  }

  Future<List<Rec>> priceHistory(String customerId) async =>
      (await _db).query('customer_prices',
          where: 'customer_id=?',
          whereArgs: [customerId],
          orderBy: 'effective_from DESC');

  // --------------------------------------------------------------- sales
  Future<String> addSale({
    required String customerId,
    required String date,
    required double litres,
    String? note,
  }) async {
    final price = await priceOn(customerId, date);
    if (price == null)
      throw StateError('This customer has no price for that date.');
    final db = await _db;
    final id = _uuid.v4();
    final now = _now();
    final total = (litres * price * 100).round() / 100;
    await db.transaction((t) async {
      await t.insert('milk_sales', {
        'id': id,
        'customer_id': customerId,
        'sold_on': date,
        'litres': litres,
        'price_per_litre': price,
        'total_amount': total,
        'note': note,
        'created_at': now,
      });
      await t.insert('inventory_movements', {
        'id': _uuid.v4(),
        'movement_date': date,
        'movement_type': 'sale',
        'litres': litres,
        'sale_id': id,
        'created_at': now,
      });
    });
    salesRevision.value++;
    financeRevision.value++;
    inventoryRevision.value++;
    return id;
  }

  Future<List<Rec>> sales(
      {String? customerId, String? from, String? to, int limit = 200}) async {
    final w = <String>[];
    final a = <Object?>[];
    if (customerId != null) {
      w.add('s.customer_id=?');
      a.add(customerId);
    }
    if (from != null) {
      w.add('s.sold_on>=?');
      a.add(from);
    }
    if (to != null) {
      w.add('s.sold_on<=?');
      a.add(to);
    }
    return (await _db).rawQuery(
        'SELECT s.*, c.name AS customer_name FROM milk_sales s JOIN customers c ON c.id=s.customer_id '
        '${w.isEmpty ? '' : 'WHERE ${w.join(' AND ')}'} ORDER BY s.sold_on DESC, s.created_at DESC LIMIT ?',
        [...a, limit]);
  }

  Future<Map<String, double>> soldOn(String date) async {
    final r = await (await _db).rawQuery(
        'SELECT customer_id, SUM(litres) AS l FROM milk_sales WHERE sold_on=? GROUP BY customer_id',
        [date]);
    return {for (final x in r) str(x['customer_id']): dbl(x['l'])};
  }

  Future<void> deleteSale(String id) async {
    final db = await _db;
    await db.transaction((t) async {
      await t.update('payments', {'sale_id': null},
          where: 'sale_id=?', whereArgs: [id]);
      await t
          .delete('inventory_movements', where: 'sale_id=?', whereArgs: [id]);
      await t.delete('milk_sales', where: 'id=?', whereArgs: [id]);
    });
    salesRevision.value++;
    financeRevision.value++;
    inventoryRevision.value++;
  }

  // ------------------------------------------------------------ payments
  Future<void> addPayment({
    required String customerId,
    required double amount,
    required String date,
    required String method,
    String? reference,
    String? note,
  }) async {
    await (await _db).insert('payments', {
      'id': _uuid.v4(),
      'customer_id': customerId,
      'paid_on': date,
      'amount': amount,
      'method': method,
      'reference': reference,
      'note': note,
    });
    financeRevision.value++;
  }

  Future<List<Rec>> payments(
      {String? customerId, String? from, String? to, int limit = 200}) async {
    final w = <String>[];
    final a = <Object?>[];
    if (customerId != null) {
      w.add('p.customer_id=?');
      a.add(customerId);
    }
    if (from != null) {
      w.add('p.paid_on>=?');
      a.add(from);
    }
    if (to != null) {
      w.add('p.paid_on<=?');
      a.add(to);
    }
    return (await _db).rawQuery(
        'SELECT p.*, c.name AS customer_name FROM payments p JOIN customers c ON c.id=p.customer_id '
        '${w.isEmpty ? '' : 'WHERE ${w.join(' AND ')}'} ORDER BY p.paid_on DESC LIMIT ?',
        [...a, limit]);
  }

  Future<void> deletePayment(String id) async {
    await (await _db).delete('payments', where: 'id=?', whereArgs: [id]);
    financeRevision.value++;
  }

  // ------------------------------------------------------------ expenses
  Future<void> addExpense({
    required String category,
    required double amount,
    required String date,
    String? description,
    String? method,
  }) async {
    await (await _db).insert('expenses', {
      'id': _uuid.v4(),
      'category': category,
      'amount': amount,
      'spent_on': date,
      'description': description,
      'payment_method': method,
      'created_at': _now(),
    });
    financeRevision.value++;
  }

  Future<List<Rec>> expenses(
          {required String from, required String to}) async =>
      (await _db).query('expenses',
          where: 'spent_on>=? AND spent_on<=?',
          whereArgs: [from, to],
          orderBy: 'spent_on DESC');

  Future<void> deleteExpense(String id) async {
    await (await _db).delete('expenses', where: 'id=?', whereArgs: [id]);
    financeRevision.value++;
  }

  Future<List<Rec>> expenseByCategory(String from, String to) async =>
      (await _db).rawQuery(
          'SELECT category, SUM(amount) AS total FROM expenses WHERE spent_on>=? AND spent_on<=? '
          'GROUP BY category ORDER BY total DESC',
          [from, to]);

  // -------------------------------------------------------------- health
  Future<void> addHealth(Rec v) async {
    await (await _db).insert(
        'health_records', {...v, 'id': _uuid.v4(), 'created_at': _now()});
    animalRevision.value++;
  }

  Future<List<Rec>> healthFor(String cowId) async =>
      (await _db).query('health_records',
          where: 'cow_id=?', whereArgs: [cowId], orderBy: 'event_date DESC');

  Future<List<Rec>> recentHealth({int limit = 50}) async => (await _db).rawQuery(
      'SELECT h.*, c.name AS cow_name FROM health_records h JOIN cows c ON c.id=h.cow_id '
      'ORDER BY h.event_date DESC LIMIT ?',
      [limit]);

  Future<void> deleteHealth(String id) async {
    await (await _db).delete('health_records', where: 'id=?', whereArgs: [id]);
    animalRevision.value++;
  }

  /// Cows whose milk must be withheld today.
  Future<List<Rec>> withdrawalAlerts(String date) async => (await _db).rawQuery(
      'SELECT h.*, c.name AS cow_name, c.code AS cow_code FROM health_records h '
      'JOIN cows c ON c.id=h.cow_id WHERE h.withdrawal_until IS NOT NULL '
      'AND h.event_date<=? AND h.withdrawal_until>=? AND c.is_archived=0 ORDER BY h.withdrawal_until',
      [date, date]);

  Future<void> addBreeding(Rec v) async {
    await (await _db).insert(
        'breeding_records', {...v, 'id': _uuid.v4(), 'created_at': _now()});
    animalRevision.value++;
  }

  Future<List<Rec>> breedingFor(String cowId) async =>
      (await _db).query('breeding_records',
          where: 'cow_id=?', whereArgs: [cowId], orderBy: 'event_date DESC');

  Future<void> deleteBreeding(String id) async {
    await (await _db)
        .delete('breeding_records', where: 'id=?', whereArgs: [id]);
    animalRevision.value++;
  }

  Future<
      List<
          Rec>> upcomingCalvings(String from, String to) async => (await _db).rawQuery(
      'SELECT b.*, c.name AS cow_name FROM breeding_records b JOIN cows c ON c.id=b.cow_id '
      "WHERE b.expected_calving>=? AND b.expected_calving<=? AND c.is_archived=0 "
      "AND NOT EXISTS (SELECT 1 FROM breeding_records k WHERE k.cow_id=b.cow_id "
      "AND k.event_type='calving' AND k.event_date>=b.event_date) ORDER BY b.expected_calving",
      [from, to]);

  // ----------------------------------------------------------- inventory
  /// available = produced - withheld (treated cows) - everything that left stock.
  Future<Map<String, double>> stock() async {
    final db = await _db;
    final produced = dbl(
        (await db.rawQuery('SELECT SUM(litres) AS v FROM milk_records'))
            .first['v']);
    final withheld = dbl((await db.rawQuery(
            'SELECT SUM(m.litres) AS v FROM milk_records m WHERE EXISTS (SELECT 1 FROM health_records h '
            'WHERE h.cow_id=m.cow_id AND h.withdrawal_until IS NOT NULL '
            'AND m.recorded_on>=h.event_date AND m.recorded_on<=h.withdrawal_until)'))
        .first['v']);
    final out = dbl(
        (await db.rawQuery('SELECT SUM(litres) AS v FROM inventory_movements'))
            .first['v']);
    return {
      'produced': produced,
      'withheld': withheld,
      'out': out,
      'available': produced - withheld - out
    };
  }

  Future<void> addMovement({
    required String date,
    required String type,
    required double litres,
    String? note,
  }) async {
    await (await _db).insert('inventory_movements', {
      'id': _uuid.v4(),
      'movement_date': date,
      'movement_type': type,
      'litres': litres,
      'note': note,
      'created_at': _now(),
    });
    inventoryRevision.value++;
  }

  Future<List<Rec>> movements({int limit = 100}) async =>
      (await _db).query('inventory_movements',
          orderBy: 'movement_date DESC, created_at DESC', limit: limit);

  Future<List<Rec>> movementTotals() async => (await _db).rawQuery(
      'SELECT movement_type AS t, SUM(litres) AS l FROM inventory_movements GROUP BY movement_type');

  Future<void> deleteMovement(String id) async {
    await (await _db).delete('inventory_movements',
        where: 'id=? AND sale_id IS NULL', whereArgs: [id]);
    inventoryRevision.value++;
  }

  // ------------------------------------------------------------- finance
  Future<Map<String, double>> finance(String from, String to) async {
    final db = await _db;
    Future<double> one(String sql, List<Object?> a) async =>
        dbl((await db.rawQuery(sql, a)).first['v']);
    final revenue = await one(
        'SELECT SUM(total_amount) AS v FROM milk_sales WHERE sold_on>=? AND sold_on<=?',
        [from, to]);
    final cash = await one(
        'SELECT SUM(amount) AS v FROM payments WHERE paid_on>=? AND paid_on<=?',
        [from, to]);
    final spent = await one(
        'SELECT SUM(amount) AS v FROM expenses WHERE spent_on>=? AND spent_on<=?',
        [from, to]);
    final litresSold = await one(
        'SELECT SUM(litres) AS v FROM milk_sales WHERE sold_on>=? AND sold_on<=?',
        [from, to]);
    return {
      'revenue': revenue,
      'cash': cash,
      'expenses': spent,
      'result': revenue - spent,
      'litresSold': litresSold,
      'outstanding': await totalOutstanding(),
    };
  }

  Future<double> totalOutstanding() async {
    final db = await _db;
    final s = dbl(
        (await db.rawQuery('SELECT SUM(total_amount) AS v FROM milk_sales'))
            .first['v']);
    final p = dbl((await db.rawQuery('SELECT SUM(amount) AS v FROM payments'))
        .first['v']);
    return s - p;
  }

  Future<int> activeCowCount() async =>
      Sqflite.firstIntValue(await (await _db)
          .rawQuery('SELECT COUNT(*) FROM cows WHERE is_archived=0')) ??
      0;

  Future<List<Rec>> salesByCustomer(String from, String to) async =>
      (await _db).rawQuery(
          'SELECT c.name AS name, SUM(s.litres) AS litres, SUM(s.total_amount) AS total '
          'FROM milk_sales s JOIN customers c ON c.id=s.customer_id '
          'WHERE s.sold_on>=? AND s.sold_on<=? GROUP BY c.id ORDER BY total DESC',
          [from, to]);

  Future<
      List<
          Rec>> productionByCow(String from, String to) async => (await _db).rawQuery(
      'SELECT c.name AS name, SUM(m.litres) AS litres, COUNT(DISTINCT m.recorded_on) AS days '
      'FROM milk_records m JOIN cows c ON c.id=m.cow_id '
      'WHERE m.recorded_on>=? AND m.recorded_on<=? GROUP BY c.id ORDER BY litres DESC',
      [from, to]);
}
