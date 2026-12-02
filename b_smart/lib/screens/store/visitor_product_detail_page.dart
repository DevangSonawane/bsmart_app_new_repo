import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../../api/chat_api.dart';
import '../../api/phase2_store_api.dart';
import '../../utils/url_helper.dart';
import '../chat_conversation_screen.dart';
import '../messaging_screen.dart';
import 'shared/marketplace_detail_widgets.dart';
import 'shared/marketplace_figma_home.dart';
import 'shared/marketplace_people_section.dart';
import 'shared/store_money.dart';
import 'shared/store_shared_widgets.dart';
import 'store_address_book.dart';
import 'store_models.dart';
import 'store_saved_address_page.dart';
import 'store_wishlist.dart';
import 'visitor_product_reviews_page.dart';

class VisitorProductDetailData {
  final StoreMockCatalogItem item;

  const VisitorProductDetailData({
    required this.item,
  });

  String get imageUrl => item.imageUrl;
  String get title => item.title;
  String get price => item.priceLabel;
  String get rating => item.rating;
  String get reviews => item.reviews;
  String get category => item.category;
  String get description => item.description;
}

class VisitorProductDetailPage extends StatefulWidget {
  final VisitorProductDetailData product;
  final String? ownerUserId;

  const VisitorProductDetailPage({
    super.key,
    required this.product,
    this.ownerUserId,
  });

  @override
  State<VisitorProductDetailPage> createState() =>
      _VisitorProductDetailPageState();
}

class _VisitorProductDetailPageState extends State<VisitorProductDetailPage> {
  late StoreMockCatalogItem _item;
  int _quantity = 1;
  String? _selectedColor;
  String? _selectedSize;

  static final _serverIdPattern = RegExp(r'^[0-9a-fA-F]{24}$');

  List<Map<String, String>> get _variants => StoreMockState.variantsOf(_item);

  Set<String> get _colors => StoreMockState.colorsOf(_item);

  Set<String> get _sizes => StoreMockState.sizesOf(_item);

  Map<String, dynamic> get _selectedVariant {
    final variant = <String, dynamic>{
      if (_selectedColor != null) 'color': _selectedColor,
      if (_selectedSize != null) 'size': _selectedSize,
    };
    for (final option in _variants) {
      final matchesColor =
          _selectedColor == null || option['color'] == _selectedColor;
      final matchesSize =
          _selectedSize == null || option['size'] == _selectedSize;
      if (!matchesColor || !matchesSize) continue;
      final price = double.tryParse(option['price'] ?? '');
      final stock = int.tryParse(option['stock'] ?? '');
      if (price != null && price > 0) variant['price'] = price;
      if (stock != null) variant['stock_quantity'] = stock;
      break;
    }
    return variant;
  }

  int get _maxQuantity =>
      StoreMockState.instance.maxQuantityFor(_item, variant: _selectedVariant);

  bool get _isOutOfStock => _maxQuantity <= 0;

  String get _displayPrice {
    return formatStoreMoney(_displayPriceValue);
  }

  double get _displayPriceValue {
    if (_variants.isNotEmpty) {
      for (final v in _variants) {
        final matchesColor =
            _selectedColor == null || v['color'] == _selectedColor;
        final matchesSize = _selectedSize == null || v['size'] == _selectedSize;
        if (matchesColor && matchesSize) {
          final parsed = double.tryParse(v['price'] ?? '');
          if (parsed != null && parsed > 0) return parsed;
        }
      }
    }
    return _item.price;
  }

  /// Compare-at price, only from real data: an explicit MRP on the listing,
  /// or the highest variant price when it sits above the selected one.
  double? get _mrp {
    final raw = _item.raw;
    for (final key in const [
      'mrp',
      'MRP',
      'original_price',
      'compare_at_price',
      'comparePrice',
      'list_price',
      'regular_price',
    ]) {
      final value = raw[key];
      final parsed = value is num
          ? value.toDouble()
          : double.tryParse(value?.toString() ?? '');
      if (parsed != null && parsed > _displayPriceValue) return parsed;
    }
    var maxVariant = 0.0;
    for (final v in _variants) {
      final parsed = double.tryParse(v['price'] ?? '');
      if (parsed != null && parsed > maxVariant) maxVariant = parsed;
    }
    if (maxVariant > _displayPriceValue) return maxVariant;
    return null;
  }

  int? get _discountPct {
    final mrp = _mrp;
    if (mrp == null || mrp <= 0) return null;
    final pct = ((mrp - _displayPriceValue) / mrp * 100).round();
    return pct > 0 ? pct : null;
  }

  /// Every usable image on the listing (gallery keys + cover fallback).
  List<String> get _galleryImages {
    final out = <String>[];
    void add(String? url) {
      final trimmed = (url ?? '').trim();
      if (trimmed.isEmpty || out.contains(trimmed)) return;
      out.add(UrlHelper.absoluteUrl(trimmed));
    }

    final raw = _item.raw;
    for (final key in const [
      'images',
      'image_urls',
      'imageUrls',
      'media',
      'photos',
      'gallery',
      'attachments',
      'files',
    ]) {
      final value = raw[key];
      if (value is! List) continue;
      for (final entry in value) {
        if (entry is String) {
          add(entry);
        } else if (entry is Map) {
          final map = entry.map((k, v) => MapEntry(k.toString(), v));
          for (final rk in const [
            'fileUrl',
            'file_url',
            'secure_url',
            'download_url',
            'url',
            'src',
            'image_url',
            'imageUrl',
            'image',
            'path',
          ]) {
            final candidate = map[rk]?.toString() ?? '';
            if (candidate.trim().isNotEmpty) {
              add(candidate);
              break;
            }
          }
        }
      }
    }
    add(_item.imageUrl);
    return out;
  }

  static String? _rawText(Map<String, dynamic> raw, List<String> keys) {
    for (final key in keys) {
      final value = raw[key]?.toString().trim();
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  static List<String> _rawStringList(
      Map<String, dynamic> raw, List<String> keys) {
    for (final key in keys) {
      final value = raw[key];
      if (value is List) {
        final out = value
            .map((e) => e?.toString().trim() ?? '')
            .where((e) => e.isNotEmpty)
            .toList();
        if (out.isNotEmpty) return out;
      } else if (value is String) {
        final out = value
            .split(RegExp(r'[\n•\-]+'))
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
        if (out.isNotEmpty) return out;
      }
    }
    return const [];
  }

  double? get _ratingValue => double.tryParse(_item.rating.trim());

  int get _reviewsCount {
    final digits = _item.reviews.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digits) ?? 0;
  }

  List<String> get _highlights => _rawStringList(_item.raw, const [
        'highlights',
        'key_features',
        'features',
        'keyFeatures',
      ]);

  String? get _dimensions => _rawText(_item.raw, const [
        'dimensions',
        'dimension',
        'size_info',
      ]);

  String? get _warranty => _rawText(_item.raw, const [
        'warranty',
      ]);

  String get _returnPolicy =>
      _rawText(_item.raw, const [
        'return_policy',
        'returnPolicy',
        'returns',
        'return_policy_text',
      ]) ??
      '7 Days Replacement';

  String get _dispatchLabel {
    final raw = _item.duration.trim();
    if (raw.isEmpty) return '2-3 days';
    // Listings sometimes store a bare number of days ("3").
    return RegExp(r'^\d+(\s*-\s*\d+)?$').hasMatch(raw) ? '$raw Days' : raw;
  }

  /// Same-category items first, then the rest — never the item itself.
  List<StoreMockCatalogItem> get _similarItems {
    final pool = StoreMockState.catalog.where((e) => e.id != _item.id).toList();
    int score(StoreMockCatalogItem e) {
      var s = 0;
      if (e.category.trim().toLowerCase() ==
          _item.category.trim().toLowerCase()) {
        s += 2;
      }
      if (e.type == _item.type) s += 1;
      return s;
    }

    pool.sort((a, b) => score(b).compareTo(score(a)));
    return pool.take(8).toList();
  }

  @override
  void initState() {
    super.initState();
    _item = widget.product.item;
    _selectDefaultVariant();
    _quantity = StoreMockState.instance
        .quantityForVariant(_item, _selectedVariant)
        .clamp(1, _maxQuantity <= 0 ? 1 : _maxQuantity);
    if (StoreMockState.instance.quantityFor(_item.id) == 0) {
      _quantity = 1;
    }
    StoreMockState.instance.addListener(_syncQuantityFromCart);
    _refreshDetail();
  }

  @override
  void dispose() {
    StoreMockState.instance.removeListener(_syncQuantityFromCart);
    super.dispose();
  }

  void _selectDefaultVariant() {
    final colors = StoreMockState.colorsOf(_item);
    final sizes = StoreMockState.sizesOf(_item);
    if (colors.isNotEmpty) _selectedColor = colors.first;
    if (sizes.isNotEmpty) _selectedSize = sizes.first;
  }

  void _onVariantChanged() {
    final qty = StoreMockState.instance.quantityForVariant(
      _item,
      _selectedVariant,
    );
    final maxQuantity = _maxQuantity;
    setState(() {
      _quantity = maxQuantity <= 0 ? 1 : (qty > 0 ? qty : 1);
    });
  }

  /// Refetches the product by id so detail is never stale.
  /// Seed/offline items keep the passed-in data on any failure.
  Future<void> _refreshDetail() async {
    final id = _item.id.trim();
    if (!_serverIdPattern.hasMatch(id)) return;
    try {
      final data = await Phase2StoreApi().getProduct(id);
      if (!mounted || data.isEmpty) return;
      final fresh = StoreMockState.productFromApi(data);
      setState(() {
        _item = fresh;
        if (_selectedColor != null &&
            !StoreMockState.colorsOf(fresh).contains(_selectedColor)) {
          _selectedColor = null;
        }
        if (_selectedSize != null &&
            !StoreMockState.sizesOf(fresh).contains(_selectedSize)) {
          _selectedSize = null;
        }
        if (_selectedColor == null || _selectedSize == null) {
          _selectDefaultVariant();
        }
        final maxQuantity = _maxQuantity;
        _quantity = maxQuantity <= 0 ? 1 : _quantity.clamp(1, maxQuantity);
      });
    } catch (_) {
      // Keep the listed data; browse/Search already show server content.
    }
  }

  void _syncQuantityFromCart() {
    final cartQuantity = StoreMockState.instance.quantityForVariant(
      _item,
      _selectedVariant,
    );
    final maxQuantity = _maxQuantity;
    final nextQuantity =
        maxQuantity <= 0 ? 1 : (cartQuantity > 0 ? cartQuantity : 1);
    if (!mounted || nextQuantity == _quantity) return;
    setState(() => _quantity = nextQuantity);
  }

  void _openCart() {
    final ownerId = widget.ownerUserId?.trim();
    Navigator.of(context).pushNamed(
      '/store',
      arguments: {
        'openCart': true,
        'isSelfStore': ownerId == null || ownerId.isEmpty,
        if (ownerId != null && ownerId.isNotEmpty) 'ownerUserId': ownerId,
      },
    );
  }

  Future<void> _addToCart({required bool openCart}) async {
    if (_isOutOfStock) return;
    final store = StoreMockState.instance;
    final quantity = _quantity.clamp(1, _maxQuantity);
    final currentQuantity = store.quantityForVariant(_item, _selectedVariant);
    if (currentQuantity > 0) {
      store.setCartQuantity(
        _item,
        quantity,
        variant: _selectedVariant,
      );
    } else {
      store.addToCart(
        _item,
        quantity: quantity,
        variant: _selectedVariant,
      );
    }
    if (openCart) {
      try {
        await store.ensureCartSynced();
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not sync cart. Please try again.'),
          ),
        );
        return;
      }
      if (!mounted) return;
      _openCart();
      return;
    }
  }

  void _setQuantity(int quantity) {
    final maxQuantity = _maxQuantity;
    if (maxQuantity <= 0) {
      setState(() => _quantity = 1);
      return;
    }
    final nextQuantity = quantity.clamp(1, maxQuantity);
    setState(() => _quantity = nextQuantity);
    if (StoreMockState.instance.quantityForVariant(
          _item,
          _selectedVariant,
        ) >
        0) {
      StoreMockState.instance.setCartQuantity(
        _item,
        nextQuantity,
        variant: _selectedVariant,
      );
    }
  }

  void _openReviews() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VisitorProductReviewsPage(
          product: VisitorProductDetailData(item: _item),
          ownerUserId: widget.ownerUserId,
        ),
      ),
    );
  }

  // ── Redesign state (Figma "Product details") ──
  int _detailTab = 0;
  bool _openingChat = false;

  String get _ownerId {
    final explicit = widget.ownerUserId?.trim() ?? '';
    return explicit.isNotEmpty ? explicit : mkOwnerIdOf(_item.raw);
  }

  MkCreator? get _creator {
    final id = _ownerId;
    if (id.isEmpty) return null;
    final store = StoreMockState.instance;
    for (final c in mkCreatorsFromCatalog(store.products, store.services)) {
      if (c.id == id) return c;
    }
    return null;
  }

  String get _sizeLabel =>
      _rawText(_item.raw, const ['variant_label', 'size_label', 'sizeLabel']) ??
      'Size';

  double? _priceForSize(String size) {
    for (final v in _variants) {
      final matchesColor =
          _selectedColor == null || v['color'] == _selectedColor;
      if (v['size'] == size && matchesColor) {
        final p = double.tryParse(v['price'] ?? '');
        if (p != null && p > 0) return p;
      }
    }
    return null;
  }

  Map<String, String> get _specifications {
    final raw = _item.raw;
    for (final key in const ['specifications', 'specs', 'attributes']) {
      final v = raw[key];
      if (v is Map && v.isNotEmpty) {
        return {
          for (final e in v.entries)
            if ('${e.value}'.trim().isNotEmpty) '${e.key}': '${e.value}',
        };
      }
      if (v is List && v.isNotEmpty) {
        final out = <String, String>{};
        for (final e in v) {
          if (e is Map) {
            final k = (e['key'] ?? e['name'] ?? e['label'] ?? '').toString();
            final val = (e['value'] ?? '').toString();
            if (k.isNotEmpty && val.isNotEmpty) out[k] = val;
          }
        }
        if (out.isNotEmpty) return out;
      }
    }
    return const {};
  }

  List<String> get _inTheBox => _rawStringList(_item.raw, const [
        'in_the_box',
        'whats_in_the_box',
        'box_contents',
        'inTheBox',
      ]);

  Future<void> _pickAddress() async {
    final picked = await Navigator.of(context).push<ShipAddress>(
      MaterialPageRoute<ShipAddress>(
        builder: (_) => const StoreSavedAddressPage(selectMode: true),
      ),
    );
    if (picked == null || !mounted) return;
    StoreAddressBook.instance.select(picked.id);
    setState(() {});
  }

  Future<void> _openChat() async {
    final id = _ownerId;
    if (id.isEmpty || _openingChat) return;
    setState(() => _openingChat = true);
    try {
      final conversation =
          await ChatApi().createOrGetConversation(participantId: id);
      if (!mounted) return;
      final convoId = (conversation['_id'] ?? conversation['id'])?.toString();
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => convoId == null || convoId.isEmpty
            ? const MessagingScreen()
            : ChatConversationScreen(
                conversationId: convoId,
                initialConversation: conversation,
              ),
      ));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't start a chat with the seller.")),
      );
    } finally {
      if (mounted) setState(() => _openingChat = false);
    }
  }

  void _share() {
    final text = [
      _item.title,
      formatStoreMoney(_displayPriceValue),
    ].join(' · ');
    Share.share(text);
  }

  @override
  Widget build(BuildContext context) {
    final product = VisitorProductDetailData(item: _item);
    final maxQuantity = _maxQuantity;
    final isOutOfStock = maxQuantity <= 0;
    final creator = _creator;
    final address = StoreAddressBook.instance.selected;
    final mrp = _mrp;
    final discount = _discountPct;
    final isNew = () {
      final created = DateTime.tryParse(
          '${_item.raw['created_at'] ?? _item.raw['createdAt'] ?? ''}');
      return created != null && DateTime.now().difference(created).inDays <= 30;
    }();
    final rating = _ratingValue ?? 0;
    final top = MediaQuery.of(context).padding.top;

    final accordion = <MkAccordionEntry>[
      if (_specifications.isNotEmpty)
        MkAccordionEntry('Specifications', rows: _specifications),
      if (_inTheBox.isNotEmpty)
        MkAccordionEntry("What's in the box", body: _inTheBox.join('\n')),
      if (_dimensions != null)
        MkAccordionEntry('Dimensions', body: _dimensions),
      if (_warranty != null) MkAccordionEntry('Warranty', body: _warranty),
      MkAccordionEntry('Return Policy', body: _returnPolicy),
    ];

    return Scaffold(
      backgroundColor: MkDetail.pageBg,
      body: ListView(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 24),
        children: [
          // Gallery + thumbnails (white block under the status bar).
          Container(
            color: Colors.white,
            padding: EdgeInsets.only(top: top),
            child: _MkGallery(
              images: _galleryImages,
              productId: _item.id,
              onBack: () => Navigator.of(context).maybePop(),
              onShare: _share,
            ),
          ),
          if (_colors.isNotEmpty) ...[
            const SizedBox(height: 16),
            MkWhiteSection(
              child: _MkColorPicker(
                colors: _colors.toList(),
                selected: _selectedColor,
                onSelected: (c) {
                  setState(() => _selectedColor = c);
                  _onVariantChanged();
                },
              ),
            ),
          ],
          const SizedBox(height: 16),
          MkWhiteSection(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.title,
                  style: GoogleFonts.sourceSans3(
                    fontSize: 20,
                    color: MkColors.ink,
                    height: 1.4,
                  ),
                ),
                if (creator != null) ...[
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: () => mkOpenCreatorStore(context, creator),
                    child: Text.rich(
                      TextSpan(children: [
                        const TextSpan(text: 'Sold by '),
                        TextSpan(
                          text: creator.name,
                          style: const TextStyle(
                              decoration: TextDecoration.underline),
                        ),
                      ]),
                      style: GoogleFonts.roboto(
                          fontSize: 12, color: MkDetail.grey),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 11,
                  runSpacing: 8,
                  children: [
                    MkPillTag(
                      label: isOutOfStock ? 'Out of Stock' : 'In Stock',
                      background: isOutOfStock
                          ? const Color(0xFFFFD6DC)
                          : const Color(0xFFB5FAC8),
                      foreground: isOutOfStock
                          ? const Color(0xFF8A0017)
                          : const Color(0xFF034214),
                    ),
                    if (product.category.trim().isNotEmpty)
                      MkPillTag(
                        label: product.category,
                        background: const Color(0xFFF9E0DD),
                        foreground: const Color(0xFFF7250F),
                      ),
                    if (isNew)
                      const MkPillTag(
                        label: 'New',
                        background: Color(0xFFF4E3AA),
                        foreground: Color(0xFF564003),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: () => setState(() => _detailTab = 1),
                  child: Row(
                    children: [
                      MkStars(rating: rating, size: 20),
                      const SizedBox(width: 6),
                      Text(rating.toStringAsFixed(1),
                          style: GoogleFonts.roboto(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: MkDetail.text2)),
                      const SizedBox(width: 2),
                      Text('($_reviewsCount Reviews)',
                          style: GoogleFonts.roboto(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: MkDetail.grey2)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(_displayPrice,
                        style: GoogleFonts.sourceSans3(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: MkColors.ink)),
                    if (mrp != null) ...[
                      const SizedBox(width: 4),
                      Text(formatStoreMoney(mrp),
                          style: GoogleFonts.manrope(
                              fontSize: 16,
                              fontWeight: FontWeight.w300,
                              color: MkColors.ink,
                              decoration: TextDecoration.lineThrough)),
                    ],
                    if (discount != null) ...[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 3, vertical: 3),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4.7),
                          border: Border.all(
                              color: const Color(0xFF00BD32)
                                  .withValues(alpha: 0.3)),
                        ),
                        child: Text('$discount% OFF',
                            style: GoogleFonts.roboto(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF00BD32))),
                      ),
                    ],
                  ],
                ),
                if (_highlights.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final h in _highlights.take(6))
                        MkHighlightChip(label: h),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          MkWhiteSection(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_sizes.isNotEmpty) ...[
                  Text(_sizeLabel,
                      style: GoogleFonts.roboto(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: MkColors.ink)),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 86,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _sizes.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 13),
                      itemBuilder: (context, i) {
                        final size = _sizes.elementAt(i);
                        final price = _priceForSize(size) ?? _displayPriceValue;
                        return _MkVariantCard(
                          label: size,
                          price: formatStoreMoney(price),
                          mrp: mrp != null && mrp > price
                              ? formatStoreMoney(mrp)
                              : null,
                          selected: _selectedSize == size,
                          onTap: () {
                            setState(() => _selectedSize = size);
                            _onVariantChanged();
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 15),
                ],
                MkQuantityBox(
                  quantity: _quantity,
                  onMinus: isOutOfStock || _quantity <= 1
                      ? null
                      : () => _setQuantity(_quantity - 1),
                  onPlus: isOutOfStock || _quantity >= maxQuantity
                      ? null
                      : () => _setQuantity(_quantity + 1),
                  total: formatStoreMoney(_displayPriceValue * _quantity),
                ),
                const SizedBox(height: 15),
                MkAddressRow(
                  label: address == null
                      ? null
                      : '${address.name} - ${address.city} ${address.pincode}',
                  onTap: _pickAddress,
                ),
                const SizedBox(height: 15),
                MkPrimaryButton(
                  label: isOutOfStock ? 'Out of stock' : 'Buy Now',
                  icon: LucideIcons.zap,
                  onTap: isOutOfStock ? null : () => _addToCart(openCart: true),
                ),
                const SizedBox(height: 16),
                MkPrimaryButton(
                  label: 'Add to cart',
                  icon: LucideIcons.shoppingCart,
                  outlined: true,
                  onTap: isOutOfStock
                      ? null
                      : () async {
                          await _addToCart(openCart: false);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Added to cart')),
                          );
                        },
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 42,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      MkInfoBadge(
                          icon: LucideIcons.truck,
                          label: 'Dispatched in $_dispatchLabel'),
                      const SizedBox(width: 10),
                      const MkInfoBadge(
                          icon: LucideIcons.shieldCheck,
                          label: 'Secure checkout'),
                      const SizedBox(width: 10),
                      MkInfoBadge(
                          icon: LucideIcons.refreshCcw, label: _returnPolicy),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_similarItems.isNotEmpty) ...[
            const SizedBox(height: 16),
            MkWhiteSection(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text('Similar Products',
                              style: GoogleFonts.sourceSans3(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                  color: MkColors.ink)),
                        ),
                        GestureDetector(
                          onTap: () =>
                              openStoreSearch(context, query: product.category),
                          child: Text('See All',
                              style: GoogleFonts.roboto(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFFA3F5E))),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 262,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      clipBehavior: Clip.none,
                      itemCount: _similarItems.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 16),
                      itemBuilder: (context, i) => SizedBox(
                        width: 197,
                        child: MkCompactProductCard(item: _similarItems[i]),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          MkUnderlineTabs(
            labels: const ['Overview', 'Ratings & Reviews', 'FAQs'],
            selected: _detailTab,
            onSelected: (i) => setState(() => _detailTab = i),
          ),
          MkWhiteSection(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: KeyedSubtree(
                key: ValueKey(_detailTab),
                child: switch (_detailTab) {
                  1 => MkReviewsSection(
                      rating: rating,
                      reviewsCount: _reviewsCount,
                      breakdown: mkRatingBreakdown(_item.raw),
                      reviews: MkReview.fromRaw(_item.raw),
                      onReadAll: _openReviews,
                    ),
                  2 => MkFaqSection(faqs: mkFaqsFromRaw(_item.raw)),
                  _ => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (product.description.trim().isNotEmpty) ...[
                          MkReadMoreText(text: product.description.trim()),
                          const SizedBox(height: 16),
                        ],
                        MkAccordion(entries: accordion),
                        if (creator != null) ...[
                          const SizedBox(height: 16),
                          _MkSellerCard(
                            creator: creator,
                            chatBusy: _openingChat,
                            onTap: () => mkOpenCreatorStore(context, creator),
                            onChat: _openChat,
                          ),
                        ],
                      ],
                    ),
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MkGallery extends StatefulWidget {
  final List<String> images;
  final String productId;
  final VoidCallback onBack;
  final VoidCallback onShare;
  const _MkGallery({
    required this.images,
    required this.productId,
    required this.onBack,
    required this.onShare,
  });

  @override
  State<_MkGallery> createState() => _MkGalleryState();
}

class _MkGalleryState extends State<_MkGallery> {
  final _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _circle(Widget child, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: Center(child: child),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    final count = images.isEmpty ? 1 : images.length;
    return Column(
      children: [
        SizedBox(
          height: 254,
          child: Stack(
            children: [
              Positioned.fill(
                child: images.isEmpty
                    ? const StoreItemImage(
                        imageUrl: '',
                        icon: LucideIcons.package,
                        fit: BoxFit.cover,
                      )
                    : PageView.builder(
                        controller: _controller,
                        itemCount: images.length,
                        onPageChanged: (i) => setState(() => _index = i),
                        itemBuilder: (context, i) => StoreItemImage(
                          imageUrl: images[i],
                          icon: LucideIcons.package,
                          fit: BoxFit.cover,
                          debugLabel: 'mk-product-gallery',
                        ),
                      ),
              ),
              Positioned(
                left: 16,
                top: 16,
                child: _circle(
                    const Icon(LucideIcons.chevronLeft,
                        size: 22, color: MkColors.ink),
                    widget.onBack),
              ),
              Positioned(
                right: 72,
                top: 16,
                child: WishlistHeartButton(
                    productId: widget.productId, size: 40, iconSize: 22),
              ),
              Positioned(
                right: 16,
                top: 16,
                child: _circle(
                    const Icon(LucideIcons.share,
                        size: 20, color: MkColors.ink),
                    widget.onShare),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: LayoutBuilder(builder: (context, c) {
            final thumbW = (c.maxWidth / count).clamp(24.0, 64.0);
            final left = count <= 1
                ? 0.0
                : (c.maxWidth - thumbW) * (_index / (count - 1));
            return Container(
              height: 5,
              decoration: BoxDecoration(
                color: MkDetail.pageBg,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 200),
                    left: left,
                    top: 0,
                    bottom: 0,
                    width: thumbW,
                    child: Container(
                      decoration: BoxDecoration(
                        color: MkDetail.line,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
        if (images.length > 1)
          SizedBox(
            height: 72,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
              itemCount: images.length,
              separatorBuilder: (_, __) => const SizedBox(width: 16),
              itemBuilder: (context, i) => GestureDetector(
                onTap: () => _controller.animateToPage(i,
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOut),
                child: Container(
                  width: 64,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: i == _index
                          ? MkColors.brand
                          : const Color(0xFFD0D0D0),
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: StoreItemImage(
                      imageUrl: images[i],
                      icon: LucideIcons.image,
                      fit: BoxFit.cover,
                      debugLabel: 'mk-product-thumb',
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MkColorPicker extends StatelessWidget {
  final List<String> colors;
  final String? selected;
  final ValueChanged<String> onSelected;
  const _MkColorPicker({
    required this.colors,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 62,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: colors.length,
        separatorBuilder: (_, __) => const SizedBox(width: 16),
        itemBuilder: (context, i) {
          final name = colors[i];
          final isSel = name == selected;
          final swatch = mkParseColor(name) ?? MkDetail.line;
          return GestureDetector(
            onTap: () => onSelected(name),
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  padding: EdgeInsets.all(isSel ? 2 : 2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: isSel ? MkColors.brand : Colors.transparent),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: swatch,
                      shape: BoxShape.circle,
                      border: swatch.computeLuminance() > 0.9
                          ? Border.all(color: MkDetail.line)
                          : null,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  mkColorLabel(name),
                  style: GoogleFonts.roboto(
                    fontSize: 12,
                    fontWeight: isSel ? FontWeight.w500 : FontWeight.w400,
                    color: isSel ? MkColors.ink : MkDetail.text2,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MkVariantCard extends StatelessWidget {
  final String label;
  final String price;
  final String? mrp;
  final bool selected;
  final VoidCallback onTap;
  const _MkVariantCard({
    required this.label,
    required this.price,
    required this.mrp,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 139,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: selected ? MkColors.brand : const Color(0xFFD2D2D2)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            children: [
              if (selected)
                Positioned(
                  right: -30,
                  top: 30,
                  child: Container(
                    width: 90,
                    height: 70,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [
                        MkColors.brand.withValues(alpha: 0.28),
                        MkColors.brand.withValues(alpha: 0),
                      ]),
                    ),
                  ),
                ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 33,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.centerLeft,
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: MkDetail.line)),
                    ),
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.roboto(
                            fontSize: 16, color: MkColors.ink)),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(price,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.notoSans(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: MkDetail.text2)),
                          ),
                          if (mrp != null) ...[
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(mrp!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.roboto(
                                      fontSize: 14,
                                      color: MkDetail.grey,
                                      decoration: TextDecoration.lineThrough)),
                            ),
                          ],
                        ],
                      ),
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

class _MkSellerCard extends StatelessWidget {
  final MkCreator creator;
  final bool chatBusy;
  final VoidCallback onTap;
  final VoidCallback onChat;
  const _MkSellerCard({
    required this.creator,
    required this.chatBusy,
    required this.onTap,
    required this.onChat,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFEDEE3),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            MkRingAvatar(creator: creator),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(creator.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.sourceSans3(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: MkColors.ink)),
                      ),
                      if (creator.verified) ...[
                        const SizedBox(width: 5),
                        const Icon(Icons.verified,
                            size: 20, color: Color(0xFF22A447)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(creator.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.roboto(
                          fontSize: 14, color: const Color(0xFF434343))),
                ],
              ),
            ),
            Material(
              color: MkColors.brand,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: chatBusy ? null : onChat,
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: Center(
                    child: chatBusy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Icon(LucideIcons.messageCircleMore,
                            size: 20, color: Colors.white),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
