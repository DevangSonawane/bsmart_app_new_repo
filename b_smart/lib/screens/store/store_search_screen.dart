import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../api/phase2_store_api.dart';
import 'shared/marketplace_detail_widgets.dart';
import 'shared/marketplace_detail_cards.dart';
import 'shared/marketplace_figma_home.dart';
import 'shared/marketplace_people_section.dart';
import 'shared/marketplace_promotions.dart';
import 'shared/marketplace_tab_sections.dart';
import 'shared/store_shared_widgets.dart';
import 'store_models.dart';
import 'shared/marketplace_font.dart';

/// Marketplace search (Figma "Search", "Search results", "Filter Results",
/// "Filters"). Live results come from `q` + `category` + `tags` on
/// `GET /api/influencer-products` and `GET /api/influencer-services`;
/// filters and sorting apply to those results on the device.
///
/// Route arguments: a query string, or `{q, category, tags, tag}` where
/// `tags` is comma-separated tag names and `tag` opens the dedicated Tag
/// results screen for one tag (banner links `/market/tag/:name`).
class StoreSearchScreen extends StatefulWidget {
  const StoreSearchScreen({super.key});

  @override
  State<StoreSearchScreen> createState() => _StoreSearchScreenState();
}

enum _Scope { all, products, services, creators }

enum _Sort { relevance, priceLow, priceHigh, newest, rating }

class _Filters {
  _Sort sort = _Sort.relevance;
  (double, double)? price;
  String? category;
  double? minRating;
  bool inStockOnly = false;

  /// Admin tag names; a listing matches when it carries any of them.
  Set<String> tags = {};

  int get count =>
      (sort != _Sort.relevance ? 1 : 0) +
      (price != null ? 1 : 0) +
      (category != null ? 1 : 0) +
      (minRating != null ? 1 : 0) +
      (inStockOnly ? 1 : 0) +
      tags.length;

  _Filters copy() => _Filters()
    ..sort = sort
    ..price = price
    ..category = category
    ..minRating = minRating
    ..inStockOnly = inStockOnly
    ..tags = {...tags};
}

const _priceBands = <String, (double, double)>{
  'Under ₹499': (0, 499),
  '₹500 – ₹1,999': (500, 1999),
  '₹2,000 – ₹9,999': (2000, 9999),
  '₹10,000 & above': (10000, double.infinity),
};

class _StoreSearchScreenState extends State<StoreSearchScreen> {
  static const _recentKey = 'store_recent_searches';
  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _loadedInitialQuery = false;
  _Scope _scope = _Scope.all;
  Timer? _debounce;
  Future<List<StoreMockCatalogItem>>? _results;
  String _activeQuery = '';
  String? _routeCategory;

  /// Set when opened as the Tag screen (`/market/tag/:name`).
  String? _landingTag;
  _Filters _filters = _Filters();
  List<String> _recent = const [];

  /// Figma "Search results": after a search the bar collapses into a
  /// title with counts; the search icon reopens the field.
  bool _editing = true;
  String _summary = '';

  @override
  void initState() {
    super.initState();
    _loadRecent();
    MkTags.instance.loadAll().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loadedInitialQuery) return;
    _loadedInitialQuery = true;
    final initial = ModalRoute.of(context)?.settings.arguments;
    if (initial is String && initial.trim().isNotEmpty) {
      _controller.text = initial;
      _editing = false;
      _search();
    } else if (initial is Map) {
      final query = initial['q']?.toString() ?? '';
      final category = initial['category']?.toString() ?? '';
      final landingTag = initial['tag']?.toString().trim() ?? '';
      if (landingTag.isNotEmpty) _landingTag = landingTag;
      final tags = [
        if (landingTag.isNotEmpty) landingTag,
        ...(initial['tags']?.toString() ?? '')
            .split(',')
            .map((t) => t.trim())
            .where((t) => t.isNotEmpty),
      ];
      _controller.text = query;
      if (category.trim().isNotEmpty) _routeCategory = category.trim();
      _filters.tags = {...tags};
      if (_filters.tags.isNotEmpty) _editing = false;
      if (query.trim().isNotEmpty ||
          category.trim().isNotEmpty ||
          _filters.tags.isNotEmpty) {
        // Category browsing keeps the search bar (Figma "Product/Service
        // category Results"); a text query collapses it into a title.
        _editing = query.trim().isEmpty && _filters.tags.isEmpty;
        _search();
      }
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _loadRecent() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() => _recent = prefs.getStringList(_recentKey) ?? const []);
    } catch (_) {}
  }

  Future<void> _remember(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    final next = [
      q,
      ..._recent.where((e) => e.toLowerCase() != q.toLowerCase())
    ].take(8).toList();
    setState(() => _recent = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_recentKey, next);
    } catch (_) {}
  }

  Future<void> _clearRecent() async {
    setState(() => _recent = const []);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_recentKey);
    } catch (_) {}
  }

  /// Still showing exactly the tag this Tag screen was opened for.
  bool get _isTagLanding =>
      _landingTag != null &&
      _controller.text.trim().isEmpty &&
      _filters.tags.length == 1 &&
      _filters.tags.first == _landingTag;

  void _scheduleSearch() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), _search);
  }

  void _search({bool remember = false}) {
    final query = _controller.text.trim();
    final category = _routeCategory;
    final tags = _filters.tags.toList();
    if (query.isEmpty && (category ?? '').isEmpty && tags.isEmpty) {
      setState(() {
        _results = null;
        _activeQuery = '';
      });
      return;
    }
    if (remember) _remember(query);
    setState(() {
      _activeQuery = query.isNotEmpty
          ? query
          : ((category ?? '').isNotEmpty ? category! : tags.join(', '));
      _results = _runSearch(
        query: query.isEmpty ? null : query,
        category: (category ?? '').isEmpty ? null : category,
        tags: tags,
      );
    });
  }

  void _runQuery(String q) {
    _controller.text = q;
    _controller.selection = TextSelection.collapsed(offset: q.length);
    _routeCategory = null;
    _focus.unfocus();
    _editing = false;
    _search(remember: true);
  }

  static Future<List<StoreMockCatalogItem>> _runSearch({
    String? query,
    String? category,
    List<String> tags = const [],
  }) async {
    final api = Phase2StoreApi();
    final results = await Future.wait([
      api.listProducts(query: query, category: category, tags: tags),
      api.listServices(query: query, category: category, tags: tags),
    ]);
    return [
      ...results[0].map(StoreMockState.productFromApi),
      ...results[1].map(StoreMockState.serviceFromApi),
    ].where((item) => item.id.trim().isNotEmpty).toList(growable: false);
  }

  List<StoreMockCatalogItem> _applyFilters(List<StoreMockCatalogItem> items) {
    final f = _filters;
    var out = items.where((i) {
      if (f.price != null && (i.price < f.price!.$1 || i.price > f.price!.$2)) {
        return false;
      }
      if (f.category != null &&
          i.category.trim().toLowerCase() != f.category!.toLowerCase()) {
        return false;
      }
      if (f.minRating != null &&
          (double.tryParse(i.rating) ?? 0) < f.minRating!) {
        return false;
      }
      if (!mkMatchesTagFilter(mkTagsOf(i.raw), f.tags)) return false;
      if (f.inStockOnly && i.type == StoreMockItemType.product) {
        final stock = StoreMockState.instance.stockQuantityFor(i);
        if (stock != null && stock <= 0) return false;
      }
      return true;
    }).toList();
    DateTime created(StoreMockCatalogItem i) =>
        DateTime.tryParse('${i.raw['created_at'] ?? ''}') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    switch (f.sort) {
      case _Sort.priceLow:
        out.sort((a, b) => a.price.compareTo(b.price));
      case _Sort.priceHigh:
        out.sort((a, b) => b.price.compareTo(a.price));
      case _Sort.newest:
        out.sort((a, b) => created(b).compareTo(created(a)));
      case _Sort.rating:
        out.sort((a, b) => (double.tryParse(b.rating) ?? 0)
            .compareTo(double.tryParse(a.rating) ?? 0));
      case _Sort.relevance:
        break;
    }
    return out;
  }

  Future<void> _openFilters(List<String> categories, {int group = 0}) async {
    final result = await Navigator.of(context).push<_Filters>(
      MaterialPageRoute<_Filters>(
        fullscreenDialog: true,
        builder: (_) => _FiltersPage(
          initial: _filters.copy(),
          categories: categories,
          initialGroup: group,
        ),
      ),
    );
    if (result == null || !mounted) return;
    final tagsChanged = result.tags.length != _filters.tags.length ||
        !result.tags.containsAll(_filters.tags);
    setState(() => _filters = result);
    // Tags are a server filter too, so a change refetches.
    if (tagsChanged) _search();
  }

  List<String> get _trending {
    final counts = <String, int>{};
    for (final i in StoreMockState.catalog) {
      final c = i.category.trim();
      if (c.isNotEmpty) counts[c] = (counts[c] ?? 0) + 1;
    }
    final sorted = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return sorted.take(8).toList();
  }

  // ── UI ──

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          if (_results != null && !_editing)
            _ResultsTitleHeader(
              breadcrumb: _isTagLanding ? 'Marketplace  ›  Tag' : null,
              title: _isTagLanding
                  ? _landingTag!
                  : _activeQuery.isNotEmpty
                      ? _activeQuery
                      : (_routeCategory ?? _filters.category ?? 'Results'),
              summary: _summary,
              onSearch: () {
                setState(() => _editing = true);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _focus.requestFocus();
                });
              },
            )
          else
            _SearchHeader(
              controller: _controller,
              focusNode: _focus,
              onChanged: (_) {
                _routeCategory = null;
                _scheduleSearch();
              },
              onSubmitted: (q) => _runQuery(q),
              onClear: () {
                _controller.clear();
                _routeCategory = null;
                _search();
              },
            ),
          Expanded(
            child: _results == null ? _buildIdle() : _buildResults(),
          ),
        ],
      ),
    );
  }

  Widget _buildIdle() {
    final trending = _trending;
    Widget scopeChip(String label, _Scope s) => GestureDetector(
          onTap: () => setState(() => _scope = s),
          // Hug the label: `alignment` made each chip fill the row
          // (audit 2026-12-10 "fix filter buttons").
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: ShapeDecoration(
              color: _scope == s
                  ? MkColors.brand.withValues(alpha: 0.25)
                  : Colors.white,
              shape: StadiumBorder(
                side: BorderSide(
                    color: _scope == s ? MkColors.brand : MkDetail.text2),
              ),
            ),
            child: Center(
              widthFactor: 1,
              child: Text(label,
                  style: mkFont(
                      fontSize: 14,
                      fontWeight:
                          _scope == s ? FontWeight.w700 : FontWeight.w400,
                      color: _scope == s ? MkColors.brand : MkColors.ink)),
            ),
          ),
        );
    return ListView(
      padding: const EdgeInsets.fromLTRB(13, 24, 13, 24),
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            scopeChip('All', _Scope.all),
            scopeChip('Products', _Scope.products),
            scopeChip('Services', _Scope.services),
            scopeChip('Creators', _Scope.creators),
          ],
        ),
        if (_recent.isNotEmpty) ...[
          const SizedBox(height: 32),
          Row(
            children: [
              Expanded(
                child: Text('Recent Searches',
                    style: mkFont(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: MkColors.ink)),
              ),
              GestureDetector(
                onTap: _clearRecent,
                child: Text('Clear All',
                    style: mkFont(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: MkColors.brand)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          for (final q in _recent) ...[
            GestureDetector(
              onTap: () => _runQuery(q),
              child: Container(
                height: 56,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: MkDetail.pageBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.clock,
                        size: 22, color: MkColors.ink),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(q,
                          style: mkFont(fontSize: 16, color: MkColors.ink)),
                    ),
                    GestureDetector(
                      onTap: () {
                        _controller.text = q;
                        _controller.selection =
                            TextSelection.collapsed(offset: q.length);
                        _focus.requestFocus();
                      },
                      child: const Icon(LucideIcons.arrowUpLeft,
                          size: 20, color: MkColors.ink),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ],
        if (trending.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Trending Now',
              style: mkFont(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: MkColors.ink)),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in trending)
                GestureDetector(
                  onTap: () => _runQuery(t),
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: const ShapeDecoration(
                      color: Colors.white,
                      shape: StadiumBorder(
                          side: BorderSide(color: MkDetail.grey2)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(LucideIcons.trendingUp,
                            size: 16, color: MkColors.ink),
                        const SizedBox(width: 8),
                        Text(t,
                            style: mkFont(fontSize: 12, color: MkColors.ink)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildResults() {
    return FutureBuilder<List<StoreMockCatalogItem>>(
      future: _results,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: StoreEmptyState(
              icon: LucideIcons.cloudOff,
              title: 'Search failed',
              body: '${snap.error}',
            ),
          );
        }
        final raw = snap.data ?? const <StoreMockCatalogItem>[];
        final categories = {
          for (final i in raw)
            if (i.category.trim().isNotEmpty) i.category.trim()
        }.toList()
          ..sort();
        final items = _applyFilters(raw);
        final products =
            items.where((i) => i.type == StoreMockItemType.product).toList();
        final services =
            items.where((i) => i.type == StoreMockItemType.service).toList();
        final q = _activeQuery.toLowerCase();
        final creators = mkCreatorsFromCatalog(products, services);
        // Also creators whose name matches, from the loaded catalog.
        for (final c in mkCreatorsFromCatalog(StoreMockState.instance.products,
            StoreMockState.instance.services)) {
          if (c.name.toLowerCase().contains(q) &&
              !creators.any((e) => e.id == c.id)) {
            creators.add(c);
          }
        }
        final count = switch (_scope) {
          _Scope.all => items.length,
          _Scope.products => products.length,
          _Scope.services => services.length,
          _Scope.creators => creators.length,
        };
        final categoryMode =
            (_routeCategory ?? '').isNotEmpty && _activeQuery.isEmpty;
        final routeSubs = categoryMode
            ? mkCategories
                .where((c) =>
                    c.label.toLowerCase() == _routeCategory!.toLowerCase())
                .expand((c) => c.subcategories)
                .toList()
            : const <MkSubCategory>[];
        String plural(int n, String w) => '$n $w${n == 1 ? '' : 's'}';
        final summary = [
          plural(products.length, 'Product'),
          plural(services.length, 'Service'),
          plural(creators.length, 'Creator'),
        ].join('  •  ');
        if (summary != _summary) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _summary = summary);
          });
        }
        final subcats = mkCategories
            .where((c) =>
                c.subcategories.isNotEmpty &&
                (q.contains(c.label.toLowerCase()) ||
                    (_filters.category ?? '').toLowerCase() ==
                        c.label.toLowerCase()))
            .expand((c) => c.subcategories)
            .toList();

        Widget sectionHead(String title, VoidCallback? onSeeAll) => Padding(
              padding: const EdgeInsets.fromLTRB(13, 24, 13, 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(title,
                        style: mkFont(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: MkColors.ink)),
                  ),
                  if (onSeeAll != null)
                    GestureDetector(
                      onTap: onSeeAll,
                      child: Text('See All',
                          style: mkFont(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: MkColors.brand)),
                    ),
                ],
              ),
            );
        Widget row(List<StoreMockCatalogItem> list) => SizedBox(
              height: 290,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(13, 0, 13, 10),
                clipBehavior: Clip.none,
                itemCount: list.length.clamp(0, 10),
                separatorBuilder: (_, __) => const SizedBox(width: 16),
                itemBuilder: (context, i) =>
                    SizedBox(width: 177, child: MkProductCard(item: list[i])),
              ),
            );

        final body = <Widget>[];
        if (categoryMode) {
          if (products.isNotEmpty) {
            body
              ..add(sectionHead('Products', null))
              ..add(MkCompactGrid(items: products));
          }
          if (services.isNotEmpty) {
            body
              ..add(sectionHead('Services', null))
              ..add(MkCompactGrid(items: services));
          }
        } else {
          switch (_scope) {
            case _Scope.all:
              if (products.isNotEmpty) {
                body
                  ..add(sectionHead('Products',
                      () => setState(() => _scope = _Scope.products)))
                  ..add(row(products));
              }
              if (services.isNotEmpty) {
                body
                  ..add(sectionHead('Services',
                      () => setState(() => _scope = _Scope.services)))
                  ..add(row(services));
              }
              if (creators.isNotEmpty) {
                body.add(sectionHead('Creators',
                    () => setState(() => _scope = _Scope.creators)));
                for (final c in creators.take(3)) {
                  body.add(Padding(
                    padding: const EdgeInsets.fromLTRB(13, 0, 13, 16),
                    child: MkCreatorCard(creator: c),
                  ));
                }
              }
            case _Scope.products:
            case _Scope.services:
              final list = _scope == _Scope.products ? products : services;
              body
                ..add(sectionHead(
                    _scope == _Scope.products ? 'Products' : 'Services', null))
                ..add(MkCompactGrid(items: list));
            case _Scope.creators:
              body.add(const SizedBox(height: 16));
              for (final c in creators) {
                body.add(Padding(
                  padding: const EdgeInsets.fromLTRB(13, 0, 13, 16),
                  child: MkCreatorCard(creator: c),
                ));
              }
          }
        }
        return ListView(
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).padding.bottom + 24),
          children: [
            if (categoryMode)
              _CategoryTabs(
                selected: _routeCategory!,
                onSelected: (c) {
                  _routeCategory = c;
                  _filters.category = null;
                  _search();
                },
              )
            else
              _ResultTabs(
                selected: _scope,
                onSelected: (s) => setState(() => _scope = s),
              ),
            if (categoryMode && routeSubs.isNotEmpty)
              _SubcategoryStrip(
                subcategories: routeSubs,
                showAll: true,
                onTap: (label) => _runQuery(label),
              ),
            if (_scope == _Scope.products && subcats.isNotEmpty)
              _SubcategoryStrip(
                subcategories: subcats,
                onTap: (label) => _runQuery(label),
              ),
            SizedBox(
              height: 72,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(13, 16, 13, 16),
                children: [
                  _FilterPill(
                    label: 'Filter',
                    icon: LucideIcons.slidersHorizontal,
                    highlighted: true,
                    badge: _filters.count,
                    onTap: () => _openFilters(categories),
                  ),
                  const SizedBox(width: 10),
                  _FilterPill(
                    label: _filters.price == null
                        ? 'Price'
                        : _priceBands.entries
                            .firstWhere((e) => e.value == _filters.price)
                            .key,
                    dropdown: true,
                    active: _filters.price != null,
                    onTap: () => _openFilters(categories, group: 1),
                  ),
                  const SizedBox(width: 10),
                  if (_filters.category != null)
                    _FilterPill(
                      label: _filters.category!,
                      active: true,
                      onClear: () => setState(() => _filters.category = null),
                      onTap: () => _openFilters(categories, group: 2),
                    )
                  else
                    _FilterPill(
                      label: 'Categories',
                      dropdown: true,
                      onTap: () => _openFilters(categories, group: 2),
                    ),
                  const SizedBox(width: 10),
                  // Each selected tag is its own removable chip.
                  if (_filters.tags.isEmpty) ...[
                    _FilterPill(
                      label: 'Tags',
                      dropdown: true,
                      onTap: () => _openFilters(categories, group: 5),
                    ),
                    const SizedBox(width: 10),
                  ] else
                    for (final t in _filters.tags.toList()) ...[
                      _FilterPill(
                        label: t,
                        active: true,
                        onClear: () {
                          setState(() =>
                              _filters.tags = {..._filters.tags}..remove(t));
                          _search();
                        },
                        onTap: () => _openFilters(categories, group: 5),
                      ),
                      const SizedBox(width: 10),
                    ],
                  _FilterPill(
                    label: _filters.minRating == null
                        ? 'Rating'
                        : '${_filters.minRating!.toStringAsFixed(0)}★ & up',
                    dropdown: true,
                    active: _filters.minRating != null,
                    onTap: () => _openFilters(categories, group: 3),
                  ),
                  // One tap resets tags and every other filter.
                  if (_filters.count > 0) ...[
                    const SizedBox(width: 10),
                    _FilterPill(
                      label: 'Clear',
                      onTap: () {
                        final hadTags = _filters.tags.isNotEmpty;
                        setState(() => _filters = _Filters());
                        if (hadTags) _search();
                      },
                    ),
                  ],
                ],
              ),
            ),
            if (count == 0)
              const Padding(
                padding: EdgeInsets.all(24),
                child: StoreEmptyState(
                  icon: LucideIcons.searchX,
                  title: 'No results',
                  body: 'Try another word or clear some filters.',
                ),
              )
            else
              ...body,
          ],
        );
      },
    );
  }
}

class _SearchHeader extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;
  const _SearchHeader({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final style = mkFont(fontSize: 14, color: MkColors.ink);
    return Container(
      padding: EdgeInsets.fromLTRB(
          16, MediaQuery.of(context).padding.top + 14, 16, 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE3E7EF))),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              // No ring; 24pt chevron (audit 2026-12-10).
              child: SvgPicture.asset(
                  'assets/store/marketplace/header/back.svg',
                  width: 24,
                  height: 24),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F5),
                borderRadius: BorderRadius.circular(8),
                boxShadow: const [
                  BoxShadow(color: Color(0x1A000000), blurRadius: 4),
                ],
              ),
              child: Row(
                children: [
                  SvgPicture.asset('assets/store/marketplace/header/search.svg',
                      width: 20, height: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      onChanged: onChanged,
                      onSubmitted: onSubmitted,
                      textInputAction: TextInputAction.search,
                      style: style,
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        hintText: 'Search products, services...',
                        hintStyle: style.copyWith(color: MkDetail.text2),
                      ),
                    ),
                  ),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: controller,
                    builder: (context, v, _) => v.text.isEmpty
                        ? const SizedBox.shrink()
                        : GestureDetector(
                            onTap: onClear,
                            child: const Icon(LucideIcons.x, size: 18),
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

/// Category tabs of the "category Results" frame (Beauty / Fashion / …).
class _CategoryTabs extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelected;
  const _CategoryTabs({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFD9D9D9))),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final c in mkCategories)
            GestureDetector(
              onTap: () => onSelected(c.label),
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      width: 4,
                      color: c.label.toLowerCase() == selected.toLowerCase()
                          ? MkColors.brand
                          : Colors.transparent,
                    ),
                  ),
                ),
                child: Text(c.label,
                    style: mkSegoe(14,
                        weight: c.label.toLowerCase() == selected.toLowerCase()
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: Colors.black)),
              ),
            ),
        ],
      ),
    );
  }
}

class _ResultsTitleHeader extends StatelessWidget {
  final String title;
  final String summary;
  final String? breadcrumb;
  final VoidCallback onSearch;
  const _ResultsTitleHeader({
    required this.title,
    required this.summary,
    required this.onSearch,
    this.breadcrumb,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
          16, MediaQuery.paddingOf(context).top + 14, 8, 10),
      color: Colors.white,
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Back',
            child: GestureDetector(
              onTap: () => Navigator.of(context).maybePop(),
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                // No ring; 24pt chevron (audit 2026-12-10).
                child: SvgPicture.asset(
                    'assets/store/marketplace/header/back.svg',
                    width: 24,
                    height: 24),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (breadcrumb != null)
                  Text(breadcrumb!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: mkSegoe(11, color: const Color(0xFF555964))),
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: mkSegoe(20, weight: FontWeight.w600)),
                if (summary.isNotEmpty)
                  Text(summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: mkSegoe(12, color: const Color(0xFF555964))),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Search',
            onPressed: onSearch,
            icon: SvgPicture.asset('assets/store/marketplace/header/search.svg',
                width: 24,
                height: 24,
                colorFilter:
                    const ColorFilter.mode(MkColors.ink, BlendMode.srcIn)),
          ),
        ],
      ),
    );
  }
}

class _ResultTabs extends StatelessWidget {
  final _Scope selected;
  final ValueChanged<_Scope> onSelected;
  const _ResultTabs({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    const labels = {
      _Scope.all: 'All',
      _Scope.products: 'PRODUCTS',
      _Scope.services: 'SERVICES',
      _Scope.creators: 'CREATORS',
    };
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFD9D5F2))),
      ),
      child: Row(
        children: [
          for (final s in _Scope.values)
            Expanded(
              child: GestureDetector(
                onTap: () => onSelected(s),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 56,
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(labels[s]!,
                          style: mkFont(
                              fontSize: 14,
                              fontWeight: s == selected
                                  ? FontWeight.w500
                                  : FontWeight.w400,
                              color: MkColors.ink)),
                      const SizedBox(height: 12),
                      Container(
                        height: 4,
                        width: 86,
                        decoration: BoxDecoration(
                          color: s == selected
                              ? MkColors.brand
                              : Colors.transparent,
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SubcategoryStrip extends StatelessWidget {
  final List<MkSubCategory> subcategories;
  final ValueChanged<String> onTap;

  /// Leading selected "All" tile (category browsing).
  final bool showAll;
  const _SubcategoryStrip(
      {required this.subcategories, required this.onTap, this.showAll = false});

  Widget _allTile() => SizedBox(
        width: 62,
        child: Column(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: MkColors.brand),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFE1DEFC), Colors.white],
                ),
              ),
              child: const Icon(LucideIcons.layoutGrid,
                  size: 24, color: MkColors.brand),
            ),
            const SizedBox(height: 6),
            Text('All',
                style: mkFont(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: MkColors.ink)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 124,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        itemCount: subcategories.length + (showAll ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(width: 30),
        itemBuilder: (context, index) {
          if (showAll && index == 0) return _allTile();
          final s = subcategories[index - (showAll ? 1 : 0)];
          return GestureDetector(
            onTap: () => onTap(s.label),
            child: SizedBox(
              width: 62,
              child: Column(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFE1DEFC), Colors.white],
                      ),
                      boxShadow: const [
                        BoxShadow(color: Color(0x1A000000), blurRadius: 6),
                      ],
                    ),
                    child: Image.asset(
                        'assets/store/marketplace/home/${s.image}.webp',
                        fit: BoxFit.contain),
                  ),
                  const SizedBox(height: 6),
                  Text(s.label,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      style: mkFont(fontSize: 12, color: MkColors.ink)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool highlighted;
  final bool dropdown;
  final bool active;
  final int badge;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  const _FilterPill({
    required this.label,
    required this.onTap,
    this.icon,
    this.highlighted = false,
    this.dropdown = false,
    this.active = false,
    this.badge = 0,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final pink = highlighted || active;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: ShapeDecoration(
          color: active ? MkColors.brand.withValues(alpha: 0.25) : Colors.white,
          shape: StadiumBorder(
            side: BorderSide(color: pink ? MkColors.brand : MkColors.ink),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20, color: MkColors.brand),
              const SizedBox(width: 8),
            ],
            Text(label,
                style: mkFont(
                    fontSize: icon != null ? 18 : 16,
                    fontWeight:
                        icon != null ? FontWeight.w500 : FontWeight.w400,
                    color: pink ? MkColors.brand : MkColors.ink)),
            if (badge > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: MkColors.brand,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text('$badge',
                    style: mkFont(fontSize: 12, color: Colors.white)),
              ),
            ],
            if (dropdown) ...[
              const SizedBox(width: 6),
              Icon(LucideIcons.chevronDown,
                  size: 20, color: pink ? MkColors.brand : MkColors.ink),
            ],
            if (onClear != null) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onClear,
                child:
                    const Icon(LucideIcons.x, size: 16, color: MkColors.brand),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Full-screen filters (Figma "Filters"): groups on the left, options on
/// the right, Reset All and Apply.
class _FiltersPage extends StatefulWidget {
  final _Filters initial;
  final List<String> categories;
  final int initialGroup;
  const _FiltersPage({
    required this.initial,
    required this.categories,
    required this.initialGroup,
  });

  @override
  State<_FiltersPage> createState() => _FiltersPageState();
}

class _FiltersPageState extends State<_FiltersPage> {
  late _Filters _f = widget.initial;
  late int _group = widget.initialGroup;
  String _optionQuery = '';

  static const _groups = [
    'Sort By',
    'Price',
    'Categories',
    'Ratings',
    'Availability',
    'Tags',
  ];

  int _groupCount(int g) => switch (g) {
        0 => _f.sort == _Sort.relevance ? 0 : 1,
        1 => _f.price == null ? 0 : 1,
        2 => _f.category == null ? 0 : 1,
        3 => _f.minRating == null ? 0 : 1,
        4 => _f.inStockOnly ? 1 : 0,
        _ => _f.tags.length,
      };

  static const _tagsGroup = 5;

  void _toggleTag(String name) => setState(() {
        if (!_f.tags.remove(name)) _f.tags.add(name);
      });

  /// Spec: "Product Tags" and "Service Tags" as two separate groups (the
  /// same name can exist in both), empty groups hidden, toggle pills.
  /// Selection is by tag *name*, which is what listings carry.
  Widget _tagGroups() {
    final q = _optionQuery.toLowerCase();
    List<String> names(String type) => [
          for (final t in MkTags.instance.of(type))
            if (q.isEmpty || t.name.toLowerCase().contains(q)) t.name,
        ];
    final product = names('product');
    final service = names('service');
    final known = {...product, ...service}.map((n) => n.toLowerCase());
    // Pre-selected names no longer in either list (e.g. from an old banner
    // link) stay visible so they can be deselected.
    final other = [
      for (final n in _f.tags)
        if (!known.contains(n.toLowerCase()) &&
            (q.isEmpty || n.toLowerCase().contains(q)))
          n,
    ];
    final groups = [
      ('Product Tags', product),
      ('Service Tags', service),
      ('Selected', other),
    ].where((g) => g.$2.isNotEmpty).toList();
    if (groups.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text('No tags yet.',
            style: mkFont(fontSize: 14, color: MkDetail.grey)),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final g in groups) ...[
            Text(g.$1,
                style: mkFont(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: MkColors.ink)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final n in g.$2)
                  MkTagTogglePill(
                    label: n,
                    selected: _f.tags.contains(n),
                    onTap: () => _toggleTag(n),
                  ),
              ],
            ),
            const SizedBox(height: 20),
          ],
        ],
      ),
    );
  }

  List<(String, bool, VoidCallback)> _options() {
    switch (_group) {
      case 0:
        const labels = {
          _Sort.relevance: 'Relevance',
          _Sort.priceLow: 'Price: Low to High',
          _Sort.priceHigh: 'Price: High to Low',
          _Sort.newest: 'Newest first',
          _Sort.rating: 'Top rated',
        };
        return [
          for (final e in labels.entries)
            (e.value, _f.sort == e.key, () => setState(() => _f.sort = e.key)),
        ];
      case 1:
        return [
          for (final e in _priceBands.entries)
            (
              e.key,
              _f.price == e.value,
              () => setState(
                  () => _f.price = _f.price == e.value ? null : e.value)
            ),
        ];
      case 2:
        return [
          for (final c in widget.categories)
            (
              c,
              _f.category == c,
              () => setState(() => _f.category = _f.category == c ? null : c)
            ),
        ];
      case 3:
        return [
          for (final r in const [4.0, 3.0, 2.0])
            (
              '${r.toStringAsFixed(0)}★ & above',
              _f.minRating == r,
              () => setState(() => _f.minRating = _f.minRating == r ? null : r)
            ),
        ];
      case 4:
        return [
          (
            'In stock only',
            _f.inStockOnly,
            () => setState(() => _f.inStockOnly = !_f.inStockOnly)
          ),
        ];
      default:
        return const []; // tags render as grouped pills (_tagGroups)
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = _options()
        .where((o) =>
            _optionQuery.isEmpty ||
            o.$1.toLowerCase().contains(_optionQuery.toLowerCase()))
        .toList();
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(
                16, MediaQuery.of(context).padding.top + 18, 16, 14),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: MkDetail.line)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text('Filters',
                      style: mkSegoe(20, weight: FontWeight.w600)),
                ),
                GestureDetector(
                  onTap: () => setState(() => _f = _Filters()),
                  child: Text('Reset All',
                      style: mkFont(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: MkColors.brand)),
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 153,
                  color: MkDetail.pageBg,
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      for (var g = 0; g < _groups.length; g++)
                        GestureDetector(
                          onTap: () => setState(() {
                            _group = g;
                            _optionQuery = '';
                          }),
                          child: Container(
                            height: 55,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            margin: g == _group
                                ? const EdgeInsets.fromLTRB(8, 4, 0, 4)
                                : EdgeInsets.zero,
                            decoration: BoxDecoration(
                              color: g == _group ? Colors.white : null,
                              borderRadius: g == _group
                                  ? const BorderRadius.horizontal(
                                      left: Radius.circular(8))
                                  : null,
                              border: g == _group
                                  ? const Border(
                                      left: BorderSide(color: MkColors.brand),
                                      top: BorderSide(color: MkColors.brand),
                                      bottom: BorderSide(color: MkColors.brand))
                                  : null,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(_groups[g],
                                      style: mkFont(
                                          fontSize: 12, color: MkColors.ink)),
                                ),
                                if (_groupCount(g) > 0)
                                  Text('${_groupCount(g)}',
                                      style: mkFont(
                                          fontSize: 12, color: MkColors.ink)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                    children: [
                      if (_group == _tagsGroup)
                        _tagGroups()
                      else if (options.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text('Nothing to choose here yet.',
                              style:
                                  mkFont(fontSize: 14, color: MkDetail.grey)),
                        ),
                      for (final o in options)
                        InkWell(
                          onTap: o.$3,
                          child: Container(
                            height: 57,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: const BoxDecoration(
                              border: Border(
                                  bottom: BorderSide(color: MkDetail.line)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(o.$1,
                                      style: mkFont(
                                          fontSize: 14,
                                          color: o.$2
                                              ? MkColors.brand
                                              : MkColors.ink)),
                                ),
                                if (o.$2)
                                  const Icon(LucideIcons.check,
                                      size: 18, color: MkColors.brand),
                              ],
                            ),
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
                  child: MkPrimaryButton(
                    label: 'Close',
                    outlined: true,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MkPrimaryButton(
                    label: 'Apply',
                    onTap: () => Navigator.of(context).pop(_f),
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
