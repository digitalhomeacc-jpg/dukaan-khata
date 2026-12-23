import 'package:dukaan_khata/accounting/ledger_repo.dart';
import 'package:dukaan_khata/accounting/models.dart';
import 'package:dukaan_khata/accounting/reports.dart';
import 'package:dukaan_khata/accounting/voucher_service.dart';
import 'package:dukaan_khata/core/audit.dart';
import 'package:dukaan_khata/core/money.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

void main() {
  test('customer list export: page-number order, nil balances left out', () async {
    final db = await openTestDb('pl');
    final lr = LedgerRepo(db, 'pl');
    Future<void> c(String n, String? page, int bal) =>
        lr.create(name: n, group: LedgerGroup.customer, pageNo: page, openingBalance: bal);
    await c('Zero', '2', 0);
    await c('Eleven', '11', 500);
    await c('Two', '2', 300);
    await c('Ten', '10', -200); // advance
    await c('NoPage', null, 100);
    await c('One', '1/2', 50);
    final t = await Reports(db, 'pl', (k) => k).partyList(LedgerGroup.customer);
    expect([for (final r in t.rows) r[1]], ['One', 'Two', 'Ten', 'Eleven', 'NoPage']);
    expect(t.rows[2][2], '');
    expect(t.totals![2], Money.fmt(950));
    expect(t.totals![3], Money.fmt(200));
    expect(t.rows[2][3], Money.fmt(200));
    await db.close();
  });

  test('pending since date: dates the opening for the days count, changes no balance', () async {
    final keep = Books.start;
    Books.start = isoDate(DateTime.now().subtract(const Duration(days: 10)));
    AuditLog.actor = const Actor(userId: 'u', name: 'Owner', isOwner: true);
    try {
      final db = await openTestDb('ps');
      final lr = LedgerRepo(db, 'ps');
      final id = await lr.create(name: 'Old due', group: LedgerGroup.customer, openingBalance: 2000000);
      expect((await lr.daysUnpaid())[id], 10);
      final since = isoDate(DateTime.now().subtract(const Duration(days: 200)));
      await lr.setOpeningSince(id, 'Old due', since);
      expect(await lr.openingSince(id), since);
      expect((await lr.daysUnpaid())[id], 200);
      expect(await lr.balanceAt(id), 2000000);
      // bill-wise pending dates the opening by it too
      final st = await lr.statement(id);
      expect(pendingBills(st, since).single.date, since);
      // the oldest-dues list counts the days from it
      final out = await Reports(db, 'ps', (k) => k).outstanding(LedgerGroup.customer);
      expect(out.rows.single[4], '200');
      // cleared → back to the books start
      await lr.setOpeningSince(id, 'Old due', null);
      expect(await lr.openingSince(id), isNull);
      expect((await lr.daysUnpaid())[id], 10);
      await db.close();
    } finally {
      Books.start = keep;
    }
  });
}
