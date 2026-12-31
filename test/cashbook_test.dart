import 'package:flutter_test/flutter_test.dart';
import 'package:ss_cashbook/models.dart';
import 'package:ss_cashbook/update_checker.dart';

void main() {
  group('balances', () {
    test('account balance with income/expense/transfer', () {
      final d = CashData.defaults();
      d.accounts.first.opening = 1000;
      final cash = d.accounts[0].id;
      final bank = d.accounts[1].id;
      d.txns.addAll([
        Txn(id: '1', kind: TxnKind.income, amount: 500, accountId: cash, date: DateTime.now()),
        Txn(id: '2', kind: TxnKind.expense, amount: 200, accountId: cash, date: DateTime.now()),
        Txn(id: '3', kind: TxnKind.transfer, amount: 300, accountId: cash, toAccountId: bank, date: DateTime.now()),
      ]);
      expect(accountBalance(d, cash), 1000);
      expect(accountBalance(d, bank), 300);
      expect(totalBalance(d), 1300);
    });
  });

  group('budget', () {
    test('progress + near limit + over', () {
      final d = CashData.defaults();
      final now = DateTime(2026, 12, 15);
      d.txns.add(Txn(
          id: '1',
          kind: TxnKind.expense,
          amount: 850,
          accountId: d.accounts.first.id,
          categoryId: 'cat_bazar',
          date: now));
      final b = Budget(id: 'b', categoryId: 'cat_bazar', limit: 1000);
      final st = budgetStatus(d, b, now);
      expect(st.spent, 850);
      expect(st.nearLimit, isTrue);
      expect(st.over, isFalse);
      d.txns.add(Txn(
          id: '2',
          kind: TxnKind.expense,
          amount: 200,
          accountId: d.accounts.first.id,
          categoryId: 'cat_bazar',
          date: now));
      expect(budgetStatus(d, b, now).over, isTrue);
      // Other month does not count.
      expect(budgetStatus(d, b, DateTime(2026, 11, 15)).spent, 0);
    });
  });

  group('POS sale', () {
    test('stock decrement, due, profit, receipt', () {
      final d = CashData.defaults();
      d.customers.add(Party(id: 'c1', name: 'Rahim'));
      d.products.add(Product(
          id: 'p1', name: 'Chal', buyPrice: 60, sellPrice: 75, stock: 10));
      final sale = Trade(
          id: 's1',
          isSale: true,
          partyId: 'c1',
          partyName: 'Rahim',
          items: [
            SaleItem(productId: 'p1', name: 'Chal', qty: 4, price: 75, cost: 60)
          ],
          discount: 20,
          paid: 200,
          date: DateTime.now());
      final receipt =
          applySale(d, sale, accountId: d.accounts.first.id);
      expect(d.products.first.stock, 6);
      expect(sale.total, 280);
      expect(sale.due, 80);
      expect(customerDue(d, 'c1'), 80);
      expect(sale.profit, 40);
      expect(receipt, contains('বাকি: ৳80'));
      expect(accountBalance(d, d.accounts.first.id), 200);
    });

    test('insufficient stock throws', () {
      final d = CashData.defaults();
      d.products.add(Product(id: 'p1', name: 'Dal', sellPrice: 100, stock: 1));
      final sale = Trade(
          id: 's1',
          isSale: true,
          items: [SaleItem(productId: 'p1', name: 'Dal', qty: 5, price: 100)],
          paid: 500,
          date: DateTime.now());
      expect(() => applySale(d, sale, accountId: d.accounts.first.id),
          throwsStateError);
      expect(d.products.first.stock, 1);
    });

    test('purchase increases stock + supplier due', () {
      final d = CashData.defaults();
      d.suppliers.add(Party(id: 'sup1', name: 'Wholesale'));
      d.products.add(Product(id: 'p1', name: 'Tel', buyPrice: 180, sellPrice: 200, stock: 2));
      final purchase = Trade(
          id: 'b1',
          isSale: false,
          partyId: 'sup1',
          partyName: 'Wholesale',
          items: [SaleItem(productId: 'p1', name: 'Tel', qty: 10, price: 175)],
          paid: 1000,
          date: DateTime.now());
      applyPurchase(d, purchase, accountId: d.accounts.first.id);
      expect(d.products.first.stock, 12);
      expect(d.products.first.buyPrice, 175);
      expect(supplierDue(d, 'sup1'), 750);
    });
  });

  group('profit/loss', () {
    test('sales - cost - business expense', () {
      final d = CashData.defaults();
      final now = DateTime(2026, 12, 10);
      d.products.add(Product(id: 'p1', name: 'X', buyPrice: 50, sellPrice: 80, stock: 100));
      applySale(
          d,
          Trade(
              id: 's1',
              isSale: true,
              items: [SaleItem(productId: 'p1', name: 'X', qty: 10, price: 80, cost: 50)],
              paid: 800,
              date: now),
          accountId: d.accounts.first.id);
      d.txns.add(Txn(
          id: 'e1',
          kind: TxnKind.expense,
          amount: 100,
          accountId: d.accounts.first.id,
          categoryId: 'cat_business_exp',
          date: now));
      final pl = profitLoss(d, now);
      expect(pl.sales, 800);
      expect(pl.cost, 500);
      expect(pl.expenses, 100);
      expect(pl.profit, 200);
    });
  });

  group('recurring', () {
    test('generates once per month on/after due day', () {
      final d = CashData.defaults();
      d.bills.add(RecurringBill(
          id: 'bill1',
          name: 'Basa bhara',
          amount: 8000,
          dayOfMonth: 5,
          accountId: d.accounts.first.id,
          categoryId: 'cat_bhara'));
      expect(generateRecurring(d, DateTime(2026, 12, 3)), 0);
      expect(generateRecurring(d, DateTime(2026, 12, 5)), 1);
      expect(generateRecurring(d, DateTime(2026, 12, 20)), 0);
      expect(generateRecurring(d, DateTime(2027, 1, 6)), 1);
      expect(d.txns.length, 2);
    });
  });

  group('loans + receivable', () {
    test('outstanding totals', () {
      final d = CashData.defaults();
      d.loans.addAll([
        Loan(id: 'l1', person: 'A', given: true, amount: 1000, repaid: 400, date: DateTime.now()),
        Loan(id: 'l2', person: 'B', given: false, amount: 500, date: DateTime.now()),
      ]);
      expect(totalReceivable(d), 600);
      expect(totalPayable(d), 500);
    });
  });

  group('csv + taka', () {
    test('csv escaping', () {
      final d = CashData.defaults();
      d.txns.add(Txn(
          id: '1',
          kind: TxnKind.expense,
          amount: 123.5,
          accountId: d.accounts.first.id,
          categoryId: 'cat_bazar',
          date: DateTime(2026, 12, 1),
          note: 'bazar, "special"'));
      final csv = transactionsCsv(d);
      expect(csv, contains('date,kind,amount'));
      expect(csv, contains('"bazar, ""special"""'));
      expect(csv, contains('123.50'));
    });

    test('taka lakh grouping + bengali digits', () {
      expect(taka(123456), '৳১,২৩,৪৫৬');
      expect(taka(1000, bengaliDigits: false), '৳1,000');
      expect(taka(-500.5, bengaliDigits: false), '-৳500.50');
    });
  });

  group('json roundtrip', () {
    test('defaults survive', () {
      final d = CashData.defaults();
      d.txns.add(Txn(
          id: '1',
          kind: TxnKind.income,
          amount: 99,
          accountId: d.accounts.first.id,
          date: DateTime.now()));
      final back = CashData.fromJson(d.toJson());
      expect(back.accounts.length, 5);
      expect(back.txns.single.amount, 99);
      expect(back.categories.any((c) => c.id == 'cat_bazar'), isTrue);
    });
  });

  group('update checker', () {
    test('version + asset pick', () {
      expect(kAppVersion, '1.0.3');
      expect(isNewerVersion('1.1.0', kAppVersion), isTrue);
      final asset = pickApkAsset(
        const [
          UpdateAsset('SSCashBook-v1.1.0-arm64-v8a.apk', 'u', 1),
          UpdateAsset('SSCashBook-v1.1.0-x86_64.apk', 'u2', 1),
        ],
        version: '1.1.0',
        supportedAbis: ['arm64-v8a'],
      );
      expect(asset?.name, 'SSCashBook-v1.1.0-arm64-v8a.apk');
    });

    test('update popup snooze: পরে 3 days, cross 7 days', () {
      const now = 1000000000000;
      const day = 24 * 3600 * 1000;
      expect(kUpdateLaterSnoozeDays, 3);
      expect(kUpdateCrossSnoozeDays, 7);
      expect(updateSnoozeUntilMs(nowMs: now, days: kUpdateLaterSnoozeDays),
          now + 3 * day);
      expect(updateSnoozeUntilMs(nowMs: now, days: kUpdateCrossSnoozeDays),
          now + 7 * day);
      // Same version, snooze still running: auto popup suppressed.
      expect(
          shouldShowUpdatePopup(
              manual: false,
              nowMs: now + day,
              snoozeUntilMs: now + 3 * day,
              snoozedVersion: '1.0.4',
              latestVersion: '1.0.4'),
          isFalse);
      // Snooze expired: auto popup shows again.
      expect(
          shouldShowUpdatePopup(
              manual: false,
              nowMs: now + 3 * day,
              snoozeUntilMs: now + 3 * day,
              snoozedVersion: '1.0.4',
              latestVersion: '1.0.4'),
          isTrue);
      // Newer version than the snoozed one: shows immediately.
      expect(
          shouldShowUpdatePopup(
              manual: false,
              nowMs: now + day,
              snoozeUntilMs: now + 7 * day,
              snoozedVersion: '1.0.4',
              latestVersion: '1.0.5'),
          isTrue);
      // Manual check always shows, even inside a snooze.
      expect(
          shouldShowUpdatePopup(
              manual: true,
              nowMs: now + day,
              snoozeUntilMs: now + 7 * day,
              snoozedVersion: '1.0.4',
              latestVersion: '1.0.4'),
          isTrue);
      // No snooze recorded: auto popup shows.
      expect(
          shouldShowUpdatePopup(
              manual: false,
              nowMs: now,
              snoozeUntilMs: 0,
              snoozedVersion: '',
              latestVersion: '1.0.4'),
          isTrue);
    });

    test('update APK dest stays under the given (files) directory', () {
      // Regression: v1.0.0/v1.0.1 downloaded into app_flutter, which is
      // not a FileProvider root, so installApk threw on Sajib's phone.
      // The caller now passes getApplicationSupportDirectory() (the app
      // files dir, a configured files-path root); the helper must keep
      // the APK directly under that directory.
      expect(
        updateApkDestPath(
            '/data/data/com.sajibsarder.ss_cashbook/files',
            'SSCashBook-v1.0.2-arm64-v8a.apk'),
        '/data/data/com.sajibsarder.ss_cashbook/files/'
        'SSCashBook-v1.0.2-arm64-v8a.apk',
      );
    });
  });
}
