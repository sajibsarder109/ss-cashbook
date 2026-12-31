import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'models.dart';
import 'store.dart';
import 'update_checker.dart';

const _native = MethodChannel('ss_cashbook/native');

final store = CashStore();
bool get bn => store.bengali;
String tr(String en, String bnText) => bn ? bnText : en;
String tk(double v) => taka(v, bengaliDigits: bn);

const kGreen = Color(0xFF0E9F6E);
const kTeal = Color(0xFF0B7285);
const kRed = Color(0xFFE03131);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CashBookApp());
}

class CashBookApp extends StatefulWidget {
  const CashBookApp({super.key});
  @override
  State<CashBookApp> createState() => _CashBookAppState();
}

class _CashBookAppState extends State<CashBookApp> {
  bool _unlocked = false;
  @override
  void initState() {
    super.initState();
    store.addListener(_onStore);
    store.load();
  }

  void _onStore() => setState(() {});
  @override
  void dispose() {
    store.removeListener(_onStore);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = store.darkMode;
    final scheme = ColorScheme.fromSeed(
        seedColor: kGreen,
        brightness: dark ? Brightness.dark : Brightness.light);
    return MaterialApp(
      title: 'SS CashBook',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: Colors.transparent,
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          filled: true,
        ),
        filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)))),
      ),
      home: !store.loaded
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : (store.pin.isNotEmpty && !_unlocked)
              ? PinLockPage(onUnlock: () => setState(() => _unlocked = true))
              : const HomeShell(),
    );
  }
}

/// Liquid Glass background: gradient + soft color blobs.
class GlassBg extends StatelessWidget {
  final Widget child;
  const GlassBg({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF06231B), Color(0xFF0A2E33), Color(0xFF101820)]
              : const [Color(0xFFD9F5E7), Color(0xFFD3F0F2), Color(0xFFF2F7EE)],
        ),
      ),
      child: Stack(children: [
        Positioned(
            top: -60,
            right: -40,
            child: _blob(200, kGreen.withValues(alpha: dark ? .25 : .35))),
        Positioned(
            bottom: 80,
            left: -70,
            child: _blob(220, kTeal.withValues(alpha: dark ? .22 : .30))),
        child,
      ]),
    );
  }

  Widget _blob(double size, Color color) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
            child: const SizedBox.expand()),
      );
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  const GlassCard(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(16),
      this.onTap});
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(colors: [
          (dark ? Colors.white : Colors.white)
              .withValues(alpha: dark ? .08 : .55),
          (dark ? Colors.white : Colors.white)
              .withValues(alpha: dark ? .03 : .30),
        ]),
        border: Border.all(
            color: (dark ? Colors.white : Colors.white)
                .withValues(alpha: dark ? .14 : .65)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: dark ? .25 : .06),
              blurRadius: 18,
              offset: const Offset(0, 6))
        ],
      ),
      child: child,
    );
    return onTap == null
        ? card
        : InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: card);
  }
}

Widget sectionTitle(String text, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Row(children: [
        Expanded(
            child: Text(text,
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
        if (trailing != null) trailing,
      ]),
    );

void snack(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

Future<bool> confirmDialog(BuildContext context, String title,
    {String? body}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (_) => AlertDialog(
      title: Text(title),
      content: body == null ? null : Text(body),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('Cancel', 'বাতিল'))),
        FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Yes', 'হ্যাঁ'))),
      ],
    ),
  );
  return r == true;
}

class PinLockPage extends StatefulWidget {
  final VoidCallback onUnlock;
  const PinLockPage({super.key, required this.onUnlock});
  @override
  State<PinLockPage> createState() => _PinLockPageState();
}

class _PinLockPageState extends State<PinLockPage> {
  String entered = '';
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GlassBg(
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: GlassCard(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.lock, size: 44, color: kGreen),
                  const SizedBox(height: 10),
                  Text(tr('Enter PIN', 'PIN দিন'),
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                          4,
                          (i) => Container(
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 6),
                                width: 16,
                                height: 16,
                                decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: i < entered.length
                                        ? kGreen
                                        : Colors.grey.withValues(alpha: .35)),
                              ))),
                  const SizedBox(height: 20),
                  for (final row in [
                    ['1', '2', '3'],
                    ['4', '5', '6'],
                    ['7', '8', '9'],
                    ['', '0', '⌫']
                  ])
                    Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: row
                            .map((d) => Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: SizedBox(
                                    width: 72,
                                    height: 56,
                                    child: d.isEmpty
                                        ? const SizedBox()
                                        : OutlinedButton(
                                            onPressed: () {
                                              setState(() {
                                                if (d == '⌫') {
                                                  if (entered.isNotEmpty) {
                                                    entered = entered.substring(
                                                        0, entered.length - 1);
                                                  }
                                                } else if (entered.length <
                                                    4) {
                                                  entered += d;
                                                }
                                              });
                                              if (entered.length == 4) {
                                                if (entered == store.pin) {
                                                  widget.onUnlock();
                                                } else {
                                                  setState(() => entered = '');
                                                  snack(
                                                      context,
                                                      tr('Wrong PIN',
                                                          'ভুল PIN'));
                                                }
                                              }
                                            },
                                            child: Text(d,
                                                style: const TextStyle(
                                                    fontSize: 20)),
                                          ),
                                  ),
                                ))
                            .toList()),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (store.firstRun) {
        store.firstRun = false;
        showFirstRunSetup(context);
      }
      maybeAutoUpdateCheck(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      const DashboardPage(),
      const HisabPage(),
      const ReportPage(),
      const MorePage(),
    ];
    return Scaffold(
      body: GlassBg(child: SafeArea(child: pages[tab])),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kGreen,
        foregroundColor: Colors.white,
        onPressed: () => showAddEntry(context),
        icon: const Icon(Icons.add),
        label: Text(tr('Add Hisab', 'হিসাব যোগ')),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home),
              label: tr('Home', 'হোম')),
          NavigationDestination(
              icon: const Icon(Icons.receipt_long_outlined),
              selectedIcon: const Icon(Icons.receipt_long),
              label: tr('Hisab', 'হিসাব')),
          NavigationDestination(
              icon: const Icon(Icons.bar_chart_outlined),
              selectedIcon: const Icon(Icons.bar_chart),
              label: tr('Report', 'রিপোর্ট')),
          NavigationDestination(
              icon: const Icon(Icons.grid_view_outlined),
              selectedIcon: const Icon(Icons.grid_view),
              label: tr('More', 'আরও')),
        ],
      ),
    );
  }
}

Future<void> showFirstRunSetup(BuildContext context) async {
  final cashCtrl = TextEditingController();
  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: Text(tr('Welcome to SS CashBook', 'SS CashBook এ স্বাগতম')),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(tr(
            'All premium features are free & unlocked. Enter your current cash balance to start (you can change later).',
            'সব প্রিমিয়াম ফিচার ফ্রি ও আনলক করা। শুরুতে বর্তমান নগদ ব্যালেন্স দিন (পরে বদলানো যাবে)।')),
        const SizedBox(height: 14),
        TextField(
          controller: cashCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
              labelText: tr('Cash balance (৳)', 'নগদ ব্যালেন্স (৳)'),
              prefixText: '৳ '),
        ),
      ]),
      actions: [
        FilledButton(
          onPressed: () async {
            final v = double.tryParse(cashCtrl.text.trim()) ?? 0;
            await store.update(() {
              final cash = store.data.accounts
                  .where((a) => a.type == AccountType.cash)
                  .firstOrNull;
              if (cash != null) cash.opening = r2(v);
            });
            if (ctx.mounted) Navigator.pop(ctx);
          },
          child: Text(tr('Start', 'শুরু করুন')),
        ),
      ],
    ),
  );
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});
  @override
  Widget build(BuildContext context) {
    final d = store.data;
    final now = DateTime.now();
    final todayIn =
        sumKind(d, TxnKind.income, (t) => sameDay(t.date, now));
    final todayOut =
        sumKind(d, TxnKind.expense, (t) => sameDay(t.date, now));
    final monthIn =
        sumKind(d, TxnKind.income, (t) => sameMonth(t.date, now));
    final monthOut =
        sumKind(d, TxnKind.expense, (t) => sameMonth(t.date, now));
    final recent = [...d.txns]..sort((a, b) => b.date.compareTo(a.date));
    final lowStock = d.products.where((p) => p.isLowStock).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Row(children: [
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('SS CashBook', 'SS CashBook'),
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.w800)),
                  Text(tr('Hisab hok sohoj', 'হিসাব হোক সহজ'),
                      style: TextStyle(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: .65))),
                ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [kGreen, kTeal]),
                borderRadius: BorderRadius.circular(999)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.workspace_premium,
                  color: Colors.white, size: 16),
              const SizedBox(width: 4),
              Text(tr('Premium FREE', 'প্রিমিয়াম ফ্রি'),
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        GlassCard(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Total balance', 'মোট ব্যালেন্স'),
                    style: TextStyle(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: .65))),
                Text(tk(totalBalance(d)),
                    style: const TextStyle(
                        fontSize: 34, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                SizedBox(
                  height: 74,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: d.accounts.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (_, i) {
                      final a = d.accounts[i];
                      return Container(
                        width: 138,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            color: kGreen.withValues(alpha: .12)),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(a.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              const Spacer(),
                              Text(tk(accountBalance(d, a.id)),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800)),
                            ]),
                      );
                    },
                  ),
                ),
              ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
              child: _miniStat(context, tr('Today income', 'আজকের আয়'),
                  todayIn, kGreen, Icons.arrow_downward)),
          const SizedBox(width: 12),
          Expanded(
              child: _miniStat(context, tr('Today expense', 'আজকের খরচ'),
                  todayOut, kRed, Icons.arrow_upward)),
        ]),
        const SizedBox(height: 12),
        GlassCard(
          child: Row(children: [
            Expanded(
                child: _monthCol(tr('This month income', 'এ মাসের আয়'),
                    monthIn, kGreen)),
            Expanded(
                child: _monthCol(tr('This month expense', 'এ মাসের খরচ'),
                    monthOut, kRed)),
            Expanded(
                child: _monthCol(tr('Saved', 'জমা'), monthIn - monthOut,
                    monthIn - monthOut >= 0 ? kGreen : kRed)),
          ]),
        ),
        if (d.budgets.isNotEmpty) ...[
          sectionTitle(tr('Budget', 'বাজেট')),
          ...d.budgets.map((b) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: budgetTile(context, b),
              )),
        ],
        if (totalReceivable(d) > 0 || totalPayable(d) > 0) ...[
          sectionTitle(tr('Baki / Pawna', 'বাকি / পাওনা')),
          Row(children: [
            Expanded(
                child: _miniStat(context, tr('Receivable', 'পাবো'),
                    totalReceivable(d), kTeal, Icons.call_received)),
            const SizedBox(width: 12),
            Expanded(
                child: _miniStat(context, tr('Payable', 'দেবো'),
                    totalPayable(d), Colors.orange, Icons.call_made)),
          ]),
        ],
        if (lowStock.isNotEmpty) ...[
          sectionTitle(tr('Low stock alert', 'স্টক কম সতর্কতা')),
          GlassCard(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: lowStock
                    .map((p) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(children: [
                            const Icon(Icons.warning_amber,
                                color: Colors.orange, size: 18),
                            const SizedBox(width: 8),
                            Expanded(child: Text(p.name)),
                            Text('${p.stock} ${p.unit}'),
                          ]),
                        ))
                    .toList()),
          ),
        ],
        sectionTitle(tr('Quick actions', 'দ্রুত কাজ')),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          children: [
            _quick(context, Icons.point_of_sale, tr('POS Sale', 'POS বিক্রি'),
                () => pushPage(context, const PosPage())),
            _quick(context, Icons.people, tr('Baki', 'বাকি'),
                () => pushPage(context, const CustomersPage())),
            _quick(context, Icons.inventory_2, tr('Stock', 'স্টক'),
                () => pushPage(context, const InventoryPage())),
            _quick(context, Icons.pie_chart, tr('Budget', 'বাজেট'),
                () => pushPage(context, const BudgetsPage())),
            _quick(context, Icons.savings, tr('Goals', 'লক্ষ্য'),
                () => pushPage(context, const GoalsPage())),
            _quick(context, Icons.repeat, tr('Bills', 'বিল'),
                () => pushPage(context, const BillsPage())),
            _quick(context, Icons.handshake, tr('Udhar', 'উধার'),
                () => pushPage(context, const LoansPage())),
            _quick(context, Icons.account_balance_wallet,
                tr('Accounts', 'অ্যাকাউন্ট'),
                () => pushPage(context, const AccountsPage())),
          ],
        ),
        sectionTitle(tr('Recent hisab', 'সাম্প্রতিক হিসাব')),
        if (recent.isEmpty)
          GlassCard(
              child: Text(tr('No entries yet. Tap + Add Hisab.',
                  'এখনো কোনো হিসাব নেই। + হিসাব যোগ চাপুন।')))
        else
          ...recent.take(8).map((t) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: txnTile(context, t),
              )),
      ],
    );
  }

  Widget _miniStat(
      BuildContext c, String label, double v, Color color, IconData icon) {
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 6),
          Expanded(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
        const SizedBox(height: 8),
        Text(tk(v),
            style: TextStyle(
                fontSize: 19, fontWeight: FontWeight.w800, color: color)),
      ]),
    );
  }

  Widget _monthCol(String label, double v, Color color) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(tk(v),
            style: TextStyle(fontWeight: FontWeight.w800, color: color)),
      ]);

  Widget _quick(
      BuildContext c, IconData icon, String label, VoidCallback onTap) {
    return GlassCard(
      padding: const EdgeInsets.all(8),
      onTap: onTap,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, color: kGreen, size: 26),
        const SizedBox(height: 6),
        Text(label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

void pushPage(BuildContext context, Widget page) {
  Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => Scaffold(body: GlassBg(child: SafeArea(child: page)))));
}

Widget pageHeader(BuildContext context, String title, {Widget? action}) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
    child: Row(children: [
      IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back)),
      Expanded(
          child: Text(title,
              style:
                  const TextStyle(fontSize: 21, fontWeight: FontWeight.w800))),
      if (action != null) action,
    ]),
  );
}

String catName(String? id) {
  for (final c in store.data.categories) {
    if (c.id == id) return '${c.icon} ${c.name}';
  }
  return tr('Other', 'অন্যান্য');
}

String accName(String? id) {
  for (final a in store.data.accounts) {
    if (a.id == id) return a.name;
  }
  return '';
}

String fmtDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

Widget txnTile(BuildContext context, Txn t) {
  final isIn = t.kind == TxnKind.income;
  final isTransfer = t.kind == TxnKind.transfer;
  final color = isTransfer ? kTeal : (isIn ? kGreen : kRed);
  final title = t.note.isNotEmpty
      ? t.note
      : (isTransfer
          ? '${accName(t.accountId)} → ${accName(t.toAccountId)}'
          : catName(t.categoryId));
  return GlassCard(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    onTap: () => showAddEntry(context, existing: t),
    child: Row(children: [
      CircleAvatar(
        backgroundColor: color.withValues(alpha: .14),
        child: Icon(
            isTransfer
                ? Icons.swap_horiz
                : (isIn ? Icons.arrow_downward : Icons.arrow_upward),
            color: color),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(
              '${fmtDate(t.date)} • ${accName(t.accountId)}${isTransfer ? '' : ' • ${catName(t.categoryId)}'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: .6))),
        ]),
      ),
      Text('${isIn ? '+' : (isTransfer ? '' : '-')}${tk(t.amount)}',
          style: TextStyle(fontWeight: FontWeight.w800, color: color)),
    ]),
  );
}

Widget budgetTile(BuildContext context, Budget b) {
  final st = budgetStatus(store.data, b, DateTime.now());
  final name = b.categoryId == null
      ? tr('Overall budget', 'সার্বিক বাজেট')
      : catName(b.categoryId);
  final color = st.over
      ? kRed
      : (st.nearLimit ? Colors.orange : kGreen);
  return GlassCard(
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
            child: Text(
                '$name (${b.period == 'weekly' ? tr('weekly', 'সাপ্তাহিক') : tr('monthly', 'মাসিক')})',
                style: const TextStyle(fontWeight: FontWeight.w700))),
        Text('${tk(st.spent)} / ${tk(b.limit)}',
            style: TextStyle(fontWeight: FontWeight.w700, color: color)),
      ]),
      const SizedBox(height: 8),
      ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: LinearProgressIndicator(
          value: st.fraction.clamp(0, 1).toDouble(),
          minHeight: 10,
          color: color,
          backgroundColor: color.withValues(alpha: .15),
        ),
      ),
      if (st.over)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(tr('⚠ Budget exceeded!', '⚠ বাজেট ছাড়িয়ে গেছে!'),
              style: const TextStyle(color: kRed, fontWeight: FontWeight.w700)),
        )
      else if (st.nearLimit)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
              tr('⚠ Near budget limit (80%+)', '⚠ বাজেট সীমার কাছে (৮০%+)'),
              style: const TextStyle(
                  color: Colors.orange, fontWeight: FontWeight.w700)),
        ),
    ]),
  );
}

// ---------- Add / edit entry ----------

Future<void> showAddEntry(BuildContext context, {Txn? existing}) async {
  final d = store.data;
  if (d.accounts.isEmpty) {
    snack(context, tr('Add an account first', 'আগে অ্যাকাউন্ট যোগ করুন'));
    return;
  }
  var kind = existing?.kind ?? TxnKind.expense;
  final amountCtrl =
      TextEditingController(text: existing?.amount.toString() ?? '');
  final noteCtrl = TextEditingController(text: existing?.note ?? '');
  var accountId = existing?.accountId ?? d.accounts.first.id;
  var toAccountId = existing?.toAccountId ??
      (d.accounts.length > 1 ? d.accounts[1].id : d.accounts.first.id);
  var categoryId = existing?.categoryId;
  var date = existing?.date ?? DateTime.now();

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setSt) {
      final cats = d.categories
          .where((c) => c.isIncome == (kind == TxnKind.income))
          .toList();
      if (kind != TxnKind.transfer &&
          (categoryId == null || !cats.any((c) => c.id == categoryId))) {
        categoryId = cats.isEmpty ? null : cats.first.id;
      }
      return Padding(
        padding: EdgeInsets.fromLTRB(
            18, 4, 18, 18 + MediaQuery.of(ctx).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    existing == null
                        ? tr('Add hisab', 'হিসাব যোগ করুন')
                        : tr('Edit hisab', 'হিসাব বদলান'),
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                SegmentedButton<TxnKind>(
                  segments: [
                    ButtonSegment(
                        value: TxnKind.expense,
                        label: Text(tr('Expense', 'খরচ')),
                        icon: const Icon(Icons.arrow_upward)),
                    ButtonSegment(
                        value: TxnKind.income,
                        label: Text(tr('Income', 'আয়')),
                        icon: const Icon(Icons.arrow_downward)),
                    ButtonSegment(
                        value: TxnKind.transfer,
                        label: Text(tr('Transfer', 'ট্রান্সফার')),
                        icon: const Icon(Icons.swap_horiz)),
                  ],
                  selected: {kind},
                  onSelectionChanged: (s) => setSt(() => kind = s.first),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w800),
                  decoration: InputDecoration(
                      labelText: tr('Amount', 'পরিমাণ'), prefixText: '৳ '),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: accountId,
                  decoration: InputDecoration(
                      labelText: kind == TxnKind.transfer
                          ? tr('From account', 'যে অ্যাকাউন্ট থেকে')
                          : tr('Account', 'অ্যাকাউন্ট')),
                  items: d.accounts
                      .map((a) =>
                          DropdownMenuItem(value: a.id, child: Text(a.name)))
                      .toList(),
                  onChanged: (v) => setSt(() => accountId = v ?? accountId),
                ),
                const SizedBox(height: 12),
                if (kind == TxnKind.transfer)
                  DropdownButtonFormField<String>(
                    initialValue: toAccountId,
                    decoration: InputDecoration(
                        labelText: tr('To account', 'যে অ্যাকাউন্টে')),
                    items: d.accounts
                        .map((a) => DropdownMenuItem(
                            value: a.id, child: Text(a.name)))
                        .toList(),
                    onChanged: (v) =>
                        setSt(() => toAccountId = v ?? toAccountId),
                  )
                else
                  DropdownButtonFormField<String>(
                    initialValue: categoryId,
                    decoration:
                        InputDecoration(labelText: tr('Category', 'ক্যাটাগরি')),
                    items: cats
                        .map((c) => DropdownMenuItem(
                            value: c.id, child: Text('${c.icon} ${c.name}')))
                        .toList(),
                    onChanged: (v) => setSt(() => categoryId = v),
                  ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  decoration:
                      InputDecoration(labelText: tr('Note', 'নোট')),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_today),
                      label: Text(fmtDate(date)),
                      onPressed: () async {
                        final picked = await showDatePicker(
                            context: ctx,
                            initialDate: date,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100));
                        if (picked != null) setSt(() => date = picked);
                      },
                    ),
                  ),
                  if (existing != null) ...[
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.delete, color: kRed),
                      label: Text(tr('Delete', 'মুছুন'),
                          style: const TextStyle(color: kRed)),
                      onPressed: () async {
                        await store.update(() =>
                            store.data.txns.removeWhere((t) => t.id == existing.id));
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                    ),
                  ],
                ]),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: kGreen),
                    onPressed: () async {
                      final amount =
                          double.tryParse(amountCtrl.text.trim()) ?? 0;
                      if (amount <= 0) {
                        snack(ctx, tr('Enter amount', 'পরিমাণ দিন'));
                        return;
                      }
                      if (kind == TxnKind.transfer &&
                          accountId == toAccountId) {
                        snack(ctx,
                            tr('Choose different accounts', 'আলাদা অ্যাকাউন্ট বাছুন'));
                        return;
                      }
                      await store.update(() {
                        if (existing != null) {
                          existing
                            ..kind = kind
                            ..amount = r2(amount)
                            ..accountId = accountId
                            ..toAccountId =
                                kind == TxnKind.transfer ? toAccountId : null
                            ..categoryId =
                                kind == TxnKind.transfer ? null : categoryId
                            ..date = date
                            ..note = noteCtrl.text.trim();
                        } else {
                          store.data.txns.add(Txn(
                              id: newId(),
                              kind: kind,
                              amount: r2(amount),
                              accountId: accountId,
                              toAccountId: kind == TxnKind.transfer
                                  ? toAccountId
                                  : null,
                              categoryId: kind == TxnKind.transfer
                                  ? null
                                  : categoryId,
                              date: date,
                              note: noteCtrl.text.trim()));
                        }
                      });
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: Text(tr('Save', 'সেভ করুন')),
                  ),
                ),
              ]),
        ),
      );
    }),
  );
}

// ---------- Hisab (transactions) ----------

class HisabPage extends StatefulWidget {
  const HisabPage({super.key});
  @override
  State<HisabPage> createState() => _HisabPageState();
}

class _HisabPageState extends State<HisabPage> {
  String query = '';
  TxnKind? filter;
  DateTime month = DateTime.now();
  bool allMonths = false;

  @override
  Widget build(BuildContext context) {
    final d = store.data;
    var list = [...d.txns]..sort((a, b) => b.date.compareTo(a.date));
    list = list.where((t) {
      if (!allMonths && !sameMonth(t.date, month)) return false;
      if (filter != null && t.kind != filter) return false;
      if (query.isNotEmpty) {
        final hay =
            '${t.note} ${catName(t.categoryId)} ${accName(t.accountId)} ${t.amount}'
                .toLowerCase();
        if (!hay.contains(query.toLowerCase())) return false;
      }
      return true;
    }).toList();
    final inSum = list
        .where((t) => t.kind == TxnKind.income)
        .fold(0.0, (s, t) => s + t.amount);
    final outSum = list
        .where((t) => t.kind == TxnKind.expense)
        .fold(0.0, (s, t) => s + t.amount);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Row(children: [
          Expanded(
              child: Text(tr('Hisab', 'হিসাব'),
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w800))),
          IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: () => setState(() {
                    month = DateTime(month.year, month.month - 1);
                    allMonths = false;
                  })),
          Text(allMonths
              ? tr('All time', 'সব সময়')
              : '${month.month}/${month.year}'),
          IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: () => setState(() {
                    month = DateTime(month.year, month.month + 1);
                    allMonths = false;
                  })),
          TextButton(
              onPressed: () => setState(() => allMonths = !allMonths),
              child: Text(tr('All', 'সব'))),
        ]),
        const SizedBox(height: 8),
        TextField(
          onChanged: (v) => setState(() => query = v),
          decoration: InputDecoration(
              hintText: tr('Search hisab…', 'হিসাব খুঁজুন…'),
              prefixIcon: const Icon(Icons.search)),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, children: [
          ChoiceChip(
              label: Text(tr('All', 'সব')),
              selected: filter == null,
              onSelected: (_) => setState(() => filter = null)),
          ChoiceChip(
              label: Text(tr('Income', 'আয়')),
              selected: filter == TxnKind.income,
              onSelected: (_) => setState(() => filter = TxnKind.income)),
          ChoiceChip(
              label: Text(tr('Expense', 'খরচ')),
              selected: filter == TxnKind.expense,
              onSelected: (_) => setState(() => filter = TxnKind.expense)),
          ChoiceChip(
              label: Text(tr('Transfer', 'ট্রান্সফার')),
              selected: filter == TxnKind.transfer,
              onSelected: (_) => setState(() => filter = TxnKind.transfer)),
        ]),
        const SizedBox(height: 12),
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Expanded(
                child: Text('${tr('Income', 'আয়')}: ${tk(inSum)}',
                    style: const TextStyle(
                        color: kGreen, fontWeight: FontWeight.w800))),
            Expanded(
                child: Text('${tr('Expense', 'খরচ')}: ${tk(outSum)}',
                    style: const TextStyle(
                        color: kRed, fontWeight: FontWeight.w800))),
          ]),
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          GlassCard(
              child: Text(tr('No hisab found.', 'কোনো হিসাব পাওয়া যায়নি।')))
        else
          ...list.map((t) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: txnTile(context, t),
              )),
      ],
    );
  }
}

// ---------- Report ----------

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});
  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  DateTime month = DateTime.now();
  @override
  Widget build(BuildContext context) {
    final d = store.data;
    final expCats = categoryTotals(d, TxnKind.expense, month);
    final incCats = categoryTotals(d, TxnKind.income, month);
    final series = monthlySeries(d, DateTime.now(), 6);
    final pl = profitLoss(d, month);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Row(children: [
          Expanded(
              child: Text(tr('Report', 'রিপোর্ট'),
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w800))),
          IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: () =>
                  setState(() => month = DateTime(month.year, month.month - 1))),
          Text('${month.month}/${month.year}'),
          IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: () =>
                  setState(() => month = DateTime(month.year, month.month + 1))),
        ]),
        sectionTitle(tr('Expense by category', 'ক্যাটাগরি অনুযায়ী খরচ')),
        GlassCard(
          child: expCats.isEmpty
              ? Text(tr('No expense this month.', 'এ মাসে খরচ নেই।'))
              : Row(children: [
                  SizedBox(
                      width: 140,
                      height: 140,
                      child: CustomPaint(painter: _PiePainter(expCats))),
                  const SizedBox(width: 14),
                  Expanded(child: _legend(expCats)),
                ]),
        ),
        sectionTitle(tr('Income by category', 'ক্যাটাগরি অনুযায়ী আয়')),
        GlassCard(
          child: incCats.isEmpty
              ? Text(tr('No income this month.', 'এ মাসে আয় নেই।'))
              : _legend(incCats),
        ),
        sectionTitle(tr('Last 6 months', 'শেষ ৬ মাস')),
        GlassCard(
          child: SizedBox(
              height: 180,
              child: CustomPaint(
                  painter: _BarPainter(series), size: Size.infinite)),
        ),
        const SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _dot(kGreen, tr('Income', 'আয়')),
          const SizedBox(width: 18),
          _dot(kRed, tr('Expense', 'খরচ')),
        ]),
        sectionTitle(tr('Business profit / loss', 'ব্যবসার লাভ / ক্ষতি')),
        GlassCard(
          child: Column(children: [
            _plRow(tr('Sales', 'বিক্রি'), pl.sales),
            _plRow(tr('Product cost', 'পণ্যের খরচ'), -pl.cost),
            _plRow(tr('Business expense', 'ব্যবসার খরচ'), -pl.expenses),
            const Divider(),
            _plRow(tr('Profit', 'লাভ'), pl.profit, bold: true),
          ]),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: kTeal),
          icon: const Icon(Icons.download),
          label: Text(tr('Export CSV (free)', 'CSV এক্সপোর্ট (ফ্রি)')),
          onPressed: () async {
            try {
              final path = await _native.invokeMethod<String>(
                  'saveToDownloads', {
                'name': 'ss-cashbook-transactions.csv',
                'content': transactionsCsv(store.data),
                'mime': 'text/csv',
              });
              if (context.mounted) {
                snack(context, '${tr('Saved', 'সেভ হয়েছে')}: $path');
              }
            } catch (e) {
              if (context.mounted) snack(context, 'Error: $e');
            }
          },
        ),
      ],
    );
  }

  Widget _dot(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 12, height: 12, color: c),
        const SizedBox(width: 6),
        Text(label),
      ]);

  Widget _plRow(String label, double v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontWeight: bold ? FontWeight.w800 : FontWeight.w500))),
          Text(tk(v),
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: v >= 0 ? kGreen : kRed)),
        ]),
      );

  Widget _legend(Map<String, double> totals) {
    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final sum = entries.fold(0.0, (s, e) => s + e.value);
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: entries.asMap().entries.map((e) {
          final pct = sum > 0 ? (e.value.value / sum * 100) : 0;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                      color: _pieColors[e.key % _pieColors.length],
                      borderRadius: BorderRadius.circular(3))),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(catName(e.value.key),
                      maxLines: 1, overflow: TextOverflow.ellipsis)),
              Text('${tk(e.value.value)} (${pct.toStringAsFixed(0)}%)',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          );
        }).toList());
  }
}

const _pieColors = [
  Color(0xFF0E9F6E),
  Color(0xFF0B7285),
  Color(0xFFF08C00),
  Color(0xFFE03131),
  Color(0xFF7048E8),
  Color(0xFF1098AD),
  Color(0xFFD6336C),
  Color(0xFF66A80F),
  Color(0xFF1971C2),
  Color(0xFFA61E4D),
];

class _PiePainter extends CustomPainter {
  final Map<String, double> totals;
  _PiePainter(this.totals);
  @override
  void paint(Canvas canvas, Size size) {
    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final sum = entries.fold(0.0, (s, e) => s + e.value);
    if (sum <= 0) return;
    final rect = Offset.zero & size;
    var start = -math.pi / 2;
    for (var i = 0; i < entries.length; i++) {
      final sweep = entries[i].value / sum * 2 * math.pi;
      canvas.drawArc(
          rect,
          start,
          sweep,
          true,
          Paint()..color = _pieColors[i % _pieColors.length]);
      start += sweep;
    }
    // Donut hole
    canvas.drawCircle(size.center(Offset.zero), size.width * 0.26,
        Paint()..color = Colors.white.withValues(alpha: .85));
  }

  @override
  bool shouldRepaint(covariant _PiePainter old) => old.totals != totals;
}

class _BarPainter extends CustomPainter {
  final List<({DateTime month, double income, double expense})> series;
  _BarPainter(this.series);
  @override
  void paint(Canvas canvas, Size size) {
    final maxV = series.fold(
        1.0, (m, s) => math.max(m, math.max(s.income, s.expense)));
    final groupW = size.width / series.length;
    final barW = groupW * 0.32;
    final base = size.height - 22;
    for (var i = 0; i < series.length; i++) {
      final s = series[i];
      final x = i * groupW + groupW * 0.14;
      final hIn = s.income / maxV * (base - 10);
      final hOut = s.expense / maxV * (base - 10);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(x, base - hIn, barW, hIn),
              const Radius.circular(4)),
          Paint()..color = kGreen);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(x + barW + 3, base - hOut, barW, hOut),
              const Radius.circular(4)),
          Paint()..color = kRed);
      final tp = TextPainter(
        text: TextSpan(
            text: '${s.month.month}/${s.month.year % 100}',
            style: const TextStyle(fontSize: 11, color: Colors.grey)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x, base + 4));
    }
  }

  @override
  bool shouldRepaint(covariant _BarPainter old) => old.series != series;
}

// ---------- More ----------

class MorePage extends StatelessWidget {
  const MorePage({super.key});
  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, Widget)>[
      (Icons.point_of_sale, tr('POS Sale', 'POS বিক্রি'), const PosPage()),
      (Icons.people, tr('Customers & Baki', 'কাস্টমার ও বাকি'),
          const CustomersPage()),
      (Icons.local_shipping, tr('Suppliers', 'সাপ্লায়ার'),
          const SuppliersPage()),
      (Icons.inventory_2, tr('Inventory / Products', 'ইনভেন্টরি / পণ্য'),
          const InventoryPage()),
      (Icons.shopping_cart, tr('Purchase', 'ক্রয়'), const PurchasePage()),
      (Icons.account_balance_wallet, tr('Accounts', 'অ্যাকাউন্ট'),
          const AccountsPage()),
      (Icons.category, tr('Categories', 'ক্যাটাগরি'),
          const CategoriesPage()),
      (Icons.pie_chart, tr('Budget', 'বাজেট'), const BudgetsPage()),
      (Icons.savings, tr('Savings Goals', 'সঞ্চয় লক্ষ্য'), const GoalsPage()),
      (Icons.repeat, tr('Recurring Bills', 'নিয়মিত বিল'),
          const BillsPage()),
      (Icons.handshake, tr('Udhar-Pawna', 'উধার-পাওনা'), const LoansPage()),
      (Icons.settings, tr('Settings', 'সেটিংস'), const SettingsPage()),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Text(tr('More', 'আরও'),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        GlassCard(
          child: Row(children: [
            const Icon(Icons.workspace_premium, color: kGreen),
            const SizedBox(width: 10),
            Expanded(
                child: Text(tr(
                    'Premium: all features unlocked, free forever.',
                    'প্রিমিয়াম: সব ফিচার আনলক, চিরদিন ফ্রি।'))),
          ]),
        ),
        const SizedBox(height: 14),
        ...items.map((it) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlassCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                onTap: () => pushPage(context, it.$3),
                child: Row(children: [
                  Icon(it.$1, color: kGreen),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Text(it.$2,
                          style:
                              const TextStyle(fontWeight: FontWeight.w700))),
                  const Icon(Icons.chevron_right),
                ]),
              ),
            )),
      ],
    );
  }
}

// Generic small form dialog: fields (label, initial, numeric)
Future<List<String>?> formDialog(
  BuildContext context,
  String title,
  List<(String, String, bool)> fields, {
  bool showDelete = false,
}) async {
  final ctrls = fields.map((f) => TextEditingController(text: f.$2)).toList();
  final result = await showDialog<List<String>>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < fields.length; i++) ...[
            TextField(
              controller: ctrls[i],
              keyboardType: fields[i].$3
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : TextInputType.text,
              decoration: InputDecoration(labelText: fields[i].$1),
            ),
            const SizedBox(height: 12),
          ],
        ]),
      ),
      actions: [
        if (showDelete)
          TextButton(
              onPressed: () => Navigator.pop(ctx, ['__delete__']),
              child: Text(tr('Delete', 'মুছুন'),
                  style: const TextStyle(color: kRed))),
        TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('Cancel', 'বাতিল'))),
        FilledButton(
            onPressed: () =>
                Navigator.pop(ctx, ctrls.map((c) => c.text.trim()).toList()),
            child: Text(tr('Save', 'সেভ'))),
      ],
    ),
  );
  return result;
}

double _pd(String s) => double.tryParse(s) ?? 0;

// ---------- Accounts ----------

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final d = store.data;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
      pageHeader(context, tr('Accounts', 'অ্যাকাউন্ট'),
          action: IconButton(
              icon: const Icon(Icons.add_circle, color: kGreen),
              onPressed: () => _edit(context, null))),
      ...d.accounts.map((a) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              onTap: () => _edit(context, a),
              child: Row(children: [
                Icon(_accIcon(a.type), color: kGreen),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(a.name,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(a.type.name,
                          style: const TextStyle(
                              fontSize: 12, color: Colors.grey)),
                    ])),
                Text(tk(accountBalance(d, a.id)),
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
            ),
          )),
      Text(tr('Tap an account to edit or delete it.',
          'অ্যাকাউন্টে চাপ দিয়ে বদলান বা মুছুন।')),
    ]);
  }

  IconData _accIcon(AccountType t) => switch (t) {
        AccountType.cash => Icons.payments,
        AccountType.bank => Icons.account_balance,
        AccountType.bkash || AccountType.nagad || AccountType.rocket =>
          Icons.phone_android,
        AccountType.other => Icons.wallet,
      };

  Future<void> _edit(BuildContext context, Account? a) async {
    final r = await formDialog(
        context,
        a == null ? tr('New account', 'নতুন অ্যাকাউন্ট') : tr('Edit account', 'অ্যাকাউন্ট বদলান'),
        [
          (tr('Name', 'নাম'), a?.name ?? '', false),
          (tr('Opening balance (৳)', 'শুরুর ব্যালেন্স (৳)'),
              a?.opening.toString() ?? '0', true),
        ],
        showDelete: a != null);
    if (r == null) return;
    if (r.first == '__delete__' && a != null) {
      final used = store.data.txns.any((t) =>
          t.accountId == a.id || t.toAccountId == a.id);
      if (used && context.mounted) {
        final ok = await confirmDialog(context,
            tr('This account has hisab entries. Delete anyway?',
                'এই অ্যাকাউন্টে হিসাব আছে। তবু মুছবেন?'));
        if (!ok) return;
      }
      await store.update(
          () => store.data.accounts.removeWhere((e) => e.id == a.id));
      return;
    }
    if (r[0].isEmpty) return;
    await store.update(() {
      if (a != null) {
        a.name = r[0];
        a.opening = r2(_pd(r[1]));
      } else {
        store.data.accounts.add(Account(
            id: newId(), name: r[0], opening: r2(_pd(r[1]))));
      }
    });
  }
}

// ---------- Categories ----------

class CategoriesPage extends StatelessWidget {
  const CategoriesPage({super.key});
  @override
  Widget build(BuildContext context) {
    final d = store.data;
    Widget list(bool income) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            sectionTitle(income
                ? tr('Income categories', 'আয়ের ক্যাটাগরি')
                : tr('Expense categories', 'খরচের ক্যাটাগরি')),
            ...d.categories.where((c) => c.isIncome == income).map((c) =>
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GlassCard(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    onTap: () => _edit(context, c),
                    child: Row(children: [
                      Text(c.icon, style: const TextStyle(fontSize: 20)),
                      const SizedBox(width: 12),
                      Expanded(child: Text(c.name)),
                      const Icon(Icons.edit, size: 18, color: Colors.grey),
                    ]),
                  ),
                )),
          ],
        );
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
      pageHeader(context, tr('Categories', 'ক্যাটাগরি'),
          action: IconButton(
              icon: const Icon(Icons.add_circle, color: kGreen),
              onPressed: () => _edit(context, null))),
      list(false),
      list(true),
    ]);
  }

  Future<void> _edit(BuildContext context, Category? c) async {
    var isIncome = c?.isIncome ?? false;
    final r = await showDialog<List<String>>(
      context: context,
      builder: (ctx) {
        final nameCtrl = TextEditingController(text: c?.name ?? '');
        final iconCtrl = TextEditingController(text: c?.icon ?? '📦');
        return StatefulBuilder(
            builder: (ctx, setSt) => AlertDialog(
                  title: Text(c == null
                      ? tr('New category', 'নতুন ক্যাটাগরি')
                      : tr('Edit category', 'ক্যাটাগরি বদলান')),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    TextField(
                        controller: nameCtrl,
                        decoration:
                            InputDecoration(labelText: tr('Name', 'নাম'))),
                    const SizedBox(height: 12),
                    TextField(
                        controller: iconCtrl,
                        decoration: InputDecoration(
                            labelText: tr('Icon (emoji)', 'আইকন (ইমোজি)'))),
                    SwitchListTile(
                      title: Text(tr('Income category', 'আয়ের ক্যাটাগরি')),
                      value: isIncome,
                      onChanged: (v) => setSt(() => isIncome = v),
                    ),
                  ]),
                  actions: [
                    if (c != null)
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, ['__delete__']),
                          child: Text(tr('Delete', 'মুছুন'),
                              style: const TextStyle(color: kRed))),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(tr('Cancel', 'বাতিল'))),
                    FilledButton(
                        onPressed: () => Navigator.pop(
                            ctx, [nameCtrl.text.trim(), iconCtrl.text.trim()]),
                        child: Text(tr('Save', 'সেভ'))),
                  ],
                ));
      },
    );
    if (r == null) return;
    if (r.first == '__delete__' && c != null) {
      await store.update(
          () => store.data.categories.removeWhere((e) => e.id == c.id));
      return;
    }
    if (r[0].isEmpty) return;
    await store.update(() {
      if (c != null) {
        c.name = r[0];
        c.icon = r[1].isEmpty ? '📦' : r[1];
        c.isIncome = isIncome;
      } else {
        store.data.categories.add(Category(
            id: newId(),
            name: r[0],
            icon: r[1].isEmpty ? '📦' : r[1],
            isIncome: isIncome));
      }
    });
  }
}

// ---------- Budgets ----------

class BudgetsPage extends StatelessWidget {
  const BudgetsPage({super.key});
  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
      pageHeader(context, tr('Budget', 'বাজেট'),
          action: IconButton(
              icon: const Icon(Icons.add_circle, color: kGreen),
              onPressed: () => _edit(context, null))),
      if (store.data.budgets.isEmpty)
        GlassCard(
            child: Text(tr('No budget yet. Add monthly/weekly budget.',
                'এখনো বাজেট নেই। মাসিক/সাপ্তাহিক বাজেট যোগ করুন।'))),
      ...store.data.budgets.map((b) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
                onTap: () => _edit(context, b),
                child: budgetTile(context, b)),
          )),
    ]);
  }

  Future<void> _edit(BuildContext context, Budget? b) async {
    String? catId = b?.categoryId;
    var period = b?.period ?? 'monthly';
    final limitCtrl =
        TextEditingController(text: b?.limit.toString() ?? '');
    final cats = store.data.categories.where((c) => !c.isIncome).toList();
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSt) => AlertDialog(
                title: Text(b == null
                    ? tr('New budget', 'নতুন বাজেট')
                    : tr('Edit budget', 'বাজেট বদলান')),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  DropdownButtonFormField<String?>(
                    initialValue: catId,
                    decoration:
                        InputDecoration(labelText: tr('Category', 'ক্যাটাগরি')),
                    items: [
                      DropdownMenuItem(
                          value: null,
                          child: Text(tr('Overall', 'সার্বিক'))),
                      ...cats.map((c) => DropdownMenuItem(
                          value: c.id, child: Text('${c.icon} ${c.name}'))),
                    ],
                    onChanged: (v) => setSt(() => catId = v),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                          value: 'monthly',
                          label: Text(tr('Monthly', 'মাসিক'))),
                      ButtonSegment(
                          value: 'weekly',
                          label: Text(tr('Weekly', 'সাপ্তাহিক'))),
                    ],
                    selected: {period},
                    onSelectionChanged: (s) => setSt(() => period = s.first),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: limitCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true),
                    decoration: InputDecoration(
                        labelText: tr('Limit (৳)', 'সীমা (৳)'),
                        prefixText: '৳ '),
                  ),
                ]),
                actions: [
                  if (b != null)
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, 'delete'),
                        child: Text(tr('Delete', 'মুছুন'),
                            style: const TextStyle(color: kRed))),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(tr('Cancel', 'বাতিল'))),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, 'save'),
                      child: Text(tr('Save', 'সেভ'))),
                ],
              )),
    );
    if (r == null) return;
    await store.update(() {
      if (r == 'delete' && b != null) {
        store.data.budgets.removeWhere((e) => e.id == b.id);
      } else if (b != null) {
        b.categoryId = catId;
        b.period = period;
        b.limit = r2(_pd(limitCtrl.text));
      } else {
        store.data.budgets.add(Budget(
            id: newId(),
            categoryId: catId,
            period: period,
            limit: r2(_pd(limitCtrl.text))));
      }
    });
  }
}

// ---------- Goals ----------

class GoalsPage extends StatelessWidget {
  const GoalsPage({super.key});
  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
      pageHeader(context, tr('Savings Goals', 'সঞ্চয় লক্ষ্য'),
          action: IconButton(
              icon: const Icon(Icons.add_circle, color: kGreen),
              onPressed: () => _edit(context, null))),
      if (store.data.goals.isEmpty)
        GlassCard(
            child: Text(tr('No goal yet.', 'এখনো কোনো লক্ষ্য নেই।'))),
      ...store.data.goals.map((g) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              onTap: () => _edit(context, g),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Icon(Icons.savings, color: kGreen),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(g.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700))),
                      Text('${tk(g.saved)} / ${tk(g.target)}',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                          value: g.progress,
                          minHeight: 10,
                          color: kGreen,
                          backgroundColor: kGreen.withValues(alpha: .15)),
                    ),
                    if (g.dailyNeeded != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(tr(
                            'Save ${tk(g.dailyNeeded!)} daily to reach goal (${g.daysLeft} days left)',
                            'লক্ষ্যে পৌঁছাতে প্রতিদিন ${tk(g.dailyNeeded!)} জমান (${g.daysLeft} দিন বাকি)')),
                      ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.add),
                      label: Text(tr('Add savings', 'সঞ্চয় যোগ')),
                      onPressed: () async {
                        final r = await formDialog(
                            context, tr('Add savings', 'সঞ্চয় যোগ'), [
                          (tr('Amount (৳)', 'পরিমাণ (৳)'), '', true)
                        ]);
                        if (r != null) {
                          await store.update(
                              () => g.saved = r2(g.saved + _pd(r[0])));
                        }
                      },
                    ),
                  ]),
            ),
          )),
    ]);
  }

  Future<void> _edit(BuildContext context, Goal? g) async {
    final r = await formDialog(
        context,
        g == null ? tr('New goal', 'নতুন লক্ষ্য') : tr('Edit goal', 'লক্ষ্য বদলান'),
        [
          (tr('Name', 'নাম'), g?.name ?? '', false),
          (tr('Target (৳)', 'লক্ষ্য (৳)'), g?.target.toString() ?? '', true),
          (tr('Saved so far (৳)', 'এখন পর্যন্ত জমা (৳)'),
              g?.saved.toString() ?? '0', true),
          (tr('Deadline days from now (optional)',
              'কত দিনের মধ্যে (ঐচ্ছিক)'), '', true),
        ],
        showDelete: g != null);
    if (r == null) return;
    if (r.first == '__delete__' && g != null) {
      await store.update(() => store.data.goals.removeWhere((e) => e.id == g.id));
      return;
    }
    if (r[0].isEmpty) return;
    await store.update(() {
      final days = int.tryParse(r[3]);
      if (g != null) {
        g.name = r[0];
        g.target = r2(_pd(r[1]));
        g.saved = r2(_pd(r[2]));
        if (days != null) {
          g.deadline = DateTime.now().add(Duration(days: days));
        }
      } else {
        store.data.goals.add(Goal(
            id: newId(),
            name: r[0],
            target: r2(_pd(r[1])),
            saved: r2(_pd(r[2])),
            deadline: days == null
                ? null
                : DateTime.now().add(Duration(days: days))));
      }
    });
  }
}

// ---------- Recurring bills ----------

class BillsPage extends StatelessWidget {
  const BillsPage({super.key});
  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
      pageHeader(context, tr('Recurring Bills', 'নিয়মিত বিল'),
          action: IconButton(
              icon: const Icon(Icons.add_circle, color: kGreen),
              onPressed: () => _edit(context, null))),
      GlassCard(
          child: Text(tr(
              'Rent, electricity, internet etc. auto-added to hisab on due day each month when app opens.',
              'বাসা ভাড়া, বিদ্যুৎ, ইন্টারনেট ইত্যাদি প্রতি মাসে নির্দিষ্ট দিনে app খুললেই হিসাবে যোগ হবে।'))),
      const SizedBox(height: 12),
      ...store.data.bills.map((b) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              onTap: () => _edit(context, b),
              child: Row(children: [
                const Icon(Icons.repeat, color: kTeal),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(b.name,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                          '${tr('Day', 'তারিখ')} ${b.dayOfMonth} • ${accName(b.accountId)}',
                          style: const TextStyle(
                              fontSize: 12, color: Colors.grey)),
                    ])),
                Text(tk(b.amount),
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
            ),
          )),
    ]);
  }

  Future<void> _edit(BuildContext context, RecurringBill? b) async {
    final r = await formDialog(
        context,
        b == null ? tr('New bill', 'নতুন বিল') : tr('Edit bill', 'বিল বদলান'),
        [
          (tr('Name (Rent/Electric/Internet)', 'নাম (ভাড়া/বিদ্যুৎ/ইন্টারনেট)'),
              b?.name ?? '', false),
          (tr('Amount (৳)', 'পরিমাণ (৳)'), b?.amount.toString() ?? '', true),
          (tr('Day of month (1-28)', 'মাসের তারিখ (১-২৮)'),
              b?.dayOfMonth.toString() ?? '1', true),
        ],
        showDelete: b != null);
    if (r == null) return;
    if (r.first == '__delete__' && b != null) {
      await store.update(() => store.data.bills.removeWhere((e) => e.id == b.id));
      return;
    }
    if (r[0].isEmpty || store.data.accounts.isEmpty) return;
    await store.update(() {
      if (b != null) {
        b.name = r[0];
        b.amount = r2(_pd(r[1]));
        b.dayOfMonth = (int.tryParse(r[2]) ?? 1).clamp(1, 28);
      } else {
        store.data.bills.add(RecurringBill(
            id: newId(),
            name: r[0],
            amount: r2(_pd(r[1])),
            dayOfMonth: (int.tryParse(r[2]) ?? 1).clamp(1, 28),
            accountId: store.data.accounts.first.id,
            categoryId: 'cat_bill'));
      }
      generateRecurring(store.data, DateTime.now());
    });
  }
}

// ---------- Udhar-Pawna ----------

class LoansPage extends StatelessWidget {
  const LoansPage({super.key});
  @override
  Widget build(BuildContext context) {
    final d = store.data;
    Widget loanTile(Loan l) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassCard(
            onTap: () => _edit(context, l),
            child: Row(children: [
              Icon(l.given ? Icons.call_made : Icons.call_received,
                  color: l.given ? kTeal : Colors.orange),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(l.person,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                        '${l.given ? tr('Lent', 'ধার দিয়েছি') : tr('Borrowed', 'ধার নিয়েছি')} • ${fmtDate(l.date)}${l.dueDate != null ? ' • ${tr('due', 'ফেরত')} ${fmtDate(l.dueDate!)}' : ''}${l.isOverdue ? ' ⚠' : ''}',
                        style: TextStyle(
                            fontSize: 12,
                            color: l.isOverdue ? kRed : Colors.grey)),
                  ])),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(tk(l.outstanding),
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                if (l.repaid > 0)
                  Text('${tr('repaid', 'ফেরত')} ${tk(l.repaid)}',
                      style:
                          const TextStyle(fontSize: 11, color: Colors.grey)),
              ]),
            ]),
          ),
        );
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
      pageHeader(context, tr('Udhar-Pawna', 'উধার-পাওনা'),
          action: IconButton(
              icon: const Icon(Icons.add_circle, color: kGreen),
              onPressed: () => _edit(context, null))),
      sectionTitle(tr('Lent (receivable)', 'ধার দিয়েছি (পাবো)')),
      ...d.loans.where((l) => l.given).map(loanTile),
      sectionTitle(tr('Borrowed (payable)', 'ধার নিয়েছি (দেবো)')),
      ...d.loans.where((l) => !l.given).map(loanTile),
    ]);
  }

  Future<void> _edit(BuildContext context, Loan? l) async {
    var given = l?.given ?? true;
    final nameCtrl = TextEditingController(text: l?.person ?? '');
    final amountCtrl =
        TextEditingController(text: l?.amount.toString() ?? '');
    final repaidCtrl =
        TextEditingController(text: l?.repaid.toString() ?? '0');
    final dueCtrl = TextEditingController(text: '');
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSt) => AlertDialog(
                title: Text(l == null
                    ? tr('New udhar', 'নতুন উধার')
                    : tr('Edit udhar', 'উধার বদলান')),
                content: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    SegmentedButton<bool>(
                      segments: [
                        ButtonSegment(
                            value: true, label: Text(tr('Lent', 'দিয়েছি'))),
                        ButtonSegment(
                            value: false,
                            label: Text(tr('Borrowed', 'নিয়েছি'))),
                      ],
                      selected: {given},
                      onSelectionChanged: (s) => setSt(() => given = s.first),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                        controller: nameCtrl,
                        decoration: InputDecoration(
                            labelText: tr('Person name', 'ব্যক্তির নাম'))),
                    const SizedBox(height: 12),
                    TextField(
                        controller: amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                            labelText: tr('Amount (৳)', 'পরিমাণ (৳)'))),
                    const SizedBox(height: 12),
                    TextField(
                        controller: repaidCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                            labelText: tr('Repaid (৳)', 'ফেরত পেয়েছি/দিয়েছি (৳)'))),
                    const SizedBox(height: 12),
                    TextField(
                        controller: dueCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                            labelText: tr('Due in days (optional)',
                                'কত দিনে ফেরত (ঐচ্ছিক)'))),
                  ]),
                ),
                actions: [
                  if (l != null)
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, 'delete'),
                        child: Text(tr('Delete', 'মুছুন'),
                            style: const TextStyle(color: kRed))),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(tr('Cancel', 'বাতিল'))),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, 'save'),
                      child: Text(tr('Save', 'সেভ'))),
                ],
              )),
    );
    if (r == null) return;
    await store.update(() {
      if (r == 'delete' && l != null) {
        store.data.loans.removeWhere((e) => e.id == l.id);
        return;
      }
      final days = int.tryParse(dueCtrl.text.trim());
      if (l != null) {
        l.person = nameCtrl.text.trim();
        l.given = given;
        l.amount = r2(_pd(amountCtrl.text));
        l.repaid = r2(_pd(repaidCtrl.text));
        if (days != null) {
          l.dueDate = DateTime.now().add(Duration(days: days));
        }
      } else if (nameCtrl.text.trim().isNotEmpty) {
        store.data.loans.add(Loan(
            id: newId(),
            person: nameCtrl.text.trim(),
            given: given,
            amount: r2(_pd(amountCtrl.text)),
            repaid: r2(_pd(repaidCtrl.text)),
            date: DateTime.now(),
            dueDate:
                days == null ? null : DateTime.now().add(Duration(days: days))));
      }
    });
  }
}

// ---------- Customers / Suppliers ----------

class CustomersPage extends StatelessWidget {
  const CustomersPage({super.key});
  @override
  Widget build(BuildContext context) =>
      _PartiesPage(isCustomer: true, title: tr('Customers & Baki', 'কাস্টমার ও বাকি'));
}

class SuppliersPage extends StatelessWidget {
  const SuppliersPage({super.key});
  @override
  Widget build(BuildContext context) =>
      _PartiesPage(isCustomer: false, title: tr('Suppliers', 'সাপ্লায়ার'));
}

class _PartiesPage extends StatelessWidget {
  final bool isCustomer;
  final String title;
  const _PartiesPage({required this.isCustomer, required this.title});

  List<Party> get parties =>
      isCustomer ? store.data.customers : store.data.suppliers;
  double dueOf(String id) => isCustomer
      ? customerDue(store.data, id)
      : supplierDue(store.data, id);

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
      pageHeader(context, title,
          action: IconButton(
              icon: const Icon(Icons.add_circle, color: kGreen),
              onPressed: () => _edit(context, null))),
      if (parties.isEmpty)
        GlassCard(
            child: Text(isCustomer
                ? tr('No customer yet.', 'এখনো কাস্টমার নেই।')
                : tr('No supplier yet.', 'এখনো সাপ্লায়ার নেই।'))),
      ...parties.map((p) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              onTap: () => pushPage(
                  context, _PartyDetailPage(party: p, isCustomer: isCustomer)),
              child: Row(children: [
                CircleAvatar(
                    backgroundColor: kGreen.withValues(alpha: .14),
                    child: Text(p.name.isEmpty ? '?' : p.name[0])),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(p.name,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      if (p.phone.isNotEmpty)
                        Text(p.phone,
                            style: const TextStyle(
                                fontSize: 12, color: Colors.grey)),
                    ])),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(tk(dueOf(p.id)),
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: dueOf(p.id) > 0 ? kRed : kGreen)),
                  Text(isCustomer ? tr('baki', 'বাকি') : tr('due', 'দেনা'),
                      style:
                          const TextStyle(fontSize: 11, color: Colors.grey)),
                ]),
              ]),
            ),
          )),
    ]);
  }

  Future<void> _edit(BuildContext context, Party? p) async {
    final r = await formDialog(
        context,
        p == null
            ? (isCustomer
                ? tr('New customer', 'নতুন কাস্টমার')
                : tr('New supplier', 'নতুন সাপ্লায়ার'))
            : tr('Edit', 'বদলান'),
        [
          (tr('Name', 'নাম'), p?.name ?? '', false),
          (tr('Phone', 'মোবাইল'), p?.phone ?? '', false),
          (tr('Address', 'ঠিকানা'), p?.address ?? '', false),
        ],
        showDelete: p != null);
    if (r == null) return;
    await store.update(() {
      if (r.first == '__delete__' && p != null) {
        parties.removeWhere((e) => e.id == p.id);
      } else if (p != null) {
        p.name = r[0];
        p.phone = r[1];
        p.address = r[2];
      } else if (r[0].isNotEmpty) {
        parties.add(Party(id: newId(), name: r[0], phone: r[1], address: r[2]));
      }
    });
  }
}

class _PartyDetailPage extends StatelessWidget {
  final Party party;
  final bool isCustomer;
  const _PartyDetailPage({required this.party, required this.isCustomer});
  @override
  Widget build(BuildContext context) {
    final trades = store.data.trades
        .where((t) => t.partyId == party.id && t.isSale == isCustomer)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final due = isCustomer
        ? customerDue(store.data, party.id)
        : supplierDue(store.data, party.id);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
      pageHeader(context, party.name),
      GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (party.phone.isNotEmpty) Text('📱 ${party.phone}'),
          if (party.address.isNotEmpty) Text('🏠 ${party.address}'),
          const SizedBox(height: 8),
          Text(
              '${isCustomer ? tr('Total baki', 'মোট বাকি') : tr('Total due', 'মোট দেনা')}: ${tk(due)}',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: due > 0 ? kRed : kGreen)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: kGreen),
                icon: const Icon(Icons.payments),
                label: Text(isCustomer
                    ? tr('Receive payment', 'টাকা নিন')
                    : tr('Pay', 'টাকা দিন')),
                onPressed: due <= 0
                    ? null
                    : () async {
                        final r = await formDialog(
                            context,
                            isCustomer
                                ? tr('Receive payment', 'টাকা নিন')
                                : tr('Pay supplier', 'সাপ্লায়ারকে দিন'),
                            [(tr('Amount (৳)', 'পরিমাণ (৳)'), '', true)]);
                        if (r == null) return;
                        var amount = r2(_pd(r[0]));
                        if (amount <= 0 || store.data.accounts.isEmpty) return;
                        await store.update(() {
                          // Apply to oldest due trades first.
                          final sorted = [...trades]
                            ..sort((a, b) => a.date.compareTo(b.date));
                          for (final t in sorted) {
                            if (amount <= 0) break;
                            final pay = amount > t.due ? t.due : amount;
                            t.paid = r2(t.paid + pay);
                            amount = r2(amount - pay);
                          }
                          store.data.txns.add(Txn(
                              id: newId(),
                              kind: isCustomer
                                  ? TxnKind.income
                                  : TxnKind.expense,
                              amount: r2(_pd(r[0])),
                              accountId: store.data.accounts.first.id,
                              categoryId: isCustomer
                                  ? 'cat_sales'
                                  : 'cat_business_exp',
                              date: DateTime.now(),
                              note: isCustomer
                                  ? 'বাকি আদায় - ${party.name}'
                                  : 'সাপ্লায়ার পেমেন্ট - ${party.name}',
                              source: isCustomer ? 'baki' : 'supplier'));
                        });
                      },
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.edit),
              label: Text(tr('Edit', 'বদলান')),
              onPressed: () =>
                  _PartiesPage(isCustomer: isCustomer, title: '')
                      ._edit(context, party),
            ),
          ]),
        ]),
      ),
      sectionTitle(tr('History', 'ইতিহাস')),
      if (trades.isEmpty)
        GlassCard(child: Text(tr('No records.', 'কোনো রেকর্ড নেই।'))),
      ...trades.map((t) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                          child: Text(fmtDate(t.date),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700))),
                      Text(tk(t.total),
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                    ...t.items.map((i) => Text(
                        '${i.name} x${i.qty} = ${tk(i.lineTotal)}',
                        style: const TextStyle(fontSize: 13))),
                    Text(
                        '${tr('Paid', 'পরিশোধ')}: ${tk(t.paid)} • ${tr('Due', 'বাকি')}: ${tk(t.due)}',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: t.due > 0 ? kRed : kGreen)),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        icon: const Icon(Icons.share, size: 16),
                        label: Text(tr('Share receipt', 'রসিদ শেয়ার')),
                        onPressed: () => _native.invokeMethod(
                            'shareText', {'text': receiptText(t)}),
                      ),
                    ),
                  ]),
            ),
          )),
    ]);
  }
}

// ---------- Inventory ----------

class InventoryPage extends StatelessWidget {
  const InventoryPage({super.key});
  @override
  Widget build(BuildContext context) {
    final d = store.data;
    final totalValue =
        d.products.fold(0.0, (s, p) => s + p.stockValue);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
      pageHeader(context, tr('Inventory', 'ইনভেন্টরি'),
          action: IconButton(
              icon: const Icon(Icons.add_circle, color: kGreen),
              onPressed: () => _edit(context, null))),
      GlassCard(
          child: Text(
              '${tr('Stock value', 'স্টকের মূল্য')}: ${tk(totalValue)} • ${d.products.length} ${tr('products', 'পণ্য')}',
              style: const TextStyle(fontWeight: FontWeight.w800))),
      const SizedBox(height: 12),
      ...d.products.map((p) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              onTap: () => _edit(context, p),
              child: Row(children: [
                Icon(Icons.inventory_2,
                    color: p.isLowStock ? Colors.orange : kGreen),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(p.name,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                          '${tr('Buy', 'ক্রয়')} ${tk(p.buyPrice)} • ${tr('Sell', 'বিক্রি')} ${tk(p.sellPrice)}${p.isLowStock ? ' • ⚠ ${tr('low stock', 'স্টক কম')}' : ''}',
                          style: TextStyle(
                              fontSize: 12,
                              color:
                                  p.isLowStock ? Colors.orange : Colors.grey)),
                    ])),
                Text('${p.stock} ${p.unit}',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
            ),
          )),
    ]);
  }

  Future<void> _edit(BuildContext context, Product? p) async {
    final r = await formDialog(
        context,
        p == null ? tr('New product', 'নতুন পণ্য') : tr('Edit product', 'পণ্য বদলান'),
        [
          (tr('Name', 'নাম'), p?.name ?? '', false),
          (tr('Unit (pcs/kg)', 'একক (pcs/kg)'), p?.unit ?? 'pcs', false),
          (tr('Buy price (৳)', 'ক্রয় মূল্য (৳)'),
              p?.buyPrice.toString() ?? '', true),
          (tr('Sell price (৳)', 'বিক্রয় মূল্য (৳)'),
              p?.sellPrice.toString() ?? '', true),
          (tr('Stock qty', 'স্টক পরিমাণ'), p?.stock.toString() ?? '0', true),
          (tr('Low stock alert at', 'স্টক কম সতর্কতা'),
              p?.lowStockAt.toString() ?? '5', true),
        ],
        showDelete: p != null);
    if (r == null) return;
    await store.update(() {
      if (r.first == '__delete__' && p != null) {
        store.data.products.removeWhere((e) => e.id == p.id);
      } else if (p != null) {
        p.name = r[0];
        p.unit = r[1].isEmpty ? 'pcs' : r[1];
        p.buyPrice = r2(_pd(r[2]));
        p.sellPrice = r2(_pd(r[3]));
        p.stock = r2(_pd(r[4]));
        p.lowStockAt = r2(_pd(r[5]));
      } else if (r[0].isNotEmpty) {
        store.data.products.add(Product(
            id: newId(),
            name: r[0],
            unit: r[1].isEmpty ? 'pcs' : r[1],
            buyPrice: r2(_pd(r[2])),
            sellPrice: r2(_pd(r[3])),
            stock: r2(_pd(r[4])),
            lowStockAt: r2(_pd(r[5]))));
      }
    });
  }
}

// ---------- POS & Purchase ----------

class PosPage extends StatelessWidget {
  const PosPage({super.key});
  @override
  Widget build(BuildContext context) =>
      _TradePage(isSale: true, title: tr('POS Sale', 'POS বিক্রি'));
}

class PurchasePage extends StatelessWidget {
  const PurchasePage({super.key});
  @override
  Widget build(BuildContext context) =>
      _TradePage(isSale: false, title: tr('Purchase', 'ক্রয়'));
}

class _TradePage extends StatefulWidget {
  final bool isSale;
  final String title;
  const _TradePage({required this.isSale, required this.title});
  @override
  State<_TradePage> createState() => _TradePageState();
}

class _TradePageState extends State<_TradePage> {
  final cart = <String, double>{}; // productId -> qty
  String? partyId;
  String accountId = '';
  final discountCtrl = TextEditingController(text: '0');
  final paidCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (store.data.accounts.isNotEmpty) {
      accountId = store.data.accounts.first.id;
    }
  }

  double get subtotal {
    var s = 0.0;
    for (final e in cart.entries) {
      final p = store.data.products.where((x) => x.id == e.key).firstOrNull;
      if (p != null) {
        s += e.value * (widget.isSale ? p.sellPrice : p.buyPrice);
      }
    }
    return r2(s);
  }

  double get total => r2(subtotal - _pd(discountCtrl.text));

  @override
  Widget build(BuildContext context) {
    final d = store.data;
    final parties = widget.isSale ? d.customers : d.suppliers;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
      pageHeader(context, widget.title),
      if (d.products.isEmpty)
        GlassCard(
            child: Text(tr('Add products in Inventory first.',
                'আগে ইনভেন্টরিতে পণ্য যোগ করুন।'))),
      ...d.products.map((p) {
        final qty = cart[p.id] ?? 0;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(p.name,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                        '${tk(widget.isSale ? p.sellPrice : p.buyPrice)} • ${tr('stock', 'স্টক')} ${p.stock} ${p.unit}',
                        style:
                            const TextStyle(fontSize: 12, color: Colors.grey)),
                  ])),
              IconButton(
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: qty <= 0
                      ? null
                      : () => setState(() {
                            final q = qty - 1;
                            if (q <= 0) {
                              cart.remove(p.id);
                            } else {
                              cart[p.id] = q;
                            }
                          })),
              Text('$qty',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 16)),
              IconButton(
                  icon: const Icon(Icons.add_circle, color: kGreen),
                  onPressed: () => setState(() => cart[p.id] = qty + 1)),
            ]),
          ),
        );
      }),
      const SizedBox(height: 6),
      DropdownButtonFormField<String?>(
        initialValue: partyId,
        decoration: InputDecoration(
            labelText: widget.isSale
                ? tr('Customer (for baki)', 'কাস্টমার (বাকির জন্য)')
                : tr('Supplier', 'সাপ্লায়ার')),
        items: [
          DropdownMenuItem(
              value: null,
              child: Text(widget.isSale
                  ? tr('Walk-in customer', 'সাধারণ কাস্টমার')
                  : tr('No supplier', 'সাপ্লায়ার ছাড়া'))),
          ...parties
              .map((p) => DropdownMenuItem(value: p.id, child: Text(p.name))),
        ],
        onChanged: (v) => setState(() => partyId = v),
      ),
      const SizedBox(height: 12),
      if (d.accounts.isNotEmpty)
        DropdownButtonFormField<String>(
          initialValue: accountId,
          decoration: InputDecoration(
              labelText: tr('Payment account', 'পেমেন্ট অ্যাকাউন্ট')),
          items: d.accounts
              .map((a) => DropdownMenuItem(value: a.id, child: Text(a.name)))
              .toList(),
          onChanged: (v) => setState(() => accountId = v ?? accountId),
        ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: TextField(
            controller: discountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
                labelText: tr('Discount (৳)', 'ছাড় (৳)')),
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
            controller: paidCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
                labelText: tr('Paid (৳) — blank = full',
                    'পরিশোধ (৳) — ফাঁকা = পুরো')),
            onChanged: (_) => setState(() {}),
          ),
        ),
      ]),
      const SizedBox(height: 14),
      GlassCard(
        child: Column(children: [
          Row(children: [
            Expanded(child: Text(tr('Subtotal', 'উপমোট'))),
            Text(tk(subtotal)),
          ]),
          Row(children: [
            Expanded(
                child: Text(tr('Total', 'সর্বমোট'),
                    style: const TextStyle(fontWeight: FontWeight.w800))),
            Text(tk(total),
                style: const TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 18)),
          ]),
          Row(children: [
            Expanded(child: Text(tr('Due (baki)', 'বাকি'))),
            Text(
                tk(r2(total -
                    (paidCtrl.text.trim().isEmpty
                        ? total
                        : _pd(paidCtrl.text)))),
                style: const TextStyle(
                    fontWeight: FontWeight.w800, color: kRed)),
          ]),
        ]),
      ),
      const SizedBox(height: 14),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
              backgroundColor: kGreen, padding: const EdgeInsets.all(16)),
          icon: const Icon(Icons.check_circle),
          label: Text(widget.isSale
              ? tr('Complete sale', 'বিক্রি সম্পন্ন')
              : tr('Complete purchase', 'ক্রয় সম্পন্ন')),
          onPressed: cart.isEmpty ? null : _complete,
        ),
      ),
    ]);
  }

  Future<void> _complete() async {
    final d = store.data;
    final parties = widget.isSale ? d.customers : d.suppliers;
    final party = parties.where((p) => p.id == partyId).firstOrNull;
    final paid = paidCtrl.text.trim().isEmpty ? total : r2(_pd(paidCtrl.text));
    if (paid < total && party == null) {
      snack(
          context,
          widget.isSale
              ? tr('Select customer for baki', 'বাকির জন্য কাস্টমার বাছুন')
              : tr('Select supplier for due', 'দেনার জন্য সাপ্লায়ার বাছুন'));
      return;
    }
    final items = cart.entries.map((e) {
      final p = d.products.firstWhere((x) => x.id == e.key);
      return SaleItem(
          productId: p.id,
          name: p.name,
          qty: e.value,
          price: widget.isSale ? p.sellPrice : p.buyPrice,
          cost: p.buyPrice);
    }).toList();
    final trade = Trade(
        id: newId(),
        isSale: widget.isSale,
        partyId: party?.id,
        partyName: party?.name ?? '',
        items: items,
        discount: r2(_pd(discountCtrl.text)),
        paid: paid,
        date: DateTime.now());
    String receipt;
    try {
      receipt = '';
      await store.update(() {
        if (widget.isSale) {
          receipt = applySale(store.data, trade, accountId: accountId);
        } else {
          applyPurchase(store.data, trade, accountId: accountId);
          receipt = receiptText(trade);
        }
      });
    } on StateError catch (e) {
      if (mounted) snack(context, e.message);
      return;
    }
    if (!mounted) return;
    setState(() {
      cart.clear();
      discountCtrl.text = '0';
      paidCtrl.clear();
    });
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Done ✓', 'সম্পন্ন ✓')),
        content: SingleChildScrollView(child: Text(receipt)),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.share),
            label: Text(tr('Share receipt', 'রসিদ শেয়ার')),
            onPressed: () =>
                _native.invokeMethod('shareText', {'text': receipt}),
          ),
          FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr('OK', 'ঠিক আছে'))),
        ],
      ),
    );
  }
}

// ---------- Settings + update ----------

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
      pageHeader(context, tr('Settings', 'সেটিংস')),
      GlassCard(
        child: Column(children: [
          SwitchListTile(
            title: const Text('বাংলা / English'),
            subtitle: Text(bn ? 'বাংলা চালু' : 'English on'),
            value: bn,
            onChanged: (v) async {
              store.bengali = v;
              await store.saveSettings();
            },
          ),
          SwitchListTile(
            title: Text(tr('Dark mode', 'ডার্ক মোড')),
            value: store.darkMode,
            onChanged: (v) async {
              store.darkMode = v;
              await store.saveSettings();
            },
          ),
          ListTile(
            leading: const Icon(Icons.lock, color: kGreen),
            title: Text(tr('PIN lock', 'PIN লক')),
            subtitle: Text(store.pin.isEmpty
                ? tr('Off', 'বন্ধ')
                : tr('On', 'চালু')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final r = await formDialog(
                  context, tr('Set 4-digit PIN (blank = off)',
                      '৪ সংখ্যার PIN দিন (ফাঁকা = বন্ধ)'),
                  [(tr('PIN', 'PIN'), '', true)]);
              if (r == null) return;
              final pin = r[0].trim();
              if (pin.isNotEmpty && pin.length != 4) {
                if (context.mounted) {
                  snack(context, tr('PIN must be 4 digits', 'PIN ৪ সংখ্যার হতে হবে'));
                }
                return;
              }
              store.pin = pin;
              await store.saveSettings();
              if (context.mounted) {
                snack(context,
                    pin.isEmpty ? tr('PIN off', 'PIN বন্ধ') : tr('PIN set', 'PIN সেট হয়েছে'));
              }
            },
          ),
        ]),
      ),
      sectionTitle(tr('Backup', 'ব্যাকআপ')),
      GlassCard(
        child: Column(children: [
          ListTile(
            leading: const Icon(Icons.upload_file, color: kTeal),
            title: Text(tr('Export backup (JSON)', 'ব্যাকআপ এক্সপোর্ট (JSON)')),
            subtitle: Text(tr('Saves to Download/SSCashBook',
                'Download/SSCashBook এ সেভ হবে')),
            onTap: () async {
              try {
                final path = await _native.invokeMethod<String>(
                    'saveToDownloads', {
                  'name': 'ss-cashbook-backup.json',
                  'content': store.exportJson(),
                  'mime': 'application/json',
                });
                if (context.mounted) {
                  snack(context, '${tr('Saved', 'সেভ হয়েছে')}: $path');
                }
              } catch (e) {
                if (context.mounted) snack(context, 'Error: $e');
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.download, color: kTeal),
            title: Text(tr('Import backup (paste JSON)',
                'ব্যাকআপ ইমপোর্ট (JSON পেস্ট করুন)')),
            onTap: () async {
              final ctrl = TextEditingController();
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(tr('Import backup', 'ব্যাকআপ ইমপোর্ট')),
                  content: TextField(
                    controller: ctrl,
                    maxLines: 8,
                    decoration: InputDecoration(
                        hintText: tr('Paste backup JSON here…',
                            'ব্যাকআপ JSON এখানে পেস্ট করুন…')),
                  ),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(tr('Cancel', 'বাতিল'))),
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(tr('Import', 'ইমপোর্ট'))),
                  ],
                ),
              );
              if (ok != true || ctrl.text.trim().isEmpty) return;
              try {
                await store.importJson(ctrl.text.trim());
                if (context.mounted) {
                  snack(context, tr('Backup imported ✓', 'ব্যাকআপ ইমপোর্ট হয়েছে ✓'));
                }
              } catch (e) {
                if (context.mounted) {
                  snack(context, '${tr('Invalid backup', 'ভুল ব্যাকআপ')}: $e');
                }
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.table_chart, color: kTeal),
            title: Text(tr('Export CSV', 'CSV এক্সপোর্ট')),
            onTap: () async {
              try {
                final path = await _native.invokeMethod<String>(
                    'saveToDownloads', {
                  'name': 'ss-cashbook-transactions.csv',
                  'content': transactionsCsv(store.data),
                  'mime': 'text/csv',
                });
                if (context.mounted) {
                  snack(context, '${tr('Saved', 'সেভ হয়েছে')}: $path');
                }
              } catch (e) {
                if (context.mounted) snack(context, 'Error: $e');
              }
            },
          ),
        ]),
      ),
      sectionTitle(tr('App', 'অ্যাপ')),
      GlassCard(
        child: Column(children: [
          ListTile(
            leading: const Icon(Icons.workspace_premium, color: kGreen),
            title: Text(tr('Premium — all features free',
                'প্রিমিয়াম — সব ফিচার ফ্রি')),
            subtitle: const Text('SS CashBook v$kAppVersion'),
          ),
          ListTile(
            leading: const Icon(Icons.system_update, color: kGreen),
            title: Text(tr('Check for updates', 'আপডেট চেক করুন')),
            subtitle: Text(tr('Directly from GitHub', 'সরাসরি GitHub থেকে')),
            onTap: () => checkForUpdate(context, manual: true),
          ),
        ]),
      ),
    ]);
  }
}

Future<void> maybeAutoUpdateCheck(BuildContext context) async {
  final now = DateTime.now().millisecondsSinceEpoch;
  if (now - store.lastUpdateCheck < 24 * 3600 * 1000) return;
  store.lastUpdateCheck = now;
  await store.saveSettings();
  if (context.mounted) await checkForUpdate(context, manual: false);
}

Future<void> checkForUpdate(BuildContext context,
    {required bool manual}) async {
  UpdateInfo info;
  try {
    info = await fetchLatestRelease();
  } catch (e) {
    if (manual && context.mounted) {
      snack(context, '${tr('Update check failed', 'আপডেট চেক ব্যর্থ')}: $e');
    }
    return;
  }
  if (!context.mounted) return;
  if (!isNewerVersion(info.version, kAppVersion)) {
    if (manual) {
      snack(context,
          tr('You are on the latest version ✓', 'আপনি সর্বশেষ version এ আছেন ✓'));
    }
    return;
  }
  // Sajib's rule: auto popup respects the snooze (পরে = 3 days,
  // cross = 7 days); manual check always shows.
  if (!shouldShowUpdatePopup(
    manual: manual,
    nowMs: DateTime.now().millisecondsSinceEpoch,
    snoozeUntilMs: store.updateSnoozeUntilMs,
    snoozedVersion: store.updateSnoozedVersion,
    latestVersion: info.version,
  )) {
    return;
  }
  Future<void> snoozeAndClose(BuildContext ctx, int days) async {
    store.updateSnoozeUntilMs = updateSnoozeUntilMs(
        nowMs: DateTime.now().millisecondsSinceEpoch, days: days);
    store.updateSnoozedVersion = info.version;
    await store.saveSettings();
    if (ctx.mounted) Navigator.pop(ctx);
  }

  var progress = -1.0;
  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => PopScope(
            canPop: false,
            child: AlertDialog(
              title: Row(children: [
                Expanded(
                    child: Text(
                        '${tr('Update available', 'নতুন আপডেট')}: v${info.version}')),
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: tr('Close', 'বন্ধ করুন'),
                  onPressed: progress >= 0
                      ? null
                      : () => snoozeAndClose(ctx, kUpdateCrossSnoozeDays),
                ),
              ]),
              content: SingleChildScrollView(
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('v$kAppVersion → v${info.version}'),
                      if (info.notes.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(info.notes),
                      ],
                      if (progress >= 0) ...[
                        const SizedBox(height: 14),
                        LinearProgressIndicator(
                            value: progress > 1 ? null : progress),
                        const SizedBox(height: 6),
                        Text(
                            '${tr('Downloading', 'ডাউনলোড হচ্ছে')} ${(progress * 100).toStringAsFixed(0)}%'),
                      ],
                    ]),
              ),
              actions: [
                TextButton(
                    onPressed: progress >= 0
                        ? null
                        : () => snoozeAndClose(ctx, kUpdateLaterSnoozeDays),
                    child: Text(tr('Later', 'পরে'))),
                FilledButton(
                  onPressed: progress >= 0
                      ? null
                      : () async {
                          try {
                            final abis = await _native.invokeMethod<List>(
                                'supportedAbis');
                            final asset = pickApkAsset(info.assets,
                                version: info.version,
                                supportedAbis: (abis ?? [])
                                    .map((e) => e.toString())
                                    .toList());
                            if (asset == null) {
                              throw Exception('No APK asset found');
                            }
                            // Must be a FileProvider-configured root:
                            // getApplicationSupportDirectory() is the app
                            // files dir (files-path in file_paths.xml).
                            // getApplicationDocumentsDirectory() is
                            // .../app_flutter, which is NOT a configured
                            // root, so installApk threw "Failed to find
                            // configured root" on v1.0.0/v1.0.1.
                            final dir =
                                await getApplicationSupportDirectory();
                            final dest =
                                updateApkDestPath(dir.path, asset.name);
                            setSt(() => progress = 0);
                            await downloadUpdateApk(asset, dest,
                                onProgress: (p) =>
                                    setSt(() => progress = p < 0 ? 0 : p));
                            final canInstall =
                                await _native.invokeMethod<bool>(
                                        'canInstallPackages') ??
                                    false;
                            if (!canInstall) {
                              await _native
                                  .invokeMethod('requestInstallPermission');
                              if (ctx.mounted) {
                                snack(
                                    ctx,
                                    tr(
                                        'Allow install permission, then tap update again.',
                                        'Install permission দিন, তারপর আবার আপডেট চাপুন।'));
                              }
                              setSt(() => progress = -1);
                              return;
                            }
                            await _native
                                .invokeMethod('installApk', {'path': dest});
                            if (ctx.mounted) Navigator.pop(ctx);
                          } catch (e) {
                            setSt(() => progress = -1);
                            if (ctx.mounted) snack(ctx, 'Error: $e');
                          }
                        },
                  child: Text(tr('Download & install', 'ডাউনলোড ও ইনস্টল')),
                ),
              ],
            ))),
  );
}
