// Rules from "Home Banners & Tags — Flutter Developer Guide"
// (marketplace-home-banners-and-tags.md).
import 'package:b_smart/screens/store/shared/marketplace_figma_home.dart';
import 'package:b_smart/screens/store/shared/marketplace_promotions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

MkPromoBanner _banner(String highlight, {String cta = '', String size = ''}) =>
    MkPromoBanner.fromJson({
      'title': 'Label',
      'highlight': highlight,
      'ctaText': cta,
      'ctaLink': '/market/tag/$highlight',
      'theme': 'dark',
      'size': size,
    });

Widget _host(Widget child, {double width = 370}) => MaterialApp(
      home: Scaffold(
        body: Center(child: SizedBox(width: width, child: child)),
      ),
    );

void main() {
  group('§3 promo banner model', () {
    test('empty ctaText defaults to "Explore Deals"', () {
      expect(_banner('A').ctaLabel, 'Explore Deals');
      expect(_banner('A', cta: 'Shop now').ctaLabel, 'Shop now');
    });

    test('size defaults to small; only "large" is large', () {
      expect(_banner('A').isLarge, isFalse);
      expect(_banner('A', size: 'large').isLarge, isTrue);
    });

    test('theme dark → white text flag', () {
      expect(MkPromoBanner.fromJson({'theme': 'dark'}).dark, isTrue);
      expect(MkPromoBanner.fromJson({'theme': 'light'}).dark, isFalse);
    });
  });

  group('§2 hero slides', () {
    test('fallback slide when the admin has none', () {
      expect(MkPromotions.heroSlidesOrFallback, [MkHeroSlide.fallback]);
      expect(MkHeroSlide.fallback.title,
          'Discover products & services from creators');
    });

    test('height is ~340 on phones, ~300 on wider screens', () {
      expect(MkHeroSlides.heightFor(390), 340);
      expect(MkHeroSlides.heightFor(800), 300);
    });

    testWidgets('one slide: no arrows, no dots, no auto-advance',
        (tester) async {
      await tester.pumpWidget(_host(const MkHeroSlides(
        slides: [MkHeroSlide('Only', '', '')],
        productsCount: 12,
      )));
      expect(find.text('Only'), findsOneWidget);
      expect(find.byIcon(LucideIcons.chevronLeft), findsNothing);
      expect(find.text('12+ Products'), findsOneWidget);
      // Zero counts hide their pills.
      expect(find.textContaining('Services'), findsNothing);
      expect(find.text('Verified Creators'), findsNothing);
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('Only'), findsOneWidget);
    });

    testWidgets('two slides auto-advance after 5.5s and have arrows',
        (tester) async {
      await tester.pumpWidget(_host(const MkHeroSlides(
        slides: [MkHeroSlide('First', 'd', ''), MkHeroSlide('Second', '', '')],
      )));
      expect(find.byIcon(LucideIcons.chevronRight), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 5400));
      expect(find.text('First'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 800)); // crossfade done
      expect(find.text('Second'), findsOneWidget);
      expect(find.text('First'), findsNothing);
      // Arrow goes back.
      await tester.tap(find.byIcon(LucideIcons.chevronLeft));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text('First'), findsOneWidget);
      await tester.pumpWidget(const SizedBox()); // cancel the timer
    });
  });

  group('§3 bento grid', () {
    for (final n in [1, 2, 3, 4]) {
      testWidgets('$n banner(s) lay out without overflow, all tappable',
          (tester) async {
        final tapped = <String>[];
        final banners = [for (var i = 0; i < n; i++) _banner('H$i')];
        await tester.pumpWidget(_host(MkPromoBentoGrid(
          banners: banners,
          onTap: (b) => tapped.add(b.highlight),
        )));
        expect(tester.takeException(), isNull);
        expect(find.byType(MkPromoBannerCard), findsNWidgets(n));
        expect(find.text('Explore Deals'), findsNWidgets(n));
        for (var i = 0; i < n; i++) {
          await tester.tap(find.text('H$i'));
        }
        expect(tapped, [for (var i = 0; i < n; i++) 'H$i']);
      });
    }

    testWidgets('1 banner is 3:1, 2 banners are 2:1 each', (tester) async {
      await tester.pumpWidget(_host(
          MkPromoBentoGrid(banners: [_banner('A')], onTap: (_) {}),
          width: 300));
      expect(tester.getSize(find.byType(MkPromoBannerCard)).height,
          closeTo(100, 0.5));
      await tester.pumpWidget(_host(
          MkPromoBentoGrid(
              banners: [_banner('A'), _banner('B')], onTap: (_) {}),
          width: 310));
      final size = tester.getSize(find.byType(MkPromoBannerCard).first);
      expect(size.width / size.height, closeTo(2, 0.01));
    });

    testWidgets('4 banners: hero is twice the side column width',
        (tester) async {
      await tester.pumpWidget(_host(MkPromoBentoGrid(
        banners: [for (final h in ['A', 'B', 'C', 'D']) _banner(h)],
        onTap: (_) {},
      )));
      final cards = find.byType(MkPromoBannerCard);
      final hero = tester.getSize(cards.at(0));
      final mid = tester.getSize(cards.at(1));
      final side = tester.getSize(cards.at(3));
      expect(hero.width, closeTo(side.width * 2, 1));
      expect(hero.height, closeTo(side.height, 0.5));
      expect(mid.height, lessThan(hero.height / 2));
    });
  });

  group('§4 deep links', () {
    test('multi-tag needs the exact /market?tags= form', () {
      final l = mkParseMarketLink('/market?tags=New,Bestseller');
      expect((l as MkTagsLink).tags, ['New', 'Bestseller']);
    });

    test('/market/tag/:name is a single-tag (Tag screen) link', () {
      expect(mkParseMarketLink('/market/tag/New'), isA<MkTagLink>());
    });

    test('instagram link opens externally', () {
      expect(mkParseMarketLink('https://instagram.com/bsmart'),
          isA<MkExternalLink>());
    });
  });

  group('§6 tag filter', () {
    test('no selection matches everything', () {
      expect(mkMatchesTagFilter(const [], const []), isTrue);
    });

    test('OR across selected tags', () {
      const listing = ['25% off', 'New'];
      expect(mkMatchesTagFilter(listing, ['Bestseller', 'New']), isTrue);
      expect(mkMatchesTagFilter(listing, ['Bestseller']), isFalse);
    });

    testWidgets('toggle pill: filled pink when selected', (tester) async {
      var selected = false;
      await tester.pumpWidget(_host(StatefulBuilder(
        builder: (context, setState) => MkTagTogglePill(
          label: 'New',
          selected: selected,
          onTap: () => setState(() => selected = !selected),
        ),
      )));
      BoxDecoration deco() => tester
          .widget<AnimatedContainer>(find.byType(AnimatedContainer))
          .decoration! as BoxDecoration;
      expect(deco().color, Colors.white);
      await tester.tap(find.text('New'));
      await tester.pumpAndSettle();
      expect(deco().color, MkTagTogglePill.pink);
    });
  });
}
