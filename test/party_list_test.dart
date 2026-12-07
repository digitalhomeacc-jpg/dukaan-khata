import 'package:dukaan_khata/accounting/ledger_repo.dart';
import 'package:dukaan_khata/accounting/models.dart';
import 'package:dukaan_khata/accounting/reports.dart';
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
}
