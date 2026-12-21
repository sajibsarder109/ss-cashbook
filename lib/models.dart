/// SS CashBook data model + pure business logic (unit-tested).
/// Money is stored as double taka, rounded to 2 decimals on write.
library;

double r2(double v) => (v * 100).roundToDouble() / 100;

String newId() =>
    DateTime.now().microsecondsSinceEpoch.toRadixString(36) +
    (DateTime.now().millisecond * 7919 % 100000).toString();

enum TxnKind { income, expense, transfer }

enum AccountType { cash, bank, bkash, nagad, rocket, other }

class Account {
  String id, name;
  AccountType type;
  double opening;
  Account(
      {required this.id,
      required this.name,
      this.type = AccountType.cash,
      this.opening = 0});
  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'type': type.name, 'opening': opening};
  factory Account.fromJson(Map j) => Account(
      id: j['id'] as String,
      name: j['name'] as String? ?? '',
      type: AccountType.values.firstWhere((e) => e.name == j['type'],
          orElse: () => AccountType.cash),
      opening: (j['opening'] as num?)?.toDouble() ?? 0);
}

class Category {
  String id, name, icon;
  bool isIncome;
  Category(
      {required this.id,
      required this.name,
      this.icon = '•',
      this.isIncome = false});
  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'icon': icon, 'isIncome': isIncome};
  factory Category.fromJson(Map j) => Category(
      id: j['id'] as String,
      name: j['name'] as String? ?? '',
      icon: j['icon'] as String? ?? '•',
      isIncome: j['isIncome'] == true);
}

class Txn {
  String id;
  TxnKind kind;
  double amount;
  String accountId;
  String? toAccountId; // transfer destination
  String? categoryId;
  DateTime date;
  String note;
  String source; // manual | pos | purchase | recurring | loan | baki | supplier
  String? refId; // sale/purchase/loan id
  Txn(
      {required this.id,
      required this.kind,
      required this.amount,
      required this.accountId,
      this.toAccountId,
      this.categoryId,
      required this.date,
      this.note = '',
      this.source = 'manual',
      this.refId});
  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'amount': amount,
        'accountId': accountId,
        'toAccountId': toAccountId,
        'categoryId': categoryId,
        'date': date.toIso8601String(),
        'note': note,
        'source': source,
        'refId': refId,
      };
  factory Txn.fromJson(Map j) => Txn(
      id: j['id'] as String,
      kind: TxnKind.values.firstWhere((e) => e.name == j['kind'],
          orElse: () => TxnKind.expense),
      amount: (j['amount'] as num?)?.toDouble() ?? 0,
      accountId: j['accountId'] as String? ?? '',
      toAccountId: j['toAccountId'] as String?,
      categoryId: j['categoryId'] as String?,
      date: DateTime.tryParse(j['date'] as String? ?? '') ?? DateTime.now(),
      note: j['note'] as String? ?? '',
      source: j['source'] as String? ?? 'manual',
      refId: j['refId'] as String?);
}

class Budget {
  String id;
  String? categoryId; // null = overall
  double limit;
  String period; // monthly | weekly
  Budget(
      {required this.id,
      this.categoryId,
      required this.limit,
      this.period = 'monthly'});
  Map<String, dynamic> toJson() =>
      {'id': id, 'categoryId': categoryId, 'limit': limit, 'period': period};
  factory Budget.fromJson(Map j) => Budget(
      id: j['id'] as String,
      categoryId: j['categoryId'] as String?,
      limit: (j['limit'] as num?)?.toDouble() ?? 0,
      period: j['period'] as String? ?? 'monthly');
}

class Goal {
  String id, name;
  double target, saved;
  DateTime? deadline;
  Goal(
      {required this.id,
      required this.name,
      required this.target,
      this.saved = 0,
      this.deadline});
  double get progress => target <= 0 ? 0 : (saved / target).clamp(0, 1);
  int? get daysLeft => deadline?.difference(DateTime.now()).inDays;
  double? get dailyNeeded {
    final d = daysLeft;
    if (d == null || d <= 0 || saved >= target) return null;
    return r2((target - saved) / d);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'target': target,
        'saved': saved,
        'deadline': deadline?.toIso8601String()
      };
  factory Goal.fromJson(Map j) => Goal(
      id: j['id'] as String,
      name: j['name'] as String? ?? '',
      target: (j['target'] as num?)?.toDouble() ?? 0,
      saved: (j['saved'] as num?)?.toDouble() ?? 0,
      deadline: DateTime.tryParse(j['deadline'] as String? ?? ''));
}

class RecurringBill {
  String id, name;
  double amount;
  int dayOfMonth;
  String accountId;
  String? categoryId;
  bool active;
  String lastGenerated; // yyyy-MM
  RecurringBill(
      {required this.id,
      required this.name,
      required this.amount,
      required this.dayOfMonth,
      required this.accountId,
      this.categoryId,
      this.active = true,
      this.lastGenerated = ''});
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'amount': amount,
        'dayOfMonth': dayOfMonth,
        'accountId': accountId,
        'categoryId': categoryId,
        'active': active,
        'lastGenerated': lastGenerated
      };
  factory RecurringBill.fromJson(Map j) => RecurringBill(
      id: j['id'] as String,
      name: j['name'] as String? ?? '',
      amount: (j['amount'] as num?)?.toDouble() ?? 0,
      dayOfMonth: (j['dayOfMonth'] as num?)?.toInt() ?? 1,
      accountId: j['accountId'] as String? ?? '',
      categoryId: j['categoryId'] as String?,
      active: j['active'] != false,
      lastGenerated: j['lastGenerated'] as String? ?? '');
}

/// Udhar-pawna: lent (given=true, receivable) or borrowed.
class Loan {
  String id, person;
  bool given;
  double amount, repaid;
  DateTime date;
  DateTime? dueDate;
  String note;
  Loan(
      {required this.id,
      required this.person,
      required this.given,
      required this.amount,
      this.repaid = 0,
      required this.date,
      this.dueDate,
      this.note = ''});
  double get outstanding => r2(amount - repaid);
  bool get isOverdue =>
      outstanding > 0 &&
      dueDate != null &&
      dueDate!.isBefore(DateTime.now());
  Map<String, dynamic> toJson() => {
        'id': id,
        'person': person,
        'given': given,
        'amount': amount,
        'repaid': repaid,
        'date': date.toIso8601String(),
        'dueDate': dueDate?.toIso8601String(),
        'note': note
      };
  factory Loan.fromJson(Map j) => Loan(
      id: j['id'] as String,
      person: j['person'] as String? ?? '',
      given: j['given'] == true,
      amount: (j['amount'] as num?)?.toDouble() ?? 0,
      repaid: (j['repaid'] as num?)?.toDouble() ?? 0,
      date: DateTime.tryParse(j['date'] as String? ?? '') ?? DateTime.now(),
      dueDate: DateTime.tryParse(j['dueDate'] as String? ?? ''),
      note: j['note'] as String? ?? '');
}

class Party {
  // customer or supplier
  String id, name, phone, address;
  Party(
      {required this.id,
      required this.name,
      this.phone = '',
      this.address = ''});
  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'phone': phone, 'address': address};
  factory Party.fromJson(Map j) => Party(
      id: j['id'] as String,
      name: j['name'] as String? ?? '',
      phone: j['phone'] as String? ?? '',
      address: j['address'] as String? ?? '');
}

class Product {
  String id, name, unit;
  double buyPrice, sellPrice, stock, lowStockAt;
  Product(
      {required this.id,
      required this.name,
      this.unit = 'pcs',
      this.buyPrice = 0,
      this.sellPrice = 0,
      this.stock = 0,
      this.lowStockAt = 5});
  bool get isLowStock => stock <= lowStockAt;
  double get stockValue => r2(stock * buyPrice);
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'unit': unit,
        'buyPrice': buyPrice,
        'sellPrice': sellPrice,
        'stock': stock,
        'lowStockAt': lowStockAt
      };
  factory Product.fromJson(Map j) => Product(
      id: j['id'] as String,
      name: j['name'] as String? ?? '',
      unit: j['unit'] as String? ?? 'pcs',
      buyPrice: (j['buyPrice'] as num?)?.toDouble() ?? 0,
      sellPrice: (j['sellPrice'] as num?)?.toDouble() ?? 0,
      stock: (j['stock'] as num?)?.toDouble() ?? 0,
      lowStockAt: (j['lowStockAt'] as num?)?.toDouble() ?? 5);
}

class SaleItem {
  String productId, name;
  double qty, price, cost;
  SaleItem(
      {required this.productId,
      required this.name,
      required this.qty,
      required this.price,
      this.cost = 0});
  double get lineTotal => r2(qty * price);
  Map<String, dynamic> toJson() => {
        'productId': productId,
        'name': name,
        'qty': qty,
        'price': price,
        'cost': cost
      };
  factory SaleItem.fromJson(Map j) => SaleItem(
      productId: j['productId'] as String? ?? '',
      name: j['name'] as String? ?? '',
      qty: (j['qty'] as num?)?.toDouble() ?? 0,
      price: (j['price'] as num?)?.toDouble() ?? 0,
      cost: (j['cost'] as num?)?.toDouble() ?? 0);
}

/// A sale (POS or manual) or purchase record with due tracking.
class Trade {
  String id;
  bool isSale;
  String? partyId;
  String partyName;
  List<SaleItem> items;
  double discount, paid;
  DateTime date;
  String note;
  Trade(
      {required this.id,
      required this.isSale,
      this.partyId,
      this.partyName = '',
      required this.items,
      this.discount = 0,
      this.paid = 0,
      required this.date,
      this.note = ''});
  double get subtotal => r2(items.fold(0.0, (s, i) => s + i.lineTotal));
  double get total => r2(subtotal - discount);
  double get due => r2(total - paid);
  double get costTotal => r2(items.fold(0.0, (s, i) => s + i.qty * i.cost));
  double get profit => isSale ? r2(total - costTotal) : 0;
  Map<String, dynamic> toJson() => {
        'id': id,
        'isSale': isSale,
        'partyId': partyId,
        'partyName': partyName,
        'items': items.map((e) => e.toJson()).toList(),
        'discount': discount,
        'paid': paid,
        'date': date.toIso8601String(),
        'note': note
      };
  factory Trade.fromJson(Map j) => Trade(
      id: j['id'] as String,
      isSale: j['isSale'] == true,
      partyId: j['partyId'] as String?,
      partyName: j['partyName'] as String? ?? '',
      items: ((j['items'] as List?) ?? [])
          .map((e) => SaleItem.fromJson(e as Map))
          .toList(),
      discount: (j['discount'] as num?)?.toDouble() ?? 0,
      paid: (j['paid'] as num?)?.toDouble() ?? 0,
      date: DateTime.tryParse(j['date'] as String? ?? '') ?? DateTime.now(),
      note: j['note'] as String? ?? '');
}

/// Whole app state.
class CashData {
  List<Account> accounts = [];
  List<Category> categories = [];
  List<Txn> txns = [];
  List<Budget> budgets = [];
  List<Goal> goals = [];
  List<RecurringBill> bills = [];
  List<Loan> loans = [];
  List<Party> customers = [];
  List<Party> suppliers = [];
  List<Product> products = [];
  List<Trade> trades = [];

  Map<String, dynamic> toJson() => {
        'version': 1,
        'accounts': accounts.map((e) => e.toJson()).toList(),
        'categories': categories.map((e) => e.toJson()).toList(),
        'txns': txns.map((e) => e.toJson()).toList(),
        'budgets': budgets.map((e) => e.toJson()).toList(),
        'goals': goals.map((e) => e.toJson()).toList(),
        'bills': bills.map((e) => e.toJson()).toList(),
        'loans': loans.map((e) => e.toJson()).toList(),
        'customers': customers.map((e) => e.toJson()).toList(),
        'suppliers': suppliers.map((e) => e.toJson()).toList(),
        'products': products.map((e) => e.toJson()).toList(),
        'trades': trades.map((e) => e.toJson()).toList(),
      };

  static CashData fromJson(Map j) {
    final d = CashData();
    List<T> parse<T>(String key, T Function(Map) f) =>
        ((j[key] as List?) ?? []).map((e) => f(e as Map)).toList();
    d.accounts = parse('accounts', Account.fromJson);
    d.categories = parse('categories', Category.fromJson);
    d.txns = parse('txns', Txn.fromJson);
    d.budgets = parse('budgets', Budget.fromJson);
    d.goals = parse('goals', Goal.fromJson);
    d.bills = parse('bills', RecurringBill.fromJson);
    d.loans = parse('loans', Loan.fromJson);
    d.customers = parse('customers', Party.fromJson);
    d.suppliers = parse('suppliers', Party.fromJson);
    d.products = parse('products', Product.fromJson);
    d.trades = parse('trades', Trade.fromJson);
    return d;
  }

  static CashData defaults() {
    final d = CashData();
    d.accounts = [
      Account(id: 'acc_cash', name: 'নগদ ক্যাশ', type: AccountType.cash),
      Account(id: 'acc_bank', name: 'ব্যাংক', type: AccountType.bank),
      Account(id: 'acc_bkash', name: 'বিকাশ', type: AccountType.bkash),
      Account(id: 'acc_nagad', name: 'নগদ (মোবাইল)', type: AccountType.nagad),
      Account(id: 'acc_rocket', name: 'রকেট', type: AccountType.rocket),
    ];
    d.categories = [
      Category(id: 'cat_bazar', name: 'বাজার', icon: '🛒'),
      Category(id: 'cat_bhara', name: 'বাসা ভাড়া', icon: '🏠'),
      Category(id: 'cat_jataiat', name: 'যাতায়াত', icon: '🚌'),
      Category(id: 'cat_khabar', name: 'খাবার', icon: '🍽'),
      Category(id: 'cat_bill', name: 'বিল (বিদ্যুৎ/ইন্টারনেট)', icon: '💡'),
      Category(id: 'cat_oshudh', name: 'ওষুধ/চিকিৎসা', icon: '💊'),
      Category(id: 'cat_shopping', name: 'কেনাকাটা', icon: '🛍'),
      Category(id: 'cat_shikkha', name: 'শিক্ষা', icon: '📚'),
      Category(id: 'cat_business_exp', name: 'ব্যবসার খরচ', icon: '🏪'),
      Category(id: 'cat_other_exp', name: 'অন্যান্য খরচ', icon: '📦'),
      Category(id: 'cat_salary', name: 'বেতন', icon: '💼', isIncome: true),
      Category(id: 'cat_business_inc', name: 'ব্যবসার আয়', icon: '🏪', isIncome: true),
      Category(id: 'cat_sales', name: 'বিক্রি', icon: '🧾', isIncome: true),
      Category(id: 'cat_other_inc', name: 'অন্যান্য আয়', icon: '💰', isIncome: true),
    ];
    return d;
  }
}

// ---------- Pure logic ----------

double accountBalance(CashData d, String accountId) {
  var bal = 0.0;
  for (final a in d.accounts) {
    if (a.id == accountId) bal += a.opening;
  }
  for (final t in d.txns) {
    if (t.kind == TxnKind.income && t.accountId == accountId) bal += t.amount;
    if (t.kind == TxnKind.expense && t.accountId == accountId) bal -= t.amount;
    if (t.kind == TxnKind.transfer) {
      if (t.accountId == accountId) bal -= t.amount;
      if (t.toAccountId == accountId) bal += t.amount;
    }
  }
  return r2(bal);
}

double totalBalance(CashData d) =>
    r2(d.accounts.fold(0.0, (s, a) => s + accountBalance(d, a.id)));

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
bool sameMonth(DateTime a, DateTime b) => a.year == b.year && a.month == b.month;

double sumKind(CashData d, TxnKind kind, bool Function(Txn) where) => r2(d.txns
    .where((t) => t.kind == kind && where(t))
    .fold(0.0, (s, t) => s + t.amount));

/// Budget spent in current period (monthly = this month, weekly = last 7d
/// window starting Monday). Returns (spent, fraction, nearLimit>=80%).
({double spent, double fraction, bool nearLimit, bool over}) budgetStatus(
    CashData d, Budget b, DateTime now) {
  bool inPeriod(DateTime date) {
    if (b.period == 'weekly') {
      final monday = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: now.weekday - 1));
      return !date.isBefore(monday) &&
          date.isBefore(monday.add(const Duration(days: 7)));
    }
    return sameMonth(date, now);
  }

  final spent = sumKind(
      d,
      TxnKind.expense,
      (t) =>
          inPeriod(t.date) &&
          (b.categoryId == null || t.categoryId == b.categoryId));
  final fraction = b.limit <= 0 ? 0.0 : spent / b.limit;
  return (
    spent: spent,
    fraction: fraction,
    nearLimit: fraction >= 0.8 && fraction < 1,
    over: fraction >= 1
  );
}

double customerDue(CashData d, String customerId) => r2(d.trades
    .where((t) => t.isSale && t.partyId == customerId)
    .fold(0.0, (s, t) => s + t.due));

double supplierDue(CashData d, String supplierId) => r2(d.trades
    .where((t) => !t.isSale && t.partyId == supplierId)
    .fold(0.0, (s, t) => s + t.due));

double totalReceivable(CashData d) =>
    r2(d.customers.fold(0.0, (s, c) => s + customerDue(d, c.id)) +
        d.loans.where((l) => l.given).fold(0.0, (s, l) => s + l.outstanding));

double totalPayable(CashData d) =>
    r2(d.suppliers.fold(0.0, (s, c) => s + supplierDue(d, c.id)) +
        d.loans.where((l) => !l.given).fold(0.0, (s, l) => s + l.outstanding));

/// Apply a POS sale: decrement stock, record trade, add income txn for
/// paid part. Returns receipt text. Throws StateError on insufficient stock
/// when [allowNegativeStock] is false.
String applySale(CashData d, Trade sale,
    {required String accountId, bool allowNegativeStock = false}) {
  for (final item in sale.items) {
    final p = d.products.where((e) => e.id == item.productId).firstOrNull;
    if (p != null && !allowNegativeStock && p.stock < item.qty) {
      throw StateError('স্টক কম: ${p.name} (আছে ${p.stock})');
    }
  }
  for (final item in sale.items) {
    final p = d.products.where((e) => e.id == item.productId).firstOrNull;
    if (p != null) p.stock = r2(p.stock - item.qty);
  }
  d.trades.add(sale);
  if (sale.paid > 0) {
    d.txns.add(Txn(
        id: newId(),
        kind: TxnKind.income,
        amount: sale.paid,
        accountId: accountId,
        categoryId: 'cat_sales',
        date: sale.date,
        note: 'বিক্রি${sale.partyName.isEmpty ? '' : ' - ${sale.partyName}'}',
        source: 'pos',
        refId: sale.id));
  }
  return receiptText(sale);
}

/// Apply a purchase: increase stock, record trade, expense txn for paid.
void applyPurchase(CashData d, Trade purchase, {required String accountId}) {
  for (final item in purchase.items) {
    final p = d.products.where((e) => e.id == item.productId).firstOrNull;
    if (p != null) {
      p.stock = r2(p.stock + item.qty);
      if (item.price > 0) p.buyPrice = item.price;
    }
  }
  d.trades.add(purchase);
  if (purchase.paid > 0) {
    d.txns.add(Txn(
        id: newId(),
        kind: TxnKind.expense,
        amount: purchase.paid,
        accountId: accountId,
        categoryId: 'cat_business_exp',
        date: purchase.date,
        note:
            'ক্রয়${purchase.partyName.isEmpty ? '' : ' - ${purchase.partyName}'}',
        source: 'purchase',
        refId: purchase.id));
  }
}

String receiptText(Trade t) {
  final b = StringBuffer()
    ..writeln('🧾 SS CashBook রসিদ')
    ..writeln(t.isSale ? 'বিক্রি' : 'ক্রয়')
    ..writeln(
        'তারিখ: ${t.date.day}/${t.date.month}/${t.date.year}');
  if (t.partyName.isNotEmpty) {
    b.writeln('${t.isSale ? 'কাস্টমার' : 'সাপ্লায়ার'}: ${t.partyName}');
  }
  b.writeln('----------------');
  for (final i in t.items) {
    b.writeln('${i.name} x${_num(i.qty)} = ৳${_num(i.lineTotal)}');
  }
  b.writeln('----------------');
  b.writeln('মোট: ৳${_num(t.subtotal)}');
  if (t.discount > 0) b.writeln('ছাড়: ৳${_num(t.discount)}');
  b.writeln('সর্বমোট: ৳${_num(t.total)}');
  b.writeln('পরিশোধ: ৳${_num(t.paid)}');
  if (t.due > 0) b.writeln('বাকি: ৳${_num(t.due)}');
  return b.toString().trim();
}

String _num(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

/// Profit/loss for a month: sales total - cost - business expenses
/// (expense txns not from purchases, to avoid double counting stock buys).
({double sales, double cost, double expenses, double profit}) profitLoss(
    CashData d, DateTime month) {
  final salesTrades =
      d.trades.where((t) => t.isSale && sameMonth(t.date, month));
  final sales = r2(salesTrades.fold(0.0, (s, t) => s + t.total));
  final cost = r2(salesTrades.fold(0.0, (s, t) => s + t.costTotal));
  final expenses = sumKind(
      d,
      TxnKind.expense,
      (t) =>
          sameMonth(t.date, month) &&
          t.source != 'purchase' &&
          t.categoryId == 'cat_business_exp');
  return (
    sales: sales,
    cost: cost,
    expenses: expenses,
    profit: r2(sales - cost - expenses)
  );
}

/// Generate due recurring-bill expense entries for [now]'s month.
/// Returns number generated. Idempotent per month via lastGenerated.
int generateRecurring(CashData d, DateTime now) {
  var made = 0;
  final key = '${now.year}-${now.month.toString().padLeft(2, '0')}';
  for (final bill in d.bills) {
    if (!bill.active || bill.lastGenerated == key) continue;
    if (now.day < bill.dayOfMonth) continue;
    final lastDay = DateTime(now.year, now.month + 1, 0).day;
    final day = bill.dayOfMonth.clamp(1, lastDay);
    d.txns.add(Txn(
        id: newId(),
        kind: TxnKind.expense,
        amount: bill.amount,
        accountId: bill.accountId,
        categoryId: bill.categoryId,
        date: DateTime(now.year, now.month, day),
        note: bill.name,
        source: 'recurring',
        refId: bill.id));
    bill.lastGenerated = key;
    made++;
  }
  return made;
}

Map<String, double> categoryTotals(
    CashData d, TxnKind kind, DateTime month) {
  final out = <String, double>{};
  for (final t in d.txns) {
    if (t.kind != kind || !sameMonth(t.date, month)) continue;
    final key = t.categoryId ?? 'none';
    out[key] = r2((out[key] ?? 0) + t.amount);
  }
  return out;
}

/// Last [months] months income/expense pairs, oldest first.
List<({DateTime month, double income, double expense})> monthlySeries(
    CashData d, DateTime now, int months) {
  return List.generate(months, (i) {
    final m = DateTime(now.year, now.month - (months - 1 - i));
    return (
      month: m,
      income: sumKind(d, TxnKind.income, (t) => sameMonth(t.date, m)),
      expense: sumKind(d, TxnKind.expense, (t) => sameMonth(t.date, m)),
    );
  });
}

String _csvCell(String s) =>
    s.contains(',') || s.contains('"') || s.contains('\n')
        ? '"${s.replaceAll('"', '""')}"'
        : s;

String transactionsCsv(CashData d) {
  final accName = {for (final a in d.accounts) a.id: a.name};
  final catName = {for (final c in d.categories) c.id: c.name};
  final sorted = [...d.txns]..sort((a, b) => a.date.compareTo(b.date));
  final b = StringBuffer('date,kind,amount,account,to_account,category,note,source\n');
  for (final t in sorted) {
    b.writeln([
      t.date.toIso8601String().substring(0, 10),
      t.kind.name,
      t.amount.toStringAsFixed(2),
      _csvCell(accName[t.accountId] ?? t.accountId),
      _csvCell(accName[t.toAccountId] ?? ''),
      _csvCell(catName[t.categoryId] ?? ''),
      _csvCell(t.note),
      t.source,
    ].join(','));
  }
  return b.toString();
}

/// Bengali digit formatting with lakh-style grouping: ৳১,২৩,৪৫৬
String taka(double v, {bool bengaliDigits = true}) {
  final neg = v < 0;
  final abs = v.abs();
  final whole = abs.floor();
  final paisa = ((abs - whole) * 100).round();
  var s = whole.toString();
  if (s.length > 3) {
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    s = '${parts.join(',')},$last3';
  }
  var out = paisa > 0 ? '$s.${paisa.toString().padLeft(2, '0')}' : s;
  if (bengaliDigits) {
    const bn = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
    out = out.split('').map((c) {
      final n = int.tryParse(c);
      return n == null ? c : bn[n];
    }).join();
  }
  return '${neg ? '-' : ''}৳$out';
}
