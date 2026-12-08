// Renders the Dec 2026 marketplace redesign widgets with sample data and
// writes PNG screenshots for a visual check against the Figma frames.
//
//   flutter test test/marketplace_redesign_shots_test.dart
//
// Output folder: $MK_SHOTS_DIR (defaults to build/mk_shots).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:b_smart/screens/store/shared/marketplace_bottom_nav.dart';
import 'package:b_smart/screens/store/shared/marketplace_detail_cards.dart';
import 'package:b_smart/screens/store/shared/marketplace_figma_home.dart';
import 'package:b_smart/screens/store/store_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    final bytes = File(p).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

StoreMockCatalogItem _item(String id, String title,
        {bool service = false, double price = 75000}) =>
    StoreMockCatalogItem(
      id: id,
      type: service ? StoreMockItemType.service : StoreMockItemType.product,
      title: title,
      category: service ? 'Repair' : 'Electronics',
      description: '',
      imageUrl: '',
      icon: service ? LucideIcons.wrench : LucideIcons.laptop,
      price: price,
      duration: service ? '60 min' : '',
      rating: '4.0',
      reviews: '344',
      raw: {
        'mrp': price * 1.0667,
        'created_at': DateTime.now().toIso8601String(),
        'seller': {'full_name': 'Marvin'},
      },
    );

void main() {
  final outDir = Platform.environment['MK_SHOTS_DIR'] ?? 'build/mk_shots';

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    const fonts =
        '/Users/devangsonawane/tools/flutter/bin/cache/artifacts/material_fonts';
    await _loadFont('Roboto', [
      '$fonts/Roboto-Regular.ttf',
      '$fonts/Roboto-Medium.ttf',
      '$fonts/Roboto-Bold.ttf',
    ]);
    // google_fonts falls back to the bare family name when it cannot fetch,
    // so register local stand-ins under those names.
    const sup = '/System/Library/Fonts/Supplemental';
    await _loadFont('NotoSans', ['$sup/Arial.ttf', '$sup/Arial Bold.ttf']);
    await _loadFont('MaterialIcons', ['$fonts/MaterialIcons-Regular.otf']);
    final lucide =
        Directory('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev')
            .listSync()
            .whereType<Directory>()
            .firstWhere((d) => d.path.contains('lucide_icons_flutter-3'));
    await _loadFont('packages/lucide_icons_flutter/Lucide',
        ['${lucide.path}/assets/lucide.ttf']);
    Directory(outDir).createSync(recursive: true);
  });

  Future<void> shoot(WidgetTester tester, String name, Widget body,
      {double height = 844}) async {
    const width = 402.0;
    tester.view.physicalSize = Size(width * 2, height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Roboto', useMaterial3: true),
        home: Scaffold(backgroundColor: const Color(0xFFF1F5F5), body: body),
      ),
    ));
    // Let asset images decode, then repaint.
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 800)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  testWidgets('nav + product cards', (tester) async {
    await shoot(
      tester,
      'nav_and_cards',
      Column(
        children: [
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    child: MkProductCard(
                        item: _item('p1',
                            'Lenovo 15.6" FHD Student Laptop Computers, Intel'))),
                const SizedBox(width: 16),
                Expanded(
                    child: MkProductCard(
                        item: _item('s1', 'Computer Flickering Repair',
                            service: true, price: 1800))),
              ],
            ),
          ),
          const Spacer(),
          MarketplaceBottomNav(
            items: const [
              MarketplaceNavEntry(
                  svgAsset: 'assets/store/marketplace/nav/home.svg',
                  label: 'Home'),
              MarketplaceNavEntry(
                  svgAsset: 'assets/store/marketplace/nav/shop.svg',
                  label: 'Creator'),
              MarketplaceNavEntry(svgAsset: null, label: ''),
              MarketplaceNavEntry(
                  svgAsset: 'assets/store/marketplace/nav/bag.svg',
                  label: 'Cart'),
              MarketplaceNavEntry(
                  svgAsset: 'assets/store/marketplace/nav/user.svg',
                  label: 'Profile'),
            ],
            selectedIndex: 0,
            onSelected: (_) {},
          ),
        ],
      ),
    );
  });

  testWidgets('tab hero banners', (tester) async {
    Widget hero(Color bg, Widget banner) => Container(
          color: bg,
          padding: const EdgeInsets.only(top: 16),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: MkSearchField(
                  controller: TextEditingController(), onChanged: (_) {}),
            ),
            banner,
          ]),
        );
    await shoot(
      tester,
      'heroes',
      ListView(children: [
        hero(
          const Color(0xFFF9F2C6),
          MkIllustratedBanner(
            title: 'Discover Your Next Favourite',
            body:
                'Shop unique finds, trending products and creator collections.',
            image: 'assets/store/marketplace/home/hero_products.webp',
            imageWidth: 202,
            imageHeight: 202,
            imageRight: 10,
            textTop: 25,
            onExplore: () {},
          ),
        ),
        hero(
          const Color(0xFFC7FBCF),
          MkIllustratedBanner(
            title: 'Services That Make Life Easier',
            body:
                'From home care to personal services, find the right expert for every need.',
            image: 'assets/store/marketplace/home/hero_services.webp',
            imageWidth: 233.3,
            imageHeight: 136,
            imageRight: 16.4,
            onExplore: () {},
          ),
        ),
      ]),
      height: 560,
    );
  });

  testWidgets('detail cards', (tester) async {
    await shoot(
      tester,
      'detail_cards',
      ListView(
        padding: const EdgeInsets.all(16),
        children: [
          MkThumbStripCard(
            label: 'Color',
            value: 'Black',
            thumbs: const [
              MkThumb('', 'Black', swatch: Colors.black),
              MkThumb('', 'Silver', swatch: Color(0xFFC0C0C0)),
              MkThumb('', 'Yellow', swatch: Color(0xFFF5EE9E)),
            ],
            selected: 0,
            onSelected: (_) {},
          ),
          const SizedBox(height: 16),
          MkVariantCard(
            title: 'Select Variant',
            options: const [
              MkVariantOption('256 GB', '₹75,000', ''),
              MkVariantOption('512 GB', '₹95,000', ''),
              MkVariantOption('1 TB', '₹1,25,000', '', enabled: false),
            ],
            selected: 0,
            onSelected: (_) {},
            quantity: 1,
            onMinus: null,
            onPlus: () {},
            trailing: '256 GB',
          ),
          const SizedBox(height: 16),
          MkDeliveryCard(
            address: '405055 - Ganesh Road, Thane, Navi Mumbai',
            onChange: () {},
            badges: const [
              (MkDeliveryCard.truck, 'Dispatched in 5 Days'),
              (MkDeliveryCard.shield, 'Secure checkout'),
              (MkDeliveryCard.replacement, '7 Days Replacement'),
            ],
          ),
          const SizedBox(height: 16),
          const Wrap(spacing: 8, runSpacing: 8, children: [
            MkSparkChip(label: 'AMD Ryzen 5-40 Processor'),
            MkSparkChip(label: '8GB LPDDR5 RAM'),
          ]),
          const SizedBox(height: 16),
          MkStickyActionBar(
            secondaryLabel: 'Add to cart',
            onSecondary: () {},
            primaryLabel: 'Buy Now',
            onPrimary: () {},
          ),
        ],
      ),
      height: 900,
    );
  });
}
