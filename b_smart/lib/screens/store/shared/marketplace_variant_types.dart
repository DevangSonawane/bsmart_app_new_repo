/// Variant type master list, the Dart copy of the web client's
/// `b-smart/src/data/variantTypes.js` ("Decision needed" option 1 in the
/// Tags, Banners & Variants spec).
///
/// The backend does not enforce this list: it accepts any non-empty
/// `variant_type` / `value`. [MkVariantTypes.load] first tries
/// `GET /api/variant-types` (option 2, if the backend ever adds it) and
/// falls back to this bundled copy.
///
/// Every list ends with [mkCustomVariantValue] (seller types a free value)
/// except Gender, which is a closed set. Lists the spec abbreviated
/// ("3XL...6XL", "50g...50kg") are filled in step by step here, so check
/// them against variantTypes.js if the web copy changes.
library;

import '../../../api/api_client.dart';

const mkCustomVariantValue = 'Custom';

/// Types whose value is always typed by the seller.
const mkFreeTextVariantTypes = {'Custom Text', 'Custom Dimensions'};

/// Closed sets: no Custom option.
const mkClosedVariantTypes = {'Gender'};

List<String> _range(List<num> steps, String unit, {String prefix = ''}) => [
      for (final s in steps) '$prefix${s % 1 == 0 ? s.toInt() : s}$unit',
    ];

final Map<String, List<String>> mkBundledVariantTypes = {
  'Size': [
    'XXXS', 'XXS', 'XS', 'S', 'M', 'L', 'XL', 'XXL', '3XL', '4XL', '5XL', //
    '6XL', 'Free Size', 'One Size',
  ],
  'Color': [
    'Black', 'White', 'Red', 'Blue', 'Green', 'Yellow', 'Orange', 'Pink', //
    'Purple', 'Brown', 'Grey', 'Silver', 'Gold', 'Beige', 'Maroon',
    'Navy Blue', 'Olive', 'Cream', 'Multicolor',
  ],
  'Material': [
    'Cotton', 'Polyester', 'Silk', 'Wool', 'Linen', 'Denim', 'Leather', //
    'Synthetic Leather', 'Plastic', 'Rubber', 'Wood', 'Steel',
    'Stainless Steel', 'Aluminum', 'Glass', 'Ceramic', 'Copper', 'Brass',
    'Gold', 'Silver', 'Platinum',
  ],
  'Weight': [
    ..._range([1, 5, 10, 25, 50, 100, 200, 250, 500], 'g'),
    ..._range([1, 2, 5, 10, 20, 25, 50], 'kg'),
  ],
  'Volume': [
    ..._range([5, 10, 15, 30, 50, 100, 200, 250, 500, 750], 'ml'),
    ..._range([1, 2, 5, 10, 20], 'L'),
  ],
  'Storage': [
    ..._range([8, 16, 32, 64, 128, 256, 512], 'GB'),
    ..._range([1, 2, 4, 8], 'TB'),
  ],
  'RAM': _range([1, 2, 3, 4, 6, 8, 12, 16, 32, 64, 128], 'GB'),
  'Capacity': [
    ..._range([100, 250, 500], 'ml'),
    ..._range([1, 2, 5, 10, 20, 50, 100, 200, 500], 'L'),
  ],
  'Length': _range([1, 5, 10, 15, 20, 30, 50, 75, 100, 150, 200, 300], 'cm'),
  'Width': _range([1, 5, 10, 15, 20, 30, 50, 75, 100, 150, 200], 'cm'),
  'Height': _range([5, 10, 15, 20, 30, 50, 75, 100, 150, 200], 'cm'),
  'Flavor': [
    'Vanilla', 'Chocolate', 'Strawberry', 'Mango', 'Orange', 'Pineapple', //
    'Apple', 'Banana', 'Lemon', 'Mint', 'Coffee', 'Caramel', 'Butterscotch',
    'Mixed Fruit', 'Unflavored',
  ],
  'Fragrance': [
    'Rose', 'Jasmine', 'Lavender', 'Sandalwood', 'Vanilla', 'Musk', //
    'Citrus', 'Ocean', 'Floral', 'Woody', 'Fruity', 'Fresh', 'Oud', 'Amber',
    'Unscented',
  ],
  'Pattern': [
    'Solid', 'Plain', 'Striped', 'Checked', 'Printed', 'Floral', //
    'Polka Dot', 'Geometric', 'Abstract', 'Camouflage', 'Animal Print',
    'Embroidered',
  ],
  'Style': [
    'Casual', 'Formal', 'Traditional', 'Modern', 'Classic', 'Vintage', //
    'Sports', 'Party', 'Ethnic', 'Contemporary', 'Minimalist', 'Premium',
  ],
  'Shape': [
    'Round', 'Square', 'Rectangle', 'Oval', 'Triangle', 'Hexagon', //
    'Heart', 'Star', 'Cylindrical', 'Irregular',
  ],
  'Finish': [
    'Matte', 'Glossy', 'Semi-Gloss', 'Metallic', 'Brushed', 'Polished', //
    'Satin', 'Textured', 'Chrome', 'Natural',
  ],
  'Model': [
    'Basic', 'Standard', 'Pro', 'Pro Max', 'Plus', 'Ultra', 'Lite', //
    'Mini', 'Max', 'Premium',
  ],
  'Edition': [
    'Standard', 'Basic', 'Premium', 'Deluxe', 'Limited', 'Special', //
    "Collector's", 'Professional', 'Enterprise',
  ],
  'Quantity': [
    'Single',
    for (final n in [2, 3, 4, 5, 6, 10, 12, 20, 24, 50, 100]) 'Pack of $n',
  ],
  'Age Group': [
    'Newborn', 'Infant', 'Toddler', 'Kids', 'Teens', 'Adults', 'Seniors', //
    'All Ages',
  ],
  'Gender': ['Men', 'Women', 'Boys', 'Girls', 'Unisex'],
  'Voltage': _range([5, 12, 24, 48, 110, 220, 230, 240, 415], 'V'),
  'Power': _range(
      [5, 10, 15, 20, 25, 30, 45, 60, 65, 100, 250, 500, 1000, 1500, 2000],
      'W'),
  'Compatibility': [
    'Android', 'iOS', 'Windows', 'macOS', 'Linux', 'Universal', //
    'Device-Specific',
  ],
  'Resolution': ['HD', 'Full HD', '2K', 'QHD', '4K', '5K', '8K'],
  'Shoe Size': [for (var n = 3; n <= 13; n++) 'UK $n'],
  'Clothing Fit': [
    'Slim Fit', 'Regular Fit', 'Relaxed Fit', 'Loose Fit', 'Oversized', //
    'Skinny Fit',
  ],
  'Waist Size': [for (var n = 24; n <= 46; n += 2) '$n'],
  'Inseam Length': ['28', '30', '32', '34', '36'],
  'Sleeve Length': [
    'Sleeveless', 'Short Sleeve', 'Half Sleeve', 'Three-Quarter Sleeve', //
    'Full Sleeve',
  ],
  'Neck Type': [
    'Round Neck', 'V-Neck', 'Polo', 'Collar', 'Turtle Neck', 'Boat Neck', //
  ],
  'Fabric': [
    'Cotton', 'Polyester', 'Silk', 'Linen', 'Wool', 'Rayon', 'Nylon', //
    'Spandex', 'Denim',
  ],
  'Screen Size': [
    for (final s in [5.5, 6.1, 6.5, 6.7, 7, 8, 10, 11, 13, 14, 15.6, 17]) //
      '${s % 1 == 0 ? s.toInt() : s}"',
    for (final s in [24, 27, 32, 40, 43, 50, 55, 65, 75, 85]) '$s"',
  ],
  'Processor': [
    'Intel Core i3', 'Intel Core i5', 'Intel Core i7', 'Intel Core i9', //
    'AMD Ryzen 3', 'AMD Ryzen 5', 'AMD Ryzen 7', 'AMD Ryzen 9',
    'Apple M-Series', 'Snapdragon', 'MediaTek',
  ],
  'Operating System': [
    'Android', 'iOS', 'Windows', 'macOS', 'Linux', 'ChromeOS', //
  ],
  'Connectivity': [
    'Wi-Fi', 'Bluetooth', 'USB', 'USB-C', 'HDMI', 'Ethernet', '4G', '5G', //
  ],
  'Battery Capacity':
      _range([1000, 2000, 3000, 4000, 5000, 6000, 10000, 15000, 20000], 'mAh'),
  'Refresh Rate': _range([60, 75, 90, 120, 144, 165, 240], 'Hz'),
  'Metal Type': [
    'Gold', 'Silver', 'Platinum', 'Rose Gold', 'White Gold', //
    'Stainless Steel', 'Titanium',
  ],
  'Metal Purity': [
    '9K', '14K', '18K', '22K', '24K', '925 Silver', '950 Platinum', //
  ],
  'Stone Type': [
    'Diamond', 'Ruby', 'Emerald', 'Sapphire', 'Pearl', 'Opal', 'Topaz', //
    'Zircon', 'Amethyst',
  ],
  'Ring Size': [for (var n = 4; n <= 13; n++) 'US $n'],
  'Skin Type': [
    'Normal', 'Dry', 'Oily', 'Combination', 'Sensitive', 'All Skin Types', //
  ],
  'Hair Type': [
    'Straight', 'Wavy', 'Curly', 'Coily', 'Dry', 'Oily', 'Damaged', //
    'All Hair Types',
  ],
  'Shade': [
    'Fair', 'Light', 'Medium', 'Tan', 'Deep', 'Ivory', 'Beige', 'Natural', //
    'Honey', 'Caramel',
  ],
  'SPF': ['SPF 15', 'SPF 20', 'SPF 30', 'SPF 40', 'SPF 50', 'SPF 50+'],
  'Dosage Form': [
    'Tablet', 'Capsule', 'Syrup', 'Cream', 'Gel', 'Drops', 'Injection', //
    'Powder', 'Spray',
  ],
  'Strength':
      _range([5, 10, 20, 25, 50, 100, 200, 250, 400, 500, 650, 1000], 'mg'),
  'Book Format': ['Paperback', 'Hardcover', 'eBook', 'Audiobook'],
  'Language': [
    'English', 'Hindi', 'Telugu', 'Tamil', 'Kannada', 'Malayalam', //
    'Marathi', 'Bengali', 'Gujarati', 'Urdu', 'Other',
  ],
  'License Type': [
    'Personal', 'Commercial', 'Single User', 'Multi-User', 'Enterprise', //
  ],
  'Access Duration': [
    '1 Day', '7 Days', '30 Days', '3 Months', '6 Months', '1 Year', //
    'Lifetime',
  ],
  'Subscription Period': [
    'Weekly', 'Monthly', 'Quarterly', 'Half-Yearly', 'Yearly', //
  ],
  'Furniture Size': ['Single', 'Double', 'Queen', 'King', 'Super King'],
  'Mattress Firmness': [
    'Soft', 'Medium Soft', 'Medium', 'Medium Firm', 'Firm', 'Extra Firm', //
  ],
  'Seating Capacity': [for (var n = 1; n <= 8; n++) '$n Seater'],
  'Vehicle Type': ['Bike', 'Scooter', 'Car', 'SUV', 'Truck', 'Bus'],
  'Fuel Type': ['Petrol', 'Diesel', 'Electric', 'CNG', 'LPG', 'Hybrid'],
  'Transmission': ['Manual', 'Automatic', 'AMT', 'CVT', 'DCT'],
  'Wheel Size': [
    for (final n in [12, 14, 16, 18, 20, 24, 26, 27.5, 29]) //
      '${n % 1 == 0 ? n.toInt() : n}"'
  ],
  'Pack Type': [
    'Single Pack', 'Twin Pack', 'Multipack', 'Combo Pack', 'Family Pack', //
    'Economy Pack',
  ],
  'Food Preference': ['Vegetarian', 'Non-Vegetarian', 'Vegan'],
  'Spice Level': ['Mild', 'Medium', 'Hot', 'Extra Hot'],
  'Pet Size': ['Extra Small', 'Small', 'Medium', 'Large', 'Extra Large'],
  'Pet Life Stage': ['Puppy/Kitten', 'Junior', 'Adult', 'Senior'],
  'Diaper Size': ['Newborn', 'XS', 'S', 'M', 'L', 'XL', 'XXL'],
  'Custom Text': const [],
  'Custom Dimensions': const [],
};

/// Category keyword → recommended types (web `getRecommendedVariantTypes`).
/// UI-only: shortens the seller's picker; the backend accepts any type.
const _recommendedByKeyword = <List<String>, List<String>>{
  ['fashion', 'cloth', 'apparel', 'wear', 'dress', 'shirt']: [
    'Size', 'Shoe Size', 'Color', 'Material', 'Fabric', 'Pattern', //
    'Style', 'Clothing Fit', 'Sleeve Length', 'Neck Type', 'Waist Size',
    'Gender', 'Age Group',
  ],
  ['shoe', 'footwear', 'sneaker']: ['Shoe Size', 'Color', 'Material', 'Gender'],
  ['tech', 'electronic', 'mobile', 'phone', 'laptop', 'gadget', 'computer']: [
    'Storage', 'RAM', 'Color', 'Model', 'Edition', 'Screen Size', //
    'Processor', 'Operating System', 'Connectivity', 'Battery Capacity',
    'Refresh Rate', 'Resolution', 'Compatibility', 'Voltage', 'Power',
  ],
  ['beauty', 'cosmetic', 'skin', 'makeup', 'personal care']: [
    'Shade', 'Volume', 'Weight', 'Skin Type', 'Hair Type', 'SPF', //
    'Fragrance', 'Pack Type',
  ],
  ['home', 'furniture', 'decor', 'kitchen', 'living']: [
    'Color', 'Material', 'Finish', 'Furniture Size', 'Mattress Firmness', //
    'Seating Capacity', 'Capacity', 'Length', 'Width', 'Height', 'Shape',
  ],
  ['jewel', 'ring', 'necklace']: [
    'Metal Type', 'Metal Purity', 'Stone Type', 'Ring Size', 'Color', //
  ],
  ['food', 'grocery', 'snack', 'beverage']: [
    'Flavor', 'Weight', 'Volume', 'Pack Type', 'Food Preference', //
    'Spice Level',
  ],
  ['health', 'medicine', 'pharma', 'supplement']: [
    'Dosage Form', 'Strength', 'Flavor', 'Pack Type', //
  ],
  ['book', 'stationery']: ['Book Format', 'Language', 'Edition'],
  ['software', 'digital', 'course']: [
    'License Type', 'Access Duration', 'Subscription Period', //
  ],
  ['auto', 'vehicle', 'bike', 'car']: [
    'Vehicle Type', 'Fuel Type', 'Transmission', 'Wheel Size', 'Color', //
  ],
  ['pet']: ['Pet Size', 'Pet Life Stage', 'Flavor', 'Weight'],
  ['baby', 'kid', 'toy']: ['Diaper Size', 'Age Group', 'Color', 'Size'],
};

const _universalRecommended = ['Size', 'Color', 'Material', 'Quantity'];

class MkVariantTypes {
  MkVariantTypes._();

  static Map<String, List<String>> _types = mkBundledVariantTypes;
  static bool _loaded = false;

  static Map<String, List<String>> get types => _types;

  static List<String> get names => _types.keys.toList(growable: false);

  /// Uses `GET /api/variant-types` when the backend serves it (expected
  /// `{types: {Name: [values]}}` or `[{name, values}]`), else the bundle.
  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final data = await ApiClient().get('/variant-types');
      final parsed = <String, List<String>>{};
      final body = data is Map ? (data['types'] ?? data['data'] ?? data) : data;
      if (body is Map) {
        body.forEach((k, v) {
          if (v is List) parsed['$k'] = [for (final e in v) '$e'];
        });
      } else if (body is List) {
        for (final e in body.whereType<Map>()) {
          final name = '${e['name'] ?? ''}'.trim();
          final values = e['values'] ?? e['options'];
          if (name.isNotEmpty && values is List) {
            parsed[name] = [for (final v in values) '$v'];
          }
        }
      }
      if (parsed.isNotEmpty) _types = parsed;
    } catch (_) {
      // No endpoint yet: keep the bundled copy.
    }
  }

  /// Preset values for [type], without the trailing Custom entry.
  static List<String> valuesOf(String type) =>
      (_types[type] ?? const <String>[])
          .where((v) => v != mkCustomVariantValue)
          .toList(growable: false);

  static bool allowsCustom(String type) => !mkClosedVariantTypes.contains(type);

  static bool isFreeText(String type) =>
      mkFreeTextVariantTypes.contains(type) ||
      (_types.containsKey(type) && valuesOf(type).isEmpty) ||
      !_types.containsKey(type);

  /// Short list for a category, universal types always included, then
  /// the rest of the master list.
  static List<String> recommendedFor(String category) {
    final c = category.toLowerCase();
    final out = <String>[];
    _recommendedByKeyword.forEach((keys, types) {
      if (keys.any(c.contains)) {
        for (final t in types) {
          if (!out.contains(t)) out.add(t);
        }
      }
    });
    for (final t in _universalRecommended) {
      if (!out.contains(t)) out.add(t);
    }
    return out.where(_types.containsKey).toList(growable: false);
  }
}
