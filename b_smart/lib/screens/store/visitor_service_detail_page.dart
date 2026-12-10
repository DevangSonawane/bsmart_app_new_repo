import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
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
import 'shared/store_money.dart';
import 'shared/store_shared_widgets.dart';
import 'store_models.dart';
import 'visitor_service_booking_flow_page.dart';
import 'shared/marketplace_font.dart';

class VisitorServiceDetailPage extends StatefulWidget {
  final String? ownerUserId;
  final StoreMockCatalogItem item;

  const VisitorServiceDetailPage({
    super.key,
    required this.ownerUserId,
    required this.item,
  });

  String get imageUrl => item.imageUrl;
  String get category => item.category;
  String get title => item.title;
  String get description => item.description;
  String get duration => item.duration;
  String get price => item.priceLabel;
  String get rating => item.rating;
  String get reviews => item.reviews;
  IconData get methodIcon => item.icon;

  @override
  State<VisitorServiceDetailPage> createState() =>
      _VisitorServiceDetailPageState();
}

class _VisitorServiceDetailPageState extends State<VisitorServiceDetailPage> {
  StoreMockCatalogItem? _freshItem;

  @override
  void initState() {
    super.initState();
    MkTags.instance.loadAll().then((_) {
      if (mounted) setState(() {});
    });
    _refreshDetail();
  }

  /// Refetches the service by id so detail is never stale.
  /// Seed/offline items keep the passed-in data on any failure.
  Future<void> _refreshDetail() async {
    final id = widget.item.id.trim();
    if (!RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(id)) return;
    try {
      final data = await Phase2StoreApi().getService(id);
      if (!mounted || data.isEmpty) return;
      setState(() => _freshItem = StoreMockState.serviceFromApi(data));
    } catch (_) {
      // Keep the listed data; browse/search already show server content.
    }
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
            .split(RegExp(r'[\n\u2022\-]+'))
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
        if (out.isNotEmpty) return out;
      }
    }
    return const [];
  }

  List<String> _highlights(StoreMockCatalogItem item) =>
      _rawStringList(item.raw, const [
        'key_highlights',
        'keyHighlights',
        'highlights',
        'key_features',
        'features',
        'keyFeatures',
        'includes',
        'included',
        'whats_included',
      ]);

  List<String> _galleryImages(StoreMockCatalogItem item) {
    final out = <String>[];
    void add(String? url) {
      final trimmed = (url ?? '').trim();
      if (trimmed.isEmpty || trimmed == 'null') return;
      final resolved = UrlHelper.absoluteUrl(trimmed);
      if (resolved.isNotEmpty && !out.contains(resolved)) out.add(resolved);
    }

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
      final value = item.raw[key];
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
            'downloadUrl',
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
    add(item.imageUrl);
    return out;
  }

  String _cancellationPolicy(StoreMockCatalogItem item) =>
      _rawText(item.raw, const [
        'cancellation_policy',
        'cancellationPolicy',
        'cancellation',
        'return_policy',
        'returnPolicy',
      ]) ??
      'Free cancellation up to 24 hours before the appointment.';

  double? _ratingValue(StoreMockCatalogItem item) =>
      double.tryParse(item.rating.trim());

  int _reviewsCount(StoreMockCatalogItem item) {
    final digits = item.reviews.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digits) ?? 0;
  }

  // ── Redesign state (Figma "Service details") ──
  final Map<String, int> _picked = {};
  final _subSearch = TextEditingController();
  String _subQuery = '';
  bool _showAllSubs = false;
  int _detailTab = 0;
  bool _openingChat = false;
  final _galleryController = PageController();
  int _galleryIndex = 0;

  @override
  void dispose() {
    _subSearch.dispose();
    _galleryController.dispose();
    super.dispose();
  }

  StoreMockCatalogItem get _current => _freshItem ?? widget.item;

  String get _ownerId {
    final explicit = widget.ownerUserId?.trim() ?? '';
    return explicit.isNotEmpty ? explicit : mkOwnerIdOf(_current.raw);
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

  List<_MkSub> _subs(StoreMockCatalogItem item) {
    final raw = item.raw['subservices'];
    if (raw is! List) return const [];
    final out = <_MkSub>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      final m = entry.map((k, v) => MapEntry(k.toString(), v));
      final name = m['name']?.toString().trim() ?? '';
      if (name.isEmpty) continue;
      final image = m['image'];
      out.add(_MkSub(
        name: name,
        price: double.tryParse('${m['price'] ?? ''}') ?? 0,
        hours: (m['hours'] ?? m['duration'])?.toString().trim() ?? '',
        description: (m['description'] ?? m['details'] ?? '').toString().trim(),
        imageUrl: image is Map
            ? (image['fileUrl'] ?? image['file_url'] ?? '').toString()
            : (image is String ? image : ''),
        allowMultiple: m['allow_multiple'] == true,
        optionCount: m['options'] is List ? (m['options'] as List).length : 0,
      ));
    }
    return out;
  }

  static String _hoursLabel(String hours) {
    final h = double.tryParse(hours);
    if (h == null) return hours;
    final whole = h.floor();
    final mins = ((h - whole) * 60).round();
    if (whole == 0) return '$mins mins';
    return mins == 0 ? '$whole hrs' : '$whole hrs $mins mins';
  }

  void _setPicked(String name, int qty) =>
      setState(() => qty <= 0 ? _picked.remove(name) : _picked[name] = qty);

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
        const SnackBar(
            content: Text("Couldn't start a chat with the provider.")),
      );
    } finally {
      if (mounted) setState(() => _openingChat = false);
    }
  }

  void _setAvailability(StoreMockCatalogItem item) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => VisitorServiceBookingFlowPage(
        ownerUserId: widget.ownerUserId,
        item: item,
        initialSubservices: Map.of(_picked),
      ),
    ));
  }

  List<String> _serviceMethods(StoreMockCatalogItem item) =>
      _rawStringList(item.raw, const [
        'service_method',
        'service_methods',
        'serviceMethod',
        'service_mode',
        'serviceMode',
        'delivery_mode',
        'location_type',
      ]);

  @override
  Widget build(BuildContext context) {
    final item = _current;
    final subs = _subs(item);
    final creator = _creator;
    final rating = _ratingValue(item) ?? 0;
    final reviewsCount = _reviewsCount(item);
    final highlights = _highlights(item);
    final methods = _serviceMethods(item);
    final images = _galleryImages(item);
    final startPrice = subs.where((s) => s.price > 0).fold<double?>(
            null, (m, s) => m == null || s.price < m ? s.price : m) ??
        item.price;
    final perHour = subs.isEmpty &&
        item.duration.toLowerCase().contains(RegExp(r'hour|hr'));

    final shownSubs = subs
        .where((s) =>
            _subQuery.isEmpty ||
            s.name.toLowerCase().contains(_subQuery) ||
            s.description.toLowerCase().contains(_subQuery))
        .toList();
    final visibleSubs = _showAllSubs ? shownSubs : shownSubs.take(3).toList();

    // Bottom bar totals: chosen sub-services, or the base service.
    final subPrice = {for (final s in subs) s.name: s.price};
    final selectedCount =
        subs.isEmpty ? 1 : _picked.values.fold<int>(0, (a, b) => a + b);
    final total = subs.isEmpty
        ? item.price
        : _picked.entries
            .fold<double>(0, (a, e) => a + (subPrice[e.key] ?? 0) * e.value);
    final canBook = subs.isEmpty || _picked.isNotEmpty;

    final serviceRows = <String, String>{
      if (item.duration.trim().isNotEmpty) 'Duration': item.duration.trim(),
      if (item.category.trim().isNotEmpty) 'Category': item.category.trim(),
      if ((item.raw['service_area'] ?? item.raw['location'] ?? '')
          .toString()
          .trim()
          .isNotEmpty)
        'Service area':
            (item.raw['service_area'] ?? item.raw['location']).toString(),
    };

    Widget pad(Widget child) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16), child: child);
    const gap = SizedBox(height: 16);

    return Scaffold(
      backgroundColor: MkDetail.pageBg,
      bottomNavigationBar: _MkServiceBottomBar(
        selectedCount: selectedCount,
        total: formatStoreMoney(total),
        onSetAvailability: canBook ? () => _setAvailability(item) : null,
      ),
      body: ListView(
        padding:
            EdgeInsets.only(top: MediaQuery.paddingOf(context).top, bottom: 16),
        children: [
          MkDetailGallery(
            images: images,
            placeholderIcon: LucideIcons.briefcaseBusiness,
            controller: _galleryController,
            index: _galleryIndex,
            onPageChanged: (i) => setState(() => _galleryIndex = i),
            onBack: () => Navigator.of(context).maybePop(),
            onShare: () => Share.share(
                '${item.title} · from ${formatStoreMoney(startPrice)}'),
          ),
          gap,
          // Figma 1007:7905 — title card.
          pad(MkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (item.category.trim().isNotEmpty) ...[
                  Text(item.category.trim().toUpperCase(),
                      style: mkSegoe(14,
                          weight: FontWeight.w600,
                          color: const Color(0xFFF7250F))),
                  const SizedBox(height: 10),
                ],
                Text(item.title,
                    style: mkSegoe(20, weight: FontWeight.w600, height: 1.4)),
                if (mkTagsOf(item.raw).isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final t in mkTagsOf(item.raw))
                        MkTagBadge(t, fontSize: 12),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: () => setState(() => _detailTab = 1),
                  child: Row(
                    children: [
                      MkStars(rating: rating, size: 18),
                      const SizedBox(width: 10),
                      Text(rating.toStringAsFixed(1),
                          style: mkSegoe(14,
                              color: const Color(0xFF272B36),
                              decoration: TextDecoration.underline,
                              decorationStyle: TextDecorationStyle.dotted)),
                      const SizedBox(width: 2),
                      Text('($reviewsCount Reviews)',
                          style: mkSegoe(14,
                              color: const Color(0xFF747883),
                              decoration: TextDecoration.underline,
                              decorationStyle: TextDecorationStyle.dotted)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(subs.isEmpty ? 'Price' : 'Start from',
                        style: mkSegoe(16)),
                    Text(formatStoreMoney(startPrice),
                        style: mkSegoe(24, weight: FontWeight.w600)),
                    if (perHour)
                      Container(
                        height: 24,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4.7),
                          border: Border.all(
                              color: const Color(0xFF00BD32), width: 0.5),
                        ),
                        child: Text('per hour',
                            style: mkSegoe(14,
                                weight: FontWeight.w600,
                                color: const Color(0xFF00BD32),
                                height: 1)),
                      ),
                  ],
                ),
                if (item.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(item.description.trim(),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: mkSegoe(16,
                          color: const Color(0xFF272B36), height: 1.45)),
                ],
              ],
            ),
          )),
          // Figma 1007:7988 — What's Included | Service Method.
          if (highlights.isNotEmpty || methods.isNotEmpty) ...[
            gap,
            pad(MkCard(
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (highlights.isNotEmpty)
                      Expanded(
                          child: _MkCheckColumn(
                              title: 'What’s Included', items: highlights)),
                    if (highlights.isNotEmpty && methods.isNotEmpty)
                      Container(
                        width: 1,
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        color: const Color(0xFFD9D9D9),
                      ),
                    if (methods.isNotEmpty)
                      Expanded(
                          child: _MkCheckColumn(
                              title: 'Service Method', items: methods)),
                  ],
                ),
              ),
            )),
          ],
          if (creator != null) ...[
            gap,
            // 4pt inset + 12pt inner radius: concentric with the 16pt card
            // (audit 2026-12-10, "align to parent container").
            pad(MkCard(
              padding: const EdgeInsets.all(4),
              child: _MkProviderCard(
                creator: creator,
                chatBusy: _openingChat,
                onTap: () => mkOpenCreatorStore(context, creator),
                onChat: _openChat,
              ),
            )),
          ],
          if (subs.isNotEmpty) ...[
            gap,
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text.rich(TextSpan(children: [
                    TextSpan(
                        text: 'Our Sub-Services',
                        style: mkSegoe(20, weight: FontWeight.w600)),
                    TextSpan(
                        text: ' (${subs.length})',
                        style: mkSegoe(16, color: const Color(0xFF555964))),
                  ])),
                  const SizedBox(height: 16),
                  Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        SvgPicture.asset(
                            'assets/store/marketplace/header/search.svg',
                            width: 20,
                            height: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _subSearch,
                            onChanged: (v) => setState(
                                () => _subQuery = v.trim().toLowerCase()),
                            style: mkSegoe(14, color: MkColors.ink),
                            decoration: InputDecoration(
                              isDense: true,
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              hintText: 'Search by services',
                              hintStyle:
                                  mkSegoe(14, color: const Color(0xFF555964)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (visibleSubs.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text('No services match "$_subQuery".',
                          textAlign: TextAlign.center,
                          style: mkSegoe(14, color: MkDetail.grey)),
                    ),
                  for (final s in visibleSubs) ...[
                    _MkSubCard(
                      sub: s,
                      hoursLabel: _hoursLabel(s.hours),
                      quantity: _picked[s.name] ?? 0,
                      onChanged: (q) => _setPicked(s.name, q),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (shownSubs.length > 3)
                    SizedBox(
                      height: 46,
                      child: OutlinedButton(
                        onPressed: () =>
                            setState(() => _showAllSubs = !_showAllSubs),
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          side: const BorderSide(color: MkColors.brand),
                          foregroundColor: MkColors.brand,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                                _showAllSubs
                                    ? 'Show Fewer'
                                    : 'View All Sub-Services',
                                style: mkSegoe(16,
                                    weight: FontWeight.w600,
                                    color: MkColors.brand)),
                            const SizedBox(width: 6),
                            RotatedBox(
                              quarterTurns: _showAllSubs ? 3 : 1,
                              child: SvgPicture.asset(
                                  'assets/store/marketplace/detail/chevron_down_pink.svg',
                                  width: 20,
                                  height: 20),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          gap,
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
                      reviewsCount: reviewsCount,
                      breakdown: mkRatingBreakdown(item.raw),
                      reviews: MkReview.fromRaw(item.raw),
                    ),
                  2 => MkFaqSection(faqs: mkFaqsFromRaw(item.raw)),
                  _ => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (item.description.trim().isNotEmpty) ...[
                          MkReadMoreText(text: item.description.trim()),
                          const SizedBox(height: 16),
                        ],
                        MkAccordion(entries: [
                          if (serviceRows.isNotEmpty)
                            MkAccordionEntry('Service Details',
                                rows: serviceRows),
                          MkAccordionEntry('Cancellation Policy',
                              body: _cancellationPolicy(item)),
                        ]),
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

class _MkCheckColumn extends StatelessWidget {
  final String title;
  final List<String> items;
  const _MkCheckColumn({required this.title, required this.items});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: mkSegoe(16, weight: FontWeight.w600)),
          const SizedBox(height: 16),
          for (final (i, label) in items.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  width: 18,
                  height: 18,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: MkColors.brand.withValues(alpha: 0.25),
                    shape: BoxShape.circle,
                  ),
                  child: SvgPicture.asset(
                      'assets/store/marketplace/detail/check.svg'),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(label,
                      style: mkSegoe(12,
                          color: const Color(0xFF272B36), height: 20 / 12)),
                ),
              ],
            ),
          ],
        ],
      );
}

class _MkSub {
  final String name;
  final double price;
  final String hours;
  final String description;
  final String imageUrl;
  final bool allowMultiple;
  final int optionCount;
  const _MkSub({
    required this.name,
    required this.price,
    required this.hours,
    required this.description,
    required this.imageUrl,
    required this.allowMultiple,
    required this.optionCount,
  });
}

class _MkSubCard extends StatelessWidget {
  final _MkSub sub;
  final String hoursLabel;
  final int quantity;
  final ValueChanged<int> onChanged;
  const _MkSubCard({
    required this.sub,
    required this.hoursLabel,
    required this.quantity,
    required this.onChanged,
  });

  void _details(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(sub.name, style: mkSegoe(20, weight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text(
                  [
                    formatStoreMoney(sub.price),
                    if (hoursLabel.isNotEmpty) hoursLabel,
                  ].join('  •  '),
                  style: mkSegoe(16,
                      weight: FontWeight.w600, color: MkColors.brand)),
              if (sub.description.isNotEmpty) ...[
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Text(sub.description,
                        style: mkSegoe(14,
                            color: const Color(0xFF272B36), height: 1.45)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = quantity > 0;
    // Figma 1007:8143 — brand outline when picked, neutral otherwise.
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: selected ? MkColors.brand : const Color(0xFFE6E6E6)),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 10)],
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(sub.name,
                        style:
                            mkSegoe(14, weight: FontWeight.w600, height: 1.4)),
                    if (sub.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(sub.description,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: mkSegoe(14,
                              color: const Color(0xFF272B36), height: 1.45)),
                      GestureDetector(
                        onTap: () => _details(context),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('Read All',
                                style: mkFont(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: MkColors.brand)),
                            const SizedBox(width: 4),
                            const RotatedBox(
                              quarterTurns: 1,
                              child: _MkSvg(
                                  'assets/store/marketplace/detail/chevron_down_pink.svg',
                                  20),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const Spacer(),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(formatStoreMoney(sub.price),
                            style: mkSegoe(20,
                                weight: FontWeight.w600,
                                color: MkColors.brand)),
                        if (hoursLabel.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 5,
                            height: 5,
                            decoration: const BoxDecoration(
                                color: Colors.black, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(hoursLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: mkSegoe(14,
                                    color: const Color(0xFF272B36))),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            SizedBox(
              width: 106,
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      height: 96,
                      width: 106,
                      child: StoreItemImage(
                        imageUrl: sub.imageUrl,
                        icon: LucideIcons.briefcaseBusiness,
                        fit: BoxFit.cover,
                        debugLabel: 'mk-subservice',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (!selected)
                    SizedBox(
                      height: 40,
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => onChanged(1),
                        style: FilledButton.styleFrom(
                          backgroundColor: MkColors.brand,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                          padding: EdgeInsets.zero,
                        ),
                        child: Text('Add',
                            style: mkSegoe(16,
                                weight: FontWeight.w600, color: Colors.white)),
                      ),
                    )
                  else
                    Container(
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: MkColors.brand),
                        boxShadow: const [
                          BoxShadow(color: Color(0x96FA3F5E), blurRadius: 4),
                        ],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              tooltip: 'Remove one',
                              onPressed: () => onChanged(quantity - 1),
                              icon: const _MkSvg(
                                  'assets/store/marketplace/detail/minus.svg',
                                  24),
                            ),
                          ),
                          Text('$quantity', style: mkSegoe(16)),
                          Expanded(
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              tooltip: 'Add one',
                              onPressed: sub.allowMultiple
                                  ? () => onChanged(quantity + 1)
                                  : null,
                              icon: Opacity(
                                opacity: sub.allowMultiple ? 1 : 0.3,
                                child: const _MkSvg(
                                    'assets/store/marketplace/detail/plus.svg',
                                    24),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (sub.optionCount > 0) ...[
                    const SizedBox(height: 4),
                    Text('${sub.optionCount} options',
                        style: mkSegoe(12, color: MkDetail.grey2)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MkSvg extends StatelessWidget {
  final String asset;
  final double size;
  const _MkSvg(this.asset, this.size);

  @override
  Widget build(BuildContext context) =>
      SvgPicture.asset(asset, width: size, height: size);
}

class _MkProviderCard extends StatelessWidget {
  final MkCreator creator;
  final bool chatBusy;
  final VoidCallback onTap;
  final VoidCallback onChat;
  const _MkProviderCard({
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
                  Row(children: [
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
                  ]),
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

class _MkServiceBottomBar extends StatelessWidget {
  final int selectedCount;
  final String total;
  final VoidCallback? onSetAvailability;
  const _MkServiceBottomBar({
    required this.selectedCount,
    required this.total,
    required this.onSetAvailability,
  });

  @override
  Widget build(BuildContext context) {
    // Figma 992:28459 — 68pt white bar, Segoe 16/20, 48pt pink pill.
    return Container(
      padding: EdgeInsets.fromLTRB(
          16, 8, 16, MediaQuery.paddingOf(context).bottom + 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 5)],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    selectedCount == 0
                        ? 'No services selected'
                        : '$selectedCount Service${selectedCount == 1 ? '' : 's'} Selected',
                    maxLines: 1,
                    style: mkSegoe(16, color: const Color(0xFF555964)),
                  ),
                ),
                const SizedBox(height: 4),
                Text(total, style: mkSegoe(20, weight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: onSetAvailability,
              style: FilledButton.styleFrom(
                backgroundColor: MkColors.brand,
                disabledBackgroundColor: const Color(0xFFE0E0E0),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 24),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Set Availability',
                      style: mkFont(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: Colors.white)),
                  const SizedBox(width: 8),
                  SvgPicture.asset(
                      'assets/store/marketplace/detail/arrow_right_white.svg',
                      width: 20,
                      height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
