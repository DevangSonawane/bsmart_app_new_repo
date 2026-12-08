// "My Vouchers" (Figma Mobile › "Coupons", node 960:25277).
//
// There is no coupon/voucher API yet, so the list shows an honest empty
// state under the banner instead of sample tickets.
import 'package:flutter/material.dart';

import 'shared/marketplace_creator_page.dart' show MkTopBar;
import 'shared/marketplace_detail_cards.dart';
import 'shared/marketplace_detail_widgets.dart';

class StoreVouchersPage extends StatelessWidget {
  const StoreVouchersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MkDetail.pageBg,
      body: Column(
        children: [
          const MkTopBar(title: 'My Vouchers'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  height: 106,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFCE6BC),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -3,
                        top: 2,
                        bottom: 0,
                        child: Image.asset(
                            'assets/store/marketplace/profile/voucher_gift.png',
                            fit: BoxFit.contain),
                      ),
                      Positioned(
                        right: 44,
                        bottom: 4,
                        width: 27,
                        height: 27,
                        child: Image.asset(
                            'assets/store/marketplace/profile/voucher_percent.png'),
                      ),
                      Positioned(
                        left: 16,
                        top: 18,
                        right: 100,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Discount Coupon Just for you',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: mkSegoe(20, weight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Text(
                                'Discover special offers and vouchers to make every purchase more rewarding.',
                                style: mkSegoe(14,
                                    color: const Color(0xFF272B36),
                                    height: 1.4)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 40),
                const Icon(Icons.local_offer_outlined,
                    size: 48, color: Color(0xFF989CAB)),
                const SizedBox(height: 12),
                Text('No vouchers right now',
                    textAlign: TextAlign.center,
                    style: mkSegoe(18, weight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(
                    'Vouchers you earn will appear here, ready to apply at checkout.',
                    textAlign: TextAlign.center,
                    style: mkSegoe(14, color: const Color(0xFF555964))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
