// Rules from "BSmart Marketplace Tags, Banners & Variants — Flutter API Spec".
import 'package:b_smart/screens/store/shared/marketplace_promotions.dart';
import 'package:b_smart/screens/store/shared/marketplace_variant_types.dart';
import 'package:b_smart/screens/store/shared/marketplace_variants.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('colour display rule', () {
    test('hex values resolve to the nearest of the 18 names', () {
      expect(mkColorName('#8B5E3C'), 'Brown');
      expect(mkColorName('#E24C4C'), 'Red');
      expect(mkColorName('#1c2b4b'), 'Navy Blue');
      expect(mkColorName('#fff'), 'White');
      expect(mkColorName('#000'), 'Black');
    });

    test('names pass through unchanged', () {
      expect(mkColorName('Multicolor'), 'Multicolor');
      expect(mkColorName('Red'), 'Red');
    });

    test('a buyer-facing label never shows raw hex', () {
      expect(
        mkChoiceLabel({
          'variant_type': 'Color',
          'value': '#8B5E3C',
          'dependent_type': 'Size',
          'dependent_value': 'M',
        }),
        'Color: Brown · Size: M',
      );
    });
  });

  group('cart variant payload', () {
    test('generic shape, never color/size', () {
      final p = mkCartVariantPayload({
        'variant_type': 'Color',
        'value': 'Red',
        'dependent_type': 'Size',
        'dependent_value': 'M',
        'price': 999,
        'stock_quantity': 4,
      });
      expect(p, {
        'variant_type': 'Color',
        'value': 'Red',
        'dependent_type': 'Size',
        'dependent_value': 'M',
      });
    });

    test('legacy flat {color, size} is converted', () {
      expect(mkCartVariantPayload({'color': 'Red', 'size': 'M'}), {
        'variant_type': 'Color',
        'value': 'Red',
        'dependent_type': 'Size',
        'dependent_value': 'M',
      });
    });

    test('single-axis variant omits the dependent pair', () {
      expect(mkCartVariantPayload({'variant_type': 'Storage', 'value': '128GB'}),
          {'variant_type': 'Storage', 'value': '128GB'});
    });

    test('no variant → empty (omit `variant` entirely)', () {
      expect(mkCartVariantPayload(null), isEmpty);
      expect(mkCartVariantPayload({}), isEmpty);
    });
  });

  group('dedupe key', () {
    test('composite type:value|dependent_type:dependent_value', () {
      expect(
        mkVariantKey({
          'variant_type': 'Color',
          'value': 'Red',
          'dependent_type': 'Size',
          'dependent_value': 'M',
        }),
        'Color:Red|Size:M',
      );
    });

    test('Red/M and Blue/L are different lines', () {
      final a = mkVariantKey({'color': 'Red', 'size': 'M'});
      final b = mkVariantKey({'color': 'Blue', 'size': 'L'});
      expect(a, isNot(b));
    });

    test('legacy and generic forms of one choice share a key', () {
      expect(
        mkVariantKey({'color': 'Red', 'size': 'M'}),
        mkVariantKey({
          'variant_type': 'Color',
          'value': 'Red',
          'dependent_type': 'Size',
          'dependent_value': 'M',
        }),
      );
    });
  });

  group('product rows', () {
    test('parses rows and skips inactive ones', () {
      final rows = mkVariantRowsOf({
        'variants': [
          {
            'variant_type': 'Color',
            'value': 'Red',
            'dependent_type': 'Size',
            'dependent_values': ['S', 'M', 'L'],
            'stock_quantity': 20,
            'price': 999,
            'image': {'fileName': 'x.jpg', 'fileUrl': 'https://cdn/x.jpg'},
            'is_default': true,
          },
          {'variant_type': 'Color', 'value': 'Blue', 'is_active': false},
        ],
      });
      expect(rows, hasLength(1));
      expect(rows.first.dependentValues, ['S', 'M', 'L']);
      expect(rows.first.stock, 20);
      expect(rows.first.price, 999);
      expect(rows.first.isDefault, isTrue);
      expect(rows.first.imageUrl, 'https://cdn/x.jpg');
    });

    test('every dependent value shares its row (stock/price per row)', () {
      final rows = mkVariantRowsOf({
        'variants': [
          {
            'variant_type': 'Color',
            'value': 'Red',
            'dependent_type': 'Size',
            'dependent_values': ['S', 'M'],
            'price': 100,
          },
        ],
      });
      final row = mkRowForChoice(rows, {
        'variant_type': 'Color',
        'value': 'Red',
        'dependent_type': 'Size',
        'dependent_value': 'M',
      });
      expect(row?.price, 100);
    });
  });

  group('banner deep links', () {
    test('category path', () {
      final l = mkParseMarketLink('/market/category/Fashion');
      expect(l, isA<MkCategoryLink>());
      expect((l as MkCategoryLink).category, 'Fashion');
    });

    test('tag path is URL-decoded', () {
      final l = mkParseMarketLink('/market/tag/25%25%20off');
      expect(l, isA<MkTagLink>());
      expect((l as MkTagLink).tag, '25% off');
    });

    test('multi-tag query applies in place', () {
      final l = mkParseMarketLink('/market?tags=New,25%25%20off');
      expect(l, isA<MkTagsLink>());
      expect((l as MkTagsLink).tags, ['New', '25% off']);
    });

    test('other leading-slash paths are in-app routes', () {
      final l = mkParseMarketLink('/wallet');
      expect(l, isA<MkInternalLink>());
      expect((l as MkInternalLink).path, '/wallet');
    });

    test('anything else is external', () {
      final l = mkParseMarketLink('https://example.com/sale');
      expect(l, isA<MkExternalLink>());
    });
  });

  group('variant type list', () {
    test('Gender is closed, others allow Custom', () {
      expect(MkVariantTypes.allowsCustom('Gender'), isFalse);
      expect(MkVariantTypes.allowsCustom('Size'), isTrue);
    });

    test('recommended types always include the universal fallback', () {
      final rec = MkVariantTypes.recommendedFor('Fashion');
      expect(rec, containsAll(['Size', 'Color', 'Material', 'Quantity']));
      expect(rec.first, 'Size');
      expect(MkVariantTypes.recommendedFor('Tech'),
          containsAll(['Storage', 'RAM']));
    });

    test('free-text types', () {
      expect(MkVariantTypes.isFreeText('Custom Text'), isTrue);
      expect(MkVariantTypes.isFreeText('Color'), isFalse);
    });
  });
}
