import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'shared/marketplace_creator_page.dart';
import 'shared/store_shared_widgets.dart';
import 'shared/marketplace_detail_widgets.dart';
import 'visitor_product_detail_page.dart';

/// All reviews for a listing (Figma "Reviews & Ratings"). Reviews come from
/// the listing data when the backend includes them; the Phase 2 API has no
/// separate reviews endpoint yet, so nothing is invented here.
class VisitorProductReviewsPage extends StatelessWidget {
  final VisitorProductDetailData product;
  final String? ownerUserId;

  const VisitorProductReviewsPage({
    super.key,
    required this.product,
    this.ownerUserId,
  });

  @override
  Widget build(BuildContext context) {
    final raw = product.item.raw;
    final rating = double.tryParse(product.rating.trim()) ?? 0;
    final count =
        int.tryParse(product.reviews.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    final reviews = MkReview.fromRaw(raw);
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          const MkTopBar(title: 'Ratings & Reviews'),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                  16, 16, 16, MediaQuery.of(context).padding.bottom + 24),
              children: [
                MkRatingsSummary(
                  rating: rating,
                  reviewsCount: count,
                  breakdown: mkRatingBreakdown(raw),
                ),
                const SizedBox(height: 16),
                const Divider(height: 1, color: MkDetail.line),
                const SizedBox(height: 16),
                if (reviews.isEmpty)
                  const StoreEmptyState(
                    icon: LucideIcons.messageSquare,
                    title: 'No reviews yet',
                    body:
                        'Customer reviews will appear here once this product is rated.',
                  )
                else
                  for (final r in reviews) ...[
                    MkReviewCard(review: r),
                    const SizedBox(height: 16),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
