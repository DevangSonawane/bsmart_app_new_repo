import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../../api/chat_api.dart';
import '../../api/phase2_store_api.dart';
import '../../utils/url_helper.dart';
import '../chat_conversation_screen.dart';
import '../messaging_screen.dart';
import 'shared/marketplace_detail_cards.dart';
import 'shared/marketplace_detail_widgets.dart';
import 'shared/marketplace_figma_home.dart';
import 'shared/marketplace_people_section.dart';
import 'shared/marketplace_promotions.dart';
import 'shared/marketplace_variants.dart';
import 'shared/store_money.dart';
import 'store_address_book.dart';
import 'store_models.dart';
import 'store_saved_address_page.dart';
import 'visitor_product_reviews_page.dart';
import 'shared/marketplace_font.dart';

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

  /// Chosen primary value (e.g. "Red") and dependent value (e.g. "M").
  String? _selectedColor;
  String? _selectedSize;

  static final _serverIdPattern = RegExp(r'^[0-9a-fA-F]{24}$');

  List<MkVariantRow> get _variants => StoreMockState.variantsOf(_item);

  /// Primary axis values in listing order (one per row, deduped).
  List<String> get _colors {
    final out = <String>[];
    for (final r in _variants) {
      if (!out.contains(r.value)) out.add(r.value);
    }
    return out;
  }

  String get _primaryType => _variants.isEmpty ? '' : _variants.first.type;

  /// Rows for the selected primary value.
  List<MkVariantRow> get _primaryRows =>
      _variants.where((r) => r.value == _selectedColor).toList();

  /// Dependent values offered under the selected primary value.
  List<String> get _sizes {
    final out = <String>[];
    for (final r in _primaryRows) {
      for (final d in r.dependentValues) {
        if (!out.contains(d)) out.add(d);
      }
    }
    return out;
  }

  String get _dependentType {
    for (final r in _primaryRows) {
      if (r.dependentType.isNotEmpty) return r.dependentType;
    }
    return '';
  }

  MkVariantRow? get _selectedRow => _variants.isEmpty || _selectedColor == null
      ? null
      : mkRowForChoice(_variants, _choice);

  Map<String, dynamic> get _choice => {
        if (_selectedColor != null) ...{
          'variant_type': _primaryType,
          'value': _selectedColor,
        },
        if (_selectedColor != null &&
            _selectedSize != null &&
            _dependentType.isNotEmpty) ...{
          'dependent_type': _dependentType,
          'dependent_value': _selectedSize,
        },
      };

  /// The buyer's choice in cart shape, plus the row's price and stock.
  Map<String, dynamic> get _selectedVariant {
    final variant = Map<String, dynamic>.from(_choice);
    if (variant.isEmpty) return variant;
    final row = _selectedRow;
    if (row?.price != null && row!.price! > 0) variant['price'] = row.price;
    if (row?.stock != null) variant['stock_quantity'] = row!.stock;
    return variant;
  }

  int get _maxQuantity =>
      StoreMockState.instance.maxQuantityFor(_item, variant: _selectedVariant);

  bool get _isOutOfStock => _maxQuantity <= 0;

  String get _displayPrice {
    return formatStoreMoney(_displayPriceValue);
  }

  double get _displayPriceValue {
    final price = _selectedRow?.price;
    if (price != null && price > 0) return price;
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
      final parsed = v.price;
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
    MkTags.instance.loadAll().then((_) {
      if (mounted) setState(() {});
    });
    _refreshDetail();
  }

  @override
  void dispose() {
    StoreMockState.instance.removeListener(_syncQuantityFromCart);
    _galleryController.dispose();
    super.dispose();
  }

  /// Default row (`is_default`, else the first) and its first dependent.
  void _selectDefaultVariant() {
    final rows = _variants;
    if (rows.isEmpty) return;
    final row = rows.firstWhere((r) => r.isDefault, orElse: () => rows.first);
    _selectedColor ??= row.value;
    final sizes = _sizes;
    if (_selectedSize == null || !sizes.contains(_selectedSize)) {
      _selectedSize = sizes.isEmpty ? null : sizes.first;
    }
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
        if (_selectedColor != null && !_colors.contains(_selectedColor)) {
          _selectedColor = null;
          _selectedSize = null;
        }
        _selectDefaultVariant();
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

  String get _sizeLabel => _dependentType.isNotEmpty
      ? _dependentType
      : (_rawText(
              _item.raw, const ['variant_label', 'size_label', 'sizeLabel']) ??
          'Size');

  /// Row price for a dependent value under the selected primary value
  /// (stock and price are per row).
  double? _priceForSize(String size) {
    final row = mkRowForChoice(_variants, {
      'variant_type': _primaryType,
      'value': _selectedColor ?? '',
      'dependent_type': _dependentType,
      'dependent_value': size,
    });
    final p = row?.price;
    return p != null && p > 0 ? p : null;
  }

  /// A row's own image, when the seller uploaded one.
  String? _rowImage(String value) {
    for (final r in _variants) {
      if (r.value == value && r.imageUrl.isNotEmpty) return r.imageUrl;
    }
    return null;
  }

  String _thumbFor(String value, int i, List<String> images, String cover) =>
      _rowImage(value) ?? (images.isEmpty ? cover : images[i % images.length]);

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

  final PageController _galleryController = PageController();
  int _galleryIndex = 0;

  void _jumpToImage(int i) {
    if (!_galleryController.hasClients) return;
    _galleryController.animateToPage(i,
        duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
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
    final rating = _ratingValue ?? 0;
    final top = MediaQuery.of(context).padding.top;
    final images = _galleryImages;
    final cover = images.isNotEmpty ? images.first : _item.imageUrl;
    final colors = _colors.toList();
    final sizes = _sizes.toList();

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

    Future<void> addToCart() async {
      await _addToCart(openCart: false);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Added to cart')),
      );
    }

    const gap = SizedBox(height: 16);
    Widget pad(Widget child) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16), child: child);

    return Scaffold(
      backgroundColor: MkDetail.pageBg,
      bottomNavigationBar: MkStickyActionBar(
        secondaryLabel: 'Add to cart',
        onSecondary: isOutOfStock ? null : addToCart,
        primaryLabel: isOutOfStock ? 'Out of stock' : 'Buy Now',
        onPrimary: isOutOfStock ? null : () => _addToCart(openCart: true),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          // Full-bleed gallery under the status bar (node 992:26796).
          Container(
            color: Colors.white,
            padding: EdgeInsets.only(top: top),
            child: MkDetailGallery(
              images: images,
              productId: _item.id,
              controller: _galleryController,
              index: _galleryIndex,
              onPageChanged: (i) => setState(() => _galleryIndex = i),
              onBack: () => Navigator.of(context).maybePop(),
              onShare: _share,
            ),
          ),
          gap,
          if (colors.isNotEmpty) ...[
            pad(MkThumbStripCard(
              label: _primaryType,
              value: _selectedColor == null
                  ? 'Select'
                  : mkAxisValueLabel(_primaryType, _selectedColor!),
              thumbs: [
                for (var i = 0; i < colors.length; i++)
                  MkThumb(
                    _thumbFor(colors[i], i, images, cover),
                    mkAxisValueLabel(_primaryType, colors[i]),
                    swatch:
                        mkIsColorAxis(_primaryType) || mkIsHexColor(colors[i])
                            ? mkColorSwatch(colors[i])
                            : null,
                  ),
              ],
              selected: colors.indexOf(_selectedColor ?? ''),
              onSelected: (i) {
                setState(() {
                  _selectedColor = colors[i];
                  final sizes = _sizes;
                  if (!sizes.contains(_selectedSize)) {
                    _selectedSize = sizes.isEmpty ? null : sizes.first;
                  }
                });
                final rowImage = _rowImage(colors[i]);
                if (rowImage == null && images.length > 1) {
                  _jumpToImage(i % images.length);
                }
                _onVariantChanged();
              },
            )),
            gap,
          ] else if (images.length > 1) ...[
            pad(MkThumbStripCard(
              thumbs: [
                for (var i = 0; i < images.length; i++)
                  MkThumb(images[i], 'Photo ${i + 1}'),
              ],
              selected: _galleryIndex,
              onSelected: _jumpToImage,
            )),
            gap,
          ],
          // Title card (node 992:26664).
          pad(MkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (product.category.trim().isNotEmpty) ...[
                  Text(product.category.trim().toUpperCase(),
                      style: mkSegoe(14,
                          weight: FontWeight.w600,
                          color: const Color(0xFFF7250F))),
                  const SizedBox(height: 10),
                ],
                Text(product.title,
                    style: mkSegoe(20, weight: FontWeight.w600, height: 1.4)),
                if (mkTagsOf(_item.raw).isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final t in mkTagsOf(_item.raw))
                        MkTagBadge(t, fontSize: 12),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: () => setState(() => _detailTab = 1),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          MkStars(rating: rating, size: 18),
                          const SizedBox(width: 10),
                          Text.rich(
                            TextSpan(children: [
                              TextSpan(
                                  text: rating.toStringAsFixed(1),
                                  style: mkSegoe(14,
                                      color: const Color(0xFF272B36))),
                              TextSpan(
                                  text: ' ($_reviewsCount Reviews)',
                                  style: mkSegoe(14,
                                      color: const Color(0xFF747883))),
                            ]),
                            style: const TextStyle(
                                decoration: TextDecoration.underline,
                                decorationStyle: TextDecorationStyle.dotted),
                          ),
                        ],
                      ),
                    ),
                    // Center(widthFactor: 1) keeps the pill hugging its
                    // label; Container(alignment:) grew to the full row.
                    Container(
                      height: 24,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: isOutOfStock
                            ? const Color(0xFFFFD6DC)
                            : const Color(0xFFD6FCE0),
                        borderRadius: BorderRadius.circular(61),
                      ),
                      child: Center(
                          widthFactor: 1,
                          child: Text(
                            isOutOfStock ? 'Out of Stock' : 'In Stock',
                            style: mkFont(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: isOutOfStock
                                    ? const Color(0xFF8A0017)
                                    : const Color(0xFF034214)),
                          )),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(_displayPrice,
                        style: mkSegoe(24, weight: FontWeight.w600)),
                    if (mrp != null)
                      Text(formatStoreMoney(mrp),
                          style: mkSegoe(16,
                              color: const Color(0xFF272B36),
                              decoration: TextDecoration.lineThrough)),
                    if (discount != null)
                      Container(
                        height: 24,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4.7),
                          border: Border.all(
                              color: const Color(0xFF00BD32), width: 0.5),
                        ),
                        child: Center(
                            widthFactor: 1,
                            child: Text('$discount% OFF',
                                style: mkSegoe(14,
                                    color: const Color(0xFF00BD32),
                                    height: 1))),
                      ),
                  ],
                ),
                if (creator != null) ...[
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: () => mkOpenCreatorStore(context, creator),
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(
                            text: 'Sold by ',
                            style: mkSegoe(14,
                                color: const Color(0xFF555964), height: 1.4)),
                        TextSpan(
                            text: creator.name,
                            style: mkSegoe(14,
                                color: const Color(0xFF272B36),
                                height: 1.4,
                                decoration: TextDecoration.underline)),
                      ]),
                    ),
                  ),
                ],
                if (_highlights.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final h in _highlights.take(6))
                        MkSparkChip(label: h),
                    ],
                  ),
                ],
              ],
            ),
          )),
          gap,
          // Variant list + quantity (node 992:27196).
          pad(MkVariantCard(
            title: sizes.isEmpty ? '' : 'Select $_sizeLabel',
            options: [
              for (final s in sizes)
                MkVariantOption(
                  mkAxisValueLabel(_dependentType, s),
                  formatStoreMoney(_priceForSize(s) ?? _displayPriceValue),
                  _rowImage(_selectedColor ?? '') ?? cover,
                ),
            ],
            selected:
                _selectedSize == null ? null : sizes.indexOf(_selectedSize!),
            onSelected: (i) {
              setState(() => _selectedSize = sizes[i]);
              _onVariantChanged();
            },
            quantity: _quantity,
            onMinus: isOutOfStock || _quantity <= 1
                ? null
                : () => _setQuantity(_quantity - 1),
            onPlus: isOutOfStock || _quantity >= maxQuantity
                ? null
                : () => _setQuantity(_quantity + 1),
            trailing: (_selectedSize == null
                    ? null
                    : mkAxisValueLabel(_dependentType, _selectedSize!)) ??
                formatStoreMoney(_displayPriceValue * _quantity),
          )),
          gap,
          // Address + trust badges (node 1111:22663).
          pad(MkDeliveryCard(
            address: address == null
                ? null
                : '${address.pincode} - ${[
                    address.city,
                    address.name
                  ].where((e) => e.trim().isNotEmpty).join(', ')}',
            onChange: _pickAddress,
            badges: [
              (MkDeliveryCard.truck, 'Dispatched in $_dispatchLabel'),
              (MkDeliveryCard.shield, 'Secure checkout'),
              (MkDeliveryCard.replacement, _returnPolicy),
            ],
          )),
          if (creator != null) ...[
            gap,
            // 4pt inset + 12pt inner radius: concentric with the 16pt card
            // (audit 2026-12-10, "align to parent container").
            pad(MkCard(
              padding: const EdgeInsets.all(4),
              child: _MkSellerCard(
                creator: creator,
                chatBusy: _openingChat,
                onTap: () => mkOpenCreatorStore(context, creator),
                onChat: _openChat,
              ),
            )),
          ],
          if (_similarItems.isNotEmpty) ...[
            gap,
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  pad(Row(
                    children: [
                      Expanded(
                        child: Text('Similar Products',
                            style: mkSegoe(20, weight: FontWeight.w600)),
                      ),
                      GestureDetector(
                        onTap: () =>
                            openStoreSearch(context, query: product.category),
                        child: Text('See All',
                            style: mkFont(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: MkColors.brand)),
                      ),
                    ],
                  )),
                  const SizedBox(height: 16),
                  // 280pt card + 10pt for its shadow: a taller row stretched
                  // the cards and left blank space at the bottom.
                  SizedBox(
                    height: 290,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      clipBehavior: Clip.none,
                      itemCount: _similarItems.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 16),
                      itemBuilder: (context, i) => SizedBox(
                        width: 177,
                        child: MkProductCard(item: _similarItems[i]),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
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

/// Full-bleed 360pt photo pager with back / wishlist / share buttons and a
/// frosted progress track (node 992:26796).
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
          borderRadius: BorderRadius.circular(12),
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
                            style: mkFont(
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
                      style:
                          mkFont(fontSize: 14, color: const Color(0xFF434343))),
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
