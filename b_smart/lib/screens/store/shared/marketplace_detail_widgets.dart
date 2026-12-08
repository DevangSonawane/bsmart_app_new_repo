// Building blocks shared by the redesigned detail screens (Figma "Product
// details", "Service details", "Reviews & Ratings", "FAQ").
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'marketplace_figma_home.dart';
import 'store_shared_widgets.dart';

abstract final class MkDetail {
  static const pageBg = Color(0xFFF1F5F5);
  static const line = Color(0xFFC5CAD7);
  static const text2 = Color(0xFF272B36);
  static const grey = Color(0xFF555964);
  static const grey2 = Color(0xFF747883);
  static const star = Color(0xFFFFAC38);
}

/// White full-width section on the grey page background.
class MkWhiteSection extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const MkWhiteSection({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: Colors.white,
        padding: padding,
        child: child,
      );
}

Color? mkParseColor(String value) {
  const named = <String, int>{
    'black': 0xFF000000,
    'white': 0xFFFFFFFF,
    'silver': 0xFFD2D2D2,
    'grey': 0xFF9E9E9E,
    'gray': 0xFF9E9E9E,
    'red': 0xFFE53935,
    'blue': 0xFF1E88E5,
    'navy': 0xFF1A237E,
    'green': 0xFF43A047,
    'yellow': 0xFFFDD835,
    'light yellow': 0xFFF9EE99,
    'orange': 0xFFFB8C00,
    'pink': 0xFFF48FB1,
    'purple': 0xFF8E24AA,
    'brown': 0xFF6D4C41,
    'beige': 0xFFF5F5DC,
    'gold': 0xFFD4AF37,
    'maroon': 0xFF800000,
  };
  final lower = value.trim().toLowerCase();
  if (named.containsKey(lower)) return Color(named[lower]!);
  var hex = lower.replaceFirst('#', '');
  if (hex.length == 3) hex = hex.split('').map((c) => '$c$c').join();
  if (hex.length == 6) {
    final parsed = int.tryParse(hex, radix: 16);
    if (parsed != null) return Color(0xFF000000 | parsed);
  }
  if (hex.length == 8) {
    final parsed = int.tryParse(hex, radix: 16);
    if (parsed != null) return Color(parsed);
  }
  return null;
}

// ─────────────────────────── Small pieces ───────────────────────────

class MkStars extends StatelessWidget {
  final double rating;
  final double size;
  const MkStars({super.key, required this.rating, this.size = 18});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            rating >= i
                ? Icons.star_rounded
                : rating >= i - 0.5
                    ? Icons.star_half_rounded
                    : Icons.star_outline_rounded,
            size: size,
            color: rating >= i - 0.5 ? MkDetail.star : MkDetail.grey2,
          ),
      ],
    );
  }
}

class MkPillTag extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;
  const MkPillTag({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: GoogleFonts.notoSans(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: foreground,
          ),
        ),
      );
}

/// Outlined pill with a pink sparkle (product highlights).
class MkHighlightChip extends StatelessWidget {
  final String label;
  const MkHighlightChip({super.key, required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(10, 9, 12, 9),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: MkDetail.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.sparkle, size: 14, color: MkColors.brand),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.notoSans(fontSize: 12, color: MkDetail.text2),
              ),
            ),
          ],
        ),
      );
}

/// Outlined info badge (Dispatched in…, Secure checkout…).
class MkInfoBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  const MkInfoBadge({super.key, required this.icon, required this.label});

  @override
  Widget build(BuildContext context) => Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: MkDetail.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: MkColors.brand),
            const SizedBox(width: 9),
            Text(
              label,
              style: GoogleFonts.notoSans(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: MkDetail.text2,
              ),
            ),
          ],
        ),
      );
}

class MkPrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool outlined;
  final bool busy;

  /// Icon after the label (e.g. a chevron on "Proceed").
  final IconData? trailingIcon;
  const MkPrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.trailingIcon,
    this.outlined = false,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !busy;
    final fg =
        outlined ? (enabled ? MkColors.brand : MkDetail.grey2) : Colors.white;
    return SizedBox(
      height: 48,
      width: double.infinity,
      child: Material(
        color: outlined
            ? Colors.white
            : (enabled ? MkColors.brand : const Color(0xFFE0E0E0)),
        shape: StadiumBorder(
          side: outlined
              ? BorderSide(
                  color: enabled ? MkColors.brand : MkDetail.line, width: 1.5)
              : BorderSide.none,
        ),
        child: InkWell(
          onTap: enabled ? onTap : null,
          customBorder: const StadiumBorder(),
          child: Center(
            child: busy
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: 20, color: fg),
                        const SizedBox(width: 10),
                      ],
                      Text(
                        label,
                        style: GoogleFonts.roboto(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: enabled || outlined
                              ? fg
                              : const Color(0xFF8A8A8A),
                        ),
                      ),
                      if (trailingIcon != null) ...[
                        const SizedBox(width: 8),
                        Icon(trailingIcon, size: 20, color: fg),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Grey row showing the delivery address with a pink check (tap to change).
class MkAddressRow extends StatelessWidget {
  final String? label;
  final VoidCallback onTap;
  const MkAddressRow({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: MkDetail.pageBg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: MkColors.brand.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(LucideIcons.check,
                    size: 12, color: MkColors.brand),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  (label ?? '').trim().isEmpty
                      ? 'Add a delivery address'
                      : label!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.notoSans(fontSize: 14, color: MkColors.ink),
                ),
              ),
              const Icon(LucideIcons.chevronDown,
                  size: 20, color: MkColors.brand),
            ],
          ),
        ),
      );
}

/// "Quantity [− n +] price" box.
class MkQuantityBox extends StatelessWidget {
  final int quantity;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  final String total;
  const MkQuantityBox({
    super.key,
    required this.quantity,
    required this.onMinus,
    required this.onPlus,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    Widget step(IconData icon, VoidCallback? onTap) => GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon,
                size: 16, color: onTap == null ? MkDetail.line : MkDetail.grey),
          ),
        );
    return Container(
      height: 50,
      padding: const EdgeInsets.fromLTRB(9, 0, 5, 0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: MkDetail.line),
      ),
      child: Row(
        children: [
          Text('Quantity',
              style: GoogleFonts.notoSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: MkColors.ink)),
          const SizedBox(width: 8),
          Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              color: MkDetail.pageBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                step(LucideIcons.minus, onMinus),
                Text('$quantity',
                    style: GoogleFonts.notoSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: MkColors.ink)),
                step(LucideIcons.plus, onPlus),
              ],
            ),
          ),
          const Spacer(),
          Text(total,
              style: GoogleFonts.notoSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: MkDetail.text2)),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

// ─────────────────────────── Tabs, accordion ───────────────────────────

class MkUnderlineTabs extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;
  const MkUnderlineTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: MkDetail.line)),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                GestureDetector(
                  onTap: () => onSelected(i),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    height: 43,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          width: 4,
                          color: i == selected
                              ? const Color(0xFFFA3F5E)
                              : Colors.transparent,
                        ),
                      ),
                    ),
                    child: Text(
                      labels[i],
                      style: GoogleFonts.notoSans(
                        fontSize: 14,
                        fontWeight:
                            i == selected ? FontWeight.w500 : FontWeight.w400,
                        color: i == selected ? MkColors.ink : MkDetail.text2,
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

class MkAccordionEntry {
  final String title;
  final Map<String, String> rows;
  final String? body;
  const MkAccordionEntry(this.title, {this.rows = const {}, this.body});
}

/// Bordered list of expandable sections with key/value rows or text.
class MkAccordion extends StatefulWidget {
  final List<MkAccordionEntry> entries;
  final bool filled;
  const MkAccordion({super.key, required this.entries, this.filled = false});

  @override
  State<MkAccordion> createState() => _MkAccordionState();
}

class _MkAccordionState extends State<MkAccordion> {
  final Set<int> _open = {};

  @override
  Widget build(BuildContext context) {
    final entries = widget.entries;
    Widget tile(int i) {
      final e = entries[i];
      final open = _open.contains(i);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => open ? _open.remove(i) : _open.add(i)),
            child: SizedBox(
              height: 44,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      e.title,
                      style: GoogleFonts.notoSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: MkColors.ink,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: const Icon(LucideIcons.chevronDown,
                        size: 20, color: MkColors.ink),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: !open
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 0, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (e.body != null)
                          Text(e.body!,
                              style: GoogleFonts.notoSans(
                                  fontSize: 14,
                                  color: MkDetail.text2,
                                  height: 1.45)),
                        for (final r in e.rows.entries)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 165,
                                  child: Text(r.key,
                                      style: GoogleFonts.notoSans(
                                          fontSize: 14, color: MkDetail.text2)),
                                ),
                                Expanded(
                                  child: Text(r.value,
                                      style: GoogleFonts.notoSans(
                                          fontSize: 14, color: MkColors.ink)),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      );
    }

    if (widget.filled) {
      // FAQ style: separate grey cards.
      return Column(
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: MkDetail.pageBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: tile(i),
            ),
          ],
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MkDetail.line),
      ),
      child: Column(
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: MkDetail.line),
            tile(i),
          ],
        ],
      ),
    );
  }
}

/// Description with a "Read more" toggle.
class MkReadMoreText extends StatefulWidget {
  final String text;
  const MkReadMoreText({super.key, required this.text});

  @override
  State<MkReadMoreText> createState() => _MkReadMoreTextState();
}

class _MkReadMoreTextState extends State<MkReadMoreText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final style =
        GoogleFonts.notoSans(fontSize: 14, color: MkDetail.text2, height: 1.43);
    return LayoutBuilder(builder: (context, c) {
      final tp = TextPainter(
        text: TextSpan(text: widget.text, style: style),
        maxLines: 7,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: c.maxWidth);
      final overflows = tp.didExceedMaxLines;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.text,
            maxLines: _expanded ? null : 7,
            overflow: _expanded ? null : TextOverflow.ellipsis,
            style: style,
          ),
          if (overflows)
            TextButton(
              onPressed: () => setState(() => _expanded = !_expanded),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                foregroundColor: MkColors.brand,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_expanded ? 'Read less' : 'Read more',
                      style: GoogleFonts.notoSans(
                          fontSize: 16, fontWeight: FontWeight.w500)),
                  const SizedBox(width: 6),
                  Icon(_expanded
                      ? LucideIcons.chevronUp
                      : LucideIcons.chevronDown),
                ],
              ),
            ),
        ],
      );
    });
  }
}

// ─────────────────────────── Reviews ───────────────────────────

class MkReview {
  final String name;
  final String avatarUrl;
  final String subtitle;
  final double rating;
  final List<String> tags;
  final String text;
  final List<String> photos;
  const MkReview({
    required this.name,
    required this.avatarUrl,
    required this.subtitle,
    required this.rating,
    required this.tags,
    required this.text,
    required this.photos,
  });

  /// Reads reviews embedded on a listing, when the backend includes them.
  static List<MkReview> fromRaw(Map<String, dynamic> raw) {
    for (final key in const [
      'reviews_list',
      'top_reviews',
      'reviewsList',
      'reviews'
    ]) {
      final v = raw[key];
      if (v is! List) continue;
      final out = <MkReview>[];
      for (final e in v) {
        if (e is! Map) continue;
        final m = e.map((k, v) => MapEntry(k.toString(), v));
        final user = m['user'] is Map
            ? (m['user'] as Map).map((k, v) => MapEntry(k.toString(), v))
            : const <String, dynamic>{};
        String s(Map<String, dynamic> src, List<String> keys) {
          for (final k in keys) {
            final x = src[k]?.toString().trim() ?? '';
            if (x.isNotEmpty) return x;
          }
          return '';
        }

        final photos = <String>[];
        final rawPhotos = m['images'] ?? m['photos'];
        if (rawPhotos is List) {
          for (final p in rawPhotos) {
            final url = p is Map
                ? (p['fileUrl'] ?? p['url'] ?? '').toString()
                : p.toString();
            if (url.startsWith('http')) photos.add(url);
          }
        }
        out.add(MkReview(
          name: s(user, const ['full_name', 'name', 'username']).isNotEmpty
              ? s(user, const ['full_name', 'name', 'username'])
              : (s(m, const ['name', 'user_name']).isEmpty
                  ? 'Customer'
                  : s(m, const ['name', 'user_name'])),
          avatarUrl: s(user, const ['avatar_url', 'avatarUrl']),
          subtitle: s(m, const ['variant', 'title', 'item_name']),
          rating: double.tryParse('${m['rating'] ?? ''}') ?? 0,
          tags: (m['tags'] is List)
              ? (m['tags'] as List).map((e) => e.toString()).toList()
              : const [],
          text: s(m, const ['comment', 'text', 'review', 'body']),
          photos: photos,
        ));
      }
      if (out.isNotEmpty) return out;
    }
    return const [];
  }
}

/// Rating breakdown `{5: pct, 4: pct…}` when the listing provides one.
Map<int, double> mkRatingBreakdown(Map<String, dynamic> raw) {
  for (final key in const [
    'rating_breakdown',
    'ratingBreakdown',
    'rating_distribution'
  ]) {
    final v = raw[key];
    if (v is Map) {
      final out = <int, double>{};
      var total = 0.0;
      for (final e in v.entries) {
        final star = int.tryParse(e.key.toString());
        final n = double.tryParse('${e.value}');
        if (star != null && n != null) {
          out[star] = n;
          total += n;
        }
      }
      if (out.isNotEmpty && total > 0) {
        // Accept counts or percentages.
        return {for (final e in out.entries) e.key: e.value / total};
      }
    }
  }
  return const {};
}

class MkRatingsSummary extends StatelessWidget {
  final double rating;
  final int reviewsCount;
  final Map<int, double> breakdown;
  const MkRatingsSummary({
    super.key,
    required this.rating,
    required this.reviewsCount,
    required this.breakdown,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Ratings & Reviews',
            style: GoogleFonts.notoSans(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: MkColors.ink)),
        const SizedBox(height: 4),
        Text('Verified customer ratings and feedback for this product.',
            style: GoogleFonts.notoSans(fontSize: 12, color: MkDetail.text2)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
          decoration: BoxDecoration(
            color: MkDetail.pageBg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Text(rating.toStringAsFixed(1),
                  style: GoogleFonts.notoSans(
                      fontSize: 52,
                      fontWeight: FontWeight.w700,
                      color: MkColors.ink)),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  MkStars(rating: rating, size: 22),
                  const SizedBox(height: 4),
                  Text('($reviewsCount Reviews)',
                      style: GoogleFonts.notoSans(
                          fontSize: 14, color: MkDetail.text2)),
                ],
              ),
            ],
          ),
        ),
        if (breakdown.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (var star = 5; star >= 1; star--)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  SizedBox(
                    width: 12,
                    child: Text('$star',
                        style: GoogleFonts.notoSans(
                            fontSize: 14, color: MkColors.ink)),
                  ),
                  const Icon(Icons.star_rounded,
                      size: 16, color: MkDetail.star),
                  const SizedBox(width: 6),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: breakdown[star] ?? 0,
                        minHeight: 8,
                        backgroundColor: const Color(0xFFE6E8EC),
                        color: MkDetail.star,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 36,
                    child: Text('${((breakdown[star] ?? 0) * 100).round()}%',
                        textAlign: TextAlign.right,
                        style: GoogleFonts.notoSans(
                            fontSize: 14, color: MkDetail.text2)),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class MkReviewCard extends StatelessWidget {
  final MkReview review;
  const MkReviewCard({super.key, required this.review});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
              color: MkColors.shadow, blurRadius: 10, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipOval(
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: review.avatarUrl.isEmpty
                      ? ColoredBox(
                          color: const Color(0xFF1B1F4A),
                          child: Center(
                            child: Text(
                              review.name.characters.first.toUpperCase(),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700),
                            ),
                          ),
                        )
                      : StoreItemImage(
                          imageUrl: review.avatarUrl,
                          icon: LucideIcons.user,
                          fit: BoxFit.cover,
                          debugLabel: 'mk-review-avatar',
                        ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(review.name,
                        style: GoogleFonts.notoSans(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: MkColors.ink)),
                    if (review.subtitle.isNotEmpty)
                      Text(review.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.notoSans(
                              fontSize: 12, color: MkColors.ink)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text.rich(TextSpan(children: [
                    TextSpan(
                        text: review.rating.toStringAsFixed(1),
                        style: GoogleFonts.notoSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: MkColors.ink)),
                    TextSpan(
                        text: '/5',
                        style: GoogleFonts.notoSans(
                            fontSize: 16, color: MkDetail.grey)),
                  ])),
                  MkStars(rating: review.rating, size: 18),
                ],
              ),
            ],
          ),
          if (review.tags.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in review.tags)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE3E7EF),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(t,
                        style: GoogleFonts.notoSans(
                            fontSize: 12, color: MkDetail.text2)),
                  ),
              ],
            ),
          ],
          if (review.text.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(review.text,
                style: GoogleFonts.notoSans(
                    fontSize: 14, color: MkDetail.text2, height: 1.43)),
          ],
          if (review.photos.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 50,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: review.photos.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, i) => ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 72,
                    child: StoreItemImage(
                      imageUrl: review.photos[i],
                      icon: LucideIcons.image,
                      fit: BoxFit.cover,
                      debugLabel: 'mk-review-photo',
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Ratings tab body: summary, filter chips, reviews (or an empty state).
class MkReviewsSection extends StatefulWidget {
  final double rating;
  final int reviewsCount;
  final Map<int, double> breakdown;
  final List<MkReview> reviews;
  final VoidCallback? onReadAll;
  const MkReviewsSection({
    super.key,
    required this.rating,
    required this.reviewsCount,
    required this.breakdown,
    required this.reviews,
    this.onReadAll,
  });

  @override
  State<MkReviewsSection> createState() => _MkReviewsSectionState();
}

class _MkReviewsSectionState extends State<MkReviewsSection> {
  bool _withPhotos = false;

  @override
  Widget build(BuildContext context) {
    final shown = _withPhotos
        ? widget.reviews.where((r) => r.photos.isNotEmpty).toList()
        : widget.reviews;
    Widget chip(String label, bool selected, VoidCallback onTap) =>
        GestureDetector(
          onTap: onTap,
          child: Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: selected
                  ? MkColors.brand.withValues(alpha: 0.25)
                  : Colors.white,
              shape: StadiumBorder(
                side:
                    BorderSide(color: selected ? MkColors.brand : MkColors.ink),
              ),
            ),
            child: Text(label,
                style: GoogleFonts.notoSans(fontSize: 14, color: MkColors.ink)),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MkRatingsSummary(
          rating: widget.rating,
          reviewsCount: widget.reviewsCount,
          breakdown: widget.breakdown,
        ),
        const SizedBox(height: 12),
        const Divider(height: 1, color: MkDetail.line),
        const SizedBox(height: 16),
        if (widget.reviews.isEmpty)
          const StoreEmptyState(
            icon: LucideIcons.messageSquare,
            title: 'No reviews yet',
            body: 'Customer reviews will appear here once this is rated.',
          )
        else ...[
          Row(
            children: [
              chip('All', !_withPhotos,
                  () => setState(() => _withPhotos = false)),
              const SizedBox(width: 10),
              chip('With photos', _withPhotos,
                  () => setState(() => _withPhotos = true)),
            ],
          ),
          const SizedBox(height: 16),
          for (final r in shown.take(3)) ...[
            MkReviewCard(review: r),
            const SizedBox(height: 16),
          ],
          if (widget.onReadAll != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: widget.onReadAll,
                style: TextButton.styleFrom(
                    padding: EdgeInsets.zero, foregroundColor: MkColors.brand),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Read all reviews',
                        style: GoogleFonts.notoSans(
                            fontSize: 16, fontWeight: FontWeight.w500)),
                    const SizedBox(width: 6),
                    const Icon(LucideIcons.chevronRight, size: 20),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}

// ─────────────────────────── FAQ ───────────────────────────

List<MkAccordionEntry> mkFaqsFromRaw(Map<String, dynamic> raw) {
  for (final key in const ['faqs', 'faq', 'FAQs']) {
    final v = raw[key];
    if (v is! List) continue;
    final out = <MkAccordionEntry>[];
    for (final e in v) {
      if (e is! Map) continue;
      final q = (e['question'] ?? e['q'] ?? '').toString().trim();
      final a = (e['answer'] ?? e['a'] ?? '').toString().trim();
      if (q.isNotEmpty) {
        out.add(MkAccordionEntry(q, body: a.isEmpty ? null : a));
      }
    }
    if (out.isNotEmpty) return out;
  }
  return const [];
}

class MkFaqSection extends StatelessWidget {
  final List<MkAccordionEntry> faqs;
  const MkFaqSection({super.key, required this.faqs});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Frequently Asked questions',
            style: GoogleFonts.notoSans(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: MkColors.ink)),
        const SizedBox(height: 16),
        if (faqs.isEmpty)
          const StoreEmptyState(
            icon: LucideIcons.circleHelp,
            title: 'No questions yet',
            body: 'The seller has not added FAQs for this listing.',
          )
        else
          MkAccordion(entries: faqs, filled: true),
      ],
    );
  }
}

/// Readable label for a colour option. Sellers sometimes save hex codes
/// ("#8B5E3C"); those are shown as the nearest common colour name.
String mkColorLabel(String value) {
  final v = value.trim();
  if (!v.startsWith('#')) return v;
  final c = mkParseColor(v);
  if (c == null) return v;
  const names = <String, int>{
    'Black': 0xFF000000, 'White': 0xFFFFFFFF, 'Off white': 0xFFF2F0EB,
    'Grey': 0xFF9E9E9E, 'Silver': 0xFFC0C0C0, 'Charcoal': 0xFF36454F,
    'Red': 0xFFE53935, 'Maroon': 0xFF800000, 'Pink': 0xFFF48FB1,
    'Orange': 0xFFFB8C00, 'Yellow': 0xFFFDD835, 'Light yellow': 0xFFF9EE99,
    'Gold': 0xFFD4AF37, 'Beige': 0xFFF5F5DC, 'Brown': 0xFF8B5E3C,
    'Tan': 0xFFD2B48C, 'Green': 0xFF43A047, 'Olive': 0xFF808000,
    'Teal': 0xFF008080, 'Blue': 0xFF1E88E5, 'Light blue': 0xFF90CAF9,
    'Navy': 0xFF1A237E, 'Purple': 0xFF8E24AA, 'Lavender': 0xFFB39DDB, //
  };
  double dist(Color a, Color b) {
    final dr = a.r - b.r, dg = a.g - b.g, db = a.b - b.b;
    return dr * dr + dg * dg + db * db;
  }

  var best = v;
  var bestD = double.infinity;
  for (final e in names.entries) {
    final d = dist(c, Color(e.value));
    if (d < bestD) {
      bestD = d;
      best = e.key;
    }
  }
  return best;
}
