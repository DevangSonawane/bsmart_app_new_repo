// Renders whole marketplace pages (product detail, cart) with sample data
// and writes PNGs for a side-by-side check against the Figma frames.
//
//   flutter test test/marketplace_pages_shots_test.dart
//
// Output folder: $MK_SHOTS_DIR (defaults to build/mk_shots). Network calls
// fail in tests; the pages must fall back to their empty/local state.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:b_smart/screens/store/shared/marketplace_people_section.dart';
import 'package:b_smart/screens/store/store_models.dart';
import 'package:b_smart/screens/store/visitor_product_detail_page.dart';
import 'package:b_smart/screens/store/visitor_store_cart_page.dart';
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

StoreMockCatalogItem _laptop() => StoreMockCatalogItem(
      id: 'p1',
      type: StoreMockItemType.product,
      title: 'Lenovo 15.6" FHD Student Laptop Computers, Intel Core i5',
      category: 'Electronics',
      description:
          'Thin and light laptop with a 15.6" FHD display, fast SSD storage '
          'and all-day battery for study and work.',
      imageUrl: '',
      icon: LucideIcons.laptop,
      price: 75000,
      duration: '',
      rating: '4.0',
      reviews: '344',
      raw: {
        'mrp': 80000,
        'stock_quantity': 10,
        'created_at': DateTime.now().toIso8601String(),
        'seller': {'full_name': 'Marvin McKinney', '_id': 'u1'},
        'variants': [
          {'color': 'Black', 'size': '256 GB', 'price': 75000, 'stock': 5},
          {'color': 'Silver', 'size': '512 GB', 'price': 95000, 'stock': 5},
        ],
        'highlights': ['AMD Ryzen 5 Processor', '8GB LPDDR5 RAM'],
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
    await _loadFont('Selawik', [
      'assets/fonts/selawik/Selawik-Regular.ttf',
      'assets/fonts/selawik/Selawik-SemiBold.ttf',
      'assets/fonts/selawik/Selawik-Bold.ttf',
    ]);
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

  Future<void> shoot(WidgetTester tester, String name, Widget page,
      {double height = 874}) async {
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
        home: page,
      ),
    ));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1200)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  testWidgets('product detail page', (tester) async {
    await shoot(
      tester,
      'page_product_detail',
      VisitorProductDetailPage(
          product: VisitorProductDetailData(item: _laptop())),
      height: 2400,
    );
  });

  testWidgets('cart page', (tester) async {
    StoreMockState.instance.addToCart(_laptop(),
        variant: const {'color': 'Black', 'size': '256 GB'});
    // The cart is a sliver (it lives inside the store home scroll view).
    await shoot(
        tester,
        'page_cart',
        const Scaffold(
          backgroundColor: Color(0xFFF1F5F5),
          body: CustomScrollView(slivers: [VisitorStoreCartPage()]),
        ),
        height: 1540);
  });

  testWidgets('creators by category', (tester) async {
    await shoot(
      tester,
      'creator_categories',
      Scaffold(
        backgroundColor: const Color(0xFFF1F5F5),
        body: ListView(children: [
          MkCreatorsByCategory(
              selected: null, onTap: (_) {}, onSeeAll: () {}),
          Center(
            child: SizedBox(
              width: 360,
              child: MkCreatorsByCategory(
                  selected: null, onTap: (_) {}, onSeeAll: () {}),
            ),
          ),
        ]),
      ),
      height: 900,
    );
  });
}
