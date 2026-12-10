// Buyer order screens (Figma "My orders", "Order details", "Track order",
// "Rate products", "Rate services"). Orders and bookings come from
// StoreMockState (GET my orders / my bookings) via TrackingOrder.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../store_models.dart';
import '../store_order_tracking_page.dart';
import 'marketplace_creator_page.dart';
import 'marketplace_detail_widgets.dart';
import 'marketplace_detail_cards.dart';
import 'marketplace_figma_home.dart';
import 'marketplace_order_actions.dart';
import 'store_money.dart';
import 'store_shared_widgets.dart';
import 'marketplace_font.dart';
import 'marketplace_variants.dart' show MkVariantChoiceText;

// ─────────────────────────── helpers ───────────────────────────

String _shortId(String id) => id.length > 8
    ? id.substring(id.length - 8).toUpperCase()
    : id.toUpperCase();

String _sellerOf(TrackingOrder o) {
  Map<String, dynamic>? asMap(dynamic v) =>
      v is Map ? v.map((k, val) => MapEntry(k.toString(), val)) : null;
  final candidates = <Map<String, dynamic>?>[
    asMap(o.raw['seller']),
    asMap(o.raw['provider']),
    asMap(asMap(o.raw['service'])?['user_id']),
  ];
  final items = o.raw['items'];
  if (items is List && items.isNotEmpty) {
    final first = asMap(items.first);
    candidates.add(asMap(asMap(first?['product'])?['user_id']));
    candidates.add(asMap(first?['seller']));
  }
  for (final c in candidates) {
    final n = '${c?['full_name'] ?? c?['name'] ?? c?['username'] ?? ''}'.trim();
    if (n.isNotEmpty) return n;
  }
  return '';
}

String? _slotLabel(TrackingOrder o) {
  final date = DateTime.tryParse('${o.raw['booking_date'] ?? ''}');
  final slot = o.raw['time_slot'];
  final start = slot is Map ? '${slot['start'] ?? ''}' : '';
  final p = start.split(':');
  var time = '';
  if (p.length == 2) {
    final h = int.tryParse(p[0]) ?? 0;
    time = '${h % 12 == 0 ? 12 : h % 12}:${p[1]} ${h >= 12 ? 'PM' : 'AM'}';
  }
  final parts = [
    if (date != null) DateFormat('EEE, d MMM').format(date),
    if (time.isNotEmpty) time,
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

String? _pinOf(TrackingOrder o) {
  for (final k in const ['otp', 'pin', 'service_otp', 'verification_code']) {
    final v = '${o.raw[k] ?? ''}'.trim();
    if (v.isNotEmpty && v != 'null') return v;
  }
  return null;
}

({Color bg, Color fg}) _statusColors(String raw) {
  final v = raw.toLowerCase();
  if (v.contains('deliver') || v.contains('complet') || v.contains('confirm')) {
    return (bg: const Color(0xFFB5FAC8), fg: const Color(0xFF034214));
  }
  if (v.contains('cancel') || v.contains('fail') || v.contains('reject')) {
    return (bg: const Color(0xFFFFD6DC), fg: const Color(0xFF8A0017));
  }
  return (bg: const Color(0xFFF4E3AA), fg: const Color(0xFF564003));
}

bool _canCancel(TrackingOrder o) {
  final v = o.rawStatus.toLowerCase();
  return !(v.contains('cancel') ||
      v.contains('deliver') ||
      v.contains('complet') ||
      v.contains('ship') ||
      v.contains('progress'));
}

bool _isDone(TrackingOrder o) {
  final v = o.rawStatus.toLowerCase();
  return v.contains('deliver') || v.contains('complet');
}

Widget _tag(String label, {bool outlined = false}) => Container(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: outlined ? 6 : 4),
      decoration: BoxDecoration(
        color: outlined ? Colors.white : const Color(0xFFE3E7EF),
        borderRadius: BorderRadius.circular(outlined ? 8 : 4),
        border: outlined ? Border.all(color: MkDetail.grey) : null,
      ),
      child: Text(label, style: mkFont(fontSize: 13, color: MkColors.ink)),
    );

/// Grey chip with the chosen variant ("Color: ● Red • Size: M").
Widget _variantTag(Map<String, dynamic> variant) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFE3E7EF),
        borderRadius: BorderRadius.circular(4),
      ),
      child: MkVariantChoiceText(variant,
          style: mkFont(fontSize: 13, color: MkColors.ink)),
    );

/// Figma "My orders": blue Product / Service pill beside the status.
Widget _typePill(String label) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFDCE8FB),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label,
          style: mkFont(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF2563C9))),
    );

Widget _statusPill(String raw) {
  final c = _statusColors(raw);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration:
        BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(8)),
    child: Text(TrackingOrder.prettyStatus(raw),
        style: mkFont(fontSize: 13, fontWeight: FontWeight.w500, color: c.fg)),
  );
}

BoxDecoration _card() => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: const [
        BoxShadow(color: MkColors.shadow, blurRadius: 10, offset: Offset(0, 4)),
      ],
    );

Widget _thumb(String url,
        {double size = 50, IconData icon = LucideIcons.package}) =>
    ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: size,
        height: size,
        child: StoreItemImage(
            imageUrl: url,
            icon: icon,
            fit: BoxFit.cover,
            debugLabel: 'mk-order'),
      ),
    );

Widget _infoLine(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: MkColors.ink),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: mkFont(fontSize: 14, color: MkColors.ink)),
          ),
        ],
      ),
    );

// ─────────────────────────── My Orders ───────────────────────────

enum _OrderFilter { all, products, services }

class MkMyOrdersPage extends StatefulWidget {
  const MkMyOrdersPage({super.key});

  @override
  State<MkMyOrdersPage> createState() => _MkMyOrdersPageState();
}

class _MkMyOrdersPageState extends State<MkMyOrdersPage> {
  _OrderFilter _filter = _OrderFilter.all;
  String _query = '';
  bool _newestFirst = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() => Future.wait([
        StoreMockState.instance.refreshBuyerOrders(),
        StoreMockState.instance.refreshBuyerBookings(),
      ]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MkDetail.pageBg,
      body: Column(
        children: [
          const MkTopBar(title: 'My Orders'),
          Expanded(
            child: AnimatedBuilder(
              animation: StoreMockState.instance,
              builder: (context, _) {
                final store = StoreMockState.instance;
                final products =
                    store.buyerOrders.map(TrackingOrder.fromApiOrder).toList();
                final services = store.buyerBookings
                    .map(TrackingOrder.fromApiBooking)
                    .toList();
                var list = switch (_filter) {
                  _OrderFilter.all => [...products, ...services],
                  _OrderFilter.products => products,
                  _OrderFilter.services => services,
                };
                if (_query.isNotEmpty) {
                  final q = _query.toLowerCase();
                  list = list
                      .where((o) =>
                          o.id.toLowerCase().contains(q) ||
                          o.lines
                              .any((l) => l.title.toLowerCase().contains(q)) ||
                          o.title.toLowerCase().contains(q))
                      .toList();
                }
                list.sort((a, b) {
                  final da = a.placedAt ?? DateTime(2000);
                  final db = b.placedAt ?? DateTime(2000);
                  return _newestFirst ? db.compareTo(da) : da.compareTo(db);
                });
                final loading = store.ordersLoading || store.bookingsLoading;
                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                        16, 24, 16, MediaQuery.of(context).padding.bottom + 24),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 40,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: const [
                                  BoxShadow(
                                      color: Color(0x14000000), blurRadius: 8),
                                ],
                              ),
                              child: Row(
                                children: [
                                  const Icon(LucideIcons.search,
                                      size: 22, color: Color(0xFF555964)),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: TextField(
                                      onChanged: (v) =>
                                          setState(() => _query = v.trim()),
                                      style: mkFont(fontSize: 14),
                                      decoration: InputDecoration(
                                        isDense: true,
                                        filled: false,
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        hintText: 'Search...',
                                        hintStyle: mkFont(
                                            fontSize: 14,
                                            color: MkDetail.text2),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          GestureDetector(
                            onTap: () =>
                                setState(() => _newestFirst = !_newestFirst),
                            child: Container(
                              width: 52,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: MkDetail.line),
                              ),
                              // Figma icon stroke #272B36 (audit: was the
                              // theme's faint grey).
                              child: Icon(
                                  _newestFirst
                                      ? LucideIcons.arrowDownWideNarrow
                                      : LucideIcons.arrowUpNarrowWide,
                                  size: 22,
                                  color: const Color(0xFF272B36)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            MkCountChip(
                              label: 'All',
                              count: products.length + services.length,
                              selected: _filter == _OrderFilter.all,
                              onTap: () =>
                                  setState(() => _filter = _OrderFilter.all),
                            ),
                            const SizedBox(width: 10),
                            MkCountChip(
                              label: 'Products',
                              count: products.length,
                              selected: _filter == _OrderFilter.products,
                              onTap: () => setState(
                                  () => _filter = _OrderFilter.products),
                            ),
                            const SizedBox(width: 10),
                            MkCountChip(
                              label: 'Services',
                              count: services.length,
                              selected: _filter == _OrderFilter.services,
                              onTap: () => setState(
                                  () => _filter = _OrderFilter.services),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (loading && list.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (list.isEmpty)
                        StoreEmptyState(
                          icon: store.lastError != null
                              ? LucideIcons.cloudOff
                              : LucideIcons.packageSearch,
                          title: store.lastError != null
                              ? "Couldn't load orders"
                              : 'No orders yet',
                          body: store.lastError != null
                              ? '${store.lastError}'
                              : 'Your product orders and service bookings will appear here.',
                        )
                      else
                        for (final o in list) ...[
                          _OrderCard(order: o),
                          const SizedBox(height: 24),
                        ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final TrackingOrder order;
  const _OrderCard({required this.order});

  void _details(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => MkOrderDetailsPage(order: order)));

  @override
  Widget build(BuildContext context) {
    final placed = order.placedAt;
    final itemCount = order.isService ? 1 : order.lines.length;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: MkDetail.pageBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Order ID #${_shortId(order.id)}',
                          style: mkFont(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              color: MkColors.ink)),
                    ),
                    Text(formatStoreMoney(order.amount),
                        style: mkFont(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: MkColors.ink)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  [
                    if (placed != null)
                      'Placed on ${DateFormat('d MMM, yyyy').format(placed)}',
                    order.isService
                        ? '1 Service'
                        : '$itemCount Product${itemCount == 1 ? '' : 's'}',
                  ].join('  •  '),
                  style: mkFont(fontSize: 12, color: MkDetail.text2),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _OrderPartCard(order: order, compact: true),
          TextButton(
            onPressed: () => _details(context),
            style: TextButton.styleFrom(foregroundColor: MkColors.brand),
            child: Text('View Details',
                style: mkFont(fontSize: 16, fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }
}

/// One product order or one service booking (used in lists and details).
class _OrderPartCard extends StatefulWidget {
  final TrackingOrder order;
  final bool compact;
  const _OrderPartCard({required this.order, this.compact = false});

  @override
  State<_OrderPartCard> createState() => _OrderPartCardState();
}

class _OrderPartCardState extends State<_OrderPartCard> {
  TrackingOrder get o => widget.order;

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  List<Widget> _actions(BuildContext context) {
    final track = MkPrimaryButton(
      label: 'Track order',
      onTap: () => _open(MkTrackOrderPage(order: o)),
    );
    if (widget.compact) return [track];
    final rate = GestureDetector(
      onTap: () => _open(MkRatePage(order: o)),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F5),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                  o.isService ? 'Rate their Services' : 'Rate this Product',
                  style: mkSegoe(13, weight: FontWeight.w500)),
            ),
            const MkStars(rating: 0, size: 24),
          ],
        ),
      ),
    );
    if (_isDone(o)) {
      if (o.isService) return [rate];
      return [
        GestureDetector(
          onTap: () => _open(MkTrackOrderPage(order: o)),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              gradient: const LinearGradient(
                  colors: [Color(0xFFDDF5DF), Color(0xFFEFFAF0)]),
            ),
            child: Row(
              children: [
                const Icon(LucideIcons.truck,
                    size: 22, color: Color(0xFF128A3E)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(TrackingOrder.prettyStatus(o.rawStatus),
                      style: mkSegoe(14, color: const Color(0xFF128A3E))),
                ),
                Text('Track Order', style: mkSegoe(16)),
                const Icon(LucideIcons.chevronRight, size: 20),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          height: 54,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFC9CCD6)),
          ),
          child: Row(
            children: [
              for (final (i, a) in [
                (MkOrderAction.returnItem, LucideIcons.rotateCcw, 'Return'),
                (MkOrderAction.replace, LucideIcons.arrowRightLeft, 'Replace'),
              ].indexed) ...[
                if (i > 0)
                  const VerticalDivider(
                      width: 1,
                      indent: 10,
                      endIndent: 10,
                      color: Color(0xFFC9CCD6)),
                Expanded(
                  child: InkWell(
                    onTap: () =>
                        _open(MkOrderActionPage(order: o, action: a.$1)),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(a.$2, size: 20, color: MkColors.brand),
                        const SizedBox(width: 8),
                        Text(a.$3, style: mkSegoe(16, color: MkColors.brand)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        rate,
      ];
    }
    final cancel = _canCancel(o)
        ? MkPrimaryButton(
            label: 'Cancel',
            outlined: true,
            onTap: () => _open(
                MkOrderActionPage(order: o, action: MkOrderAction.cancel)),
          )
        : null;
    final primary = o.isService && _canCancel(o)
        ? MkPrimaryButton(
            label: 'Reschedule',
            onTap: () => _open(MkReschedulePage(order: o)),
          )
        : track;
    return [
      Row(
        children: [
          Expanded(child: primary),
          if (cancel != null) ...[
            const SizedBox(width: 10),
            Expanded(child: cancel),
          ],
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final seller = _sellerOf(o);
    final pin = _pinOf(o);
    final slot = _slotLabel(o);
    final first = o.lines.isEmpty ? null : o.lines.first;
    final subLines =
        o.isService ? o.lines.skip(1).toList() : const <TrackingLine>[];
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: MkDetail.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (pin != null) _tag('Pin: $pin', outlined: true),
              const Spacer(),
              _typePill(o.isService ? 'Service' : 'Product'),
              const SizedBox(width: 8),
              _statusPill(o.rawStatus.isEmpty ? o.status : o.rawStatus),
            ],
          ),
          if (seller.isNotEmpty && !widget.compact) ...[
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(children: [
                const TextSpan(text: 'by '),
                TextSpan(
                    text: seller,
                    style:
                        const TextStyle(decoration: TextDecoration.underline)),
              ]),
              style: mkFont(fontSize: 12, color: MkDetail.grey),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _thumb(o.imageUrl,
                  icon: o.isService
                      ? LucideIcons.briefcaseBusiness
                      : LucideIcons.package),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(o.isService ? o.title : (first?.title ?? o.title),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: mkFont(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: MkColors.ink)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: o.isService
                          ? [
                              for (final l in subLines)
                                _tag('${l.title} × ${l.quantity}'),
                            ]
                          : [
                              if (first != null) _tag('Qty ${first.quantity}'),
                              if (first != null && first.variant.isNotEmpty)
                                _variantTag(first.variant),
                              if (o.lines.length > 1)
                                _tag('+${o.lines.length - 1} more'),
                            ],
                    ),
                    if (!widget.compact && !o.isService && first != null) ...[
                      const SizedBox(height: 6),
                      Text(formatStoreMoney(first.price * first.quantity),
                          style: mkFont(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: MkColors.ink)),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Divider(height: 1, color: MkDetail.line),
          if (o.isService && slot != null)
            _infoLine(LucideIcons.calendarDays, slot)
          else if (!o.isService)
            _infoLine(
                LucideIcons.calendarDays, TrackingOrder.prettyStatus(o.status)),
          if (o.address.trim().isNotEmpty)
            _infoLine(LucideIcons.mapPin, o.address.replaceAll('\n', ', ')),
          const SizedBox(height: 12),
          ..._actions(context),
        ],
      ),
    );
  }
}

// ─────────────────────────── Order details ───────────────────────────

class MkOrderDetailsPage extends StatelessWidget {
  final TrackingOrder order;
  const MkOrderDetailsPage({super.key, required this.order});

  String get _paymentMethod {
    final raw =
        '${order.raw['payment_method'] ?? order.raw['paymentMethod'] ?? ''}';
    if (raw.isEmpty) return '—';
    return TrackingOrder.prettyStatus(raw);
  }

  void _shareReceipt() {
    final b = StringBuffer()
      ..writeln('bSmart receipt')
      ..writeln('Order #${_shortId(order.id)}');
    if (order.placedAt != null) {
      b.writeln(
          'Placed on ${DateFormat('d MMM yyyy').format(order.placedAt!)}');
    }
    for (final l in order.lines) {
      b.writeln(
          '${l.title} × ${l.quantity}  ${formatStoreMoney(l.price * l.quantity)}');
    }
    b.writeln('Total paid: ${formatStoreMoney(order.amount)}');
    Share.share(b.toString());
  }

  @override
  Widget build(BuildContext context) {
    final placed = order.placedAt;
    final coins = double.tryParse(
            '${order.raw['coins_used'] ?? order.raw['coins_to_use'] ?? ''}') ??
        0;
    final linesTotal =
        order.lines.fold<double>(0, (s, l) => s + l.price * l.quantity);
    Padding row(String a, String b, {Color? color, bool bold = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(a,
                    style:
                        mkFont(fontSize: 14, color: color ?? MkDetail.text2)),
              ),
              Text(b,
                  style: mkFont(
                      fontSize: 14,
                      fontWeight: bold ? FontWeight.w600 : FontWeight.w500,
                      color: color ?? MkColors.ink)),
            ],
          ),
        );
    return Scaffold(
      backgroundColor: MkDetail.pageBg,
      body: Column(
        children: [
          Container(
            color: Colors.white,
            child: Column(
              children: [
                const MkTopBar(title: 'Order Details'),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Text(
                    [
                      'Order #${_shortId(order.id)}',
                      if (placed != null)
                        'Placed on ${DateFormat('d MMM, yyyy').format(placed)}',
                    ].join('  •  '),
                    style: mkFont(fontSize: 12, color: MkDetail.text2),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: StoreMockState.instance,
              builder: (context, _) => ListView(
                padding: EdgeInsets.fromLTRB(
                    16, 16, 16, MediaQuery.of(context).padding.bottom + 24),
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: _card(),
                    child: _OrderPartCard(order: order),
                  ),
                  const SizedBox(height: 24),
                  GestureDetector(
                    onTap: () =>
                        Navigator.of(context).pushNamed('/contact-support'),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: MkColors.brand),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: MkColors.brand.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(LucideIcons.lifeBuoy,
                                size: 22, color: MkColors.brand),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text('Need help with this order?',
                                style: mkFont(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: MkColors.ink)),
                          ),
                          const Icon(LucideIcons.chevronRight, size: 22),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  // 8pt inset like the bill summary (audit 2026-12-10).
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: _card(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (placed != null)
                          row('Order date',
                              DateFormat('d MMMM, yyyy').format(placed)),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text('Order ID',
                                    style: mkFont(
                                        fontSize: 14, color: MkDetail.text2)),
                              ),
                              Text('#${_shortId(order.id)}',
                                  style: mkFont(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500)),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () {
                                  Clipboard.setData(
                                      ClipboardData(text: order.id));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content: Text('Order ID copied')),
                                  );
                                },
                                child: const Icon(LucideIcons.copy, size: 18),
                              ),
                            ],
                          ),
                        ),
                        row('Payment Method', _paymentMethod),
                        const Divider(height: 16, color: MkDetail.line),
                        for (final l in order.lines) ...[
                          row('${l.title} × ${l.quantity}',
                              formatStoreMoney(l.price * l.quantity)),
                          if (l.variant.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: MkVariantChoiceText(l.variant),
                              ),
                            ),
                        ],
                        row(
                            'Subtotal',
                            formatStoreMoney(
                                linesTotal > 0 ? linesTotal : order.amount),
                            color: MkColors.brand),
                        if (coins > 0) ...[
                          const Divider(height: 16, color: MkDetail.line),
                          row('B-coins Discount', '-${formatStoreMoney(coins)}',
                              color: const Color(0xFF128A3E)),
                        ],
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 10),
                          decoration: BoxDecoration(
                            color: MkDetail.pageBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text('Total Paid',
                                    style: mkFont(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500)),
                              ),
                              Text(formatStoreMoney(order.amount),
                                  style: mkFont(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w600,
                                      color: MkColors.brand)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            onPressed: _shareReceipt,
                            style: OutlinedButton.styleFrom(
                              shape: const StadiumBorder(),
                              side: const BorderSide(color: MkDetail.grey),
                              foregroundColor: MkDetail.grey,
                            ),
                            child: Text('Download Receipt',
                                style: mkFont(
                                    fontSize: 16, fontWeight: FontWeight.w500)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────── Track order ───────────────────────────

class MkTrackOrderPage extends StatelessWidget {
  final TrackingOrder order;
  const MkTrackOrderPage({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final steps = order.isService
        ? const ['Booking Requested', 'Confirmed', 'In Progress', 'Completed']
        : const ['Order Confirmed', 'Item Packed', 'Shipped', 'Delivered'];
    final cancelled = order.rawStatus.toLowerCase().contains('cancel');
    final current = order.currentStep;
    final placed = order.placedAt;
    final first = order.lines.isEmpty ? null : order.lines.first;
    final seller = _sellerOf(order);
    return Scaffold(
      backgroundColor: MkDetail.pageBg,
      body: Column(
        children: [
          const MkTopBar(title: 'Track Order'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: _card(),
                  child: Row(
                    children: [
                      _thumb(order.imageUrl, size: 70),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (seller.isNotEmpty)
                              Text.rich(
                                TextSpan(children: [
                                  const TextSpan(text: 'by '),
                                  TextSpan(
                                      text: seller,
                                      style: const TextStyle(
                                          decoration:
                                              TextDecoration.underline)),
                                ]),
                                style:
                                    mkFont(fontSize: 12, color: MkDetail.grey),
                              ),
                            const SizedBox(height: 4),
                            Text(
                                order.isService
                                    ? order.title
                                    : (first?.title ?? order.title),
                                style: mkFont(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: MkColors.ink)),
                            const SizedBox(height: 6),
                            if (first != null) _tag('Qty ${first.quantity}'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: _card(),
                  child: cancelled
                      ? Row(
                          children: [
                            const Icon(LucideIcons.circleX,
                                color: Color(0xFFB3261E)),
                            const SizedBox(width: 10),
                            Text(
                                'This ${order.isService ? 'booking' : 'order'} was cancelled',
                                style: mkFont(fontSize: 16)),
                          ],
                        )
                      : Column(
                          children: [
                            for (var i = 0; i < steps.length; i++)
                              _TimelineRow(
                                title: steps[i],
                                subtitle: i == 0 && placed != null
                                    ? DateFormat("d MMM yyyy 'at' h:mm a")
                                        .format(placed)
                                    : i <= current
                                        ? 'Done'
                                        : 'Pending',
                                state: i < current
                                    ? 2
                                    : i == current
                                        ? 1
                                        : 0,
                                last: i == steps.length - 1,
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  final String title;
  final String subtitle;

  /// 0 = upcoming, 1 = current, 2 = done.
  final int state;
  final bool last;
  const _TimelineRow({
    required this.title,
    required this.subtitle,
    required this.state,
    required this.last,
  });

  @override
  Widget build(BuildContext context) {
    final current = state == 1;
    final reached = state >= 1;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 40,
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border:
                        Border.all(color: const Color(0xFFE3E7EF), width: 1.5),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: current
                          ? MkColors.brand
                          : reached
                              ? const Color(0xFFE5B7C7)
                              : const Color(0xFFE3E7EF),
                    ),
                    child: reached
                        ? const Icon(LucideIcons.check,
                            size: 18, color: Colors.white)
                        : null,
                  ),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 4,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: const Color(0xFFE3E7EF),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 6, bottom: last ? 0 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: mkFont(
                          fontSize: 16,
                          fontWeight:
                              current ? FontWeight.w600 : FontWeight.w400,
                          color: MkColors.ink)),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      style: mkFont(fontSize: 12, color: MkDetail.grey2)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────── Rate product / service ───────────────────────────

/// Rating form (Figma "Rate products" / "Rate services"). The backend has no
/// reviews endpoint yet, so the form explains that instead of pretending to
/// save.
class MkRatePage extends StatefulWidget {
  final TrackingOrder order;
  const MkRatePage({super.key, required this.order});

  @override
  State<MkRatePage> createState() => _MkRatePageState();
}

class _MkRatePageState extends State<MkRatePage> {
  final Map<int, int> _stars = {};
  final Set<String> _good = {};
  final _review = TextEditingController();

  @override
  void dispose() {
    _review.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final lines =
        o.isService ? o.lines.skip(1).toList() : o.lines.take(1).toList();
    final rateTargets = lines.isEmpty ? o.lines.take(1).toList() : lines;
    final chips = o.isService
        ? const [
            'Professionally handled',
            'On time',
            'Clean work',
            'Explained clearly',
            'Fair price'
          ]
        : const [
            'As described',
            'Good Packaging',
            'Value for money',
            'Fast Delivery speed'
          ];
    final seller = _sellerOf(o);
    Widget title(String t, {bool optional = false}) => Padding(
          padding: const EdgeInsets.fromLTRB(0, 24, 0, 16),
          child: Text.rich(TextSpan(children: [
            TextSpan(
                text: t,
                style: mkFont(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: MkColors.ink)),
            if (optional)
              TextSpan(
                  text: ' (optional)',
                  style: mkFont(fontSize: 18, color: MkDetail.text2)),
          ])),
        );
    Widget starRow(int i) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var s = 1; s <= 5; s++)
              GestureDetector(
                onTap: () => setState(() => _stars[i] = s),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: MkDetail.grey),
                  ),
                  child: Icon(
                    (_stars[i] ?? 0) >= s
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color:
                        (_stars[i] ?? 0) >= s ? MkDetail.star : MkDetail.grey,
                  ),
                ),
              ),
          ],
        );
    return Scaffold(
      backgroundColor: MkDetail.pageBg,
      body: Column(
        children: [
          MkTopBar(title: o.isService ? 'Rate Service' : 'Rate Product'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: _card(),
                  child: Row(
                    children: [
                      _thumb(o.imageUrl, size: 70),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (seller.isNotEmpty)
                              Text('by $seller',
                                  style: mkFont(
                                      fontSize: 12, color: MkDetail.grey)),
                            Text(o.title,
                                style: mkFont(
                                    fontSize: 14, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                title(o.isService ? 'Rate This Service' : 'Rate This product'),
                for (var i = 0; i < rateTargets.length; i++) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: _card(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (o.isService) ...[
                          Text(
                              '${rateTargets[i].title}  ·  Qty ${rateTargets[i].quantity}',
                              style: mkFont(fontSize: 14)),
                          const Divider(height: 24),
                        ],
                        starRow(i),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                title('What went well?', optional: true),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: _card(),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final c in chips)
                        GestureDetector(
                          onTap: () => setState(() => _good.contains(c)
                              ? _good.remove(c)
                              : _good.add(c)),
                          child: Container(
                            height: 40,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            alignment: Alignment.center,
                            decoration: ShapeDecoration(
                              color: _good.contains(c)
                                  ? MkColors.brand.withValues(alpha: 0.25)
                                  : Colors.white,
                              shape: StadiumBorder(
                                side: BorderSide(
                                    color: _good.contains(c)
                                        ? MkColors.brand
                                        : MkColors.ink),
                              ),
                            ),
                            child: Text(c,
                                style: mkFont(
                                    fontSize: 14,
                                    color: _good.contains(c)
                                        ? MkColors.brand
                                        : MkColors.ink)),
                          ),
                        ),
                    ],
                  ),
                ),
                title('Write a review', optional: true),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFC9CCD6)),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: TextField(
                    controller: _review,
                    maxLines: 5,
                    maxLength: 500,
                    style: mkFont(fontSize: 14),
                    decoration: InputDecoration(
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      hintText:
                          'Tell others what you liked or what could be better',
                      hintStyle: mkFont(fontSize: 14, color: MkDetail.grey2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F4C5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(LucideIcons.info, size: 16),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          "Ratings can't be submitted yet — reviews are coming to bSmart soon.",
                          style: mkFont(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(
                16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
            color: Colors.white,
            child: const MkPrimaryButton(label: 'Submit', onTap: null),
          ),
        ],
      ),
    );
  }
}
