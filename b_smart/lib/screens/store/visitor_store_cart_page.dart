// My cart (Figma "My cart", "Apply B-coins & Vouchers", "Change
// Availability"). Products come from the store cart; services are the
// booking requests in ServiceCartState. Products check out through the
// payment page; services through a booking order.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../services/razorpay_checkout_service.dart';
import '../../services/wallet_service.dart';
import 'service_cart_state.dart';
import 'shared/marketplace_availability_picker.dart';
import 'shared/marketplace_creator_page.dart';
import 'shared/marketplace_detail_widgets.dart';
import 'shared/marketplace_figma_home.dart';
import 'shared/store_money.dart';
import 'shared/store_shared_widgets.dart';
import 'store_address_book.dart';
import 'store_models.dart';
import 'store_saved_address_page.dart';
import 'store_wishlist.dart';
import 'visitor_product_payment_page.dart';
import 'visitor_service_booking_flow_page.dart';
import 'visitor_service_detail_page.dart';

class VisitorStoreCartPage extends StatefulWidget {
  final String? ownerUserId;
  final bool showBackButton;
  final bool showContinueShopping;
  final bool showHeader;
  final void Function(BuildContext context)? onBack;
  final void Function(BuildContext context)? onContinueShopping;

  const VisitorStoreCartPage({
    super.key,
    this.ownerUserId,
    this.showBackButton = false,
    this.showContinueShopping = false,
    this.showHeader = true,
    this.onBack,
    this.onContinueShopping,
  });

  @override
  State<VisitorStoreCartPage> createState() => _VisitorStoreCartPageState();
}

class _VisitorStoreCartPageState extends State<VisitorStoreCartPage> {
  final Set<String> _selectedKeys = {};
  final Set<String> _knownKeys = {};
  final Set<ServiceCartLine> _selectedServices = {};
  final Set<ServiceCartLine> _knownServices = {};
  int _coins = 0;
  bool _paying = false;
  final _razorpay = RazorpayCheckoutService();

  static String _lineKey(StoreMockCartLine line) =>
      '${line.item.id}|${line.variantLabel}|${line.schedule}';

  @override
  void initState() {
    super.initState();
    _syncSelection();
    StoreMockState.instance.addListener(_changed);
    ServiceCartState.instance.addListener(_changed);
    StoreAddressBook.instance.ensureLoaded();
  }

  @override
  void dispose() {
    StoreMockState.instance.removeListener(_changed);
    ServiceCartState.instance.removeListener(_changed);
    _razorpay.dispose();
    super.dispose();
  }

  void _changed() {
    _syncSelection();
    if (mounted) setState(() {});
  }

  /// New lines start selected; removed lines drop out of the selection.
  void _syncSelection() {
    final products = {
      for (final l in StoreMockState.instance.cartLines) _lineKey(l)
    };
    _selectedKeys
      ..addAll(products.difference(_knownKeys))
      ..retainAll(products);
    _knownKeys
      ..clear()
      ..addAll(products);
    final services = ServiceCartState.instance.lines.toSet();
    _selectedServices
      ..addAll(services.difference(_knownServices))
      ..retainAll(services);
    _knownServices
      ..clear()
      ..addAll(services);
  }

  List<StoreMockCartLine> get _productLines =>
      StoreMockState.instance.cartLines;
  List<ServiceCartLine> get _serviceLines => ServiceCartState.instance.lines;

  List<StoreMockCartLine> get _selectedProducts =>
      _productLines.where((l) => _selectedKeys.contains(_lineKey(l))).toList();
  List<ServiceCartLine> get _chosenServices =>
      _serviceLines.where(_selectedServices.contains).toList();

  double get _productsTotal =>
      _selectedProducts.fold(0.0, (s, l) => s + l.total);
  double get _servicesTotal => _chosenServices.fold(0.0, (s, l) => s + l.total);
  double get _subtotal => _productsTotal + _servicesTotal;

  static double _mrpOf(StoreMockCatalogItem item) {
    for (final k in const ['mrp', 'original_price', 'compare_at_price']) {
      final v = double.tryParse('${item.raw[k] ?? ''}');
      if (v != null && v > item.price) return v;
    }
    return 0;
  }

  double get _itemsDiscount => _selectedProducts.fold(0.0, (s, l) {
        final mrp = _mrpOf(l.item);
        return mrp > 0 ? s + (mrp - l.item.price) * l.quantity : s;
      });

  int get _coinsApplied => math.min(_coins, _subtotal.floor());
  double get _amountToPay => math.max(0, _subtotal - _coinsApplied);
  int get _selectedCount => _selectedProducts.length + _chosenServices.length;

  StoreMockCatalogItem? _serviceItem(ServiceCartLine line) {
    final id = '${line.payload['service_id'] ?? ''}';
    for (final s in StoreMockState.instance.services) {
      if (s.id == id || '${s.raw['_id'] ?? s.raw['id'] ?? ''}' == id) return s;
    }
    return null;
  }

  // ── Actions ──

  Future<void> _saveForLater(StoreMockCartLine line) async {
    try {
      if (!WishlistState.instance.isSaved(line.item.id)) {
        await WishlistState.instance.toggle(line.item.id);
      }
      StoreMockState.instance
          .removeFromCart(line.item.id, variant: line.variant);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saved to your wishlist')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save this item.')),
      );
    }
  }

  void _setSubQuantity(ServiceCartLine line, String name, int qty) {
    final item = _serviceItem(line);
    final prices = <String, double>{};
    final subs = item?.raw['subservices'];
    if (subs is List) {
      for (final s in subs) {
        if (s is Map) {
          prices['${s['name']}'] = double.tryParse('${s['price'] ?? ''}') ?? 0;
        }
      }
    }
    final selected = <Map<String, dynamic>>[];
    for (final e
        in (line.payload['selected_subservices'] as List? ?? const [])) {
      if (e is! Map) continue;
      final n = '${e['name']}';
      final q = n == name ? qty : (int.tryParse('${e['quantity']}') ?? 1);
      if (q > 0) selected.add({'name': n, 'quantity': q});
    }
    if (selected.isEmpty) {
      ServiceCartState.instance.remove(line);
      return;
    }
    final total = prices.isEmpty
        ? line.total
        : selected
            .fold<double>(0,
                (s, e) => s + (prices[e['name']] ?? 0) * (e['quantity'] as int))
            .round();
    ServiceCartState.instance.replace(
      line,
      ServiceCartLine(
        payload: {...line.payload, 'selected_subservices': selected},
        title: line.title,
        total: total,
      ),
    );
  }

  Future<void> _changeAvailability(ServiceCartLine line) async {
    final item = _serviceItem(line);
    final updated = await showModalBottomSheet<ServiceCartLine>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) =>
          _sheetTheme(_ChangeAvailabilitySheet(line: line, item: item)),
    );
    if (updated != null) ServiceCartState.instance.replace(line, updated);
  }

  Future<void> _openCoins() async {
    final coins = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _sheetTheme(_CoinsSheet(
        orderTotal: _subtotal,
        initialCoins: _coins,
        itemsDiscount: _itemsDiscount,
      )),
    );
    if (coins != null && mounted) setState(() => _coins = coins);
  }

  Future<void> _openLocationStep() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _CheckoutLocationPage(
        products: _selectedProducts,
        services: _chosenServices,
        serviceItem: _serviceItem,
        itemsDiscount: _itemsDiscount,
        coins: _coinsApplied,
        subtotal: _subtotal,
        amountToPay: _amountToPay,
        onChangeSlot: _changeAvailability,
        onProceedToPay: (ctx) async {
          Navigator.of(ctx).pop();
          await _proceed();
        },
      ),
    ));
  }

  Future<void> _proceed() async {
    if (_paying) return;
    final products = _selectedProducts;
    if (products.isNotEmpty) {
      // Products go through the existing payment page; coins apply there
      // first (capped to the product amount).
      final coins = math.min(_coinsApplied, _productsTotal.floor());
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => VisitorProductPaymentPage(
          amount: formatStoreMoney(_productsTotal - coins, decimals: 2),
          bCoinsSavings: coins.toDouble(),
        ),
      ));
      return;
    }
    await _checkoutServices();
  }

  Future<void> _checkoutServices() async {
    final lines = _chosenServices;
    if (lines.isEmpty) return;
    setState(() => _paying = true);
    try {
      final response = await StoreMockState.instance.createBookingOrder(
          lines.map((e) => e.payload).toList(), _coinsApplied);
      final order =
          response['order'] is Map ? response['order'] as Map : response;
      final id = '${order['_id'] ?? order['id'] ?? ''}';
      final rp = RazorpayCheckoutService.razorpayOf(response,
          fallbackTotal: _amountToPay);
      void done() {
        for (final l in lines) {
          ServiceCartState.instance.remove(l);
        }
        if (!mounted) return;
        setState(() {
          _paying = false;
          _coins = 0;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Booking request sent')),
        );
      }

      if (rp == null) {
        done();
        return;
      }
      _razorpay.open(
        keyId: rp.keyId,
        orderId: rp.orderId,
        amountPaise: rp.amountPaise,
        description: 'B-Smart booking $id',
        onSuccess: (p) async {
          try {
            await StoreMockState.instance.verifyBookingPayment(
              bookingId: id,
              razorpayOrderId: p.orderId,
              razorpayPaymentId: p.paymentId,
              razorpaySignature: p.signature,
            );
            done();
          } catch (e) {
            if (!mounted) return;
            setState(() => _paying = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Payment verification failed: $e')),
            );
          }
        },
        onFailure: (_) {
          if (mounted) setState(() => _paying = false);
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _paying = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  void _continueShopping() {
    final cb = widget.onContinueShopping;
    if (cb != null) {
      cb(context);
    } else if (widget.showContinueShopping || widget.showBackButton) {
      Navigator.of(context).maybePop();
    } else {
      Navigator.of(context)
          .pushNamedAndRemoveUntil('/home', (route) => route.isFirst);
    }
  }

  // ── UI ──

  @override
  Widget build(BuildContext context) {
    final products = _productLines;
    final services = _serviceLines;
    final empty = products.isEmpty && services.isEmpty;
    final allKeysSelected =
        products.every((l) => _selectedKeys.contains(_lineKey(l))) &&
            services.every(_selectedServices.contains);
    final totalLines = products.length + services.length;

    return SliverToBoxAdapter(
      child: Container(
        color: MkDetail.pageBg,
        constraints:
            BoxConstraints(minHeight: MediaQuery.of(context).size.height),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _CartHeader(
              showBack: widget.showBackButton,
              topPadding: MediaQuery.of(context).padding.top,
              subtitle: [
                '$totalLines item${totalLines == 1 ? '' : 's'}',
                '${products.length} Product${products.length == 1 ? '' : 's'}',
                '${services.length} Service${services.length == 1 ? '' : 's'}',
              ].join('  •  '),
              onBack: () => widget.onBack != null
                  ? widget.onBack!(context)
                  : Navigator.of(context).maybePop(),
            ),
            if (empty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 64, 24, 24),
                child: Column(
                  children: [
                    const StoreEmptyState(
                      icon: LucideIcons.shoppingCart,
                      title: 'Your cart is empty',
                      body: 'Products and services you add will show up here.',
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: 200,
                      child: MkPrimaryButton(
                          label: 'Start shopping', onTap: _continueShopping),
                    ),
                  ],
                ),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: GestureDetector(
                  onTap: () => setState(() {
                    if (allKeysSelected) {
                      _selectedKeys.clear();
                      _selectedServices.clear();
                    } else {
                      _selectedKeys.addAll(products.map(_lineKey));
                      _selectedServices.addAll(services);
                    }
                  }),
                  child: Container(
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: MkDetail.line),
                    ),
                    child: Row(
                      children: [
                        _Check(value: allKeysSelected),
                        const SizedBox(width: 10),
                        Text(
                            '$_selectedCount Selected Item${_selectedCount == 1 ? '' : 's'}',
                            style: GoogleFonts.roboto(
                                fontSize: 14, color: MkColors.ink)),
                      ],
                    ),
                  ),
                ),
              ),
              if (products.isNotEmpty) ...[
                _SectionTitle(
                    icon: LucideIcons.shoppingBag,
                    title: 'Products',
                    count: products.length),
                for (final line in products)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: _ProductLineCard(
                      line: line,
                      selected: _selectedKeys.contains(_lineKey(line)),
                      onToggle: () => setState(() {
                        final k = _lineKey(line);
                        if (!_selectedKeys.remove(k)) _selectedKeys.add(k);
                      }),
                      onSaveForLater: () => _saveForLater(line),
                    ),
                  ),
              ],
              if (services.isNotEmpty) ...[
                _SectionTitle(
                    icon: LucideIcons.wrench,
                    title: 'Services',
                    count: services.length),
                for (final line in services)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: _ServiceLineCard(
                      line: line,
                      item: _serviceItem(line),
                      selected: _selectedServices.contains(line),
                      onToggle: () => setState(() {
                        if (!_selectedServices.remove(line)) {
                          _selectedServices.add(line);
                        }
                      }),
                      onQuantity: (name, q) => _setSubQuantity(line, name, q),
                      onRemove: () => ServiceCartState.instance.remove(line),
                      onChangeAvailability: () => _changeAvailability(line),
                      onAddMore: () {
                        final item = _serviceItem(line);
                        if (item == null) return;
                        Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => VisitorServiceDetailPage(
                              ownerUserId: null, item: item),
                        ));
                      },
                    ),
                  ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: _CoinsEntry(
                  appliedCoins: _coinsApplied,
                  onTap: _openCoins,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _BillSummary(
                  products: _selectedProducts,
                  services: _chosenServices,
                  serviceItem: _serviceItem,
                  itemsDiscount: _itemsDiscount,
                  coins: _coinsApplied,
                  amountToPay: _amountToPay,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Text.rich(
                  const TextSpan(children: [
                    TextSpan(text: 'By tapping the Proceed you agree to our '),
                    TextSpan(
                      text: 'Terms & Conditions',
                      style: TextStyle(
                          color: MkColors.brand,
                          decoration: TextDecoration.underline),
                    ),
                    TextSpan(text: ' & '),
                    TextSpan(
                      text: 'Privacy Policy',
                      style: TextStyle(
                          color: MkColors.brand,
                          decoration: TextDecoration.underline),
                    ),
                  ]),
                  style: GoogleFonts.roboto(
                      fontSize: 14, color: MkDetail.text2, height: 1.55),
                ),
              ),
              if (_selectedProducts.isNotEmpty && _chosenServices.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Text(
                    'Products are paid first; your selected services stay in the cart to book next.',
                    style:
                        GoogleFonts.roboto(fontSize: 12, color: MkDetail.grey),
                  ),
                ),
              const SizedBox(height: 24),
              _ProceedBar(
                count: _selectedCount,
                amount: formatStoreMoney(_amountToPay),
                busy: _paying,
                onProceed: _selectedCount == 0 ? null : _openLocationStep,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class VisitorStoreCartScreen extends StatelessWidget {
  final String? ownerUserId;
  final bool showContinueShopping;
  final void Function(BuildContext context)? onBack;
  final void Function(BuildContext context)? onContinueShopping;

  const VisitorStoreCartScreen({
    super.key,
    this.ownerUserId,
    this.showContinueShopping = false,
    this.onBack,
    this.onContinueShopping,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MkDetail.pageBg,
      body: CustomScrollView(
        slivers: [
          VisitorStoreCartPage(
            ownerUserId: ownerUserId,
            showBackButton: true,
            showContinueShopping: showContinueShopping,
            onBack: onBack,
            onContinueShopping: onContinueShopping,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────── Pieces ───────────────────────────

class _CartHeader extends StatelessWidget {
  final bool showBack;
  final double topPadding;
  final String subtitle;
  final VoidCallback onBack;
  const _CartHeader({
    required this.showBack,
    required this.topPadding,
    required this.subtitle,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(15, topPadding + 18, 16, 18),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE3E7EF))),
      ),
      child: Row(
        children: [
          if (showBack) ...[
            GestureDetector(
              onTap: onBack,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: MkColors.brand, width: 1.5),
                ),
                child: const Icon(LucideIcons.chevronLeft,
                    size: 20, color: MkColors.brand),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('My Cart',
                    style: GoogleFonts.sourceSans3(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: MkColors.ink)),
                Text(subtitle,
                    style: GoogleFonts.roboto(
                        fontSize: 12, color: MkDetail.text2)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Check extends StatelessWidget {
  final bool value;
  const _Check({required this.value});

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: value ? MkColors.brand : Colors.white,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
              color: value ? MkColors.brand : MkDetail.line, width: 1.5),
        ),
        child: value
            ? const Icon(LucideIcons.check, size: 14, color: Colors.white)
            : null,
      );
}

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final String title;
  final int count;
  const _SectionTitle(
      {required this.icon, required this.title, required this.count});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
        child: Row(
          children: [
            Icon(icon, size: 24, color: MkColors.ink),
            const SizedBox(width: 6),
            Text.rich(TextSpan(children: [
              TextSpan(
                  text: title,
                  style: GoogleFonts.sourceSans3(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: MkColors.ink)),
              TextSpan(
                  text: ' ($count)',
                  style: GoogleFonts.sourceSans3(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: MkDetail.text2)),
            ])),
          ],
        ),
      );
}

BoxDecoration _cardDeco() => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: const [
        BoxShadow(color: MkColors.shadow, blurRadius: 10, offset: Offset(0, 4)),
      ],
    );

Widget _grayTag(String label) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFE3E7EF),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(label,
          style: GoogleFonts.roboto(fontSize: 12, color: MkColors.ink)),
    );

Widget _sellerLine(StoreMockCatalogItem item) {
  final owner = item.raw['user_id'];
  final name = owner is Map
      ? '${owner['full_name'] ?? owner['username'] ?? ''}'.trim()
      : '';
  if (name.isEmpty) return const SizedBox.shrink();
  return Text.rich(
    TextSpan(children: [
      const TextSpan(text: 'by '),
      TextSpan(
          text: name,
          style: const TextStyle(decoration: TextDecoration.underline)),
    ]),
    style: GoogleFonts.roboto(fontSize: 12, color: MkDetail.grey),
  );
}

class _Stepper extends StatelessWidget {
  final int value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  const _Stepper({required this.value, this.onMinus, this.onPlus});

  @override
  Widget build(BuildContext context) => Container(
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: MkColors.brand),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              onPressed: onMinus,
              icon: const Icon(LucideIcons.minus, size: 18),
              color: MkDetail.text2,
              disabledColor: MkDetail.line,
            ),
            Text('$value',
                style: GoogleFonts.roboto(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: MkColors.ink)),
            IconButton(
              onPressed: onPlus,
              icon: const Icon(LucideIcons.plus, size: 18),
              color: MkDetail.text2,
              disabledColor: MkDetail.line,
            ),
          ],
        ),
      );
}

Widget _trashButton(VoidCallback onTap) => GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: MkColors.brand),
        ),
        child: const Icon(LucideIcons.trash2, size: 20, color: MkColors.brand),
      ),
    );

class _ProductLineCard extends StatelessWidget {
  final StoreMockCartLine line;
  final bool selected;
  final VoidCallback onToggle;
  final VoidCallback onSaveForLater;
  const _ProductLineCard({
    required this.line,
    required this.selected,
    required this.onToggle,
    required this.onSaveForLater,
  });

  @override
  Widget build(BuildContext context) {
    final item = line.item;
    final store = StoreMockState.instance;
    final max = store.maxQuantityFor(item, variant: line.variant);
    final mrp = _VisitorStoreCartPageState._mrpOf(item);
    final tags = <String>[
      'Product',
      ...line.variantLabel
          .split(RegExp(r'\s*[·,/|]\s*'))
          .where((t) => t.trim().isNotEmpty),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(onTap: onToggle, child: _Check(value: selected)),
              const SizedBox(width: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 70,
                  height: 70,
                  child: StoreItemImage(
                    imageUrl: item.imageUrl,
                    icon: item.icon,
                    fit: BoxFit.cover,
                    debugLabel: 'mk-cart-product',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sellerLine(item),
                    const SizedBox(height: 6),
                    Text(item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.roboto(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: MkColors.ink)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [for (final t in tags) _grayTag(t)],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(formatStoreMoney(item.price),
                            style: GoogleFonts.roboto(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: MkColors.ink)),
                        if (mrp > 0) ...[
                          const SizedBox(width: 4),
                          Text(formatStoreMoney(mrp),
                              style: GoogleFonts.roboto(
                                  fontSize: 12,
                                  color: MkDetail.grey,
                                  decoration: TextDecoration.lineThrough)),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: MkDetail.line),
          const SizedBox(height: 8),
          Row(
            children: [
              GestureDetector(
                onTap: onSaveForLater,
                child: Row(
                  children: [
                    const Icon(LucideIcons.heart,
                        size: 18, color: MkColors.ink),
                    const SizedBox(width: 8),
                    Text('Save for later',
                        style: GoogleFonts.roboto(
                            fontSize: 14, color: MkColors.ink)),
                  ],
                ),
              ),
              const Spacer(),
              _Stepper(
                value: line.quantity,
                onMinus: line.quantity <= 1
                    ? null
                    : () => store.setCartQuantity(item, line.quantity - 1,
                        variant: line.variant),
                onPlus: line.quantity >= max
                    ? null
                    : () => store.setCartQuantity(item, line.quantity + 1,
                        variant: line.variant),
              ),
              const SizedBox(width: 10),
              _trashButton(
                  () => store.removeFromCart(item.id, variant: line.variant)),
            ],
          ),
        ],
      ),
    );
  }
}

class _ServiceLineCard extends StatelessWidget {
  final ServiceCartLine line;
  final StoreMockCatalogItem? item;
  final bool selected;
  final VoidCallback onToggle;
  final void Function(String name, int qty) onQuantity;
  final VoidCallback onRemove;
  final VoidCallback onChangeAvailability;
  final VoidCallback onAddMore;
  const _ServiceLineCard({
    required this.line,
    required this.item,
    required this.selected,
    required this.onToggle,
    required this.onQuantity,
    required this.onRemove,
    required this.onChangeAvailability,
    required this.onAddMore,
  });

  @override
  Widget build(BuildContext context) {
    final prices = <String, double>{};
    final subs = item?.raw['subservices'];
    if (subs is List) {
      for (final s in subs) {
        if (s is Map) {
          prices['${s['name']}'] = double.tryParse('${s['price'] ?? ''}') ?? 0;
        }
      }
    }
    final selectedSubs = [
      for (final e
          in (line.payload['selected_subservices'] as List? ?? const []))
        if (e is Map) e,
    ];
    final date = DateTime.tryParse('${line.payload['booking_date'] ?? ''}');
    final slot = line.payload['time_slot'];
    final slotLabel = [
      if (date != null) DateFormat('EEE, d MMM').format(date),
      if (slot is Map && slot['start'] != null) '${slot['start']}',
    ].join(' · ');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(onTap: onToggle, child: _Check(value: selected)),
              const SizedBox(width: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 74,
                  height: 74,
                  child: StoreItemImage(
                    imageUrl: item?.imageUrl ?? '',
                    icon: LucideIcons.briefcaseBusiness,
                    fit: BoxFit.cover,
                    debugLabel: 'mk-cart-service',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (item != null) _sellerLine(item!),
                    const SizedBox(height: 6),
                    Text(line.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.roboto(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: MkColors.ink)),
                    const SizedBox(height: 8),
                    _grayTag('Service'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: onChangeAvailability,
            child: Row(
              children: [
                const Icon(LucideIcons.calendarClock,
                    size: 18, color: MkColors.brand),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    slotLabel.isEmpty ? 'Set availability' : slotLabel,
                    style:
                        GoogleFonts.roboto(fontSize: 14, color: MkColors.ink),
                  ),
                ),
                Text('Change',
                    style: GoogleFonts.roboto(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: MkColors.brand)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: MkDetail.line),
          const SizedBox(height: 16),
          if (selectedSubs.isEmpty)
            Row(
              children: [
                Expanded(
                  child: Text(formatStoreMoney(line.total.toDouble()),
                      style: GoogleFonts.roboto(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: MkColors.ink)),
                ),
                _trashButton(onRemove),
              ],
            ),
          for (final s in selectedSubs) ...[
            Container(
              padding: const EdgeInsets.all(8),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: MkDetail.pageBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('${s['name']}',
                            style: GoogleFonts.roboto(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: MkColors.ink)),
                      ),
                      Text(
                          formatStoreMoney((prices['${s['name']}'] ?? 0) *
                              (int.tryParse('${s['quantity']}') ?? 1)),
                          style: GoogleFonts.roboto(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: MkColors.ink)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _Stepper(
                        value: int.tryParse('${s['quantity']}') ?? 1,
                        onMinus: () => onQuantity('${s['name']}',
                            (int.tryParse('${s['quantity']}') ?? 1) - 1),
                        onPlus: () => onQuantity('${s['name']}',
                            (int.tryParse('${s['quantity']}') ?? 1) + 1),
                      ),
                      const Spacer(),
                      _trashButton(() => onQuantity('${s['name']}', 0)),
                    ],
                  ),
                ],
              ),
            ),
          ],
          if (item != null)
            GestureDetector(
              onTap: onAddMore,
              child: Row(
                children: [
                  const Icon(LucideIcons.plus, size: 20, color: MkColors.brand),
                  const SizedBox(width: 8),
                  Text('Add more',
                      style: GoogleFonts.roboto(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: MkColors.brand)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CoinsEntry extends StatelessWidget {
  final int appliedCoins;
  final VoidCallback onTap;
  const _CoinsEntry({required this.appliedCoins, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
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
                child: const Icon(LucideIcons.tag,
                    size: 22, color: MkColors.brand),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Apply B-coins & Discounts',
                        style: GoogleFonts.roboto(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: MkColors.ink)),
                    Text(
                      appliedCoins > 0
                          ? '$appliedCoins B-Coins applied · saves ${formatStoreMoney(appliedCoins.toDouble())}'
                          : 'Optional · use your B-Coins to save',
                      style: GoogleFonts.roboto(
                          fontSize: 12, color: MkDetail.text2),
                    ),
                  ],
                ),
              ),
              const Icon(LucideIcons.chevronRight,
                  size: 22, color: MkColors.ink),
            ],
          ),
        ),
      );
}

/// Bill lines for one service booking: each chosen sub-service with its
/// price, or the booking total when it has none.
List<Widget> _serviceRows(
  ServiceCartLine l,
  Widget Function(String, String, {TextStyle? style}) row,
) {
  final subs = [
    for (final e in (l.payload['selected_subservices'] as List? ?? const []))
      if (e is Map) e,
  ];
  if (subs.isEmpty) return [row(l.title, formatStoreMoney(l.total.toDouble()))];
  StoreMockCatalogItem? item;
  final id = '${l.payload['service_id'] ?? ''}';
  for (final s in StoreMockState.instance.services) {
    if (s.id == id || '${s.raw['_id'] ?? s.raw['id'] ?? ''}' == id) item = s;
  }
  final prices = <String, double>{};
  final raw = item?.raw['subservices'];
  if (raw is List) {
    for (final s in raw) {
      if (s is Map) {
        prices['${s['name']}'] = double.tryParse('${s['price'] ?? ''}') ?? 0;
      }
    }
  }
  return [
    for (final s in subs)
      row(
          '${s['name']} × ${s['quantity']}',
          formatStoreMoney((prices['${s['name']}'] ?? 0) *
              (int.tryParse('${s['quantity']}') ?? 1))),
  ];
}

class _BillSummary extends StatelessWidget {
  final List<StoreMockCartLine> products;
  final List<ServiceCartLine> services;
  final StoreMockCatalogItem? Function(ServiceCartLine) serviceItem;
  final double itemsDiscount;
  final int coins;
  final double amountToPay;

  /// Location step variant: no heading, with a Subtotal line.
  final bool compact;
  const _BillSummary({
    required this.products,
    required this.services,
    required this.serviceItem,
    required this.itemsDiscount,
    required this.coins,
    required this.amountToPay,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final green =
        GoogleFonts.roboto(fontSize: 14, color: const Color(0xFF128A3E));
    Widget row(String label, String value, {TextStyle? style}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(label,
                    style: style ??
                        GoogleFonts.roboto(
                            fontSize: 16,
                            color: MkDetail.text2,
                            decoration: TextDecoration.underline,
                            decorationStyle: TextDecorationStyle.dotted)),
              ),
              Text(value,
                  style: style ??
                      GoogleFonts.roboto(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: MkColors.ink)),
            ],
          ),
        );
    Widget head(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Row(children: [
            Icon(icon, size: 20, color: MkColors.ink),
            const SizedBox(width: 6),
            Text(text,
                style: GoogleFonts.roboto(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: MkColors.ink)),
          ]),
        );
    final saving = itemsDiscount + coins;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!compact)
            Text('Bill Summary',
                style: GoogleFonts.sourceSans3(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: MkColors.ink)),
          if (products.isNotEmpty) ...[
            head(LucideIcons.shoppingBag, 'Products'),
            for (final l in products)
              row('${l.item.title} × ${l.quantity}', formatStoreMoney(l.total)),
          ],
          if (services.isNotEmpty) ...[
            head(LucideIcons.wrench, 'Services'),
            for (final l in services) ..._serviceRows(l, row),
          ],
          const SizedBox(height: 8),
          const Divider(height: 1, color: MkDetail.line),
          const SizedBox(height: 8),
          if (compact)
            row(
                'Subtotal',
                formatStoreMoney(
                    products.fold<double>(0, (a, l) => a + l.total) +
                        services.fold<double>(0, (a, l) => a + l.total)),
                style: GoogleFonts.roboto(fontSize: 14, color: MkColors.ink)),
          if (itemsDiscount > 0)
            row('Items Discount', '-${formatStoreMoney(itemsDiscount)}',
                style: green),
          if (coins > 0)
            row('B-coins Discount', '-${formatStoreMoney(coins.toDouble())}',
                style: green),
          if (saving > 0) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFE2F7E3),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.badgePercent,
                      size: 20, color: Color(0xFF128A3E)),
                  const SizedBox(width: 8),
                  Expanded(child: Text('You are saving!', style: green)),
                  Text(formatStoreMoney(saving),
                      style: green.copyWith(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            decoration: BoxDecoration(
              color: MkDetail.pageBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text('Amount to Pay',
                      style: GoogleFonts.roboto(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: MkColors.ink)),
                ),
                Text(formatStoreMoney(amountToPay),
                    style: GoogleFonts.roboto(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: MkColors.brand)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProceedBar extends StatelessWidget {
  final int count;
  final String amount;
  final bool busy;
  final VoidCallback? onProceed;
  const _ProceedBar({
    required this.count,
    required this.amount,
    required this.busy,
    required this.onProceed,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.fromLTRB(
            16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
                color: Color(0x1A000000),
                blurRadius: 10,
                offset: Offset(0, -2)),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$count Item${count == 1 ? '' : 's'} Selected',
                      style: GoogleFonts.roboto(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: MkDetail.grey)),
                  Text(amount,
                      style: GoogleFonts.roboto(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          color: MkColors.ink)),
                ],
              ),
            ),
            SizedBox(
              width: 136,
              child: MkPrimaryButton(
                label: 'Proceed',
                trailingIcon: LucideIcons.chevronRight,
                busy: busy,
                onTap: onProceed,
              ),
            ),
          ],
        ),
      );
}

// ─────────────────────────── Sheets ───────────────────────────

/// Bottom sheets inherit the store's muted theme; pin the Figma ink colours.
Widget _sheetTheme(Widget child) => DefaultTextStyle.merge(
      style: const TextStyle(color: MkColors.ink),
      child: IconTheme(
        data: const IconThemeData(color: MkColors.ink),
        child: child,
      ),
    );

Widget _sheetHeader(BuildContext context, String title) => Column(
      children: [
        const SizedBox(height: 12),
        Container(
          width: 64,
          height: 5,
          decoration: BoxDecoration(
            color: const Color(0xFFE3E7EF),
            borderRadius: BorderRadius.circular(99),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(title,
                    style: GoogleFonts.sourceSans3(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: MkColors.ink)),
              ),
              GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                      color: MkDetail.pageBg, shape: BoxShape.circle),
                  child: const Icon(LucideIcons.x,
                      size: 20, color: MkColors.brand),
                ),
              ),
            ],
          ),
        ),
        const Divider(
            height: 1, indent: 16, endIndent: 16, color: Color(0xFFD9D5F2)),
      ],
    );

class _CoinsSheet extends StatefulWidget {
  final double orderTotal;
  final int initialCoins;
  final double itemsDiscount;
  const _CoinsSheet({
    required this.orderTotal,
    required this.initialCoins,
    required this.itemsDiscount,
  });

  @override
  State<_CoinsSheet> createState() => _CoinsSheetState();
}

class _CoinsSheetState extends State<_CoinsSheet> {
  late final Future<int> _balance = WalletService().getCoinBalance();
  late int _coins = widget.initialCoins;
  final _coupon = TextEditingController();

  @override
  void dispose() {
    _coupon.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: FutureBuilder<int>(
        future: _balance,
        builder: (context, snap) {
          final balance = snap.data ?? 0;
          final max = math.max(0, math.min(balance, widget.orderTotal.floor()));
          final coins = _coins.clamp(0, max);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sheetHeader(context, 'Apply B-coins & Vouchers'),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      height: 60,
                      padding: const EdgeInsets.fromLTRB(12, 0, 8, 0),
                      decoration: BoxDecoration(
                        color: MkDetail.pageBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(LucideIcons.percent,
                              size: 18, color: MkColors.ink),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _coupon,
                              textAlign: TextAlign.start,
                              style: GoogleFonts.roboto(
                                  fontSize: 16, color: MkColors.ink),
                              decoration: InputDecoration(
                                isDense: true,
                                filled: false,
                                contentPadding: EdgeInsets.zero,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                hintText: 'Enter coupon code',
                                hintStyle: GoogleFonts.roboto(
                                    fontSize: 16, color: MkDetail.grey),
                              ),
                            ),
                          ),
                          OutlinedButton(
                            onPressed: () => ScaffoldMessenger.of(context)
                                .showSnackBar(const SnackBar(
                                    content: Text(
                                        "Coupon codes aren't available yet."))),
                            style: OutlinedButton.styleFrom(
                              shape: const StadiumBorder(),
                              side: const BorderSide(color: MkColors.brand),
                              foregroundColor: MkColors.brand,
                            ),
                            child: Text('Apply',
                                style: GoogleFonts.roboto(
                                    fontSize: 16, fontWeight: FontWeight.w500)),
                          ),
                        ],
                      ),
                    ),
                    if (widget.itemsDiscount > 0) ...[
                      const SizedBox(height: 16),
                      Text('Voucher Applied',
                          style: GoogleFonts.roboto(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: MkColors.ink)),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFDE8EB),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: MkColors.brand),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: MkColors.brand.withValues(alpha: 0.15),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(LucideIcons.check,
                                  size: 14, color: MkColors.brand),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Items Discounts',
                                      style: GoogleFonts.roboto(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w500)),
                                  Text(
                                      'Applied automatically to your products and services',
                                      style: GoogleFonts.roboto(fontSize: 12)),
                                ],
                              ),
                            ),
                            Text(formatStoreMoney(widget.itemsDiscount),
                                style: GoogleFonts.roboto(
                                    fontSize: 16, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: MkDetail.pageBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text('B-coins',
                                    style: GoogleFonts.roboto(
                                        fontSize: 16, color: MkColors.ink)),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE3E7EF),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                    snap.hasData
                                        ? '$balance Available'
                                        : 'Loading…',
                                    style: GoogleFonts.roboto(fontSize: 14)),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    activeTrackColor: MkColors.brand,
                                    inactiveTrackColor: const Color(0xFFE3E7EF),
                                    thumbColor: MkColors.brand,
                                    trackHeight: 4,
                                  ),
                                  child: Slider(
                                    value: coins.toDouble(),
                                    max: math.max(1, max).toDouble(),
                                    onChanged: max <= 0
                                        ? null
                                        : (v) =>
                                            setState(() => _coins = v.round()),
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: MkDetail.grey),
                                ),
                                child: Text('$coins',
                                    style: GoogleFonts.roboto(fontSize: 14)),
                              ),
                            ],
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
                decoration: const BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                        color: Color(0x1A000000),
                        blurRadius: 10,
                        offset: Offset(0, -2)),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('You saved',
                              style: GoogleFonts.roboto(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: MkDetail.grey)),
                          Text(
                              formatStoreMoney(
                                  widget.itemsDiscount + coins.toDouble()),
                              style: GoogleFonts.roboto(
                                  fontSize: 18, fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 174,
                      child: MkPrimaryButton(
                        label: 'Done',
                        onTap: () => Navigator.of(context).pop(coins),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ChangeAvailabilitySheet extends StatefulWidget {
  final ServiceCartLine line;
  final StoreMockCatalogItem? item;
  const _ChangeAvailabilitySheet({required this.line, required this.item});

  @override
  State<_ChangeAvailabilitySheet> createState() =>
      _ChangeAvailabilitySheetState();
}

class _ChangeAvailabilitySheetState extends State<_ChangeAvailabilitySheet> {
  late DateTime _date;
  String? _time;
  String _duration = '2-3 hrs';

  static const _fallbackTimes = [
    '9:00 AM', '10:00 AM', '11:00 AM', '12:00 PM', '1:00 PM', '2:00 PM',
    '3:00 PM', '4:00 PM', '5:00 PM', //
  ];

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _date = DateTime.tryParse('${widget.line.payload['booking_date'] ?? ''}') ??
        DateTime(today.year, today.month, today.day);
    final slot = widget.line.payload['time_slot'];
    if (slot is Map && slot['start'] != null) {
      final parts = '${slot['start']}'.split(':');
      final h = int.tryParse(parts.first) ?? 10;
      final m = parts.length > 1 ? parts[1] : '00';
      final twelve = h % 12 == 0 ? 12 : h % 12;
      _time = '$twelve:$m ${h >= 12 ? 'PM' : 'AM'}';
    }
  }

  List<String> _timesFor(DateTime d) =>
      (widget.item == null ? null : mkServiceSlotLabels(widget.item!.raw, d)) ??
      _fallbackTimes;

  bool _dayOff(DateTime d) {
    if (widget.item == null) return false;
    final slots = mkServiceSlotLabels(widget.item!.raw, d);
    return slots != null && slots.isEmpty;
  }

  Future<void> _pickMonth() async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(today) ? today : _date,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: today.add(const Duration(days: 180)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _save() {
    final hours =
        int.tryParse(_duration.split('-').last.replaceAll(RegExp(r'\D'), '')) ??
            2;
    final time = _time ?? _timesFor(_date).firstOrNull ?? '10:00 AM';
    Navigator.of(context).pop(ServiceCartLine(
      title: widget.line.title,
      total: widget.line.total,
      payload: {
        ...widget.line.payload,
        'booking_date': DateFormat('yyyy-MM-dd').format(_date),
        'time_slot': mkTimeSlot24h(time, hours: hours.clamp(1, 4)),
        if (StoreAddressBook.instance.selected != null)
          'customer_address':
              StoreAddressBook.instance.selected!.toCustomerJson(),
      },
    ));
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    final dates = [for (var i = 0; i < 14; i++) start.add(Duration(days: i))];
    final times = _timesFor(_date);
    return AnimatedBuilder(
      animation: StoreAddressBook.instance,
      builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sheetHeader(context, 'Availability'),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: MkAvailabilityPicker(
                dates: dates,
                selectedDate: _date,
                isDateUnavailable: _dayOff,
                onDateSelected: (d) => setState(() {
                  _date = d;
                  if (!_timesFor(d).contains(_time)) _time = null;
                }),
                onMonthTap: _pickMonth,
                times: times,
                selectedTime: _time,
                onTimeSelected: (t) => setState(() => _time = t),
                dayUnavailableMessage: _dayOff(_date)
                    ? 'Provider is unavailable on this day.'
                    : null,
                durations: const ['1-2 hrs', '2-3 hrs', '3-4 hrs'],
                selectedDuration: _duration,
                onDurationSelected: (d) => setState(() => _duration = d),
                locationLabel: StoreAddressBook.instance.selected?.summaryLine,
                onLocationTap: () async {
                  final picked = await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          const StoreSavedAddressPage(selectMode: true),
                    ),
                  );
                  if (picked != null) {
                    StoreAddressBook.instance.select(picked.id);
                  }
                },
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
                16, 0, 16, MediaQuery.of(context).padding.bottom + 16),
            child: MkPrimaryButton(
              label: 'Save',
              onTap: _dayOff(_date) ? null : _save,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────── Location step ───────────────────────────

/// Checkout step 2 of 3 (Figma "Location"): where products are delivered
/// and when services are visited, with the bill before paying.
class _CheckoutLocationPage extends StatelessWidget {
  final List<StoreMockCartLine> products;
  final List<ServiceCartLine> services;
  final StoreMockCatalogItem? Function(ServiceCartLine) serviceItem;
  final double itemsDiscount;
  final int coins;
  final double subtotal;
  final double amountToPay;
  final Future<void> Function(ServiceCartLine) onChangeSlot;
  final Future<void> Function(BuildContext) onProceedToPay;

  const _CheckoutLocationPage({
    required this.products,
    required this.services,
    required this.serviceItem,
    required this.itemsDiscount,
    required this.coins,
    required this.subtotal,
    required this.amountToPay,
    required this.onChangeSlot,
    required this.onProceedToPay,
  });

  Future<void> _changeAddress(BuildContext context) async {
    final picked = await Navigator.of(context).push<ShipAddress>(
      MaterialPageRoute<ShipAddress>(
        builder: (_) => const StoreSavedAddressPage(selectMode: true),
      ),
    );
    if (picked != null) StoreAddressBook.instance.select(picked.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MkDetail.pageBg,
      body: AnimatedBuilder(
        animation: Listenable.merge(
            [StoreAddressBook.instance, ServiceCartState.instance]),
        builder: (context, _) {
          final address = StoreAddressBook.instance.selected;
          // Service lines may have been rescheduled; show the live copies.
          final liveServices = ServiceCartState.instance.lines
              .where((l) => services.any((s) =>
                  s.payload['service_id'] == l.payload['service_id'] &&
                  s.title == l.title))
              .toList();
          return Column(
            children: [
              const MkTopBar(title: 'Location'),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const _CheckoutSteps(current: 1),
                    const SizedBox(height: 24),
                    if (products.isNotEmpty) ...[
                      _StepCard(
                        title: 'Delivery Address',
                        badge:
                            '${products.length} Product${products.length == 1 ? '' : 's'}',
                        lines: [
                          for (final l in products)
                            '${l.item.title} × ${l.quantity}'
                        ],
                        boxTitle: address?.label ?? 'Add a delivery address',
                        boxSubtitle: address?.name,
                        boxBody: address?.summaryLine,
                        onChange: () => _changeAddress(context),
                      ),
                      const SizedBox(height: 24),
                    ],
                    for (final l in liveServices) ...[
                      _StepCard(
                        title: 'Service Visit',
                        badge: '1 Service',
                        lines: [
                          for (final s
                              in (l.payload['selected_subservices'] as List? ??
                                  const []))
                            if (s is Map) '${s['name']} × ${s['quantity']}',
                          if ((l.payload['selected_subservices'] as List? ??
                                  const [])
                              .isEmpty)
                            l.title,
                        ],
                        boxTitle: _slotTitle(l),
                        boxSubtitle: _slotDuration(l),
                        boxBody: _visitAddress(l) ?? address?.summaryLine,
                        onChange: () => onChangeSlot(l),
                      ),
                      const SizedBox(height: 24),
                    ],
                    _BillSummary(
                      compact: true,
                      products: products,
                      services: liveServices,
                      serviceItem: serviceItem,
                      itemsDiscount: itemsDiscount,
                      coins: coins,
                      amountToPay: amountToPay,
                    ),
                    const SizedBox(height: 16),
                    Text.rich(
                      const TextSpan(children: [
                        TextSpan(
                            text:
                                'By tapping the “Proceed to pay” you agree to our '),
                        TextSpan(
                            text: 'Terms & Conditions',
                            style: TextStyle(
                                color: MkColors.brand,
                                decoration: TextDecoration.underline)),
                        TextSpan(text: ' & '),
                        TextSpan(
                            text: 'Privacy Policy',
                            style: TextStyle(
                                color: MkColors.brand,
                                decoration: TextDecoration.underline)),
                      ]),
                      style: GoogleFonts.roboto(
                          fontSize: 14, color: MkDetail.text2, height: 1.55),
                    ),
                  ],
                ),
              ),
              Container(
                padding: EdgeInsets.fromLTRB(
                    16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                        color: Color(0x1A000000),
                        blurRadius: 10,
                        offset: Offset(0, -2)),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Total',
                              style: GoogleFonts.roboto(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: MkDetail.grey)),
                          Text(formatStoreMoney(amountToPay),
                              style: GoogleFonts.roboto(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w500,
                                  color: MkColors.ink)),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 177,
                      child: MkPrimaryButton(
                        label: 'Proceed to pay',
                        onTap: products.isNotEmpty && address == null
                            ? () => _changeAddress(context)
                            : () => onProceedToPay(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static String _slotTitle(ServiceCartLine l) {
    final date = DateTime.tryParse('${l.payload['booking_date'] ?? ''}');
    final slot = l.payload['time_slot'];
    final start = slot is Map ? '${slot['start'] ?? ''}' : '';
    var time = '';
    final parts = start.split(':');
    if (parts.length == 2) {
      final h = int.tryParse(parts[0]) ?? 0;
      time =
          '${h % 12 == 0 ? 12 : h % 12}:${parts[1]} ${h >= 12 ? 'PM' : 'AM'}';
    }
    return [
      if (date != null) DateFormat('EEE, d MMM').format(date),
      if (time.isNotEmpty) time,
    ].join(' · ');
  }

  static String? _slotDuration(ServiceCartLine l) {
    final slot = l.payload['time_slot'];
    if (slot is! Map) return null;
    int? m(String v) {
      final p = v.split(':');
      if (p.length != 2) return null;
      return (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p[1]) ?? 0);
    }

    final a = m('${slot['start'] ?? ''}');
    final b = m('${slot['end'] ?? ''}');
    if (a == null || b == null) return null;
    final mins = (b - a) % (24 * 60);
    final h = mins ~/ 60;
    final r = mins % 60;
    return 'Duration: ${h > 0 ? '$h hrs' : ''}${r > 0 ? ' $r mins' : ''}'
        .trim();
  }

  static String? _visitAddress(ServiceCartLine l) {
    final a = l.payload['customer_address'];
    if (a is! Map) return null;
    final parts = [
      a['address_line1'] ?? a['line1'],
      a['city'],
      a['state'],
      a['pincode'],
    ].where((e) => '${e ?? ''}'.trim().isNotEmpty).join(', ');
    return parts.isEmpty ? null : parts;
  }
}

class _CheckoutSteps extends StatelessWidget {
  final int current;
  const _CheckoutSteps({required this.current});

  @override
  Widget build(BuildContext context) {
    const labels = ['Cart', 'Location', 'Checkout'];
    Widget step(int i) {
      final done = i < current;
      final active = i == current;
      final color = done
          ? const Color(0xFF128A3E)
          : active
              ? MkColors.brand
              : const Color(0xFFC5CAD7);
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 40,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 1.5),
            ),
            child: Container(
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: done
                  ? const Icon(LucideIcons.check, size: 18, color: Colors.white)
                  : Text('${i + 1}',
                      style: GoogleFonts.roboto(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: active ? Colors.white : MkColors.ink)),
            ),
          ),
          const SizedBox(width: 8),
          Text(labels[i],
              style: GoogleFonts.roboto(
                  fontSize: 14,
                  color: done ? const Color(0xFF128A3E) : MkColors.ink)),
        ],
      );
    }

    Widget dash() => Expanded(
          child: Container(
            height: 1.5,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            color: MkColors.ink,
          ),
        );
    // Laid out at the 370pt design width and scaled down on narrow phones,
    // so the connectors keep their length.
    return LayoutBuilder(
      builder: (context, c) => c.maxWidth >= 370
          ? Row(children: [step(0), dash(), step(1), dash(), step(2)])
          : FittedBox(
              child: SizedBox(
                width: 370,
                child:
                    Row(children: [step(0), dash(), step(1), dash(), step(2)]),
              ),
            ),
    );
  }
}

class _StepCard extends StatelessWidget {
  final String title;
  final String badge;
  final List<String> lines;
  final String boxTitle;
  final String? boxSubtitle;
  final String? boxBody;
  final VoidCallback onChange;
  const _StepCard({
    required this.title,
    required this.badge,
    required this.lines,
    required this.boxTitle,
    required this.boxSubtitle,
    required this.boxBody,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title,
                    style:
                        GoogleFonts.roboto(fontSize: 14, color: MkColors.ink)),
              ),
              _grayTag(badge),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: MkDetail.line),
          const SizedBox(height: 12),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(l,
                  style: GoogleFonts.roboto(fontSize: 14, color: MkColors.ink)),
            ),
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
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: MkColors.brand.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Icon(LucideIcons.tag,
                          size: 16, color: MkColors.brand),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(boxTitle,
                          style: GoogleFonts.roboto(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: MkColors.ink)),
                    ),
                    GestureDetector(
                      onTap: onChange,
                      child: Text('Change',
                          style: GoogleFonts.roboto(
                              fontSize: 16, color: MkColors.brand)),
                    ),
                  ],
                ),
                if ((boxSubtitle ?? '').isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(boxSubtitle!,
                      style: GoogleFonts.roboto(
                          fontSize: 14, color: MkColors.ink)),
                ],
                if ((boxBody ?? '').isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(boxBody!,
                      style: GoogleFonts.roboto(
                          fontSize: 14, color: MkDetail.grey, height: 1.45)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
