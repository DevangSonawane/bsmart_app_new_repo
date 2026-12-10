// Sections of the PRODUCTS and SERVICES tabs (Figma "Products" / "Services"
// frames) plus the compact listing grid shared by the non-ALL tabs.
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../models/reel_model.dart';
import '../../../services/reels_service.dart';
import '../store_models.dart';
import 'marketplace_figma_home.dart';
import 'marketplace_people_section.dart';
import 'store_shared_widgets.dart';
import 'marketplace_font.dart';

const _asset = 'assets/store/marketplace/home';

// ─────────────────────────── Category panels ───────────────────────────

class MkCategoryPanel {
  /// Section heading and the decorative word in the panel.
  final String title;

  /// Second line under the word: "Products" or "Services".
  final String kind;
  final Color titleColor;
  final List<Color> gradient;
  final String art;

  /// Art box relative to the panel's bottom-left corner (Figma values).
  final double artLeft;
  final double artWidth;
  final double artHeight;
  final List<String> keywords;

  const MkCategoryPanel({
    required this.title,
    required this.kind,
    required this.titleColor,
    required this.gradient,
    required this.art,
    required this.artLeft,
    required this.artWidth,
    required this.artHeight,
    required this.keywords,
  });

  bool matches(StoreMockCatalogItem item) {
    final c = item.category.toLowerCase();
    return keywords.any(c.contains);
  }
}

// The Figma file swaps two headings (the "Beauty" row shows the Fashion
// panel and vice versa); headings here follow the panel artwork.
const mkProductPanels = <MkCategoryPanel>[
  MkCategoryPanel(
    title: 'Fashion',
    kind: 'Products',
    titleColor: Color(0xFFD917A4),
    gradient: [Color(0xFFE8AFD7), Color(0xFFFAE4F4)],
    art: 'panel_p_fashion',
    artLeft: 0,
    artWidth: 166,
    artHeight: 225,
    keywords: ['fashion', 'cloth', 'apparel', 'wear', 'footwear', 'accessor'],
  ),
  MkCategoryPanel(
    title: 'Beauty',
    kind: 'Products',
    titleColor: Color(0xFF6B20EB),
    gradient: [Color(0xFFCEB6F7), Color(0xFFEBE3F9)],
    art: 'panel_p_beauty',
    artLeft: 0,
    artWidth: 161,
    artHeight: 218,
    keywords: ['beauty', 'makeup', 'skin', 'cosmetic', 'hair', 'care'],
  ),
  MkCategoryPanel(
    title: 'Electronic',
    kind: 'Products',
    titleColor: Color(0xFF1063CC),
    gradient: [Color(0xFFAFCDF5), Color(0xFFD4E4F9)],
    art: 'panel_p_electronic',
    artLeft: 0,
    artWidth: 161,
    artHeight: 219,
    keywords: ['tech', 'electronic', 'gadget', 'mobile', 'laptop', 'computer'],
  ),
  MkCategoryPanel(
    title: 'Home',
    kind: 'Products',
    titleColor: Color(0xFFECB811),
    gradient: [Color(0xFFF5F5A7), Color(0xFFF9F3D4)],
    art: 'panel_p_home',
    // Smaller than Figma (189×233) so "Products" under the title stays
    // readable above her head (audit 2026-12-10).
    artLeft: 0,
    artWidth: 160,
    artHeight: 196,
    keywords: ['home', 'kitchen', 'decor', 'furniture', 'grocery'],
  ),
];

const mkServicePanels = <MkCategoryPanel>[
  MkCategoryPanel(
    title: 'Home',
    kind: 'Services',
    titleColor: Color(0xFFD91717),
    gradient: [Color(0xFFA0D7E4), Color(0xFFE4F8FA)],
    art: 'panel_s_home',
    artLeft: 0,
    artWidth: 200,
    artHeight: 227,
    keywords: ['home', 'clean', 'repair', 'plumb', 'electric', 'service'],
  ),
  MkCategoryPanel(
    title: 'Education',
    kind: 'Services',
    titleColor: Color(0xFF089F6D),
    gradient: [Color(0xFFAFEDD7), Color(0xFFE1F5EE)],
    art: 'panel_s_education',
    artLeft: -17,
    artWidth: 205,
    artHeight: 210,
    keywords: ['education', 'class', 'coach', 'tutor', 'course'],
  ),
  MkCategoryPanel(
    title: 'Events',
    kind: 'Services',
    titleColor: Color(0xFFD91731),
    gradient: [Color(0xFFE8AFB0), Color(0xFFFAE4E4)],
    art: 'panel_s_events',
    artLeft: 0,
    artWidth: 168,
    artHeight: 190,
    keywords: ['event', 'party', 'celebrat', 'wedding', 'photo'],
  ),
];

TextStyle _heading() => mkFont(
      fontSize: 20,
      fontWeight: FontWeight.w600,
      color: MkColors.ink,
      height: 1.25,
    );

Widget _seeAll(VoidCallback onTap) => GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(
          'See All',
          style: mkFont(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: const Color(0xFFFA3F5E),
          ),
        ),
      ),
    );

/// Heading + gradient panel with promo art; compact cards scroll over it.
class MkCategoryPanelRow extends StatelessWidget {
  final MkCategoryPanel panel;
  final List<StoreMockCatalogItem> items;
  final VoidCallback onSeeAll;

  const MkCategoryPanelRow({
    super.key,
    required this.panel,
    required this.items,
    required this.onSeeAll,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(panel.title, style: _heading())),
              _seeAll(onSeeAll),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            // Figma Products 849:23862: 280pt card + 16pt above and below.
            height: 312,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: panel.gradient,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            // The art and the offer copy are the first item of the
            // horizontal list, so they scroll away together with the cards
            // instead of the cards sliding over the person.
            child: LayoutBuilder(builder: (context, c) {
              // Card width and lead scale with the panel (370pt in Figma)
              // so the first card stays fully visible on narrow phones.
              final k = (c.maxWidth / 370).clamp(0.85, 1.2);
              final lead = 161 * k - 16;
              return ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(right: 16),
                itemCount: items.length + 1,
                separatorBuilder: (_, __) => const SizedBox(width: 16),
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return SizedBox(
                      width: lead,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            left: panel.artLeft,
                            bottom: 0,
                            width: panel.artWidth,
                            height: panel.artHeight,
                            // Fit by height: portrait photos (Beauty,
                            // Fashion) show whole instead of losing the
                            // head; wider art still crops at the sides.
                            child: Image.asset('$_asset/${panel.art}.webp',
                                fit: BoxFit.fitHeight,
                                alignment: Alignment.bottomCenter),
                          ),
                          Positioned(
                            left: 16,
                            top: 16,
                            width: 129,
                            child: _PanelOffer(panel: panel),
                          ),
                        ],
                      ),
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: SizedBox(
                      width: 177 * k,
                      child: MkProductCard(item: items[i - 1]),
                    ),
                  );
                },
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _PanelOffer extends StatelessWidget {
  final MkCategoryPanel panel;
  const _PanelOffer({required this.panel});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            'Up to 40% OFF on',
            style: mkFont(fontSize: 12, color: const Color(0xFF272B36)),
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            panel.title,
            style: GoogleFonts.oleoScript(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: panel.titleColor,
              height: 1.15,
            ),
          ),
        ),
        Text(
          panel.kind,
          style: mkFont(fontSize: 14, color: MkColors.ink),
        ),
      ],
    );
  }
}

/// Panel rows for whichever of [panels] have matching listings (rows with
/// nothing to show are left out).
List<Widget> mkPanelRows(
  BuildContext context,
  List<MkCategoryPanel> panels,
  List<StoreMockCatalogItem> items,
) {
  final out = <Widget>[];
  for (final panel in panels) {
    final matching = items.where(panel.matches).take(12).toList();
    if (matching.isEmpty) continue;
    out
      ..add(MkCategoryPanelRow(
        panel: panel,
        items: matching,
        onSeeAll: () => openStoreSearch(context, query: panel.title),
      ))
      ..add(const SizedBox(height: 32));
  }
  return out;
}

// ─────────────────────────── Most viewed product stories ───────────────────────────

class _StoriesCache {
  static Future<List<Reel>>? _future;
  static Future<List<Reel>> load() => _future ??= () async {
        try {
          final reels = await ReelsService().fetchReels(limit: 30);
          final withThumb = reels
              .where((r) => (r.thumbnailUrl ?? '').trim().isNotEmpty)
              .toList();
          // Reels that tag products first, then the most viewed.
          withThumb.sort((a, b) {
            final ta = (a.productTags?.isNotEmpty ?? false) ? 1 : 0;
            final tb = (b.productTags?.isNotEmpty ?? false) ? 1 : 0;
            if (ta != tb) return tb.compareTo(ta);
            return b.views.compareTo(a.views);
          });
          return withThumb.take(10).toList();
        } catch (_) {
          _future = null;
          return const <Reel>[];
        }
      }();
}

class MkProductStories extends StatelessWidget {
  const MkProductStories({super.key});

  void _open(BuildContext context, Reel reel) =>
      Navigator.of(context).pushNamed('/reels',
          arguments: <String, dynamic>{'initialReelId': reel.id});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Reel>>(
      future: _StoriesCache.load(),
      builder: (context, snap) {
        final reels = snap.data ?? const <Reel>[];
        if (reels.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('Most viewed product stories',
                          style: _heading()),
                    ),
                    _seeAll(() => _open(context, reels.first)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 185,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  clipBehavior: Clip.none,
                  itemCount: reels.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 16),
                  itemBuilder: (context, i) => _StoryTile(
                    reel: reels[i],
                    onTap: () => _open(context, reels[i]),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StoryTile extends StatelessWidget {
  final Reel reel;
  final VoidCallback onTap;
  const _StoryTile({required this.reel, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 104,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
                color: Color(0x1A000000), blurRadius: 10, offset: Offset(0, 5)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            fit: StackFit.expand,
            children: [
              StoreItemImage(
                imageUrl: reel.thumbnailUrl ?? '',
                icon: LucideIcons.play,
                fit: BoxFit.cover,
                debugLabel: 'mk-story',
              ),
              Center(
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.25),
                    shape: BoxShape.circle,
                    border:
                        Border.all(color: Colors.white.withValues(alpha: 0.5)),
                  ),
                  child: const Icon(Icons.play_arrow_rounded,
                      size: 18, color: Colors.white),
                ),
              ),
              Positioned(
                right: 8,
                bottom: 8,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(37),
                  ),
                  child: Text(
                    '${mkCompactCount(reel.views)} Views',
                    style: mkFont(
                      fontSize: 8,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────── Compact grid ───────────────────────────

/// Plain two-column grid of compact cards (PRODUCTS, SERVICES, PEOPLE).
class MkCompactGrid extends StatelessWidget {
  final List<StoreMockCatalogItem> items;
  final String? ownerUserId;

  /// Side inset; 0 when the parent already pads the content.
  final double horizontalPadding;
  const MkCompactGrid(
      {super.key,
      required this.items,
      this.ownerUserId,
      this.horizontalPadding = 16});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      if (i > 0) rows.add(const SizedBox(height: 16));
      rows.add(Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: MkProductCard(item: items[i], ownerUserId: ownerUserId),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: i + 1 < items.length
                ? MkProductCard(item: items[i + 1], ownerUserId: ownerUserId)
                : const SizedBox.shrink(),
          ),
        ],
      ));
    }
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: Column(children: rows),
    );
  }
}
