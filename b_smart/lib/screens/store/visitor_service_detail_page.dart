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
import 'store_models.dart';
import 'visitor_service_booking_flow_page.dart';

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
  bool _sortByPrice = false;
  bool _showAllSubs = false;
  int _detailTab = 0;
  bool _openingChat = false;

  @override
  void dispose() {
    _subSearch.dispose();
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

  @override
  Widget build(BuildContext context) {
    final item = _current;
    final subs = _subs(item);
    final creator = _creator;
    final rating = _ratingValue(item) ?? 0;
    final reviewsCount = _reviewsCount(item);
    final highlights = _highlights(item);
    final isNew = () {
      final created = DateTime.tryParse(
          '${item.raw['created_at'] ?? item.raw['createdAt'] ?? ''}');
      return created != null && DateTime.now().difference(created).inDays <= 30;
    }();
    final startPrice = subs.where((s) => s.price > 0).fold<double?>(
            null, (m, s) => m == null || s.price < m ? s.price : m) ??
        item.price;

    var shownSubs = subs
        .where((s) =>
            _subQuery.isEmpty ||
            s.name.toLowerCase().contains(_subQuery) ||
            s.description.toLowerCase().contains(_subQuery))
        .toList();
    if (_sortByPrice) shownSubs.sort((a, b) => a.price.compareTo(b.price));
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

    return Scaffold(
      backgroundColor: MkDetail.pageBg,
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                Container(
                  color: Colors.white,
                  padding:
                      EdgeInsets.only(top: MediaQuery.of(context).padding.top),
                  child: _MkServiceGallery(
                    images: _galleryImages(item),
                    onBack: () => Navigator.of(context).maybePop(),
                    onShare: () => Share.share(
                        '${item.title} · from ${formatStoreMoney(startPrice)}'),
                  ),
                ),
                MkWhiteSection(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title,
                          style: GoogleFonts.sourceSans3(
                              fontSize: 20, color: MkColors.ink, height: 1.4)),
                      if (creator != null) ...[
                        const SizedBox(height: 10),
                        GestureDetector(
                          onTap: () => mkOpenCreatorStore(context, creator),
                          child: Text.rich(
                            TextSpan(children: [
                              const TextSpan(text: 'Provided by '),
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
                          const MkPillTag(
                            label: 'Available',
                            background: Color(0xFFB5FAC8),
                            foreground: Color(0xFF034214),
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
                            Text('($reviewsCount Reviews)',
                                style: GoogleFonts.roboto(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: MkDetail.grey2)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text.rich(
                        TextSpan(children: [
                          TextSpan(
                              text: 'Start at ',
                              style: GoogleFonts.sourceSans3(
                                  fontSize: 18, color: MkColors.ink)),
                          TextSpan(
                              text: formatStoreMoney(startPrice),
                              style: GoogleFonts.sourceSans3(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: MkColors.ink)),
                        ]),
                      ),
                      if (highlights.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 44,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: highlights.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 10),
                            itemBuilder: (context, i) =>
                                _MkAssuranceChip(label: highlights[i]),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (subs.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  MkWhiteSection(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text.rich(TextSpan(children: [
                          TextSpan(
                              text: 'Our Services',
                              style: GoogleFonts.sourceSans3(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                  color: MkColors.ink)),
                          TextSpan(
                              text: ' (${subs.length})',
                              style: GoogleFonts.sourceSans3(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                  color: MkDetail.text2)),
                        ])),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                height: 52,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                decoration: BoxDecoration(
                                  color: MkDetail.pageBg,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(LucideIcons.search,
                                        size: 20, color: MkDetail.text2),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: TextField(
                                        controller: _subSearch,
                                        onChanged: (v) => setState(() =>
                                            _subQuery = v.trim().toLowerCase()),
                                        style: GoogleFonts.roboto(
                                            fontSize: 14, color: MkColors.ink),
                                        decoration: InputDecoration(
                                          isDense: true,
                                          filled: false,
                                          border: InputBorder.none,
                                          enabledBorder: InputBorder.none,
                                          focusedBorder: InputBorder.none,
                                          contentPadding: EdgeInsets.zero,
                                          hintText: 'Search by services',
                                          hintStyle: GoogleFonts.roboto(
                                              fontSize: 14,
                                              color: MkDetail.grey),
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
                                  setState(() => _sortByPrice = !_sortByPrice),
                              child: Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: _sortByPrice
                                      ? MkColors.brand.withValues(alpha: 0.12)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: _sortByPrice
                                          ? MkColors.brand
                                          : MkDetail.line),
                                ),
                                child: Icon(LucideIcons.listFilter,
                                    size: 22,
                                    color: _sortByPrice
                                        ? MkColors.brand
                                        : MkColors.ink),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (visibleSubs.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Text('No services match "$_subQuery".',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.roboto(
                                    fontSize: 14, color: MkDetail.grey)),
                          ),
                        for (final s in visibleSubs) ...[
                          _MkSubCard(
                            sub: s,
                            rating: rating,
                            reviewsCount: reviewsCount,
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
                                shape: const StadiumBorder(),
                                side: const BorderSide(color: MkColors.brand),
                                foregroundColor: MkColors.ink,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _showAllSubs
                                        ? 'Show fewer'
                                        : 'View All ${shownSubs.length} Sub-Services',
                                    style: GoogleFonts.manrope(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(
                                      _showAllSubs
                                          ? LucideIcons.chevronUp
                                          : LucideIcons.chevronRight,
                                      size: 18),
                                ],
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
                              if (creator != null) ...[
                                const SizedBox(height: 16),
                                _MkProviderCard(
                                  creator: creator,
                                  chatBusy: _openingChat,
                                  onTap: () =>
                                      mkOpenCreatorStore(context, creator),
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
          ),
          _MkServiceBottomBar(
            selectedCount: selectedCount,
            total: formatStoreMoney(total),
            onSetAvailability: canBook ? () => _setAvailability(item) : null,
          ),
        ],
      ),
    );
  }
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

class _MkServiceGallery extends StatefulWidget {
  final List<String> images;
  final VoidCallback onBack;
  final VoidCallback onShare;
  const _MkServiceGallery({
    required this.images,
    required this.onBack,
    required this.onShare,
  });

  @override
  State<_MkServiceGallery> createState() => _MkServiceGalleryState();
}

class _MkServiceGalleryState extends State<_MkServiceGallery> {
  int _index = 0;

  Widget _circle(IconData icon, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration:
              const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          child: Icon(icon, size: 20, color: MkColors.ink),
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
                        icon: LucideIcons.briefcaseBusiness,
                        fit: BoxFit.cover)
                    : PageView.builder(
                        itemCount: images.length,
                        onPageChanged: (i) => setState(() => _index = i),
                        itemBuilder: (context, i) => StoreItemImage(
                          imageUrl: images[i],
                          icon: LucideIcons.briefcaseBusiness,
                          fit: BoxFit.cover,
                          debugLabel: 'mk-service-gallery',
                        ),
                      ),
              ),
              Positioned(
                  left: 16,
                  top: 16,
                  child: _circle(LucideIcons.chevronLeft, widget.onBack)),
              Positioned(
                  right: 16,
                  top: 16,
                  child: _circle(LucideIcons.share, widget.onShare)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: LayoutBuilder(builder: (context, c) {
            final w = (c.maxWidth / count).clamp(24.0, 64.0);
            final left =
                count <= 1 ? 0.0 : (c.maxWidth - w) * (_index / (count - 1));
            return Container(
              height: 5,
              decoration: BoxDecoration(
                color: MkDetail.pageBg,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Stack(children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 200),
                  left: left,
                  top: 0,
                  bottom: 0,
                  width: w,
                  child: Container(
                    decoration: BoxDecoration(
                      color: MkDetail.line,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
              ]),
            );
          }),
        ),
      ],
    );
  }
}

class _MkAssuranceChip extends StatelessWidget {
  final String label;
  const _MkAssuranceChip({required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(8, 0, 12, 0),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: MkDetail.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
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
            Text(label,
                style: GoogleFonts.roboto(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: MkDetail.text2)),
          ],
        ),
      );
}

class _MkSubCard extends StatelessWidget {
  final _MkSub sub;
  final double rating;
  final int reviewsCount;
  final String hoursLabel;
  final int quantity;
  final ValueChanged<int> onChanged;
  const _MkSubCard({
    required this.sub,
    required this.rating,
    required this.reviewsCount,
    required this.hoursLabel,
    required this.quantity,
    required this.onChanged,
  });

  void _details(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(sub.name,
                style: GoogleFonts.sourceSans3(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: MkColors.ink)),
            const SizedBox(height: 8),
            Text(
                [
                  formatStoreMoney(sub.price),
                  if (hoursLabel.isNotEmpty) hoursLabel,
                ].join('  •  '),
                style: GoogleFonts.roboto(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: MkColors.ink)),
            if (sub.description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(sub.description,
                  style: GoogleFonts.roboto(
                      fontSize: 14, color: MkDetail.text2, height: 1.45)),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = quantity > 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: selected ? MkColors.brand : MkDetail.line),
        boxShadow: const [
          BoxShadow(
              color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 4)),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(sub.name,
                    style: GoogleFonts.roboto(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: MkColors.ink)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.star_rounded,
                        size: 16, color: MkDetail.star),
                    const SizedBox(width: 4),
                    Text(rating.toStringAsFixed(1),
                        style: GoogleFonts.roboto(
                            fontSize: 12, color: MkDetail.text2)),
                    const SizedBox(width: 2),
                    Text('($reviewsCount Reviews)',
                        style: GoogleFonts.roboto(
                            fontSize: 12,
                            color: MkDetail.grey,
                            decoration: TextDecoration.underline)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                    [
                      formatStoreMoney(sub.price),
                      if (hoursLabel.isNotEmpty) hoursLabel,
                    ].join('  •  '),
                    style: GoogleFonts.roboto(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: MkColors.ink)),
                if (sub.description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(sub.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.roboto(
                          fontSize: 12, color: MkDetail.text2, height: 1.45)),
                ],
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: () => _details(context),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('View Details',
                          style: GoogleFonts.roboto(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: MkColors.brand)),
                      const SizedBox(width: 6),
                      const Icon(LucideIcons.chevronRight,
                          size: 18, color: MkColors.brand),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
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
                          style: GoogleFonts.manrope(
                              fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                  )
                else
                  Container(
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: MkColors.brand),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            onPressed: () => onChanged(quantity - 1),
                            icon: const Icon(LucideIcons.minus,
                                size: 18, color: MkDetail.text2),
                          ),
                        ),
                        Text('$quantity',
                            style: GoogleFonts.roboto(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: MkColors.ink)),
                        Expanded(
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            onPressed: sub.allowMultiple
                                ? () => onChanged(quantity + 1)
                                : null,
                            icon: Icon(LucideIcons.plus,
                                size: 18,
                                color: sub.allowMultiple
                                    ? MkDetail.text2
                                    : MkDetail.line),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (sub.optionCount > 0) ...[
                  const SizedBox(height: 4),
                  Text('${sub.optionCount} options',
                      style: GoogleFonts.roboto(
                          fontSize: 12, color: MkDetail.grey2)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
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
                  Row(children: [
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
                  ]),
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
    return Container(
      padding: EdgeInsets.fromLTRB(
          16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
              color: Color(0x1A000000), blurRadius: 10, offset: Offset(0, -2)),
        ],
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
                    style: GoogleFonts.roboto(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: MkDetail.grey),
                  ),
                ),
                const SizedBox(height: 4),
                Text(total,
                    style: GoogleFonts.roboto(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        color: MkColors.ink)),
              ],
            ),
          ),
          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: onSetAvailability,
              style: FilledButton.styleFrom(
                backgroundColor: MkColors.brand,
                disabledBackgroundColor: const Color(0xFFE0E0E0),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 18),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Set Availability',
                      style: GoogleFonts.roboto(
                          fontSize: 16, fontWeight: FontWeight.w500)),
                  const SizedBox(width: 6),
                  const Icon(LucideIcons.chevronRight, size: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
