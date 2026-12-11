// Marketplace home ("iPhone 18 Pro - 5" frame in the Bsmart Figma file).
//
// Every section below maps 1:1 to a block of that frame. Measurements are the
// Figma values on a 402pt-wide canvas with a 16pt gutter.
import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../services/wallet_service.dart';
import '../store_models.dart';
import '../store_wishlist.dart';
import '../visitor_product_detail_page.dart';
import '../visitor_service_detail_page.dart';
import 'marketplace_detail_cards.dart' show mkCreatorOfItem;
import 'marketplace_people_section.dart' show mkOpenCreatorStore;
import '../../../widgets/safe_network_image.dart';
import 'marketplace_promotions.dart'
    show MkHeroSlide, MkPromoBanner, MkTags, mkTagsOf;
import 'marketplace_variants.dart' show MkSwatchDot, mkColorSwatch;
import 'store_money.dart';
import 'store_shared_widgets.dart';
import 'marketplace_font.dart';

const _asset = 'assets/store/marketplace/home';

/// Design tokens pulled from the Figma file.
abstract final class MkColors {
  static const brand = Color(0xFFFA3E5E);
  static const heroPink = Color(0xFFFCB2BF);
  static const ink = Color(0xFF000000);
  static const body = Color(0xFF242424);
  static const muted = Color(0xFF414141);
  static const subtle = Color(0xFF555555);
  static const divider = Color(0xFFCBCBCB);
  static const shadow = Color(0x33000000);
}

// Figma Mobile shadows (audit 2026-12-10 asked to match them everywhere).
/// y 2, blur 5, 20% black: Trendy switch + tiles, lifestyle cards.
List<BoxShadow> get _cardShadow => const [
      BoxShadow(color: MkColors.shadow, blurRadius: 5, offset: Offset(0, 2)),
    ];

/// y 4, blur 5, 20% black: Deals & Offers banner and tiles, promo tiles.
List<BoxShadow> get _raisedShadow => const [
      BoxShadow(color: MkColors.shadow, blurRadius: 5, offset: Offset(0, 4)),
    ];

TextStyle _sectionTitle() => GoogleFonts.sourceSans3(
      fontSize: 20,
      fontWeight: FontWeight.w600,
      color: MkColors.ink,
      height: 1.25,
    );

void openStoreSearch(BuildContext context, {String? query, String? category}) {
  Navigator.of(context).pushNamed(
    '/store/search',
    arguments: <String, String>{
      if (query != null) 'q': query,
      if (category != null) 'category': category,
    },
  );
}

// ─────────────────────────── Greeting header ───────────────────────────

class MkGreetingHeader extends StatelessWidget {
  final String? userName;
  final String? location;
  final bool topStatusPadding;
  final VoidCallback? onLocationTap;
  final VoidCallback? onBellTap;

  const MkGreetingHeader({
    super.key,
    required this.userName,
    required this.location,
    this.topStatusPadding = true,
    this.onLocationTap,
    this.onBellTap,
  });

  @override
  Widget build(BuildContext context) {
    final firstName = (userName ?? '').trim().split(RegExp(r'\s+')).first;
    final top = topStatusPadding ? MediaQuery.of(context).padding.top : 0.0;
    // Figma: Segoe UI Semibold / Bold 20 (Noto Sans stands in).
    final greeting = mkFont(
      fontSize: 20,
      fontWeight: FontWeight.w600,
      color: Colors.black,
      height: 1.25,
    );
    return Container(
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(16, top + 16, 16, 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    text: firstName.isEmpty ? 'Hello!' : 'Hello ',
                    children: [
                      if (firstName.isNotEmpty)
                        TextSpan(
                          text: '$firstName!',
                          style: greeting.copyWith(
                              color: MkColors.brand,
                              fontWeight: FontWeight.w700),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: greeting,
                ),
                const SizedBox(height: 4),
                GestureDetector(
                  onTap: onLocationTap,
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: Center(
                          child: SvgPicture.asset(
                              '$_mkHeaderIcons/location.svg',
                              width: 11.34,
                              height: 13.78),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 170),
                          child: Text(
                            (location ?? '').trim().isEmpty
                                ? 'Add delivery address'
                                : location!.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.roboto(
                              fontSize: 14,
                              color: MkColors.subtle,
                            ),
                          ),
                        ),
                      ),
                      SvgPicture.asset('$_mkHeaderIcons/caret.svg',
                          width: 20, height: 20),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const _BCoinsPill(),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onBellTap,
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: MkColors.brand.withValues(alpha: 0.10),
                shape: BoxShape.circle,
                border: Border.all(color: MkColors.brand, width: 1.5),
              ),
              child: SvgPicture.asset('$_mkHeaderIcons/bell.svg',
                  width: 24, height: 24),
            ),
          ),
        ],
      ),
    );
  }
}

const String _mkHeaderIcons = 'assets/store/marketplace/header';

/// Figma header coin balance (node 1126:39999): grey pill with a raised pink
/// coin badge. Shows the member's real bCoin balance and opens the wallet.
class _BCoinsPill extends StatefulWidget {
  const _BCoinsPill();

  @override
  State<_BCoinsPill> createState() => _BCoinsPillState();
}

class _BCoinsPillState extends State<_BCoinsPill> {
  late final Future<int> _balance = WalletService().getCoinBalance();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'bCoins balance',
      child: GestureDetector(
        onTap: () => Navigator.of(context).pushNamed('/wallet'),
        child: Container(
          constraints: const BoxConstraints(minWidth: 88),
          padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F5),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0xFFC5CAD7)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: MkColors.brand,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                        color: Color(0x59000000),
                        blurRadius: 4,
                        offset: Offset(0, 2)),
                  ],
                ),
                child: SvgPicture.asset('$_mkHeaderIcons/coin.svg',
                    width: 20, height: 20),
              ),
              const SizedBox(width: 4),
              FutureBuilder<int>(
                future: _balance,
                builder: (context, snap) => Text(
                  snap.hasData ? '${snap.data}' : '–',
                  style: mkFont(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    height: 1.55,
                    color: const Color(0xFF272B36),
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

// ─────────────────────────── Folder tabs ───────────────────────────

enum MkHomeTab { all, products, services, people }

/// Per-tab colour of the hero and the active folder tab (Figma frames 5, 7).
/// Pink is used until the PRODUCTS / SERVICES frames are built.
class MkTabTheme {
  final Color hero;
  final Color tabStroke;
  const MkTabTheme(this.hero, this.tabStroke);

  static const pink = MkTabTheme(MkColors.heroPink, MkColors.brand);
  static const blue = MkTabTheme(Color(0xFFB3C8FD), Color(0xFF5075FE));
  static const purple = MkTabTheme(Color(0xFFDCCBFB), Color(0xFF8C53F4));

  static const yellow = MkTabTheme(Color(0xFFFAF2C6), Color(0xFFE5DD02));
  static const green = MkTabTheme(Color(0xFFC7FBCF), Color(0xFF28E502));

  static MkTabTheme of(MkHomeTab tab) => switch (tab) {
        MkHomeTab.all => pink,
        MkHomeTab.products => yellow,
        MkHomeTab.services => green,
        MkHomeTab.people => purple,
      };
}

class MkFolderTabs extends StatelessWidget {
  final MkHomeTab selected;
  final ValueChanged<MkHomeTab> onSelected;

  const MkFolderTabs({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  static const _labels = {
    MkHomeTab.all: 'ALL',
    MkHomeTab.products: 'PRODUCTS',
    MkHomeTab.services: 'SERVICES',
    MkHomeTab.people: 'PEOPLE',
  };

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth / MkHomeTab.values.length;
        final index = MkHomeTab.values.indexOf(selected);
        return Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: Colors.white)),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              left: index * w,
              top: 0,
              bottom: 0,
              width: w,
              child: CustomPaint(
                painter: _FolderTabPainter(theme: MkTabTheme.of(selected)),
              ),
            ),
            Row(
              children: [
                for (final tab in MkHomeTab.values)
                  Expanded(
                    child: InkWell(
                      onTap: () => onSelected(tab),
                      child: Center(
                        child: Text(
                          _labels[tab]!,
                          style: GoogleFonts.roboto(
                            fontSize: 12,
                            fontWeight: tab == selected
                                ? FontWeight.w500
                                : FontWeight.w400,
                            color:
                                tab == selected ? MkColors.ink : MkColors.muted,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      }),
    );
  }
}

/// Rounded-top tab whose bottom corners flare outwards into the hero below.
class _FolderTabPainter extends CustomPainter {
  final MkTabTheme theme;
  const _FolderTabPainter({required this.theme});

  @override
  void paint(Canvas canvas, Size size) {
    const flare = 7.0;
    const r = 10.0;
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(0, h)
      ..quadraticBezierTo(flare, h, flare, h - flare)
      ..lineTo(flare, r)
      ..quadraticBezierTo(flare, 0, flare + r, 0)
      ..lineTo(w - flare - r, 0)
      ..quadraticBezierTo(w - flare, 0, w - flare, r)
      ..lineTo(w - flare, h - flare)
      ..quadraticBezierTo(w - flare, h, w, h)
      ..close();
    canvas.drawPath(path, Paint()..color = theme.hero);
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [theme.tabStroke, theme.tabStroke.withValues(alpha: 0)],
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, border);
  }

  @override
  bool shouldRepaint(covariant _FolderTabPainter old) => old.theme != theme;
}

// ─────────────────────────── Hero ───────────────────────────

class MkSearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  /// When set, the field is a button that opens the Search screen.
  final VoidCallback? onTap;

  const MkSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Figma "Search Bar" (node 1030:7959): 40pt, radius 12, Segoe UI 14.
    final style = mkFont(fontSize: 14, color: const Color(0xFF555964));
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 10)],
      ),
      child: Row(
        children: [
          SvgPicture.asset('$_mkHeaderIcons/search.svg', width: 20, height: 20),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              readOnly: onTap != null,
              onTap: onTap,
              textInputAction: TextInputAction.search,
              style: style,
              // Override the app-wide input theme (filled + outlined).
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                hintText: 'Search by products, services & categories...',
                hintStyle: style,
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox.shrink()
                : GestureDetector(
                    onTap: () {
                      controller.clear();
                      onChanged('');
                    },
                    child: const Icon(LucideIcons.x,
                        size: 18, color: Color(0xFF373737)),
                  ),
          ),
        ],
      ),
    );
  }
}

class MkPillButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const MkPillButton({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFA3F5E),
      shape: const StadiumBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: SizedBox(
            height: 34,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: mkFont(
                    fontSize: 16,
                    color: Colors.white,
                    height: 1.1,
                  ),
                ),
                const SizedBox(width: 8),
                SvgPicture.asset('$_mkHeaderIcons/arrow_right.svg',
                    width: 20, height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MkHero extends StatelessWidget {
  final Widget search;
  final bool showBanner;
  final VoidCallback onExplore;
  final MkTabTheme theme;

  /// Frame 7 (PEOPLE) drops the illustration and runs the copy full width.
  final bool textOnly;

  /// Replaces the default banner under the search bar (PRODUCTS, SERVICES
  /// and PEOPLE frames each have their own).
  final Widget? banner;

  const MkHero({
    super.key,
    required this.search,
    required this.onExplore,
    this.showBanner = true,
    this.theme = MkTabTheme.pink,
    this.textOnly = false,
    this.banner,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      color: theme.hero,
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: search,
          ),
          if (!showBanner) const SizedBox(height: 16),
          if (showBanner && banner != null) banner!,
          if (showBanner && banner == null && textOnly)
            Padding(
              padding: const EdgeInsets.fromLTRB(34, 22, 32, 52),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Discover products & services from creators',
                    style: GoogleFonts.sourceSans3(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: MkColors.ink,
                      height: 1.28,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Explore unique finds, exciting services & creator favourites.',
                    style: GoogleFonts.roboto(
                      fontSize: 14,
                      color: const Color(0xFF252525),
                      height: 1.57,
                    ),
                  ),
                  const SizedBox(height: 8),
                  MkPillButton(label: 'Explore', onTap: onExplore),
                ],
              ),
            ),
          if (showBanner && banner == null && !textOnly)
            MkIllustratedBanner(
              title: 'Discover products &\nservices from creators',
              body:
                  'Explore unique finds, exciting\nservices & creator favourites.',
              image: '$_asset/hero_creator.webp',
              imageWidth: 179,
              imageHeight: 185,
              imageRight: 22,
              textTop: 33,
              textWidth: 215,
              onExplore: onExplore,
            ),
        ],
      ),
    );
  }
}

/// Copy + Explore button on the left, artwork bottom-right: the banner under
/// the search bar on ALL, PRODUCTS and SERVICES (Figma "Frame 2147242747",
/// 213pt below a 40pt search bar). Art scales with the screen width so the
/// copy never runs into it on phones narrower than the 402pt design.
class MkIllustratedBanner extends StatelessWidget {
  static const double height = 213;

  final String title;
  final String body;
  final String image;
  final double imageWidth;
  final double imageHeight;
  final double imageRight;
  final double imageBottom;

  /// Copy is pinned from the top when set, otherwise from [textBottom].
  final double? textTop;
  final double textBottom;
  final double textWidth;
  final VoidCallback onExplore;

  const MkIllustratedBanner({
    super.key,
    required this.title,
    required this.body,
    required this.image,
    required this.imageWidth,
    required this.imageHeight,
    required this.imageRight,
    required this.onExplore,
    this.imageBottom = 0,
    this.textTop,
    this.textBottom = 29,
    this.textWidth = 190,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final k = (c.maxWidth / 402).clamp(0.8, 1.2);
      return SizedBox(
        height: height,
        child: Stack(
          children: [
            Positioned(
              right: imageRight * k,
              bottom: imageBottom,
              width: imageWidth * k,
              height: imageHeight * k,
              child: Image.asset(image, fit: BoxFit.contain),
            ),
            Positioned(
              left: 16,
              top: textTop,
              bottom: textTop == null ? textBottom : null,
              width: textWidth * k,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MkFigmaLines(text: title, style: mkHeroTitleStyle()),
                  const SizedBox(height: 8),
                  MkFigmaLines(text: body, style: mkHeroBodyStyle()),
                  const SizedBox(height: 8),
                  MkPillButton(label: 'Explore', onTap: onExplore),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

/// Hero copy styles (Figma: Segoe UI 20/600 at 26.6 line height, 14/400 at
/// 20.3).
TextStyle mkHeroTitleStyle() => mkFont(
      fontSize: 20,
      fontWeight: FontWeight.w600,
      color: Colors.black,
      height: 1.33,
    );

TextStyle mkHeroBodyStyle() => mkFont(
      fontSize: 14,
      color: const Color(0xFF272B36),
      height: 1.45,
    );

/// Renders [text] with the line breaks given by `\n` (copied from the Figma
/// frame) instead of re-wrapping it. The stand-in font is wider than Segoe
/// UI, so free wrapping adds lines and pushes the copy into the artwork; a
/// line that does not fit is scaled down slightly instead.
class MkFigmaLines extends StatelessWidget {
  final String text;
  final TextStyle style;
  const MkFigmaLines({super.key, required this.text, required this.style});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final line in text.split('\n'))
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(line, maxLines: 1, softWrap: false, style: style),
          ),
      ],
    );
  }
}

// ─────────────────────────── Explore by category ───────────────────────────

class MkCategory {
  final String label;
  final String icon;
  final Color color;
  final List<MkSubCategory> subcategories;
  const MkCategory(this.label, this.icon, this.color,
      [this.subcategories = const []]);
}

class MkSubCategory {
  final String label;
  final String image;
  const MkSubCategory(this.label, this.image);
}

const mkCategories = <MkCategory>[
  MkCategory('Fashion', 'cat_fashion', Color(0xFFFFD6DC), [
    MkSubCategory("Women's wear", 'sub_womens_wear'),
    MkSubCategory("Men's wear", 'sub_mens_wear'),
    MkSubCategory('Kids Fashion', 'sub_kids_fashion'),
    MkSubCategory('Footwear', 'sub_footwear'),
    MkSubCategory('Bag & Wallets', 'sub_bags_wallets'),
    MkSubCategory('Jewellery & Watches', 'sub_jewellery_watches'),
    MkSubCategory('Activewear', 'sub_activewear'),
    MkSubCategory('Innerwear & Sleepwear', 'sub_innerwear'),
  ]),
  MkCategory('Tech', 'cat_tech', Color(0xFF99E6EF)),
  MkCategory('Beauty', 'cat_beauty', Color(0xFFFADDC8)),
  MkCategory('Home Services', 'cat_home_services', Color(0xFF99E6EF)),
  MkCategory('Education', 'cat_education', Color(0xFFC8FACB)),
  MkCategory('Events', 'cat_events', Color(0xFFFACAB8)),
];

class MkExploreByCategory extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final ValueChanged<MkSubCategory> onSubCategoryTap;

  /// Figma: when a category has more than seven sub-categories the eighth
  /// tile becomes "Show All ⌄" and opens the whole category.
  final ValueChanged<MkCategory>? onShowAll;

  const MkExploreByCategory({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.onSubCategoryTap,
    this.onShowAll,
  });

  @override
  Widget build(BuildContext context) {
    final subs = mkCategories[selectedIndex].subcategories;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: MkColors.divider)),
          ),
          padding: const EdgeInsets.only(top: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 17),
                child: Text('Explore by category', style: _sectionTitle()),
              ),
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 17),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < mkCategories.length; i++) ...[
                      if (i > 0) const SizedBox(width: 16),
                      _CategoryChip(
                        category: mkCategories[i],
                        selected: i == selectedIndex,
                        onTap: () => onSelected(i),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (subs.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 0),
            child: LayoutBuilder(builder: (context, c) {
              const cols = 4;
              const tileW = 80.0;
              final gap = (c.maxWidth - tileW * cols) / (cols - 1);
              return Wrap(
                spacing: gap,
                runSpacing: 16,
                children: [
                  for (var i = 0; i < subs.length && i < 8; i++)
                    if (i == 7 && onShowAll != null)
                      _SubCategoryTile(
                        sub: subs[i],
                        showAll: true,
                        onTap: () => onShowAll!(mkCategories[selectedIndex]),
                      )
                    else
                      _SubCategoryTile(
                        sub: subs[i],
                        onTap: () => onSubCategoryTap(subs[i]),
                      ),
                ],
              );
            }),
          ),
      ],
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final MkCategory category;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      // Sized to the chip so the underline can stretch to match it inside the
      // horizontal scroller (which gives unbounded width).
      child: IntrinsicWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 47,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomLeft,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 37,
                    padding: const EdgeInsets.fromLTRB(46, 0, 10, 0),
                    alignment: Alignment.center,
                    // Audit 2026-12-10: light red selected chip (was the
                    // dark red gradient), dark label like the others.
                    decoration: BoxDecoration(
                      color:
                          selected ? const Color(0xFFFFD6DC) : category.color,
                      borderRadius: BorderRadius.circular(8),
                      border:
                          selected ? Border.all(color: MkColors.brand) : null,
                    ),
                    child: Text(
                      category.label,
                      maxLines: 1,
                      softWrap: false,
                      style: GoogleFonts.roboto(
                        fontSize: 12,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w400,
                        color: MkColors.ink,
                      ),
                    ),
                  ),
                  Positioned(
                    left: -2,
                    bottom: 0,
                    width: 48,
                    height: 48,
                    child: Image.asset('$_asset/${category.icon}.webp',
                        fit: BoxFit.contain),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 4,
              decoration: BoxDecoration(
                color: selected ? MkColors.brand : Colors.transparent,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(4)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubCategoryTile extends StatelessWidget {
  final MkSubCategory sub;
  final VoidCallback onTap;
  final bool showAll;
  const _SubCategoryTile(
      {required this.sub, required this.onTap, this.showAll = false});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 80,
        child: Column(
          children: [
            Container(
              height: 99,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00FFFFFF), Color(0xFFFA3F5E)],
                ),
              ),
              padding: const EdgeInsets.all(1),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(7),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.white, Color(0xFFFBC3D5)],
                  ),
                ),
                child: Image.asset('$_asset/${sub.image}.webp',
                    fit: BoxFit.contain),
              ),
            ),
            const SizedBox(height: 4),
            if (showAll)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Show All',
                    style:
                        mkFont(fontSize: 12, color: Colors.black, height: 1.45),
                  ),
                  const SizedBox(width: 4),
                  RotatedBox(
                    quarterTurns: 1,
                    child: SvgPicture.asset('$_mkHeaderIcons/chevron_down.svg',
                        width: 20, height: 20),
                  ),
                ],
              )
            else
              Text(
                sub.label,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: GoogleFonts.roboto(
                  fontSize: 12,
                  color: MkColors.ink,
                  height: 1.4,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────── Deals & Offers ───────────────────────────

class MkDealsAndOffers extends StatelessWidget {
  final VoidCallback onCreatorOffer;
  final VoidCallback onBeauty;
  final VoidCallback onElectronics;
  final VoidCallback onBCoins;

  /// Admin promo banners (`GET /api/marketplace-banners`). When present
  /// they replace the built-in cards; each opens its own `ctaLink`.
  final List<MkPromoBanner> banners;
  final ValueChanged<MkPromoBanner>? onBannerTap;

  const MkDealsAndOffers({
    super.key,
    required this.onCreatorOffer,
    required this.onBeauty,
    required this.onElectronics,
    required this.onBCoins,
    this.banners = const [],
    this.onBannerTap,
  });

  /// Web grid parity: banners in chunks of 4, each a bento grid.
  List<Widget> _serverBanners() {
    final out = <Widget>[];
    for (var i = 0; i < banners.length; i += 4) {
      final end = (i + 4).clamp(0, banners.length);
      if (out.isNotEmpty) out.add(const SizedBox(height: MkPromoBentoGrid.gap));
      out.add(MkPromoBentoGrid(
        banners: banners.sublist(i, end),
        onTap: (b) => onBannerTap?.call(b),
      ));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFC8D2FC), Colors.white],
        ),
      ),
      padding: const EdgeInsets.only(bottom: 0),
      child: Column(
        children: [
          SizedBox(
            width: 234,
            height: 40,
            child: CustomPaint(
              painter: const _RibbonPainter(),
              child: Center(
                child: Text(
                  'Deals & Offers',
                  style: GoogleFonts.oleoScript(
                    fontSize: 20,
                    color: const Color(0xFF0F257B),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 17),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: banners.isNotEmpty
                  ? _serverBanners()
                  : [
                      _CreatorOfferBanner(onTap: onCreatorOffer),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _DealTile(
                              caption: 'Beauty Essential',
                              highlight: '50% OFF',
                              accent: MkColors.brand,
                              background: 'deal_beauty_bg',
                              product: 'deal_beauty_product',
                              onTap: onBeauty,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _DealTile(
                              caption: 'Electronics up to',
                              highlight: '50% OFF',
                              accent: const Color(0xFF0159AA),
                              background: 'deal_electronics_bg',
                              product: 'deal_electronics_product',
                              onTap: onElectronics,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(child: _BCoinsTile(onTap: onBCoins)),
                        ],
                      ),
                    ],
            ),
          ),
        ],
      ),
    );
  }
}

/// White ribbon with slanted sides hanging from the section's top edge.
class _RibbonPainter extends CustomPainter {
  const _RibbonPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const slant = 28.0;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width - slant, size.height - 4)
      ..quadraticBezierTo(size.width - slant - 2, size.height,
          size.width - slant - 8, size.height)
      ..lineTo(slant + 8, size.height)
      ..quadraticBezierTo(slant + 2, size.height, slant, size.height - 4)
      ..close();
    canvas.drawShadow(path, const Color(0x40000000), 3, false);
    canvas.drawPath(path, Paint()..color = Colors.white);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Color(0xFF5075FE), Color(0x00FFFFFF)],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CreatorOfferBanner extends StatelessWidget {
  final VoidCallback onTap;
  const _CreatorOfferBanner({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final small = GoogleFonts.roboto(fontSize: 14, color: MkColors.ink);
    final big = GoogleFonts.podkova(fontSize: 20, color: MkColors.ink);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 154,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: _raisedShadow,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset('$_asset/deal_creator_bg.webp', fit: BoxFit.cover),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                    colors: [Color(0x00FFFFFF), Color(0xB2FFFFFF)],
                  ),
                ),
              ),
              Positioned(
                right: -17,
                top: 10,
                width: 216,
                height: 144,
                child: Image.asset('$_asset/deal_creator_people.webp',
                    fit: BoxFit.cover),
              ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 24,
                top: 0,
                bottom: 0,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Special Creator offers', style: small),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(children: [
                        const TextSpan(text: 'Extra '),
                        TextSpan(
                          text: '25%',
                          style: big.copyWith(
                            color: MkColors.brand,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const TextSpan(text: ' OFF'),
                      ]),
                      style: big,
                    ),
                    const SizedBox(height: 2),
                    Text('on creator collection', style: small),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One chunk (1–4) of admin promo banners (`GET /api/marketplace-banners`),
/// web layout parity:
/// - 4 → bento: tall hero (2fr) | two compact cards stacked (1fr) | tall
///   side card (1fr), over two rows;
/// - 3 → hero + the two stacked cards (no side card);
/// - 2 → two cards side by side, each 2:1;
/// - 1 → one full-width card, 3:1.
/// The whole card is the tap target (the CTA pill is only a visual).
class MkPromoBentoGrid extends StatelessWidget {
  static const double gap = 10;

  final List<MkPromoBanner> banners;
  final ValueChanged<MkPromoBanner> onTap;
  const MkPromoBentoGrid(
      {super.key, required this.banners, required this.onTap});

  Widget _card(MkPromoBanner b, {bool compact = false}) =>
      MkPromoBannerCard(banner: b, compact: compact, onTap: () => onTap(b));

  @override
  Widget build(BuildContext context) {
    final n = banners.length;
    if (n == 0) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      if (n == 1) {
        return SizedBox(height: w / 3, child: _card(banners[0]));
      }
      if (n == 2) {
        final cw = (w - gap) / 2;
        return SizedBox(
          height: cw / 2,
          child: Row(
            children: [
              Expanded(child: _card(banners[0], compact: true)),
              const SizedBox(width: gap),
              Expanded(child: _card(banners[1], compact: true)),
            ],
          ),
        );
      }
      // Two rows tall; the hero column stays roughly square-ish on phones.
      final height = (w * 0.62).clamp(220.0, 340.0);
      final mid = Column(
        children: [
          Expanded(child: _card(banners[1], compact: true)),
          const SizedBox(height: gap),
          Expanded(child: _card(banners[2], compact: true)),
        ],
      );
      return SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 2, child: _card(banners[0])),
            const SizedBox(width: gap),
            Expanded(flex: n == 4 ? 1 : 2, child: mid),
            if (n == 4) ...[
              const SizedBox(width: gap),
              Expanded(child: _card(banners[3])),
            ],
          ],
        ),
      );
    });
  }
}

/// A promo banner card: background photo (cover) with a `theme` scrim, or
/// a flat `backgroundColor` card; title + highlight (+ description unless
/// [compact]) top-left; CTA pill with an arrow bottom-left.
class MkPromoBannerCard extends StatelessWidget {
  final MkPromoBanner banner;
  final bool compact;
  final VoidCallback onTap;
  const MkPromoBannerCard({
    super.key,
    required this.banner,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final dark = banner.dark;
    final fg = dark ? Colors.white : MkColors.ink;
    final hasImage = banner.imageUrl.isNotEmpty;
    // Flat card colour, and the tint behind a photo that fails to load.
    final base = banner.backgroundColor ??
        (dark ? const Color(0xFF1E1F24) : const Color(0xFFF4F1FF));
    return LayoutBuilder(builder: (context, c) {
      // Narrow (the side column on phones) or short (a 3:1 single card)
      // slots get the compact type scale; only [compact] drops the
      // description.
      final dense = compact || c.maxWidth < 150 || c.maxHeight < 150;
      return _build(fg, hasImage, base, dense);
    });
  }

  Widget _build(Color fg, bool hasImage, Color base, bool dense) {
    final dark = banner.dark;
    final pad = dense ? 8.0 : 14.0;
    return Semantics(
      button: true,
      label: [banner.title, banner.highlight, banner.ctaLabel]
          .where((t) => t.isNotEmpty)
          .join(', '),
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: base,
            borderRadius: BorderRadius.circular(compact ? 12 : 16),
            boxShadow: _raisedShadow,
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (hasImage) ...[
                SafeNetworkImage(
                  url: banner.imageUrl,
                  fit: BoxFit.cover,
                  errorWidget: const SizedBox.shrink(),
                  placeholder: const SizedBox.shrink(),
                  debugLabel: 'mk-promo-banner',
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: dark
                          ? const [Color(0xB3000000), Color(0x33000000)]
                          : const [Color(0xCCFFFFFF), Color(0x33FFFFFF)],
                    ),
                  ),
                ),
              ],
              Padding(
                padding: EdgeInsets.all(pad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Copy takes what's left above the pill and clips
                    // rather than overflowing in a tight slot.
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const NeverScrollableScrollPhysics(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (banner.title.isNotEmpty)
                              Text(
                                banner.title,
                                maxLines: dense ? 1 : 2,
                                overflow: TextOverflow.ellipsis,
                                style: mkFont(
                                    fontSize: dense ? 10 : 13,
                                    color: fg.withValues(alpha: 0.9)),
                              ),
                            if (banner.highlight.isNotEmpty) ...[
                              SizedBox(height: dense ? 1 : 3),
                              Text(
                                banner.highlight,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: mkFont(
                                  fontSize: dense ? 14 : 22,
                                  fontWeight: FontWeight.w700,
                                  color: fg,
                                  height: 1.15,
                                ),
                              ),
                            ],
                            if (!compact && banner.description.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                banner.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: mkFont(
                                    fontSize: dense ? 10 : 13,
                                    color: fg.withValues(alpha: 0.85)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: dense ? 4 : 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: _PromoCtaPill(
                          label: banner.ctaLabel,
                          dark: dark,
                          compact: dense,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PromoCtaPill extends StatelessWidget {
  final String label;
  final bool dark;
  final bool compact;
  const _PromoCtaPill(
      {required this.label, required this.dark, required this.compact});

  @override
  Widget build(BuildContext context) {
    final bg = dark ? Colors.white : MkColors.ink;
    final fg = dark ? MkColors.ink : Colors.white;
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 12, vertical: compact ? 4 : 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              maxLines: 1,
              style: mkFont(
                  fontSize: compact ? 10 : 13,
                  fontWeight: FontWeight.w600,
                  color: fg)),
          SizedBox(width: compact ? 3 : 5),
          Icon(LucideIcons.arrowRight, size: compact ? 11 : 14, color: fg),
        ],
      ),
    );
  }
}

/// Top hero carousel (`GET /api/marketplace-hero-slides`): full-bleed,
/// decorative only (no tap / no link). Photo covers the slide under a
/// left-to-right dark scrim; the brand gradient shows where there's no
/// photo. Auto-plays (5.5s, 700ms crossfade) only with 2+ slides, which is
/// also the only case with dots and prev/next arrows.
class MkHeroSlides extends StatefulWidget {
  /// Pass `MkPromotions.heroSlidesOrFallback` so this is never empty.
  final List<MkHeroSlide> slides;

  /// Live listing counts (not from the slide); a pill shows only when > 0.
  final int productsCount;
  final int servicesCount;
  final int creatorsCount;

  const MkHeroSlides({
    super.key,
    required this.slides,
    this.productsCount = 0,
    this.servicesCount = 0,
    this.creatorsCount = 0,
  });

  static const autoplayEvery = Duration(milliseconds: 5500);
  static const fade = Duration(milliseconds: 700);

  /// ~340pt on phones, ~300pt on wider screens.
  static double heightFor(double width) => width < 600 ? 340 : 300;

  @override
  State<MkHeroSlides> createState() => _MkHeroSlidesState();
}

class _MkHeroSlidesState extends State<MkHeroSlides> {
  Timer? _timer;
  int _page = 0;

  List<MkHeroSlide> get _slides =>
      widget.slides.isEmpty ? const [MkHeroSlide.fallback] : widget.slides;

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  @override
  void didUpdateWidget(covariant MkHeroSlides old) {
    super.didUpdateWidget(old);
    if (old.slides.length != widget.slides.length) {
      if (_page >= _slides.length) _page = 0;
      _restartTimer();
    }
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = null;
    if (_slides.length < 2) return;
    _timer = Timer.periodic(MkHeroSlides.autoplayEvery, (_) {
      if (mounted) setState(() => _page = (_page + 1) % _slides.length);
    });
  }

  void _go(int delta) {
    final n = _slides.length;
    if (n < 2) return;
    setState(() => _page = (_page + delta + n) % n);
    _restartTimer(); // a manual move gets a full 5.5s before the next one
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = _slides;
    final multi = slides.length > 1;
    final slide = slides[_page.clamp(0, slides.length - 1)];
    return LayoutBuilder(builder: (context, c) {
      final height = MkHeroSlides.heightFor(c.maxWidth);
      return SizedBox(
        height: height,
        width: double.infinity,
        child: GestureDetector(
          // Swipe is the Flutter-idiomatic stand-in for the web's arrows;
          // there is still no tap action on the slide.
          onHorizontalDragEnd: multi
              ? (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (v.abs() > 150) _go(v < 0 ? 1 : -1);
                }
              : null,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedSwitcher(
                duration: MkHeroSlides.fade,
                layoutBuilder: (current, previous) => Stack(
                  fit: StackFit.expand,
                  children: [...previous, if (current != null) current],
                ),
                child: _HeroSlideView(
                  key: ValueKey(_page),
                  slide: slide,
                  productsCount: widget.productsCount,
                  servicesCount: widget.servicesCount,
                  creatorsCount: widget.creatorsCount,
                  bottomInset: multi ? 34 : 22,
                  sideInset: multi ? 46 : 20,
                ),
              ),
              if (multi) ...[
                Positioned(
                  left: 6,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _HeroArrow(
                        icon: LucideIcons.chevronLeft, onTap: () => _go(-1)),
                  ),
                ),
                Positioned(
                  right: 6,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _HeroArrow(
                        icon: LucideIcons.chevronRight, onTap: () => _go(1)),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 12,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < slides.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _page ? 18 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: i == _page
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    });
  }
}

/// Purple → pink → orange; visible only where a slide has no photo.
const _heroBrandGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF7B2FF7), Color(0xFFFA3F5E), Color(0xFFFF8A3D)],
);

class _HeroSlideView extends StatelessWidget {
  final MkHeroSlide slide;
  final int productsCount;
  final int servicesCount;
  final int creatorsCount;
  final double bottomInset;
  final double sideInset;

  const _HeroSlideView({
    super.key,
    required this.slide,
    required this.productsCount,
    required this.servicesCount,
    required this.creatorsCount,
    required this.bottomInset,
    required this.sideInset,
  });

  @override
  Widget build(BuildContext context) {
    final pills = <String>[
      if (productsCount > 0) '$productsCount+ Products',
      if (servicesCount > 0) '$servicesCount+ Services',
      if (creatorsCount > 0) 'Verified Creators',
    ];
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
            decoration: BoxDecoration(gradient: _heroBrandGradient)),
        if (slide.imageUrl.isNotEmpty)
          SafeNetworkImage(
            url: slide.imageUrl,
            fit: BoxFit.cover,
            // A failed photo falls back to the brand gradient underneath.
            errorWidget: const SizedBox.shrink(),
            placeholder: const SizedBox.shrink(),
            debugLabel: 'mk-hero-slide',
          ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xCC000000), Color(0x66000000), Color(0x0D000000)],
              stops: [0, 0.55, 1],
            ),
          ),
        ),
        Positioned(
          left: sideInset,
          right: sideInset,
          bottom: bottomInset,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                slide.title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: mkFont(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.2,
                ),
              ),
              if (slide.description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  slide.description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: mkFont(
                    fontSize: 14,
                    color: Colors.white.withValues(alpha: 0.85),
                    height: 1.45,
                  ),
                ),
              ],
              if (pills.isNotEmpty) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final p in pills) _HeroStatPill(p)],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _HeroStatPill extends StatelessWidget {
  final String label;
  const _HeroStatPill(this.label);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
        ),
        child: Text(label,
            style: mkFont(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white)),
      );
}

class _HeroArrow extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _HeroArrow({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.9),
            shape: BoxShape.circle,
            boxShadow: const [
              BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 6,
                  offset: Offset(0, 2)),
            ],
          ),
          child: Icon(icon, size: 18, color: MkColors.ink),
        ),
      );
}

class _ArrowDot extends StatelessWidget {
  final Color color;
  final double size;
  const _ArrowDot({required this.color, this.size = 16});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Icon(LucideIcons.arrowRight,
            size: size * 0.72, color: Colors.white),
      );
}

class _DealTile extends StatelessWidget {
  final String caption;
  final String highlight;
  final Color accent;
  final String background;
  final String product;
  final VoidCallback onTap;

  const _DealTile({
    required this.caption,
    required this.highlight,
    required this.accent,
    required this.background,
    required this.product,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 147,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: _raisedShadow,
          image: DecorationImage(
            image: AssetImage('$_asset/$background.webp'),
            fit: BoxFit.cover,
          ),
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.roboto(fontSize: 10, color: MkColors.ink)),
            const SizedBox(height: 5),
            Row(
              children: [
                Text(
                  highlight,
                  style: GoogleFonts.sourceSans3(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: accent,
                    height: 1,
                  ),
                ),
                const SizedBox(width: 4),
                _ArrowDot(color: accent),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Center(
                child:
                    Image.asset('$_asset/$product.webp', fit: BoxFit.contain),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BCoinsTile extends StatelessWidget {
  final VoidCallback onTap;
  const _BCoinsTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 147,
        decoration: BoxDecoration(
          color: const Color(0xFFF7EABD),
          borderRadius: BorderRadius.circular(16),
          boxShadow: _raisedShadow,
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Text(
              'Earn B-Coins, Enjoy More Savings!',
              maxLines: 3,
              textAlign: TextAlign.center,
              style: mkFont(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Colors.black,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 5),
            // Figma "Button": 22pt pink pill, "View →".
            Container(
              height: 22,
              padding: const EdgeInsets.fromLTRB(10, 0, 8, 0),
              decoration: BoxDecoration(
                color: MkColors.brand,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('View',
                      style:
                          mkFont(fontSize: 10, color: Colors.white, height: 1)),
                  const SizedBox(width: 4),
                  SvgPicture.asset('$_mkHeaderIcons/arrow_right_small.svg',
                      width: 11.5, height: 11.5),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Center(
                child: Image.asset('$_asset/deal_bcoins.webp',
                    fit: BoxFit.contain),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────── Trendy Summer Collections ───────────────────────────

class MkSummerItem {
  final String label;
  final String image;
  const MkSummerItem(this.label, this.image);
}

const mkSummerAudiences = ["Women's", "Men's", "Kid's", "Elder's"];

/// The Figma frame only ships imagery for the Women's collection, so every
/// audience uses it until merchandising provides the rest.
const mkSummerItems = <MkSummerItem>[
  MkSummerItem('Crop tops', 'summer_crop_tops'),
  MkSummerItem('Tank tops', 'summer_tank_tops'),
  MkSummerItem('Sun glasses', 'summer_sunglasses'),
  MkSummerItem('Sun Hat', 'summer_fourth'),
];

class MkTrendySummer extends StatelessWidget {
  final int audienceIndex;
  final ValueChanged<int> onAudienceSelected;
  final ValueChanged<MkSummerItem> onItemTap;
  final VoidCallback onExploreAll;

  const MkTrendySummer({
    super.key,
    required this.audienceIndex,
    required this.onAudienceSelected,
    required this.onItemTap,
    required this.onExploreAll,
  });

  @override
  Widget build(BuildContext context) {
    final audience = mkSummerAudiences[audienceIndex];
    return Column(
      children: [
        Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 232,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset('$_asset/summer_bg.webp', fit: BoxFit.cover),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x00FFFFFF), Colors.white],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Column(
                children: [
                  Text('Trendy',
                      style: GoogleFonts.oleoScript(
                          fontSize: 20, color: MkColors.ink, height: 1.4)),
                  Text(
                    'Summer Collections',
                    style: GoogleFonts.sourceSans3(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF212121),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _AudienceSwitch(
                    selected: audienceIndex,
                    onSelected: onAudienceSelected,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 161,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      clipBehavior: Clip.none,
                      itemCount: mkSummerItems.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 18),
                      itemBuilder: (context, i) => _SummerTile(
                        item: mkSummerItems[i],
                        onTap: () => onItemTap(mkSummerItems[i]),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Material(
            color: Colors.white,
            shape: const StadiumBorder(side: BorderSide(color: MkColors.brand)),
            child: InkWell(
              onTap: onExploreAll,
              customBorder: const StadiumBorder(),
              child: SizedBox(
                height: 46,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        'Explore All $audience Summer Collections',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.manrope(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: MkColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(LucideIcons.chevronRight,
                        size: 18, color: MkColors.ink),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AudienceSwitch extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onSelected;
  const _AudienceSwitch({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 39,
      decoration: ShapeDecoration(
        color: Colors.white,
        shape: const StadiumBorder(),
        shadows: _cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < mkSummerAudiences.length; i++)
            GestureDetector(
              onTap: () => onSelected(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: i == selected
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFF5D96A), Color(0xFFF7AA74)],
                        )
                      : null,
                ),
                child: Text(
                  mkSummerAudiences[i],
                  style: GoogleFonts.roboto(
                    fontSize: 12,
                    fontWeight:
                        i == selected ? FontWeight.w500 : FontWeight.w400,
                    color: i == selected ? MkColors.ink : MkColors.muted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SummerTile extends StatelessWidget {
  final MkSummerItem item;
  final VoidCallback onTap;
  const _SummerTile({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 101,
        height: 151,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          boxShadow: _cardShadow,
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFE57D), Color(0xFFF4AE17)],
          ),
        ),
        padding: const EdgeInsets.all(2),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset('$_asset/${item.image}.webp', fit: BoxFit.cover),
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFE57D),
                    borderRadius:
                        BorderRadius.only(bottomLeft: Radius.circular(6)),
                  ),
                  child: Text(
                    'UP TO 30% OFF',
                    style: GoogleFonts.roboto(
                      fontSize: 8,
                      fontWeight: FontWeight.w500,
                      color: MkColors.ink,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                    child: Container(
                      height: 24,
                      color: Colors.black.withValues(alpha: 0.35),
                      alignment: Alignment.center,
                      child: Text(
                        item.label,
                        style: GoogleFonts.sourceSans3(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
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

// ─────────────────────────── Popular Services ───────────────────────────

class MkServicePromo {
  final String title;
  final String image;
  final int startingPrice;
  const MkServicePromo(this.title, this.image, this.startingPrice);
}

const mkPopularServices = <MkServicePromo>[
  MkServicePromo('Home Cleaning', 'svc_home_cleaning', 599),
  MkServicePromo('Electrician', 'svc_electrician', 599),
  MkServicePromo('Beauty & Salon', 'svc_beauty_salon', 599),
  MkServicePromo('Plumbing', 'svc_plumbing', 599),
  MkServicePromo('Photography', 'svc_photography', 599),
  MkServicePromo('Laptop / PC Repair', 'svc_laptop_repair', 599),
];

class MkPopularServices extends StatelessWidget {
  final ValueChanged<MkServicePromo> onTap;
  final VoidCallback? onSeeAll;
  const MkPopularServices({super.key, required this.onTap, this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(child: Text('Popular Services', style: _sectionTitle())),
              if (onSeeAll != null)
                GestureDetector(
                  onTap: onSeeAll,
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
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 256,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            clipBehavior: Clip.none,
            itemCount: mkPopularServices.length,
            separatorBuilder: (_, __) => const SizedBox(width: 17),
            itemBuilder: (context, i) => _ServiceCard(
              promo: mkPopularServices[i],
              onTap: () => onTap(mkPopularServices[i]),
            ),
          ),
        ),
      ],
    );
  }
}

class _ServiceCard extends StatelessWidget {
  final MkServicePromo promo;
  final VoidCallback onTap;
  const _ServiceCard({required this.promo, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final priceStyle = mkFont(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: MkColors.ink,
    );
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 156,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10.77),
              child: SizedBox(
                height: 220,
                width: 156,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset('$_asset/${promo.image}.webp',
                        fit: BoxFit.cover),
                    Align(
                      alignment: Alignment.topCenter,
                      child: Container(
                        height: 31,
                        color: MkColors.brand,
                        alignment: Alignment.center,
                        child: Text(
                          promo.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.sourceSans3(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 9,
              right: 8,
              top: 195,
              child: Container(
                height: 49,
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10.77),
                ),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(5.4),
                    boxShadow: const [
                      BoxShadow(color: Color(0x40000000), blurRadius: 5),
                    ],
                  ),
                  child: Text.rich(
                    TextSpan(children: [
                      const TextSpan(text: 'Start at '),
                      TextSpan(
                        text: '₹${promo.startingPrice}',
                        style: priceStyle.copyWith(color: MkColors.brand),
                      ),
                    ]),
                    style: priceStyle,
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

// ─────────────────────────── Browse by lifestyle ───────────────────────────

class MkLifestyle {
  final String label;
  final String image;
  final Color background;
  final Color accent;
  const MkLifestyle(this.label, this.image, this.background, this.accent);
}

const mkLifestyles = <MkLifestyle>[
  MkLifestyle("For Men's", 'life_men', Color(0xFFA3D8F3), Color(0xFF0CAAFA)),
  MkLifestyle(
      "For Women's", 'life_women', Color(0xFFE09DD0), Color(0xFFFC1071)),
  MkLifestyle("For Kid's", 'life_kids', Color(0xFFF5D4C0), Color(0xFFFE7520)),
  MkLifestyle(
      "For Elder's", 'life_elders', Color(0xFFBEBAEF), Color(0xFF4336EA)),
];

class MkBrowseByLifestyle extends StatelessWidget {
  final ValueChanged<MkLifestyle> onTap;
  const MkBrowseByLifestyle({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text('Browse by lifestyle', style: _sectionTitle()),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 242,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            clipBehavior: Clip.none,
            itemCount: mkLifestyles.length,
            separatorBuilder: (_, __) => const SizedBox(width: 16),
            itemBuilder: (context, i) => _LifestyleCard(
              data: mkLifestyles[i],
              onTap: () => onTap(mkLifestyles[i]),
            ),
          ),
        ),
      ],
    );
  }
}

class _LifestyleCard extends StatelessWidget {
  final MkLifestyle data;
  final VoidCallback onTap;
  const _LifestyleCard({required this.data, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final white = GoogleFonts.roboto(color: Colors.white, height: 1.2);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 224,
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: _cardShadow,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: ColoredBox(
            color: data.background,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset('$_asset/${data.image}.webp', fit: BoxFit.cover),
                Positioned(
                  left: 8,
                  top: 8,
                  child: Container(
                    width: 36,
                    height: 50,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(5.25),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFFFD0004),
                          Color(0xFFEE4245),
                          Color(0xFF970003),
                        ],
                        stops: [0, 0.51, 1],
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('UP TO',
                            style: white.copyWith(
                                fontSize: 10, fontWeight: FontWeight.w500)),
                        Text('20%',
                            style: white.copyWith(
                                fontSize: 14, fontWeight: FontWeight.w700)),
                        Text('OFF',
                            style: white.copyWith(
                                fontSize: 10, fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 8,
                  right: 7,
                  bottom: 8,
                  child: Container(
                    height: 33,
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            data.label,
                            style: GoogleFonts.sourceSans3(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: MkColors.ink,
                            ),
                          ),
                        ),
                        _ArrowDot(color: data.accent, size: 20),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────── Meet Our Creators ───────────────────────────

class MkMeetCreators extends StatelessWidget {
  final VoidCallback onExplore;
  const MkMeetCreators({super.key, required this.onExplore});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 175,
        decoration: BoxDecoration(
          color: const Color(0xFFAF9DEF),
          borderRadius: BorderRadius.circular(16),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned(
              right: 1,
              bottom: 0,
              width: 162,
              height: 110,
              child: Image.asset('$_asset/creators_illustration.webp',
                  fit: BoxFit.contain),
            ),
            Positioned(
              left: 16,
              top: 24,
              width: (MediaQuery.of(context).size.width - 32 - 16 - 168)
                  .clamp(140.0, 214.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Meet Our Creators',
                    style: GoogleFonts.sourceSans3(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: MkColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Explore talented creators, shop their exclusive collections and book services directly from verified experts.',
                    maxLines: 3,
                    style: GoogleFonts.roboto(
                      fontSize: 12,
                      color: MkColors.body,
                      height: 1.58,
                    ),
                  ),
                  const SizedBox(height: 4),
                  MkPillButton(label: 'Explore', onTap: onExplore),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────── Listing tabs + chips ───────────────────────────

enum MkListingTab { newlyArrived, nearbyServices, under499, recentlyBrowsed }

class MkListingTabs extends StatelessWidget {
  final MkListingTab selected;
  final ValueChanged<MkListingTab> onSelected;
  final List<MkListingTab> tabs;
  const MkListingTabs({
    super.key,
    required this.selected,
    required this.onSelected,
    this.tabs = const [
      MkListingTab.newlyArrived,
      MkListingTab.under499,
      MkListingTab.recentlyBrowsed,
    ],
  });

  static const _labels = {
    MkListingTab.newlyArrived: 'Newly Arrived',
    MkListingTab.nearbyServices: 'Nearby Services',
    MkListingTab.under499: 'Under ₹499',
    MkListingTab.recentlyBrowsed: 'Recently Browsed',
  };

  @override
  Widget build(BuildContext context) {
    // Full-width light red rule under the tabs (Figma "Line 4" #FC9EAE),
    // per audit 2026-12-10; the tabs themselves keep the 16pt inset.
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFFC9EAE))),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            for (final tab in tabs)
              InkWell(
                onTap: () => onSelected(tab),
                child: Container(
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        width: 4,
                        color: tab == selected
                            ? const Color(0xFFFA3F5E)
                            : Colors.transparent,
                      ),
                    ),
                  ),
                  child: Text(
                    _labels[tab]!,
                    style: GoogleFonts.roboto(
                      fontSize: 14,
                      fontWeight:
                          tab == selected ? FontWeight.w500 : FontWeight.w400,
                      color: tab == selected ? MkColors.ink : MkColors.muted,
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

class MkFilterChips extends StatelessWidget {
  final List<String> categories;
  final String? selected;
  final ValueChanged<String?> onSelected;
  const MkFilterChips({
    super.key,
    required this.categories,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, bool isSelected, VoidCallback onTap) {
      return GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            color: isSelected
                ? const Color(0xFFFA3F5E).withValues(alpha: 0.25)
                : Colors.white,
            shape: StadiumBorder(
              side: BorderSide(
                color: isSelected ? MkColors.brand : const Color(0xFF3B3B3B),
              ),
            ),
          ),
          child: Text(
            label,
            style: GoogleFonts.manrope(
              fontSize: 14,
              // Bold selected chip (audit 2026-12-10).
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
              color: MkColors.ink,
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          chip('All', selected == null, () => onSelected(null)),
          for (final c in categories) ...[
            const SizedBox(width: 10),
            chip(c, selected == c, () => onSelected(c)),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────── Product card ───────────────────────────

class MkProductGrid extends StatelessWidget {
  final List<StoreMockCatalogItem> items;
  final String? ownerUserId;
  const MkProductGrid({super.key, required this.items, this.ownerUserId});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      rows.add(IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
                child: MkProductCard(item: items[i], ownerUserId: ownerUserId)),
            const SizedBox(width: 16),
            Expanded(
              child: i + 1 < items.length
                  ? MkProductCard(item: items[i + 1], ownerUserId: ownerUserId)
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ));
      if (i + 2 < items.length) rows.add(const SizedBox(height: 28));
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(children: rows),
    );
  }
}

/// Listing ids the user opened this session, most recent first. Backs the
/// "Recently Browsed" tab.
final ValueNotifier<List<String>> mkRecentlyViewed = ValueNotifier(const []);

void _markViewed(String id) {
  final next = [id, ...mkRecentlyViewed.value.where((e) => e != id)];
  mkRecentlyViewed.value = next.take(20).toList();
}

class MkProductCard extends StatelessWidget {
  final StoreMockCatalogItem item;
  final String? ownerUserId;
  const MkProductCard({super.key, required this.item, this.ownerUserId});

  bool get _isService => item.type == StoreMockItemType.service;

  void _openDetail(BuildContext context) {
    _markViewed(item.id);
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _isService
          ? VisitorServiceDetailPage(ownerUserId: ownerUserId, item: item)
          : VisitorProductDetailPage(
              ownerUserId: ownerUserId,
              product: VisitorProductDetailData(item: item),
            ),
    ));
  }

  static String? _sellerName(Map<String, dynamic> raw) {
    for (final key in const [
      'user_id',
      'influencer',
      'seller',
      'owner',
      'user',
      'creator',
      'vendor'
    ]) {
      final v = raw[key];
      if (v is Map) {
        for (final k in const [
          'full_name',
          'fullName',
          'name',
          'username',
          'store_name'
        ]) {
          final s = v[k]?.toString().trim() ?? '';
          if (s.isNotEmpty) return s;
        }
      }
    }
    for (final key in const [
      'store_name',
      'seller_name',
      'influencer_name',
      'creator_name'
    ]) {
      final s = raw[key]?.toString().trim() ?? '';
      if (s.isNotEmpty) return s;
    }
    return null;
  }

  static double _mrp(Map<String, dynamic> raw) {
    for (final key in const ['mrp', 'compare_at_price', 'original_price']) {
      final v = raw[key];
      final n = v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
      if (n != null && n > 0) return n;
    }
    return 0;
  }

  static bool _isNew(Map<String, dynamic> raw) {
    final created =
        DateTime.tryParse('${raw['created_at'] ?? raw['createdAt'] ?? ''}');
    if (created == null) return false;
    return DateTime.now().difference(created).inDays <= 30;
  }

  static const String _icons = 'assets/store/marketplace/card';

  // Figma "Product card" (Mobile › Home grid, node 1134:41573) is set in
  // Segoe UI, which is not bundled; Noto Sans is the closest match on hand.
  static TextStyle _segoe(double size,
          {FontWeight weight = FontWeight.w400,
          Color color = Colors.black,
          double? height,
          double? letterSpacing,
          TextDecoration? decoration}) =>
      mkFont(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
        decoration: decoration,
      );

  @override
  Widget build(BuildContext context) {
    final store = StoreMockState.instance;
    final stock = _isService ? null : store.stockQuantityFor(item);
    final inStock = stock == null || stock > 0;
    final seller = _sellerName(item.raw);
    final mrp = _mrp(item.raw);
    final discount = mrp > item.price && item.price > 0
        ? ((1 - item.price / mrp) * 100).round()
        : 0;
    final rating = double.tryParse(item.rating);
    final isNew = _isNew(item.raw);
    // Admin tags ("25% off"); the card has room for the first one.
    final adminTags = mkTagsOf(item.raw)
        .where((t) => t.toLowerCase() != 'new' || !isNew)
        .toList();
    final adminTag = adminTags.isEmpty ? null : adminTags.first;
    final adminColor =
        adminTag == null ? null : MkTags.instance.colorOf(adminTag);
    // Colour variants as swatch dots (hex values never shown as text).
    final swatches = <Color>[];
    for (final r in StoreMockState.variantsOf(item)) {
      for (final v in [
        if (r.isColor) r.value,
        if (r.dependentType.toLowerCase() == 'color') ...r.dependentValues,
      ]) {
        final c = mkColorSwatch(v);
        if (c != null && !swatches.contains(c)) swatches.add(c);
      }
    }

    return GestureDetector(
      onTap: () => _openDetail(context),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
                color: Color(0x33000000), blurRadius: 5, offset: Offset(0, 2)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Fixed 232pt photo block (Figma card 280 = 232 + 48) so every
            // card in a row is the same height and grid gaps stay even.
            SizedBox(
              height: 232,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: 186,
                    child: StoreItemImage(
                      imageUrl: item.imageUrl,
                      icon: item.icon,
                      fit: BoxFit.cover,
                      debugLabel: 'mk-product-card',
                    ),
                  ),
                  // Frosted info panel that fades the photo into white
                  // (Figma: background blur 10 under the gradient).
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: ClipRect(
                        child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0x2EFFFFFF),
                                    Color(0x78FFFFFF),
                                    Colors.white,
                                  ],
                                  stops: [0.0066, 0.4959, 0.8189],
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (seller != null) ...[
                                    _SellerLink(item: item, name: seller),
                                    const SizedBox(height: 4),
                                  ],
                                  Text(
                                    item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: _segoe(14,
                                        weight: FontWeight.w600,
                                        color: const Color(0xFF0F1014),
                                        height: 1.4,
                                        letterSpacing: 0.35),
                                  ),
                                  if (!_isService ||
                                      isNew ||
                                      adminTag != null ||
                                      swatches.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        if (!_isService)
                                          _CardTag(
                                            label: inStock
                                                ? 'In stock'
                                                : 'Out of stock',
                                            background: inStock
                                                ? const Color(0xFFB5FAC8)
                                                : const Color(0xFFFFD6DC),
                                            foreground: inStock
                                                ? const Color(0xFF034214)
                                                : const Color(0xFF8A0017),
                                          ),
                                        if (!_isService && isNew)
                                          const SizedBox(width: 6.4),
                                        if (isNew)
                                          const _CardTag(
                                            label: 'New',
                                            background: Color(0xFFF4D779),
                                            foreground: Color(0xFF564003),
                                          ),
                                        if (adminTag != null) ...[
                                          if (!_isService || isNew)
                                            const SizedBox(width: 6.4),
                                          Flexible(
                                            child: _CardTag(
                                              label: adminTag,
                                              background:
                                                  adminColor ?? MkColors.brand,
                                              foreground: (adminColor ??
                                                              MkColors.brand)
                                                          .computeLuminance() >
                                                      0.6
                                                  ? MkColors.ink
                                                  : Colors.white,
                                            ),
                                          ),
                                        ],
                                        if (swatches.isNotEmpty) ...[
                                          const Spacer(),
                                          for (final c in swatches.take(4))
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                  left: 3),
                                              child: MkSwatchDot(c, size: 10),
                                            ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ))),
                  ),
                  if (rating != null)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0x59000000),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: Center(
                                child: SvgPicture.asset('$_icons/star.svg',
                                    width: 12.8, height: 12.2),
                              ),
                            ),
                            const SizedBox(width: 1.2),
                            Text.rich(
                              TextSpan(children: [
                                TextSpan(
                                  text: '${rating.toStringAsFixed(1)} ',
                                  style: GoogleFonts.roboto(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.white),
                                ),
                                TextSpan(
                                  text: '(${item.reviews})',
                                  style: GoogleFonts.roboto(
                                      fontSize: 12, color: Colors.white),
                                ),
                              ]),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (!_isService)
                    Positioned(
                      right: 9,
                      top: 8,
                      child: WishlistHeartButton(
                        productId: item.id,
                        size: 28,
                        iconSize: 17,
                      ),
                    ),
                ],
              ),
            ),
            Container(
              color: Colors.white,
              constraints: const BoxConstraints(minHeight: 48),
              alignment: Alignment.center,
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_isService)
                          Text('Start from',
                              style: _segoe(10,
                                  color: const Color(0xFF0F1014), height: 1.3)),
                        Text.rich(
                          TextSpan(children: [
                            TextSpan(
                              text: formatStoreMoney(item.price),
                              style: _segoe(16,
                                  weight: FontWeight.w700, height: 1.2),
                            ),
                          ]),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (discount > 0) ...[
                          const SizedBox(height: 2),
                          Text.rich(
                            TextSpan(children: [
                              TextSpan(
                                text: '₹ ',
                                style:
                                    _segoe(10, color: const Color(0xFF555964)),
                              ),
                              TextSpan(
                                text:
                                    formatStoreMoney(mrp).replaceFirst('₹', ''),
                                style: _segoe(10,
                                    color: const Color(0xFF555964),
                                    decoration: TextDecoration.lineThrough),
                              ),
                              TextSpan(
                                text: ' ($discount% OFF)',
                                style:
                                    _segoe(10, color: const Color(0xFF00BD32)),
                              ),
                            ]),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  _isService
                      ? _PillButton(
                          label: 'Book', onTap: () => _openDetail(context))
                      : _PillCartButton(item: item, enabled: inStock),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "by <first name>" under the card photo: underlined, opens the creator's
/// store page (audit: no surname, tap shows the profile).
class _SellerLink extends StatelessWidget {
  final StoreMockCatalogItem item;
  final String name;
  const _SellerLink({required this.item, required this.name});

  @override
  Widget build(BuildContext context) {
    final first = name.trim().split(RegExp(r'\s+')).first;
    final style = mkFont(fontSize: 12, height: 1.4, color: Colors.black);
    return Row(
      children: [
        Text('by ', style: style),
        Flexible(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              final creator = mkCreatorOfItem(item);
              if (creator != null) mkOpenCreatorStore(context, creator);
            },
            child: Text(
              first,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style.copyWith(decoration: TextDecoration.underline),
            ),
          ),
        ),
      ],
    );
  }
}

class _CardTag extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;
  const _CardTag(
      {required this.label,
      required this.background,
      required this.foreground});

  @override
  Widget build(BuildContext context) => Container(
        height: 20,
        padding: const EdgeInsets.symmetric(horizontal: 4.7),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.roboto(
              fontSize: 12, fontWeight: FontWeight.w500, color: foreground),
        ),
      );
}

/// Figma "Button" (Property 1=Default): 65×30 pink pill with a soft glow.
class _PillButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  const _PillButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Container(
      constraints: const BoxConstraints(minWidth: 65),
      height: 30,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        boxShadow: enabled
            ? const [BoxShadow(color: Color(0x96FA3F5E), blurRadius: 4)]
            : null,
      ),
      child: Material(
        color: enabled ? MkColors.brand : const Color(0xFFE0E0E0),
        shape: StadiumBorder(
            side: BorderSide(
                color: enabled ? MkColors.brand : const Color(0xFFE0E0E0))),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: GoogleFonts.roboto(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  height: 20 / 12,
                  color: enabled ? Colors.white : const Color(0xFF8A8A8A),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Add pill that turns into the outlined "− n +" stepper (Property 1=selected).
class _PillCartButton extends StatelessWidget {
  final StoreMockCatalogItem item;
  final bool enabled;
  const _PillCartButton({required this.item, required this.enabled});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: StoreMockState.instance,
      builder: (context, _) {
        final store = StoreMockState.instance;
        final quantity = store.quantityFor(item.id);
        final max = store.maxQuantityFor(item);
        if (quantity == 0) {
          return _PillButton(
            label: enabled ? 'Add' : 'Sold out',
            onTap: enabled && max > 0 ? () => store.addToCart(item) : null,
          );
        }
        Widget step(String icon, VoidCallback? onTap) => InkResponse(
              onTap: onTap,
              radius: 14,
              child: Opacity(
                opacity: onTap == null ? 0.35 : 1,
                child: SvgPicture.asset('${MkProductCard._icons}/$icon.svg',
                    width: 16, height: 16),
              ),
            );
        return Container(
          width: 65,
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: MkColors.brand),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              step('minus', () => store.updateQuantity(item.id, quantity - 1)),
              Text('$quantity',
                  style: GoogleFonts.roboto(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Colors.black)),
              step(
                'plus',
                quantity >= max
                    ? null
                    : () => store.updateQuantity(item.id, quantity + 1),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Tag extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;

  const _Tag({
    required this.label,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 16,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(4.7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 90),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.manrope(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: foreground,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MkPromoTile {
  final String image;
  final String title;
  final String subtitle;
  final String body;
  final String query;
  const MkPromoTile(
      this.image, this.title, this.subtitle, this.body, this.query);
}

const mkPromoTiles = <MkPromoTile>[
  MkPromoTile('promo_fashion', 'SHARP LOOKS', 'Shirts, Tees & Footwear',
      'Customized your design up to 30% off', 'Fashion'),
  MkPromoTile('promo_beauty', 'GLOW UP', 'Skin & Salon at Home',
      'Book beauty services up to 30% off', 'Beauty'),
  MkPromoTile('promo_repair', 'FIX IT FAST', 'Repairs & Installations',
      'Verified technicians up to 30% off', 'Repair'),
];

/// Two staggered columns: the left starts with a listing, the right with a
/// promo, and each column alternates while promos last (Figma "Home").
class MkStaggeredGrid extends StatelessWidget {
  final List<StoreMockCatalogItem> items;
  final ValueChanged<MkPromoTile> onPromoTap;
  final List<MkPromoTile> promos;

  const MkStaggeredGrid({
    super.key,
    required this.items,
    required this.onPromoTap,
    this.promos = mkPromoTiles,
  });

  static const _gap = 16.0;

  @override
  Widget build(BuildContext context) {
    final left = <Widget>[];
    final right = <Widget>[];
    var promo = 0;
    Widget promoTile() {
      final p = promos[promo++];
      return _PromoTileView(promo: p, onTap: () => onPromoTap(p));
    }

    // Right column opens with a promo.
    if (promos.isNotEmpty && items.isNotEmpty) right.add(promoTile());
    for (var i = 0; i < items.length; i++) {
      final col = i.isEven ? left : right;
      col.add(MkProductCard(item: items[i]));
      // Follow each listing with a promo in the same column until they run
      // out: left = P0, promo, P2…; right = promo, P1, promo, P3…
      if (promo < promos.length) col.add(promoTile());
    }

    Widget column(List<Widget> children) => Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(height: _gap),
              children[i],
            ],
          ],
        );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: column(left)),
          const SizedBox(width: _gap),
          Expanded(child: column(right)),
        ],
      ),
    );
  }
}

class _PromoTileView extends StatelessWidget {
  final MkPromoTile promo;
  final VoidCallback onTap;
  const _PromoTileView({required this.promo, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final white = GoogleFonts.sourceSans3(color: Colors.white, height: 1.25);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 294,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: _raisedShadow,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset('$_asset/${promo.image}.webp', fit: BoxFit.cover),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xB3000000),
                      Color(0x73000000),
                      Color(0x00000000)
                    ],
                    stops: [0, 0.29, 1],
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                top: 16,
                child: Column(
                  children: [
                    Text(promo.title,
                        textAlign: TextAlign.center,
                        style: white.copyWith(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(promo.subtitle,
                        textAlign: TextAlign.center,
                        style: white.copyWith(
                            fontSize: 14, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(promo.body,
                        textAlign: TextAlign.center,
                        style: white.copyWith(fontSize: 12)),
                  ],
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 7),
                      color: Colors.white.withValues(alpha: 0.45),
                      child: Row(
                        children: [
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Look Now',
                                maxLines: 1,
                                style: GoogleFonts.sourceSans3(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w600,
                                  color: MkColors.ink,
                                  height: 1,
                                ),
                              ),
                            ),
                          ),
                          Container(
                            width: 20,
                            height: 20,
                            decoration: const BoxDecoration(
                              color: Colors.black,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(LucideIcons.chevronRight,
                                size: 15, color: Colors.white),
                          ),
                        ],
                      ),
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

/// Compact listing card from the Home redesign (177x252 in Figma).
class MkCompactProductCard extends StatelessWidget {
  final StoreMockCatalogItem item;
  final String? ownerUserId;
  const MkCompactProductCard({super.key, required this.item, this.ownerUserId});

  bool get _isService => item.type == StoreMockItemType.service;

  void _openDetail(BuildContext context) {
    _markViewed(item.id);
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _isService
          ? VisitorServiceDetailPage(ownerUserId: ownerUserId, item: item)
          : VisitorProductDetailPage(
              ownerUserId: ownerUserId,
              product: VisitorProductDetailData(item: item),
            ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreMockState.instance;
    final stock = _isService ? null : store.stockQuantityFor(item);
    final inStock = stock == null || stock > 0;
    final seller = MkProductCard._sellerName(item.raw);
    final mrp = MkProductCard._mrp(item.raw);
    final discount = mrp > item.price && item.price > 0
        ? ((1 - item.price / mrp) * 100).round()
        : 0;
    final rating = double.tryParse(item.rating) ?? 0;
    const grey = Color(0xFF555964);
    const ink = Color(0xFF272B36);
    final small = GoogleFonts.roboto(fontSize: 10, color: grey);

    return GestureDetector(
      onTap: () => _openDetail(context),
      child: Container(
        height: 252,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
                color: MkColors.shadow, blurRadius: 10, offset: Offset(0, 4)),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 112,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  StoreItemImage(
                    imageUrl: item.imageUrl,
                    icon: item.icon,
                    fit: BoxFit.cover,
                    debugLabel: 'mk-compact-card',
                  ),
                  if (!_isService)
                    Positioned(
                      right: 7,
                      top: 7,
                      child: WishlistHeartButton(
                          productId: item.id, size: 28, iconSize: 16),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: seller == null
                              ? const SizedBox.shrink()
                              : Text.rich(
                                  TextSpan(children: [
                                    const TextSpan(text: 'by '),
                                    TextSpan(text: seller),
                                  ]),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: small,
                                ),
                        ),
                        const Icon(Icons.star_rounded,
                            size: 13, color: Color(0xFFFFAC38)),
                        const SizedBox(width: 2),
                        Text(rating.toStringAsFixed(1),
                            style: small.copyWith(color: ink)),
                        const SizedBox(width: 2),
                        Text('(${item.reviews})', style: small),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.roboto(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: ink,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (!_isService)
                          _Tag(
                            label: inStock ? 'In stock' : 'Out of stock',
                            background: inStock
                                ? const Color(0xFFB5FAC8)
                                : const Color(0xFFFFD6DC),
                            foreground: inStock
                                ? const Color(0xFF034214)
                                : const Color(0xFF8A0017),
                          ),
                        if (!_isService && MkProductCard._isNew(item.raw))
                          const SizedBox(width: 6),
                        if (MkProductCard._isNew(item.raw))
                          const _Tag(
                            label: 'New',
                            background: Color(0xFFF4D779),
                            foreground: Color(0xFF564003),
                          ),
                      ],
                    ),
                    const Spacer(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        _isService
                                            ? 'From ${formatStoreMoney(item.price)}'
                                            : formatStoreMoney(item.price),
                                        maxLines: 1,
                                        style: GoogleFonts.roboto(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: MkColors.ink,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (discount > 0) ...[
                                    const SizedBox(width: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 3, vertical: 3),
                                      decoration: BoxDecoration(
                                        borderRadius:
                                            BorderRadius.circular(4.7),
                                        border: Border.all(
                                            color: const Color(0xFF00BD32)
                                                .withValues(alpha: 0.3)),
                                      ),
                                      child: Text(
                                        '$discount% OFF',
                                        style: GoogleFonts.roboto(
                                          fontSize: 8,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF00BD32),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (discount > 0)
                                Text(
                                  formatStoreMoney(mrp),
                                  style: GoogleFonts.roboto(
                                    fontSize: 8,
                                    color: grey,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        _isService
                            ? _PillAction(
                                label: 'Book',
                                onTap: () => _openDetail(context),
                              )
                            : _CompactCartButton(item: item, enabled: inStock),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PillAction extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  const _PillAction({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: enabled ? MkColors.brand : const Color(0xFFE0E0E0),
          borderRadius: BorderRadius.circular(999),
          boxShadow: enabled
              ? const [BoxShadow(color: Color(0x96FA3F5E), blurRadius: 8)]
              : null,
        ),
        child: Text(
          label,
          style: GoogleFonts.manrope(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: enabled ? Colors.white : const Color(0xFF8A8A8A),
          ),
        ),
      ),
    );
  }
}

class _CompactCartButton extends StatelessWidget {
  final StoreMockCatalogItem item;
  final bool enabled;
  const _CompactCartButton({required this.item, required this.enabled});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: StoreMockState.instance,
      builder: (context, _) {
        final store = StoreMockState.instance;
        final qty = store.quantityFor(item.id);
        final max = store.maxQuantityFor(item);
        if (qty == 0) {
          return _PillAction(
            label: enabled ? 'Add' : 'Sold out',
            onTap: enabled && max > 0 ? () => store.addToCart(item) : null,
          );
        }
        Widget step(IconData icon, VoidCallback? onTap) => GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: SizedBox(
                width: 22,
                height: 28,
                child: Icon(icon,
                    size: 13,
                    color: onTap == null ? Colors.white54 : Colors.white),
              ),
            );
        return Container(
          height: 28,
          decoration: BoxDecoration(
            color: MkColors.brand,
            borderRadius: BorderRadius.circular(999),
            boxShadow: const [
              BoxShadow(color: Color(0x96FA3F5E), blurRadius: 8)
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              step(LucideIcons.minus,
                  () => store.updateQuantity(item.id, qty - 1)),
              Text('$qty',
                  style: GoogleFonts.manrope(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white)),
              step(
                LucideIcons.plus,
                qty >= max
                    ? null
                    : () => store.updateQuantity(item.id, qty + 1),
              ),
            ],
          ),
        );
      },
    );
  }
}
