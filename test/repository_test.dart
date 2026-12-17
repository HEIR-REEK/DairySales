import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:dairytrack/core/local_database.dart';
import 'package:dairytrack/core/repository.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  final r = Repo.i;

  setUp(() async {
    final db = await openDatabase(inMemoryDatabasePath,
        version: 2,
        onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
        onCreate: LocalDatabase.createSchema);
    LocalDatabase.instance.useForTesting(db);
  });
  tearDown(() => LocalDatabase.instance.close());

  Future<String> cow(String name, String code) =>
      r.saveCow({'name': name, 'code': code, 'status': 'lactating'});

  test('cow codes are unique and auto-increment', () async {
    expect(await r.nextCowCode(), 'COW-001');
    await cow('Daisy', 'COW-001');
    expect(await r.nextCowCode(), 'COW-002');
    expect(() => cow('Other', 'COW-001'), throwsA(anything));
  });

  test('milk totals per session and day; blank removes, zero is kept', () async {
    final a = await cow('Daisy', 'COW-001');
    final b = await cow('Bella', 'COW-002');
    await r.saveMilk('2026-12-17', 'morning', {a: 5, b: 6});
    await r.saveMilk('2026-12-17', 'evening', {a: 5, b: 0});
    var t = await r.dayTotals('2026-12-17');
    expect(t['morning'], 11);
    expect(t['evening'], 5);
    expect(t['total'], 16);
    // correction updates, not duplicates
    await r.saveMilk('2026-12-17', 'morning', {a: 7, b: null});
    t = await r.dayTotals('2026-12-17');
    expect(t['morning'], 7);
    expect((await r.milkFor('2026-12-17', 'evening')).containsKey(b), isTrue);
  });

  test('price history: old sales keep their price snapshot', () async {
    final c = await r.saveCustomer({'name': 'Brookside', 'type': 'Milk industry'},
        price: 48, effectiveFrom: '2026-01-01');
    final cowId = await cow('Daisy', 'COW-001');
    await r.saveMilk('2026-12-15', 'morning', {cowId: 300});
    await r.addSale(customerId: c, date: '2026-12-15', litres: 80);
    await r.setPrice(c, 50, '2026-12-17');
    await r.addSale(customerId: c, date: '2026-12-17', litres: 120);
    final sales = await r.sales(customerId: c);
    final byDate = {for (final s in sales) s['sold_on']: s};
    expect(byDate['2026-12-15']!['price_per_litre'], 48);
    expect(byDate['2026-12-15']!['total_amount'], 3840);
    expect(byDate['2026-12-17']!['price_per_litre'], 50);
    expect(byDate['2026-12-17']!['total_amount'], 6000);
    expect(await r.priceOn(c, '2026-12-16'), 48);
    expect(() => r.setPrice(c, 45, '2026-06-01'), throwsArgumentError);
  });

  test('balance = sales - payments; deleting a sale returns stock', () async {
    final c = await r.saveCustomer({'name': 'Shop', 'type': 'Local shop'}, price: 50, effectiveFrom: '2026-01-01');
    final cowId = await cow('Daisy', 'COW-001');
    await r.saveMilk('2026-12-17', 'morning', {cowId: 100});
    final sale = await r.addSale(customerId: c, date: '2026-12-17', litres: 20);
    await r.addPayment(customerId: c, amount: 600, date: '2026-12-17', method: 'cash');
    final row = await r.customer(c);
    expect((row!['sales'] as num) - (row['paid'] as num), 400);
    expect((await r.stock())['available'], 80);
    await r.deleteSale(sale);
    expect((await r.stock())['available'], 100);
  });

  test('milk from cows in a withdrawal window is not saleable', () async {
    final cowId = await cow('Daisy', 'COW-001');
    await r.saveMilk('2026-12-16', 'morning', {cowId: 10});
    await r.saveMilk('2026-12-18', 'morning', {cowId: 10});
    await r.saveMilk('2026-12-22', 'morning', {cowId: 10});
    await r.addHealth({'cow_id': cowId, 'event_type': 'treatment', 'event_date': '2026-12-17', 'withdrawal_until': '2026-12-20'});
    final s = await r.stock();
    expect(s['produced'], 30);
    expect(s['withheld'], 10); // only the 18th falls inside 17th..20th
    expect(s['available'], 20);
    expect((await r.withdrawalAlerts('2026-12-18')).length, 1);
    expect((await r.withdrawalAlerts('2026-12-21')).length, 0);
  });

  test('finance separates sales value from cash received', () async {
    final c = await r.saveCustomer({'name': 'Hotel', 'type': 'Hotel / restaurant'}, price: 55, effectiveFrom: '2026-01-01');
    await r.addSale(customerId: c, date: '2026-12-10', litres: 100);
    await r.addPayment(customerId: c, amount: 2000, date: '2026-12-11', method: 'mpesa', reference: 'ABC123');
    await r.addExpense(category: 'feeds', amount: 1500, date: '2026-12-12');
    final f = await r.finance('2026-12-01', '2026-12-31');
    expect(f['revenue'], 5500);
    expect(f['cash'], 2000);
    expect(f['expenses'], 1500);
    expect(f['result'], 4000);
    expect(f['outstanding'], 3500);
  });
}
