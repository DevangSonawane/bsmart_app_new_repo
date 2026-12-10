/// Generic product variants (Tags, Banners & Variants spec).
///
/// A product's `variants[]` rows are one per primary value ("Color: Red"),
/// each optionally with a dependent axis ("Size") whose values for that
/// row live in `dependent_values`. Stock and price apply to the whole row.
///
/// A cart line / order item carries the one choice the buyer made:
/// `{variant_type, value, dependent_type, dependent_value}`.
///
/// Older payloads use the flat `{color, size}` shape; everything here
/// reads both, and only ever sends the generic shape.
library;

import 'package:flutter/material.dart';

import '../../../utils/url_helper.dart';
import 'marketplace_font.dart';

// ─────────────────────────── colour names ───────────────────────────

/// The 18 named colours a hex value resolves to (same map as the web
/// `src/utils/colorNames.js`).
const kMkNamedColors = <String, String>{
  'Black': '#111111',
  'White': '#FFFFFF',
  'Red': '#E24C4C',
  'Blue': '#3B6FE2',
  'Green': '#3FA34D',
  'Yellow': '#F2C94C',
  'Orange': '#F2994A',
  'Pink': '#F582AE',
  'Purple': '#9B59B6',
  'Brown': '#8B5E3C',
  'Grey': '#9CA3AF',
  'Silver': '#C7C9CC',
  'Gold': '#D4AF37',
  'Beige': '#E8DCC8',
  'Maroon': '#7B1E2B',
  'Navy Blue': '#1B2A4A',
  'Olive': '#6B6B2A',
  'Cream': '#F5EFD9',
};

final _hexPattern =
    RegExp(r'^#([0-9a-f]{3}|[0-9a-f]{6})$', caseSensitive: false);

bool mkIsHexColor(String value) => _hexPattern.hasMatch(value.trim());

(int, int, int)? _rgbOf(String hex) {
  if (!mkIsHexColor(hex)) return null;
  var h = hex.trim().substring(1);
  if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
  final v = int.parse(h, radix: 16);
  return ((v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF);
}

/// Readable colour name: a raw hex ("#8B5E3C") becomes the nearest of
/// [kMkNamedColors] by RGB distance; anything else is already a name.
/// A buyer never sees the raw hex.
String mkColorName(String value) {
  final v = value.trim();
  final rgb = _rgbOf(v);
  if (rgb == null) return v;
  var best = v;
  var bestD = 1 << 30;
  kMkNamedColors.forEach((name, hex) {
    final c = _rgbOf(hex)!;
    final dr = rgb.$1 - c.$1, dg = rgb.$2 - c.$2, db = rgb.$3 - c.$3;
    final d = dr * dr + dg * dg + db * db;
    if (d < bestD) {
      bestD = d;
      best = name;
    }
  });
  return best;
}

/// Swatch colour for a colour value: the hex itself, or the named
/// colour's hex. Null for names outside the map (e.g. "Multicolor").
Color? mkColorSwatch(String value) {
  final v = value.trim();
  var rgb = _rgbOf(v);
  if (rgb == null) {
    for (final e in kMkNamedColors.entries) {
      if (e.key.toLowerCase() == v.toLowerCase()) {
        rgb = _rgbOf(e.value);
        break;
      }
    }
  }
  if (rgb == null) return null;
  return Color.fromARGB(255, rgb.$1, rgb.$2, rgb.$3);
}

bool mkIsColorAxis(String? type) =>
    (type ?? '').trim().toLowerCase() == 'color';

/// Display text for one axis value (colour values resolved to a name).
String mkAxisValueLabel(String? type, String value) =>
    mkIsColorAxis(type) || mkIsHexColor(value) ? mkColorName(value) : value;

// ─────────────────────────── product rows ───────────────────────────

class MkVariantRow {
  final String type;
  final String value;
  final String dependentType;
  final List<String> dependentValues;
  final int? stock;
  final double? price;
  final String imageUrl;
  final bool isDefault;
  final bool isActive;

  const MkVariantRow({
    required this.type,
    required this.value,
    this.dependentType = '',
    this.dependentValues = const [],
    this.stock,
    this.price,
    this.imageUrl = '',
    this.isDefault = false,
    this.isActive = true,
  });

  bool get isColor => mkIsColorAxis(type);
  String get label => mkAxisValueLabel(type, value);
}

int? _int(dynamic v) =>
    v is num ? v.toInt() : int.tryParse('${v ?? ''}'.trim());

double? _double(dynamic v) =>
    v is num ? v.toDouble() : double.tryParse('${v ?? ''}'.trim());

String _imageUrlOf(dynamic image) {
  if (image is String)
    return image.trim().isEmpty ? '' : UrlHelper.absoluteUrl(image);
  if (image is Map) {
    for (final k in const ['fileUrl', 'file_url', 'url', 'secure_url']) {
      final v = '${image[k] ?? ''}'.trim();
      if (v.isNotEmpty && v != 'null') return UrlHelper.absoluteUrl(v);
    }
  }
  return '';
}

/// Active variant rows of a product payload (generic or legacy shape).
List<MkVariantRow> mkVariantRowsOf(Map<String, dynamic> product) {
  final raw = product['variants'];
  if (raw is! List) return const [];
  final rows = <MkVariantRow>[];
  for (var i = 0; i < raw.length; i++) {
    final entry = raw[i];
    if (entry is! Map) continue;
    final m = entry.map((k, v) => MapEntry(k.toString(), v));
    if (m['is_active'] == false) continue;
    var type = '${m['variant_type'] ?? ''}'.trim();
    var value = '${m['value'] ?? ''}'.trim();
    var depType = '${m['dependent_type'] ?? ''}'.trim();
    var depValues = <String>[
      if (m['dependent_values'] is List)
        for (final d in m['dependent_values'] as List)
          if ('$d'.trim().isNotEmpty) '$d'.trim(),
    ];
    if (type.isEmpty || value.isEmpty) {
      // Legacy `{color, size}` row.
      final color = '${m['color'] ?? ''}'.trim();
      final size = '${m['size'] ?? ''}'.trim();
      if (color.isNotEmpty) {
        type = 'Color';
        value = color;
        if (size.isNotEmpty) {
          depType = 'Size';
          depValues = [size];
        }
      } else if (size.isNotEmpty) {
        type = 'Size';
        value = size;
      } else {
        continue;
      }
    }
    rows.add(MkVariantRow(
      type: type,
      value: value,
      dependentType:
          depValues.isEmpty ? '' : (depType.isEmpty ? 'Option' : depType),
      dependentValues: depValues,
      stock: _int(m['stock_quantity'] ?? m['stock']),
      price: _double(m['price']),
      imageUrl: _imageUrlOf(m['image']),
      isDefault: m['is_default'] == true,
      isActive: true,
    ));
  }
  return rows;
}

/// The row a choice belongs to: same primary value, and (when there is a
/// dependent axis) a row listing the chosen dependent value.
MkVariantRow? mkRowForChoice(
    List<MkVariantRow> rows, Map<String, dynamic>? choice) {
  final c = mkNormalizeChoice(choice);
  if (c.isEmpty) return null;
  final value = '${c['value']}';
  final dep = c['dependent_value']?.toString();
  for (final r in rows) {
    if (r.value != value) continue;
    if (dep == null || r.dependentValues.contains(dep)) return r;
  }
  for (final r in rows) {
    if (r.value == value) return r;
  }
  return null;
}

// ─────────────────────────── a buyer's choice ───────────────────────────

/// Normalises any variant map to the generic cart shape
/// `{variant_type, value, dependent_type?, dependent_value?}`.
/// Legacy `{color, size}` maps convert to Color + Size. Extra keys the
/// app keeps locally (`price`, `stock_quantity`) are carried along when
/// [keepExtras] is set.
Map<String, dynamic> mkNormalizeChoice(Map<String, dynamic>? variant,
    {bool keepExtras = false}) {
  if (variant == null || variant.isEmpty) return const {};
  String s(String k) => '${variant[k] ?? ''}'.trim();
  var type = s('variant_type');
  var value = s('value');
  var depType = s('dependent_type');
  var depValue = s('dependent_value');
  if (type.isEmpty || value.isEmpty) {
    final color = s('color');
    final size = s('size');
    if (color.isNotEmpty) {
      type = 'Color';
      value = color;
      if (size.isNotEmpty) {
        depType = 'Size';
        depValue = size;
      }
    } else if (size.isNotEmpty) {
      type = 'Size';
      value = size;
    }
  }
  if (type.isEmpty || value.isEmpty) return const {};
  final out = <String, dynamic>{
    'variant_type': type,
    'value': value,
    if (depType.isNotEmpty && depValue.isNotEmpty) 'dependent_type': depType,
    if (depType.isNotEmpty && depValue.isNotEmpty) 'dependent_value': depValue,
  };
  if (keepExtras) {
    final price = _double(variant['price']);
    if (price != null && price > 0) out['price'] = price;
    final stock = _int(variant['stock_quantity']);
    if (stock != null) out['stock_quantity'] = stock;
  }
  return out;
}

/// Exactly what `POST /api/cart/items` and `PATCH /api/cart/items/:id`
/// take as `variant` (no price/stock; never `color`/`size`).
Map<String, dynamic> mkCartVariantPayload(Map<String, dynamic>? variant) =>
    mkNormalizeChoice(variant);

/// Composite dedupe key `variant_type:value|dependent_type:dependent_value`
/// ('' for no variant): Red/M and Blue/L of one product are two lines.
String mkVariantKey(Map<String, dynamic>? variant) {
  final v = mkNormalizeChoice(variant);
  if (v.isEmpty) return '';
  final dep = v.containsKey('dependent_type')
      ? '${v['dependent_type']}:${v['dependent_value']}'
      : '';
  return '${v['variant_type']}:${v['value']}|$dep';
}

/// One display part per axis, e.g. `[("Color","Red",swatch), ("Size","M",null)]`.
List<({String type, String label, Color? swatch})> mkChoiceParts(
    Map<String, dynamic>? variant) {
  final v = mkNormalizeChoice(variant);
  if (v.isEmpty) return const [];
  ({String type, String label, Color? swatch}) part(String type, String value) {
    final color = mkIsColorAxis(type) || mkIsHexColor(value);
    return (
      type: type,
      label: mkAxisValueLabel(type, value),
      swatch: color ? mkColorSwatch(value) : null,
    );
  }

  return [
    part('${v['variant_type']}', '${v['value']}'),
    if (v.containsKey('dependent_type'))
      part('${v['dependent_type']}', '${v['dependent_value']}'),
  ];
}

/// Plain text, e.g. "Color: Red · Size: M".
String mkChoiceLabel(Map<String, dynamic>? variant) =>
    mkChoiceParts(variant).map((p) => '${p.type}: ${p.label}').join(' · ');

// ─────────────────────────── widgets ───────────────────────────

class MkSwatchDot extends StatelessWidget {
  final Color color;
  final double size;
  const MkSwatchDot(this.color, {super.key, this.size = 10});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0x33000000), width: 0.8),
        ),
      );
}

/// "Color: ● Red · Size: M" with a swatch dot beside every colour value.
class MkVariantChoiceText extends StatelessWidget {
  final Map<String, dynamic> variant;
  final TextStyle? style;
  final bool showType;
  const MkVariantChoiceText(this.variant,
      {super.key, this.style, this.showType = true});

  @override
  Widget build(BuildContext context) {
    final parts = mkChoiceParts(variant);
    if (parts.isEmpty) return const SizedBox.shrink();
    final st = style ?? mkFont(fontSize: 12, color: const Color(0xFF555964));
    final size = (st.fontSize ?? 12) * 0.8;
    return Text.rich(
      TextSpan(children: [
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0) const TextSpan(text: '  •  '),
          if (showType) TextSpan(text: '${parts[i].type}: '),
          if (parts[i].swatch != null)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: MkSwatchDot(parts[i].swatch!, size: size),
              ),
            ),
          TextSpan(text: parts[i].label),
        ],
      ]),
      style: st,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}
