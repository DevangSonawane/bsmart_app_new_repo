// Card-based building blocks of the Dec 2026 Product / Service details
// redesign (Figma Mobile › "Product details", node 992:26663).
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'marketplace_figma_home.dart' show MkColors;
import '../store_models.dart';
import '../store_wishlist.dart';
import 'marketplace_people_section.dart';
import 'store_shared_widgets.dart';
import 'marketplace_font.dart';

const String _icons = 'assets/store/marketplace/detail';

/// Figma sets these screens in Segoe UI; Noto Sans stands in.
TextStyle mkSegoe(double size,
        {FontWeight weight = FontWeight.w400,
        Color color = Colors.black,
        double? height,
        TextDecoration? decoration,
        TextDecorationStyle? decorationStyle}) =>
    mkFont(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      decoration: decoration,
      decorationStyle: decorationStyle,
    );

/// White rounded card with the soft all-round shadow used on every block.
class MkCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double shadowBlur;
  const MkCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(8),
    // One soft shadow on every detail block, the one the colour selection
    // card had (audit 2026-12-10).
    this.shadowBlur = 2.5,
  });

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(color: const Color(0x33000000), blurRadius: shadowBlur),
          ],
        ),
        child: child,
      );
}

/// "Color: Black" card with 65×93 image tiles (node 992:27140).
class MkThumbStripCard extends StatelessWidget {
  /// Caption key, e.g. "Color". Hidden when null.
  final String? label;
  final String? value;
  final List<MkThumb> thumbs;
  final int selected;
  final ValueChanged<int> onSelected;

  const MkThumbStripCard({
    super.key,
    required this.thumbs,
    required this.selected,
    required this.onSelected,
    this.label,
    this.value,
  });

  @override
  Widget build(BuildContext context) {
    return MkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label != null) ...[
            Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: '$label: ',
                    style: mkSegoe(12,
                        color: const Color(0xFF272B36), height: 1.4)),
                TextSpan(text: value ?? '', style: mkSegoe(12, height: 1.4)),
              ]),
            ),
            const SizedBox(height: 8),
          ],
          SizedBox(
            height: 99,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: thumbs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, i) {
                final t = thumbs[i];
                final on = i == selected;
                return Semantics(
                  button: true,
                  selected: on,
                  label: t.semanticLabel,
                  child: GestureDetector(
                    onTap: () => onSelected(i),
                    child: Container(
                      width: 65,
                      height: 93,
                      margin: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: on
                            ? Border.all(color: MkColors.brand, width: 2)
                            : null,
                        boxShadow: const [
                          BoxShadow(
                              color: Color(0x40000000),
                              blurRadius: 5,
                              offset: Offset(0, 2)),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(on ? 6 : 8),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            StoreItemImage(
                              imageUrl: t.imageUrl,
                              icon: LucideIcons.image,
                              fit: BoxFit.cover,
                              debugLabel: 'mk-thumb-strip',
                            ),
                            if (t.swatch != null)
                              Positioned(
                                left: 5,
                                bottom: 5,
                                child: Container(
                                  width: 14,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    color: t.swatch,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: Colors.white, width: 1.5),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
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

class MkThumb {
  final String imageUrl;
  final String semanticLabel;

  /// Small colour dot on the tile, so colour variants stay tellable apart
  /// when the listing has no per-colour photos.
  final Color? swatch;
  const MkThumb(this.imageUrl, this.semanticLabel, {this.swatch});
}

/// One option row of "Select Variant" (node 992:27183).
class MkVariantOption {
  final String label;
  final String price;
  final String imageUrl;
  final bool enabled;
  const MkVariantOption(this.label, this.price, this.imageUrl,
      {this.enabled = true});
}

/// "Select Variant" list + quantity row (node 992:27196).
class MkVariantCard extends StatelessWidget {
  final String title;
  final List<MkVariantOption> options;
  final int? selected;
  final ValueChanged<int> onSelected;
  final int quantity;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  /// Bold text at the right end of the quantity row.
  final String trailing;

  const MkVariantCard({
    super.key,
    required this.title,
    required this.options,
    required this.selected,
    required this.onSelected,
    required this.quantity,
    required this.onMinus,
    required this.onPlus,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return MkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (options.isNotEmpty) ...[
            Text(title,
                style: mkSegoe(18, weight: FontWeight.w600, height: 1.45)),
            const SizedBox(height: 12),
            for (var i = 0; i < options.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              _VariantRow(
                option: options[i],
                selected: i == selected,
                onTap: options[i].enabled ? () => onSelected(i) : null,
              ),
            ],
            const SizedBox(height: 20),
          ],
          Row(
            children: [
              Text('Quantity', style: mkSegoe(16, height: 1.4)),
              const SizedBox(width: 8),
              Container(
                width: 95,
                height: 38,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _StepButton(icon: 'minus', onTap: onMinus),
                    Text('$quantity', style: mkSegoe(16)),
                    _StepButton(icon: 'plus', onTap: onPlus),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  trailing,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: mkSegoe(18, weight: FontWeight.w600, height: 1.45),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  final String icon;
  final VoidCallback? onTap;
  const _StepButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => InkResponse(
        onTap: onTap,
        radius: 18,
        child: SizedBox(
          width: 28,
          height: 28,
          child: Center(
            child: Opacity(
              opacity: onTap == null ? 0.35 : 1,
              child:
                  SvgPicture.asset('$_icons/$icon.svg', width: 12, height: 12),
            ),
          ),
        ),
      );
}

class _VariantRow extends StatelessWidget {
  final MkVariantOption option;
  final bool selected;
  final VoidCallback? onTap;
  const _VariantRow(
      {required this.option, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: option.enabled ? 1 : 0.45,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: selected ? const Color(0x1AFA3F5E) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: selected ? MkColors.brand : const Color(0xFFCACACA)),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 52,
                  height: 52,
                  child: StoreItemImage(
                    imageUrl: option.imageUrl,
                    icon: LucideIcons.package,
                    fit: BoxFit.cover,
                    debugLabel: 'mk-variant-thumb',
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(option.label,
                        style: mkSegoe(16,
                            weight: FontWeight.w600,
                            color: const Color(0xFF272B36),
                            height: 1.45)),
                    const SizedBox(height: 4),
                    Text(option.enabled ? option.price : 'Out of stock',
                        style: mkSegoe(14)),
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

/// Delivery address strip + three trust badges (node 1111:22663).
class MkDeliveryCard extends StatelessWidget {
  final String? address;
  final VoidCallback onChange;
  final List<(String icon, String label)> badges;

  const MkDeliveryCard({
    super.key,
    required this.address,
    required this.onChange,
    required this.badges,
  });

  static const truck = 'truck';
  static const shield = 'shield';
  static const replacement = 'replacement';

  @override
  Widget build(BuildContext context) {
    return MkCard(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: SizedBox(
              height: 30,
              child: Row(
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Color(0x26FA3F5E),
                      shape: BoxShape.circle,
                    ),
                    child: SvgPicture.asset('$_icons/check.svg'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      address ?? 'Add a delivery address',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: mkSegoe(14, height: 20 / 14),
                    ),
                  ),
                  const SizedBox(width: 24),
                  GestureDetector(
                    onTap: onChange,
                    behavior: HitTestBehavior.opaque,
                    child: Text(
                      address == null ? 'Add' : 'Change',
                      style: GoogleFonts.roboto(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: MkColors.brand),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (badges.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFC5CAD7)),
              ),
              child: IntrinsicHeight(
                child: Row(
                  children: [
                    for (var i = 0; i < badges.length; i++) ...[
                      if (i > 0) ...[
                        const VerticalDivider(
                            width: 1, thickness: 1, color: Color(0xFFC5CAD7)),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Column(
                          children: [
                            SvgPicture.asset('$_icons/${badges[i].$1}.svg',
                                width: 24, height: 24),
                            const SizedBox(height: 7),
                            SizedBox(
                              width: 80,
                              child: Text(
                                badges[i].$2,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: mkSegoe(12,
                                    color: const Color(0xFF272B36),
                                    height: 1.45),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Highlight chip: white pill, pink outline, sparkle icon (node 992:26694).
class MkSparkChip extends StatelessWidget {
  final String label;
  const MkSparkChip({super.key, required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: MkColors.brand),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset('$_icons/sparkle.svg', width: 16, height: 16),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.roboto(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF272B36)),
              ),
            ),
          ],
        ),
      );
}

/// Fixed bottom bar with an outlined and a filled 48pt pill (node 992:27326).
class MkStickyActionBar extends StatelessWidget {
  final String secondaryLabel;
  final VoidCallback? onSecondary;
  final String primaryLabel;
  final VoidCallback? onPrimary;

  const MkStickyActionBar({
    super.key,
    required this.secondaryLabel,
    required this.onSecondary,
    required this.primaryLabel,
    required this.onPrimary,
  });

  @override
  Widget build(BuildContext context) {
    Widget pill(String label, VoidCallback? onTap, bool filled) {
      final enabled = onTap != null;
      final color = enabled ? MkColors.brand : const Color(0xFFC5CAD7);
      return Expanded(
        child: Material(
          color: filled ? color : Colors.white,
          shape: StadiumBorder(
            side:
                filled ? BorderSide.none : BorderSide(color: color, width: 1.5),
          ),
          child: InkWell(
            onTap: onTap,
            customBorder: const StadiumBorder(),
            child: SizedBox(
              height: 48,
              child: Center(
                child: Text(
                  label,
                  style: GoogleFonts.roboto(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: filled ? Colors.white : color,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
              color: Color(0x1A000000), blurRadius: 6, offset: Offset(0, -2)),
        ],
      ),
      padding: EdgeInsets.fromLTRB(
          16, 8, 16, 8 + MediaQuery.of(context).padding.bottom),
      child: Row(
        children: [
          pill(secondaryLabel, onSecondary, false),
          const SizedBox(width: 8),
          pill(primaryLabel, onPrimary, true),
        ],
      ),
    );
  }
}

/// Full-bleed swipe gallery with back / wishlist / share and a frosted
/// progress track (Figma "Product details" + "Service details" heroes).
class MkDetailGallery extends StatelessWidget {
  final List<String> images;

  /// Null hides the wishlist heart (services have no wishlist).
  final String? productId;
  final IconData placeholderIcon;
  final PageController controller;
  final int index;
  final ValueChanged<int> onPageChanged;
  final VoidCallback onBack;
  final VoidCallback onShare;
  const MkDetailGallery({
    super.key,
    required this.images,
    this.productId,
    this.placeholderIcon = LucideIcons.package,
    required this.controller,
    required this.index,
    required this.onPageChanged,
    required this.onBack,
    required this.onShare,
  });

  Widget _circle(Widget child, VoidCallback onTap, {bool outlined = false}) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: outlined ? Border.all(color: MkColors.brand) : null,
          ),
          child: Center(child: child),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final count = images.isEmpty ? 1 : images.length;
    // Figma 992:28300 hero: 8pt bottom-left / bottom-right corners.
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
      child: SizedBox(
        height: 360,
        child: Stack(
          children: [
            Positioned.fill(
              child: images.isEmpty
                  ? StoreItemImage(
                      imageUrl: '',
                      icon: placeholderIcon,
                      fit: BoxFit.cover,
                    )
                  : PageView.builder(
                      controller: controller,
                      itemCount: images.length,
                      onPageChanged: onPageChanged,
                      itemBuilder: (context, i) => StoreItemImage(
                        imageUrl: images[i],
                        icon: placeholderIcon,
                        fit: BoxFit.cover,
                        debugLabel: 'mk-detail-gallery',
                      ),
                    ),
            ),
            Positioned(
              left: 16,
              top: 16,
              child: Semantics(
                button: true,
                label: 'Back',
                child: _circle(
                  SvgPicture.asset('assets/store/marketplace/header/back.svg',
                      width: 20, height: 20),
                  onBack,
                  outlined: true,
                ),
              ),
            ),
            if (productId != null)
              Positioned(
                right: 72,
                top: 16,
                child: WishlistHeartButton(
                    productId: productId!, size: 40, iconSize: 22),
              ),
            Positioned(
              right: 16,
              top: 16,
              child: Semantics(
                button: true,
                label: 'Share',
                child: _circle(
                    const Icon(LucideIcons.share2,
                        size: 22, color: Colors.black),
                    onShare),
              ),
            ),
            if (count > 1)
              Positioned(
                left: 4,
                right: 4,
                bottom: 4,
                child: LayoutBuilder(builder: (context, c) {
                  final inner = c.maxWidth - 2;
                  final thumbW = (inner / count).clamp(24.0, 73.0);
                  final left = (inner - thumbW) * (index / (count - 1));
                  return Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Stack(
                      children: [
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 200),
                          left: 1 + left,
                          top: 1,
                          bottom: 1,
                          width: thumbW,
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(80),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
          ],
        ),
      ),
    );
  }
}

MkCreator? mkCreatorOfItem(StoreMockCatalogItem item) {
  final id = mkOwnerIdOf(item.raw);
  if (id.isEmpty) return null;
  final store = StoreMockState.instance;
  for (final c in mkCreatorsFromCatalog(store.products, store.services)) {
    if (c.id == id) return c;
  }
  return null;
}

/// Figma "My cart" card header: seller avatar + name + role, type tag.
class MkSellerTagHeader extends StatelessWidget {
  final StoreMockCatalogItem? item;
  final String tag;
  const MkSellerTagHeader({super.key, required this.item, required this.tag});

  @override
  Widget build(BuildContext context) {
    final creator = item == null ? null : mkCreatorOfItem(item!);
    final tagBox = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      // Figma My cart "Tag": same blue chip as the other screens (audit).
      decoration: BoxDecoration(
        color: const Color(0xFFDAE5FD),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(tag,
          style: GoogleFonts.roboto(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF0852F2))),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (creator != null) ...[
              ClipOval(
                child: SizedBox(
                  width: 32,
                  height: 32,
                  child: StoreItemImage(
                    imageUrl: creator.avatarUrl,
                    icon: LucideIcons.user,
                    fit: BoxFit.cover,
                    debugLabel: 'mk-cart-seller',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(creator.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: mkSegoe(14, weight: FontWeight.w600)),
                    Text(creator.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: mkSegoe(12, color: MkColors.brand)),
                  ],
                ),
              ),
            ] else
              const Spacer(),
            tagBox,
          ],
        ),
        const SizedBox(height: 8),
        const Divider(height: 1, color: Color(0xFFD9D9D9)),
        const SizedBox(height: 16),
      ],
    );
  }
}
