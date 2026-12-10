import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../utils/url_helper.dart';
import 'shared/store_shared_widgets.dart';
import 'store_models.dart';
import 'store_order_tracking_page.dart';
import 'store_theme.dart';
import 'shared/marketplace_variants.dart' show MkVariantChoiceText;

class SelfStoreOrdersPage extends StatefulWidget {
  final bool showHeader;

  const SelfStoreOrdersPage({
    super.key,
    this.showHeader = true,
  });

  @override
  State<SelfStoreOrdersPage> createState() => _SelfStoreOrdersPageState();
}

enum _OrderMode { buy, sell }

typedef _SelfOrder = StoreMockOrder;

class _SelfStoreOrdersPageState extends State<SelfStoreOrdersPage> {
  _OrderMode _orderMode = _OrderMode.buy;
  final Set<String> _advancingIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      StoreMockState.instance.refreshBuyerOrders();
      StoreMockState.instance.refreshSellerOrders();
    });
  }

  List<_SelfOrder> get _liveOrders =>
      StoreMockState.instance.sellerOrders.map(_mockFromApi).toList();

  List<_SelfOrder> get _buyerOrders =>
      StoreMockState.instance.buyerOrders.map(_mockFromApi).toList();

  static _SelfOrder _mockFromApi(Map<String, dynamic> m) {
    final id = StoreMockState.orderIdOf(m).isEmpty
        ? 'order'
        : StoreMockState.orderIdOf(m);
    final statusStr = StoreMockState.statusOf(m);
    final status = switch (statusStr) {
      'processing' => StoreMockOrderStatus.processing,
      'shipped' => StoreMockOrderStatus.shipped,
      'delivered' || 'completed' => StoreMockOrderStatus.completed,
      _ => StoreMockOrderStatus.newOrder,
    };
    final ship = m['shipping_address'];
    final customer = ship is Map
        ? (ship['name']?.toString() ?? 'Customer')
        : (m['buyer_name']?.toString() ?? 'Customer');
    final address = ship is Map
        ? [
            ship['name'],
            ship['address_line1'],
            '${ship['city'] ?? ''}, ${ship['state'] ?? ''} ${ship['pincode'] ?? ''}'
          ].where((e) => (e?.toString().trim().isNotEmpty ?? false)).join('\n')
        : '';
    final amount = StoreMockState.amountOf(m);
    final rawItems = m['items'];
    final lines = <StoreMockCartLine>[];
    if (rawItems is List) {
      for (final r in rawItems.whereType<Map>()) {
        final map = r.map((k, v) => MapEntry(k.toString(), v));
        final prod = map['product'] ??
            map['product_details'] ??
            map['productDetail'] ??
            map['item'] ??
            map['listing'];
        final pm =
            prod is Map ? prod.map((k, v) => MapEntry(k.toString(), v)) : map;
        final title = (pm['name'] ?? pm['title'] ?? 'Item').toString();
        final price = StoreMockState.amountOf(pm);
        final qty = (map['quantity'] is num)
            ? (map['quantity'] as num).toInt()
            : int.tryParse('${map['quantity'] ?? 1}') ?? 1;
        lines.add(StoreMockCartLine(
          item: StoreMockCatalogItem(
            id: (pm['id'] ?? pm['_id'] ?? title).toString(),
            type: StoreMockItemType.product,
            title: title,
            category: (pm['category'] ?? 'Product').toString(),
            description: '',
            imageUrl: _orderImageOf(pm, fallback: map),
            icon: LucideIcons.package,
            price: price,
            duration: '2-3 days',
            rating: 'New',
            reviews: '0',
            raw: Map<String, dynamic>.from(pm),
          ),
          quantity: qty.clamp(1, 99),
          // Buyer's variant snapshot (`Order.items[].variant`).
          variant: map['variant'] is Map
              ? (map['variant'] as Map).map((k, v) => MapEntry(k.toString(), v))
              : const {},
        ));
      }
    }
    return StoreMockOrder(
      id: id,
      customerName: customer,
      avatarColor: const Color(0xFFEAD8CC),
      status: status,
      lines: lines,
      paidAmount: amount,
      bCoinsSavings: 0,
      address: address.isEmpty ? customer : address,
    );
  }

  static String _orderImageOf(
    Map<String, dynamic> pm, {
    Map<String, dynamic>? fallback,
  }) {
    final primary = StoreMockState.firstImageUrl(pm);
    if (primary.isNotEmpty) return primary;

    final source = fallback;
    if (source == null) return '';
    for (final key in const [
      'product_image',
      'productImage',
      'item_image',
      'itemImage',
      'image_url',
      'imageUrl',
      'thumbnail',
      'cover_image',
      'coverImage',
    ]) {
      final value = source[key]?.toString().trim();
      if (value != null && value.isNotEmpty && value != 'null') {
        return UrlHelper.absoluteUrl(value);
      }
    }
    return StoreMockState.firstImageUrl(source);
  }

  @override
  Widget build(BuildContext context) {
    return _buildListPage();
  }

  /// One detail page for every order: the tracking detail. Buyer taps open
  /// it directly; seller taps add an advance-status action on top.
  void _openOrder(StoreMockOrder order) {
    final canAdvance = _orderMode == _OrderMode.sell &&
        order.status != StoreMockOrderStatus.completed;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StoreOrderTrackingDetailPage(
          order: TrackingOrder.fromStoreOrder(order),
          sellerAdvanceLabel:
              canAdvance ? _advanceLabelFor(order.status) : null,
          onSellerAdvance: canAdvance
              ? () => _advanceSellerOrder(order.id, order.status)
              : null,
        ),
      ),
    );
  }

  static String _advanceLabelFor(StoreMockOrderStatus status) {
    return switch (status) {
      StoreMockOrderStatus.newOrder => 'Start processing',
      StoreMockOrderStatus.processing => 'Mark as shipped',
      StoreMockOrderStatus.shipped => 'Mark as delivered',
      StoreMockOrderStatus.completed => 'Mark as delivered',
    };
  }

  Future<void> _advanceSellerOrder(
      String orderId, StoreMockOrderStatus status) async {
    if (_advancingIds.contains(orderId)) return;
    final next = switch (status) {
      StoreMockOrderStatus.newOrder => 'processing',
      StoreMockOrderStatus.processing => 'shipped',
      StoreMockOrderStatus.shipped => 'delivered',
      StoreMockOrderStatus.completed => 'delivered',
    };
    setState(() => _advancingIds.add(orderId));
    try {
      await StoreMockState.instance.advanceOrderStatus(orderId, next);
      await StoreMockState.instance.refreshSellerOrders();
      if (!mounted) return;
      Navigator.of(context).maybePop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Order status updated.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Status update failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _advancingIds.remove(orderId));
    }
  }

  Widget _buildListPage() {
    return AnimatedBuilder(
      animation: StoreMockState.instance,
      builder: (context, _) {
        final liveOrders =
            _orderMode == _OrderMode.sell ? _liveOrders : _buyerOrders;
        final loading = StoreMockState.instance.ordersLoading;
        final error = !loading && liveOrders.isEmpty
            ? StoreMockState.instance.lastError
            : null;
        final topInset =
            widget.showHeader ? 12.0 : MediaQuery.of(context).padding.top + 12;
        return SliverList.list(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(18, topInset, 18, 0),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF0B1030), Color(0xFF1B2560)],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0B1030).withValues(alpha: 0.3),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _OrderModeTab(
                        icon: LucideIcons.shoppingBag,
                        label: 'Buy',
                        count: _buyerOrders.length,
                        selected: _orderMode == _OrderMode.buy,
                        onTap: () =>
                            setState(() => _orderMode = _OrderMode.buy),
                      ),
                    ),
                    Expanded(
                      child: _OrderModeTab(
                        icon: LucideIcons.store,
                        label: 'Sell',
                        count: _liveOrders.length,
                        selected: _orderMode == _OrderMode.sell,
                        onTap: () =>
                            setState(() => _orderMode = _OrderMode.sell),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (loading)
              const Padding(
                padding: EdgeInsets.fromLTRB(18, 16, 18, 0),
                child: LinearProgressIndicator(),
              ),
            if (!loading && liveOrders.isNotEmpty)
              _MotionStrip(orders: liveOrders),
            const SizedBox(height: 8),
            for (final order in liveOrders)
              _OrderSummaryCard(
                order: order,
                isSeller: _orderMode == _OrderMode.sell,
                onViewOrder: () => _openOrder(order),
              ),
            if (liveOrders.isEmpty && !loading)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 24, 18, 0),
                child: StoreEmptyState(
                  icon: _orderMode == _OrderMode.buy
                      ? LucideIcons.shoppingBag
                      : LucideIcons.store,
                  title: 'No orders here',
                  body: _orderMode == _OrderMode.buy
                      ? 'Orders you place will appear here.'
                      : 'Orders for this status will appear here.',
                ),
              ),
            if (error != null && !loading)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                child: OutlinedButton.icon(
                  onPressed: () {
                    if (_orderMode == _OrderMode.buy) {
                      StoreMockState.instance.refreshBuyerOrders();
                    } else {
                      StoreMockState.instance.refreshSellerOrders();
                    }
                  },
                  icon: const Icon(LucideIcons.refreshCw, size: 16),
                  label: const Text('Retry'),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Plain status label for simple users (no ids, no jargon).
String _plainStatusLabel(StoreMockOrderStatus status) {
  return switch (status) {
    StoreMockOrderStatus.newOrder => 'New',
    StoreMockOrderStatus.processing => 'Processing',
    StoreMockOrderStatus.shipped => 'Shipped',
    StoreMockOrderStatus.completed => 'Delivered',
  };
}

class _MotionStrip extends StatelessWidget {
  final List<StoreMockOrder> orders;

  const _MotionStrip({required this.orders});

  @override
  Widget build(BuildContext context) {
    final active = orders
        .where((o) => o.status != StoreMockOrderStatus.completed)
        .toList();
    final value = active.fold<double>(0, (sum, o) => sum + o.paidAmount);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFF0B1030), Color(0xFF2A1B5E)],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                LucideIcons.activity,
                color: Color(0xFF5EEAD4),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${active.length} ACTIVE',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.65),
                      fontSize: 10,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${StoreMockState.instance.money(value)} in motion',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderModeTab extends StatelessWidget {
  final IconData icon;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _OrderModeTab({
    required this.icon,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 46,
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF0A9BA0), Color(0xFF078D92)],
                )
              : null,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : const Color(0xFF9AA3C7),
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : const Color(0xFF9AA3C7),
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withValues(alpha: 0.22)
                    : Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: selected ? Colors.white : const Color(0xFF9AA3C7),
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderSummaryCard extends StatelessWidget {
  final StoreMockOrder order;
  final bool isSeller;
  final VoidCallback onViewOrder;

  const _OrderSummaryCard({
    required this.order,
    this.isSeller = false,
    required this.onViewOrder,
  });

  String get _title {
    if (order.lines.isEmpty) return 'Order';
    final first = order.lines.first.item.title;
    if (order.lines.length == 1) return first;
    return '$first + ${order.lines.length - 1} more';
  }

  String get _subtitle {
    final count =
        '${order.itemCount} ${order.itemCount == 1 ? 'item' : 'items'}';
    if (isSeller && order.customerName.trim().isNotEmpty) {
      return '${order.customerName} • $count';
    }
    return count;
  }

  Color get _stripe {
    return switch (order.status) {
      StoreMockOrderStatus.newOrder => const Color(0xFF078D92),
      StoreMockOrderStatus.processing => const Color(0xFFE87822),
      StoreMockOrderStatus.shipped => const Color(0xFF2442B5),
      StoreMockOrderStatus.completed => const Color(0xFF139B54),
    };
  }

  String get _shortId {
    final id = order.id.trim().toUpperCase();
    if (id.isEmpty) return 'ORDER';
    final clean = id.replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (clean.isEmpty) return 'ORDER';
    return '#${clean.substring(0, clean.length > 8 ? 8 : clean.length)}';
  }

  @override
  Widget build(BuildContext context) {
    final firstLine = order.lines.isEmpty ? null : order.lines.first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
      child: InkWell(
        onTap: onViewOrder,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border(
              left: BorderSide(color: _stripe, width: 4),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StoreProductThumb(
                imageUrl: firstLine?.item.imageUrl ?? '',
                icon: firstLine?.item.icon ?? LucideIcons.package,
                size: 56,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _shortId,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF8B90A2),
                        fontSize: 10,
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF060D35),
                        fontSize: 14,
                        height: 1.25,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (firstLine != null &&
                        firstLine.variantKey.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      MkVariantChoiceText(firstLine.variant,
                          style: const TextStyle(
                              color: Color(0xFF596174),
                              fontSize: 12,
                              fontWeight: FontWeight.w600)),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      _subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF596174),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _StatusPill(status: order.status),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    StoreMockState.instance.money(order.paidAmount),
                    style: const TextStyle(
                      color: Color(0xFF060D35),
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F4F8),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      LucideIcons.chevronRight,
                      color: Color(0xFF060D35),
                      size: 17,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final StoreMockOrderStatus status;

  const _StatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      StoreMockOrderStatus.newOrder => (
          const Color(0xFFE9F6F5),
          const Color(0xFF078D92)
        ),
      StoreMockOrderStatus.processing => (
          const Color(0xFFFFF3E6),
          const Color(0xFFB26A00)
        ),
      StoreMockOrderStatus.shipped => (
          const Color(0xFFEAF3FF),
          const Color(0xFF2442B5)
        ),
      StoreMockOrderStatus.completed => (
          const Color(0xFFE9F8E6),
          const Color(0xFF047C58)
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _plainStatusLabel(status),
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Status hero: big pill + headline + item count.
