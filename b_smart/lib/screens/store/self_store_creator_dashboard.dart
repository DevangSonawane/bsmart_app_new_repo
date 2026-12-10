// Seller "Creator" tab (Figma Mobile › "Creator", node 1171:8517).
//
// Everything is computed from the seller's real orders, bookings and
// listings. There is no payout or "store open" API yet, so the balance
// card shows earned / pending amounts without a Withdraw action, and the
// LIVE badge reflects whether any listing is visible.
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../api/phase2_store_api.dart';
import '../../services/auth/auth_service.dart';
import '../../utils/url_helper.dart';
import 'self_store_orders_page.dart';
import 'self_store_products_page.dart';
import 'shared/marketplace_creator_page.dart';
import 'shared/marketplace_detail_cards.dart';
import 'shared/marketplace_detail_widgets.dart';
import 'shared/marketplace_figma_home.dart';
import 'shared/marketplace_people_section.dart';
import 'shared/store_money.dart';
import 'shared/store_shared_widgets.dart';
import 'store_models.dart';
import 'store_profile_page.dart';

class _Sale {
  final DateTime? at;
  final double amount;
  final bool isService;
  final bool done;
  final String status;
  final List<(String title, String image, int qty, double total)> items;
  const _Sale(
      this.at, this.amount, this.isService, this.done, this.status, this.items);
}

class _Data {
  final String userId;
  final String name;
  final String avatar;
  final List<_Sale> sales;
  final int productListings;
  final int liveListings;
  final int newRequests;
  const _Data(this.userId, this.name, this.avatar, this.sales,
      this.productListings, this.liveListings, this.newRequests);
}

Map<String, dynamic> _m(dynamic v) =>
    v is Map ? v.map((k, x) => MapEntry(k.toString(), x)) : const {};

DateTime? _dateOf(Map<String, dynamic> raw) => DateTime.tryParse(
        '${raw['createdAt'] ?? raw['created_at'] ?? raw['booking_date'] ?? ''}')
    ?.toLocal();

bool _cancelled(String s) => s.contains('cancel') || s.contains('refund');
bool _done(String s) => s.contains('deliver') || s.contains('complet');

Future<_Data> _load() async {
  final api = Phase2StoreApi();
  final r = await Future.wait<dynamic>([
    AuthService().fetchCurrentUser(),
    api.myProducts().catchError((_) => <Map<String, dynamic>>[]),
    api.myServices().catchError((_) => <Map<String, dynamic>>[]),
    api.sellerOrders().catchError((_) => <Map<String, dynamic>>[]),
    api.sellerServiceBookings().catchError((_) => <Map<String, dynamic>>[]),
  ]);
  final user = r[0];
  final products = List<Map<String, dynamic>>.from(r[1] as List);
  final services = List<Map<String, dynamic>>.from(r[2] as List);
  final sales = <_Sale>[];
  var newRequests = 0;
  for (final o in List<Map<String, dynamic>>.from(r[3] as List)) {
    final status = StoreMockState.statusOf(o);
    if (_cancelled(status)) continue;
    final items = <(String, String, int, double)>[];
    final raw = o['items'];
    if (raw is List) {
      for (final e in raw) {
        final it = _m(e);
        final p = _m(it['product']);
        final qty = int.tryParse('${it['quantity'] ?? 1}') ?? 1;
        final price = double.tryParse('${it['price'] ?? p['price'] ?? 0}') ?? 0;
        final imgs = p['images'];
        final img = imgs is List && imgs.isNotEmpty
            ? (imgs.first is Map
                ? '${_m(imgs.first)['fileUrl'] ?? _m(imgs.first)['url'] ?? ''}'
                : '${imgs.first}')
            : '';
        items.add((
          '${p['title'] ?? p['name'] ?? it['title'] ?? 'Product'}',
          img,
          qty,
          price * qty
        ));
      }
    }
    sales.add(_Sale(_dateOf(o), StoreMockState.amountOf(o), false,
        _done(status), status, items));
  }
  for (final b in List<Map<String, dynamic>>.from(r[4] as List)) {
    final status = StoreMockState.statusOf(b);
    if (_cancelled(status)) continue;
    if (status == 'pending' || status == 'paid') newRequests++;
    final svc = _m(b['service']);
    final amount = StoreMockState.amountOf(b);
    sales.add(_Sale(_dateOf(b), amount, true, _done(status), status, [
      (
        '${b['service_name'] ?? svc['name'] ?? svc['title'] ?? 'Service'}',
        '',
        1,
        amount
      )
    ]));
  }
  final live = products.where((p) => p['is_active'] != false).length +
      services.where((s) => s['visible_to_customers'] != false).length;
  return _Data(
    '${(user as dynamic)?.id ?? ''}',
    '${(user as dynamic)?.fullName ?? (user as dynamic)?.username ?? ''}',
    UrlHelper.absoluteUrl('${(user as dynamic)?.avatarUrl ?? ''}'),
    sales,
    products.length + services.length,
    live,
    newRequests,
  );
}

class SelfStoreCreatorDashboard extends StatefulWidget {
  const SelfStoreCreatorDashboard({super.key});

  @override
  State<SelfStoreCreatorDashboard> createState() =>
      _SelfStoreCreatorDashboardState();
}

class _SelfStoreCreatorDashboardState extends State<SelfStoreCreatorDashboard> {
  late Future<_Data> _data = _load();
  int _range = 1; // 0 = 7 days, 1 = 30 days, 2 = 12 months

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  void _preview(_Data d) {
    final store = StoreMockState.instance;
    final creator = mkCreatorsFromCatalog(store.products, store.services)
            .where((c) => c.id == d.userId)
            .firstOrNull ??
        MkCreator(
          id: d.userId,
          name: d.name,
          avatarUrl: d.avatar,
          verified: false,
          mainCategory: '',
          categories: const {},
          productCount: 0,
          serviceCount: 0,
          rating: null,
          reviews: 0,
          lastListedAt: null,
        );
    _open(MkCreatorPage(
      creator: creator,
      onEdit: () => _open(StoreProfilePage(ownerUserId: d.userId)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: FutureBuilder<_Data>(
        future: _data,
        builder: (context, snap) {
          final top = MediaQuery.paddingOf(context).top + 16;
          if (snap.connectionState != ConnectionState.done) {
            return Padding(
              padding: EdgeInsets.only(top: top + 80),
              child: const Center(child: CircularProgressIndicator()),
            );
          }
          if (snap.hasError || snap.data == null) {
            return Padding(
              padding: EdgeInsets.fromLTRB(24, top + 40, 24, 24),
              child: Column(
                children: [
                  const StoreEmptyState(
                    icon: LucideIcons.cloudOff,
                    title: "Couldn't load your store",
                    body: 'Check your connection and try again.',
                  ),
                  TextButton(
                      onPressed: () => setState(() => _data = _load()),
                      child: const Text('Retry')),
                ],
              ),
            );
          }
          final d = snap.data!;
          return Padding(
            padding: EdgeInsets.fromLTRB(16, top, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _BalanceCard(sales: d.sales),
                const SizedBox(height: 16),
                _MyStoreCard(
                  data: d,
                  onListings: () => _open(const SelfStoreProductsScreen()),
                  onOrders: () =>
                      _open(const SelfStoreOrdersPage(showHeader: false)),
                  onPreview: () => _preview(d),
                ),
                const SizedBox(height: 16),
                _EarningsCard(
                  sales: d.sales,
                  range: _range,
                  onRange: (r) => setState(() => _range = r),
                ),
                const SizedBox(height: 16),
                _SummaryTiles(sales: d.sales, userId: d.userId),
                const SizedBox(height: 16),
                _SourceCard(sales: d.sales),
                const SizedBox(height: 16),
                _TopEarners(
                  sales: d.sales,
                  onSeeAll: () => _open(const SelfStoreProductsScreen()),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  final List<_Sale> sales;
  const _BalanceCard({required this.sales});

  @override
  Widget build(BuildContext context) {
    final earned =
        sales.where((s) => s.done).fold<double>(0, (a, s) => a + s.amount);
    final pending =
        sales.where((s) => !s.done).fold<double>(0, (a, s) => a + s.amount);
    return MkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Earned from completed orders',
              style: mkSegoe(12, color: const Color(0xFF272B36))),
          const SizedBox(height: 4),
          Text(formatStoreMoney(earned),
              style: mkSegoe(24, weight: FontWeight.w600)),
          if (pending > 0) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F4C5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(LucideIcons.info, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text.rich(TextSpan(children: [
                      TextSpan(
                          text: '${formatStoreMoney(pending)} pending. ',
                          style: mkSegoe(14, weight: FontWeight.w600)),
                      TextSpan(
                          text: 'Counted once delivered or the visit is done.',
                          style: mkSegoe(14)),
                    ])),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MyStoreCard extends StatelessWidget {
  final _Data data;
  final VoidCallback onListings;
  final VoidCallback onOrders;
  final VoidCallback onPreview;
  const _MyStoreCard({
    required this.data,
    required this.onListings,
    required this.onOrders,
    required this.onPreview,
  });

  @override
  Widget build(BuildContext context) {
    final active = data.sales.where((s) => !s.done && !s.isService).length;
    final completed = data.sales.where((s) => s.done).length;
    String two(int n) => n.toString().padLeft(2, '0');
    Widget stat(int n, String label) => Expanded(
          child: Container(
            height: 100,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: const [
                BoxShadow(color: Color(0x33000000), blurRadius: 5)
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(two(n),
                    style: mkSegoe(20,
                        weight: FontWeight.w600, color: MkColors.brand)),
                const SizedBox(height: 4),
                // Scale down rather than break "Completed" mid-word on
                // narrow phones (audit 2026-12-10 "adjust text size").
                for (final line in label.split('\n'))
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(line,
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        style: mkSegoe(11,
                            color: const Color(0xFF272B36), height: 1.3)),
                  ),
              ],
            ),
          ),
        );
    Widget nav(IconData icon, String title, String sub, VoidCallback onTap,
            {String? badge}) =>
        Expanded(
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                boxShadow: const [
                  BoxShadow(color: Color(0x33000000), blurRadius: 5)
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, size: 22, color: MkColors.brand),
                      const Spacer(),
                      if (badge != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: MkColors.brand,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(badge,
                              style: mkSegoe(12, color: Colors.white)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Flexible(child: Text(title, style: mkSegoe(15))),
                      const Icon(LucideIcons.chevronRight, size: 18),
                    ],
                  ),
                  Text(sub, style: mkSegoe(12, color: const Color(0xFF555964))),
                ],
              ),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFB3C0)),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFD3DA), Color(0x00FFFFFF)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              // Same script face as the Home "Trendy" title (audit).
              Text('My Store',
                  style: GoogleFonts.oleoScript(
                      fontSize: 20, color: MkColors.ink, height: 1.4)),
              const SizedBox(width: 6),
              if (data.liveListings > 0)
                Text('•  LIVE',
                    style: mkSegoe(12,
                        weight: FontWeight.w600, color: MkColors.brand))
              else
                Text('•  No live listings',
                    style: mkSegoe(12, color: const Color(0xFF555964))),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              stat(active, 'Active\nOrder'),
              const SizedBox(width: 8),
              stat(completed, 'Completed\nOrder'),
              const SizedBox(width: 8),
              stat(data.newRequests, 'New\nRequests'),
              const SizedBox(width: 8),
              stat(data.liveListings, 'Live\nListings'),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              nav(LucideIcons.shoppingBag, 'My listings',
                  '${data.productListings} Listed', onListings),
              const SizedBox(width: 8),
              nav(
                  LucideIcons.package,
                  'Manage orders',
                  data.newRequests > 0
                      ? '${data.newRequests} new request${data.newRequests == 1 ? '' : 's'}'
                      : 'Orders and bookings',
                  onOrders,
                  badge:
                      data.newRequests > 0 ? '${data.newRequests} New' : null),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 46,
            child: OutlinedButton.icon(
              onPressed: onPreview,
              style: OutlinedButton.styleFrom(
                foregroundColor: MkColors.brand,
                side: const BorderSide(color: MkColors.brand),
                shape: const StadiumBorder(),
              ),
              icon: const Icon(LucideIcons.eye, size: 20),
              label: Text('Preview Store',
                  style: mkSegoe(16,
                      weight: FontWeight.w600, color: MkColors.brand)),
            ),
          ),
        ],
      ),
    );
  }
}

class _EarningsCard extends StatelessWidget {
  final List<_Sale> sales;
  final int range;
  final ValueChanged<int> onRange;
  const _EarningsCard(
      {required this.sales, required this.range, required this.onRange});

  /// Buckets for the chosen range, oldest first: (label, start, end).
  List<(String, DateTime, DateTime)> _buckets(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    switch (range) {
      case 0:
        return [
          for (var i = 6; i >= 0; i--)
            (
              DateFormat('E').format(today.subtract(Duration(days: i))),
              today.subtract(Duration(days: i)),
              today.subtract(Duration(days: i - 1)),
            )
        ];
      case 2:
        return [
          for (var i = 11; i >= 0; i--)
            (
              DateFormat('MMM').format(DateTime(now.year, now.month - i)),
              DateTime(now.year, now.month - i),
              DateTime(now.year, now.month - i + 1),
            )
        ];
      default:
        final start = today.subtract(const Duration(days: 27));
        return [
          for (var w = 0; w < 4; w++)
            (
              '${DateFormat('MMM d').format(start.add(Duration(days: w * 7)))}–${DateFormat('d').format(start.add(Duration(days: w * 7 + 6)))}',
              start.add(Duration(days: w * 7)),
              start.add(Duration(days: w * 7 + 7)),
            )
        ];
    }
  }

  double _sum(DateTime a, DateTime b) => sales
      .where((s) => s.at != null && !s.at!.isBefore(a) && s.at!.isBefore(b))
      .fold<double>(0, (t, s) => t + s.amount);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final buckets = _buckets(now);
    final values = [for (final b in buckets) _sum(b.$2, b.$3)];
    final total = values.fold<double>(0, (a, b) => a + b);
    final span = buckets.last.$3.difference(buckets.first.$2);
    final prev = _sum(buckets.first.$2.subtract(span), buckets.first.$2);
    final change = prev > 0 ? ((total - prev) / prev * 100).round() : null;
    final maxV = values.fold<double>(0, (a, b) => b > a ? b : a);
    const labels = ['7 Days', '30 Days', '12 Months'];
    final periodLabel =
        ['Last 7 days', 'Last 30 days', 'Last 12 months'][range];
    return MkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Earnings', style: mkSegoe(18, weight: FontWeight.w600)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                for (var i = 0; i < 3; i++)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => onRange(i),
                      child: Container(
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: i == range ? MkColors.brand : null,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(labels[i],
                            style: mkSegoe(14,
                                color: i == range
                                    ? Colors.white
                                    : const Color(0xFF272B36))),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Total earned · $periodLabel',
              style: mkSegoe(12, color: const Color(0xFF555964))),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(formatStoreMoney(total),
                  style: mkSegoe(24, weight: FontWeight.w700)),
              if (change != null) ...[
                const SizedBox(width: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: change >= 0
                        ? const Color(0xFFC8F5CF)
                        : const Color(0xFFFCE1E5),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text('${change >= 0 ? '+' : ''}$change% vs previous',
                      style: mkSegoe(12,
                          weight: FontWeight.w600,
                          color: change >= 0
                              ? const Color(0xFF0E6B2A)
                              : MkColors.brand)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 170,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < values.length; i++) ...[
                  if (i > 0) SizedBox(width: values.length > 7 ? 4 : 8),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (values.length <= 7 && values[i] > 0)
                          FittedBox(
                            child: Text(formatStoreMoney(values[i]),
                                style: mkSegoe(12)),
                          ),
                        const SizedBox(height: 4),
                        Container(
                          height: maxV <= 0 ? 4 : 4 + 110 * (values[i] / maxV),
                          decoration: BoxDecoration(
                            color: values[i] == maxV && maxV > 0
                                ? MkColors.brand
                                : const Color(0xFFFF9BAB),
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4)),
                          ),
                        ),
                        const SizedBox(height: 6),
                        FittedBox(
                          child: Text(buckets[i].$1,
                              style:
                                  mkSegoe(11, color: const Color(0xFF555964))),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryTiles extends StatelessWidget {
  final List<_Sale> sales;
  final String userId;
  const _SummaryTiles({required this.sales, required this.userId});

  @override
  Widget build(BuildContext context) {
    final products = sales.where((s) => !s.isService).length;
    final services = sales.length - products;
    final total = sales.fold<double>(0, (a, s) => a + s.amount);
    final avg = sales.isEmpty ? 0.0 : total / sales.length;
    final store = StoreMockState.instance;
    final me = mkCreatorsFromCatalog(store.products, store.services)
        .where((c) => c.id == userId)
        .firstOrNull;
    Widget tile(String head, Widget value, String sub) => Expanded(
          child: Container(
            height: 96,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: const [
                BoxShadow(color: Color(0x33000000), blurRadius: 5)
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(head, style: mkSegoe(12, weight: FontWeight.w600)),
                const SizedBox(height: 6),
                value,
                const SizedBox(height: 4),
                Text(sub,
                    maxLines: 2,
                    style: mkSegoe(12, color: const Color(0xFF555964))),
              ],
            ),
          ),
        );
    return Row(
      children: [
        tile('ORDER', Text('${sales.length}', style: mkSegoe(18)),
            '$products product${products == 1 ? '' : 's'}, $services service${services == 1 ? '' : 's'}'),
        const SizedBox(width: 8),
        tile(
            'AVG ORDER',
            FittedBox(child: Text(formatStoreMoney(avg), style: mkSegoe(18))),
            'Per order'),
        const SizedBox(width: 8),
        tile(
            'RATINGS',
            Row(children: [
              const Icon(Icons.star_rounded, size: 22, color: MkDetail.star),
              const SizedBox(width: 4),
              Text(me?.rating?.toStringAsFixed(1) ?? '—', style: mkSegoe(18)),
            ]),
            '${me?.reviews ?? 0} Reviews'),
      ],
    );
  }
}

class _SourceCard extends StatelessWidget {
  final List<_Sale> sales;
  const _SourceCard({required this.sales});

  @override
  Widget build(BuildContext context) {
    final p = sales
        .where((s) => !s.isService)
        .fold<double>(0, (a, s) => a + s.amount);
    final sv =
        sales.where((s) => s.isService).fold<double>(0, (a, s) => a + s.amount);
    final total = p + sv;
    String pct(double v) => total <= 0
        ? '0%'
        : '${(v / total * 100).round().toString().padLeft(2, '0')}%';
    Widget row(Color c, String label, double v) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(
            children: [
              Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                      color: c, borderRadius: BorderRadius.circular(4))),
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: mkSegoe(16))),
              Text(formatStoreMoney(v),
                  style: mkSegoe(16, weight: FontWeight.w600)),
              const SizedBox(width: 10),
              SizedBox(
                width: 36,
                child: Text(pct(v),
                    textAlign: TextAlign.right,
                    style: mkSegoe(14, color: const Color(0xFF555964))),
              ),
            ],
          ),
        );
    return MkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Where it comes from',
              style: mkSegoe(18, weight: FontWeight.w600)),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 10,
              child: total <= 0
                  ? const ColoredBox(color: Color(0xFFF1F5F5))
                  : Row(
                      children: [
                        if (p > 0)
                          Expanded(
                              flex: (p / total * 1000).round().clamp(1, 1000),
                              child: const ColoredBox(color: MkColors.brand)),
                        if (sv > 0)
                          Expanded(
                              flex: (sv / total * 1000).round().clamp(1, 1000),
                              child:
                                  const ColoredBox(color: Color(0xFF7B3FF2))),
                      ],
                    ),
            ),
          ),
          row(MkColors.brand, 'Products', p),
          row(const Color(0xFF7B3FF2), 'Services', sv),
        ],
      ),
    );
  }
}

class _TopEarners extends StatelessWidget {
  final List<_Sale> sales;
  final VoidCallback onSeeAll;
  const _TopEarners({required this.sales, required this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    final byTitle = <String, (String image, int qty, double total, bool svc)>{};
    for (final s in sales) {
      for (final it in s.items) {
        final cur = byTitle[it.$1];
        byTitle[it.$1] = (
          cur?.$1.isNotEmpty == true ? cur!.$1 : it.$2,
          (cur?.$2 ?? 0) + it.$3,
          (cur?.$3 ?? 0) + it.$4,
          s.isService,
        );
      }
    }
    final top = byTitle.entries.toList()
      ..sort((a, b) => b.value.$3.compareTo(a.value.$3));
    return MkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                  child: Text('Top Earners',
                      style: mkSegoe(18, weight: FontWeight.w600))),
              GestureDetector(
                onTap: onSeeAll,
                child: Text('See All Listings',
                    style: mkSegoe(14,
                        weight: FontWeight.w600, color: MkColors.brand)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (top.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                  'Your best sellers show up here after your first sale.',
                  style: mkSegoe(14, color: const Color(0xFF555964))),
            ),
          for (final (i, e) in top.take(3).indexed)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFC9CCD6)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 22,
                    child: Text('${i + 1}',
                        style: mkSegoe(24,
                                weight: FontWeight.w700, color: MkColors.brand)
                            .copyWith(fontStyle: FontStyle.italic)),
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: StoreItemImage(
                        imageUrl: UrlHelper.absoluteUrl(e.value.$1),
                        icon: e.value.$4
                            ? LucideIcons.briefcaseBusiness
                            : LucideIcons.package,
                        fit: BoxFit.cover,
                        debugLabel: 'mk-top-earner',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.key,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: mkSegoe(16)),
                        Text('${e.value.$2} ${e.value.$4 ? 'Booked' : 'sold'}',
                            style: mkSegoe(12, color: const Color(0xFF555964))),
                      ],
                    ),
                  ),
                  Text(formatStoreMoney(e.value.$3), style: mkSegoe(18)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
