/// Seller-side editors for the Tags, Banners & Variants spec:
/// [StoreVariantsEditor] (generic variant rows) and [StoreTagPicker]
/// (admin tags on a listing).
library;

import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../api/api_client.dart' show MultipartBytesFile;
import '../../../api/upload_api.dart';
import '../shared/marketplace_promotions.dart';
import '../shared/marketplace_variant_types.dart';
import '../shared/marketplace_variants.dart';
import 'store_publish_ui.dart';

// ─────────────────────────── draft row ───────────────────────────

/// One editable `variants[]` row: a primary value, an optional dependent
/// axis with several values, and the row's stock / price / image.
class StoreVariantDraft {
  String type;
  String value;
  String dependentType;
  List<String> dependentValues;
  bool isDefault;
  String imageFileName;
  String imageUrl;
  bool uploading = false;
  final TextEditingController customValue = TextEditingController();
  final TextEditingController dependentCustom = TextEditingController();
  final TextEditingController stockController = TextEditingController();
  final TextEditingController priceController = TextEditingController();

  StoreVariantDraft({
    this.type = 'Color',
    this.value = '',
    this.dependentType = '',
    List<String>? dependentValues,
    this.isDefault = false,
    this.imageFileName = '',
    this.imageUrl = '',
  }) : dependentValues = dependentValues ?? [];

  /// Prefills from a stored row (generic or legacy `{color, size}`).
  factory StoreVariantDraft.fromJson(Map<String, dynamic> m) {
    var type = '${m['variant_type'] ?? ''}'.trim();
    var value = '${m['value'] ?? ''}'.trim();
    var depType = '${m['dependent_type'] ?? ''}'.trim();
    var depValues = <String>[
      if (m['dependent_values'] is List)
        for (final d in m['dependent_values'] as List)
          if ('$d'.trim().isNotEmpty) '$d'.trim(),
    ];
    if (type.isEmpty || value.isEmpty) {
      final color = '${m['color'] ?? ''}'.trim();
      final size = '${m['size'] ?? ''}'.trim();
      if (color.isNotEmpty) {
        type = 'Color';
        value = color;
        if (size.isNotEmpty) {
          depType = 'Size';
          depValues = [size];
        }
      } else {
        type = 'Size';
        value = size;
      }
    }
    final image = m['image'];
    final d = StoreVariantDraft(
      type: type,
      value: value,
      dependentType: depValues.isEmpty ? '' : depType,
      dependentValues: depValues,
      isDefault: m['is_default'] == true,
      imageFileName: image is Map ? '${image['fileName'] ?? ''}' : '',
      imageUrl: image is Map ? '${image['fileUrl'] ?? ''}' : '',
    );
    final stock = m['stock_quantity'];
    if (stock != null) d.stockController.text = '$stock';
    final price = m['price'];
    if (price is num && price > 0) {
      d.priceController.text = price % 1 == 0 ? '${price.toInt()}' : '$price';
    }
    return d;
  }

  bool get isBlank =>
      value.trim().isEmpty &&
      stockController.text.trim().isEmpty &&
      priceController.text.trim().isEmpty;

  /// Create/update payload row. Never includes `color` / `size`: the
  /// server derives those.
  Map<String, dynamic> toPayload({
    required bool isDefault,
    required double fallbackPrice,
  }) {
    final price = double.tryParse(priceController.text.trim());
    return {
      'variant_type': type.trim(),
      'value': value.trim(),
      if (dependentType.trim().isNotEmpty && dependentValues.isNotEmpty) ...{
        'dependent_type': dependentType.trim(),
        'dependent_values': dependentValues,
      },
      'stock_quantity': int.tryParse(stockController.text.trim()) ?? 0,
      'price': (price != null && price > 0) ? price : fallbackPrice,
      if (imageFileName.isNotEmpty || imageUrl.isNotEmpty)
        'image': {
          if (imageFileName.isNotEmpty) 'fileName': imageFileName,
          if (imageUrl.isNotEmpty) 'fileUrl': imageUrl,
        },
      'is_default': isDefault,
      'is_active': true,
    };
  }

  void dispose() {
    customValue.dispose();
    dependentCustom.dispose();
    stockController.dispose();
    priceController.dispose();
  }
}

/// Payload for every filled row; the first row marked default wins (else
/// row 0). Returns null with [error] set when a row has data but no value.
List<Map<String, dynamic>>? storeVariantsPayload(
  List<StoreVariantDraft> drafts, {
  required double fallbackPrice,
  void Function(String message)? error,
}) {
  final filled = drafts.where((d) => !d.isBlank).toList();
  for (final d in filled) {
    if (d.type.trim().isEmpty || d.value.trim().isEmpty) {
      error?.call('Each variant needs a type and a value.');
      return null;
    }
  }
  var defaultIndex = filled.indexWhere((d) => d.isDefault);
  if (defaultIndex < 0) defaultIndex = 0;
  return [
    for (var i = 0; i < filled.length; i++)
      filled[i].toPayload(
          isDefault: i == defaultIndex, fallbackPrice: fallbackPrice),
  ];
}

// ─────────────────────────── editor ───────────────────────────

class StoreVariantsEditor extends StatefulWidget {
  final List<StoreVariantDraft> variants;

  /// Listing category, for the recommended variant types.
  final String category;
  final VoidCallback onChanged;

  const StoreVariantsEditor({
    super.key,
    required this.variants,
    required this.category,
    required this.onChanged,
  });

  @override
  State<StoreVariantsEditor> createState() => _StoreVariantsEditorState();
}

class _StoreVariantsEditorState extends State<StoreVariantsEditor> {
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    MkVariantTypes.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _changed(VoidCallback fn) {
    setState(fn);
    widget.onChanged();
  }

  Future<String?> _pickType(String current, {String? exclude}) {
    final recommended = MkVariantTypes.recommendedFor(widget.category)
        .where((t) => t != exclude)
        .toList();
    final others = MkVariantTypes.names
        .where((t) => t != exclude && !recommended.contains(t))
        .toList();
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => _TypePickerSheet(
        current: current,
        recommended: recommended,
        others: others,
      ),
    );
  }

  Future<void> _pickImage(StoreVariantDraft v) async {
    final file = await _picker.pickImage(
        source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
    if (file == null || !mounted) return;
    setState(() => v.uploading = true);
    try {
      final bytes = await file.readAsBytes();
      final up = await UploadApi().uploadInfluencerProductImages(
        byteFiles: [MultipartBytesFile(bytes: bytes, filename: file.name)],
      );
      if (up.isNotEmpty) {
        _changed(() {
          v.imageFileName = up.first.fileName;
          v.imageUrl = up.first.fileUrl;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Image upload failed: $e')),
      );
    } finally {
      if (mounted) setState(() => v.uploading = false);
    }
  }

  Future<void> _pickCustomColor(StoreVariantDraft v) async {
    final hex = await showStoreHexColorPicker(
      context,
      initial: mkIsHexColor(v.value) ? v.value : '#8B5E3C',
    );
    if (hex != null) _changed(() => v.value = hex);
  }

  Widget _chip(String label,
      {required bool selected, required VoidCallback onTap, Color? swatch}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? PublishStyle.tealSoft : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? PublishStyle.teal : PublishStyle.fieldBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (swatch != null) ...[
              MkSwatchDot(swatch, size: 12),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                color: selected ? PublishStyle.teal : PublishStyle.ink,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _typeField(String label, String value, VoidCallback onTap,
      {VoidCallback? onClear}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PublishFieldLabel(label),
        const SizedBox(height: 7),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: PublishStyle.fieldBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value.isEmpty ? 'Choose' : value,
                    style: TextStyle(
                      color:
                          value.isEmpty ? PublishStyle.soft : PublishStyle.ink,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (onClear != null)
                  GestureDetector(
                    onTap: onClear,
                    child: const Icon(LucideIcons.x,
                        size: 16, color: PublishStyle.soft),
                  )
                else
                  const Icon(LucideIcons.chevronDown,
                      size: 16, color: PublishStyle.soft),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Primary value: presets (with swatches for Color), a custom shade
  /// for Color, or a typed custom value.
  Widget _valuePicker(StoreVariantDraft v) {
    final presets = MkVariantTypes.valuesOf(v.type);
    final isColor = mkIsColorAxis(v.type);
    if (MkVariantTypes.isFreeText(v.type)) {
      if (v.customValue.text != v.value) v.customValue.text = v.value;
      return PublishField(
        label: 'Value',
        hint: 'Type a value',
        controller: v.customValue,
        onChanged: (t) => _changed(() => v.value = t),
      );
    }
    final isPreset = presets.contains(v.value);
    final isHex = isColor && mkIsHexColor(v.value);
    final isCustomText = v.value.isNotEmpty && !isPreset && !isHex;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PublishFieldLabel('Value', required: true),
        const SizedBox(height: 7),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final p in presets)
              _chip(p,
                  selected: v.value == p,
                  swatch: isColor ? mkColorSwatch(p) : null,
                  onTap: () => _changed(() => v.value = p)),
            if (isColor)
              _chip(
                isHex ? 'Custom: ${mkColorName(v.value)}' : 'Custom shade',
                selected: isHex,
                swatch: isHex ? mkColorSwatch(v.value) : null,
                onTap: () => _pickCustomColor(v),
              ),
            if (MkVariantTypes.allowsCustom(v.type))
              _chip(
                mkCustomVariantValue,
                selected: isCustomText,
                onTap: () => _changed(() {
                  v.customValue.text = isCustomText ? v.value : '';
                  v.value = isCustomText ? v.value : ' ';
                }),
              ),
          ],
        ),
        if (isCustomText) ...[
          const SizedBox(height: 8),
          PublishField(
            label: 'Custom value',
            hint: 'Type a value',
            controller: v.customValue,
            onChanged: (t) => _changed(() => v.value = t.isEmpty ? ' ' : t),
          ),
        ],
      ],
    );
  }

  /// Dependent values: multi-select presets plus typed extras.
  Widget _dependentPicker(StoreVariantDraft v) {
    final presets = MkVariantTypes.valuesOf(v.dependentType);
    final isColor = mkIsColorAxis(v.dependentType);
    final extras =
        v.dependentValues.where((d) => !presets.contains(d)).toList();
    void toggle(String d) => _changed(() {
          if (!v.dependentValues.remove(d)) v.dependentValues.add(d);
        });
    void addCustom() {
      final t = v.dependentCustom.text.trim();
      if (t.isEmpty || v.dependentValues.contains(t)) return;
      _changed(() {
        v.dependentValues.add(t);
        v.dependentCustom.clear();
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PublishFieldLabel('${v.dependentType} options', required: true),
        const SizedBox(height: 7),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final p in presets)
              _chip(p,
                  selected: v.dependentValues.contains(p),
                  swatch: isColor ? mkColorSwatch(p) : null,
                  onTap: () => toggle(p)),
            for (final e in extras)
              PublishValueChip(
                label: mkAxisValueLabel(v.dependentType, e),
                onRemove: () => toggle(e),
              ),
          ],
        ),
        if (MkVariantTypes.allowsCustom(v.dependentType)) ...[
          const SizedBox(height: 8),
          PublishField(
            label: 'Add your own',
            hint: 'Type and press +',
            controller: v.dependentCustom,
            textInputAction: TextInputAction.done,
            suffixIcon: IconButton(
              icon: const Icon(LucideIcons.plus, size: 18),
              onPressed: addCustom,
            ),
          ),
        ],
      ],
    );
  }

  Widget _row(int i) {
    final v = widget.variants[i];
    final isDefault =
        v.isDefault || (i == 0 && !widget.variants.any((d) => d.isDefault));
    return Container(
      key: ObjectKey(v),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 12),
      decoration: BoxDecoration(
        color: PublishStyle.fieldFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PublishStyle.fieldBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  v.value.trim().isEmpty
                      ? 'Variant ${i + 1}'
                      : '${v.type}: ${mkAxisValueLabel(v.type, v.value.trim())}',
                  style: const TextStyle(
                    color: PublishStyle.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => _changed(() {
                  for (final d in widget.variants) {
                    d.isDefault = identical(d, v);
                  }
                }),
                child: Row(
                  children: [
                    Icon(
                      isDefault
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 18,
                      color: isDefault ? PublishStyle.teal : PublishStyle.soft,
                    ),
                    const SizedBox(width: 4),
                    const Text('Default',
                        style: TextStyle(
                            color: PublishStyle.muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _changed(() {
                  if (widget.variants.length <= 1) {
                    final fresh = StoreVariantDraft(type: v.type);
                    widget.variants[0] = fresh;
                    v.dispose();
                  } else {
                    widget.variants.removeAt(i).dispose();
                  }
                }),
                visualDensity: VisualDensity.compact,
                tooltip: 'Remove variant',
                icon: const Icon(LucideIcons.trash2,
                    size: 17, color: PublishStyle.soft),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _typeField('Variant type', v.type, () async {
            final t = await _pickType(v.type, exclude: v.dependentType);
            if (t == null || t == v.type) return;
            _changed(() {
              v.type = t;
              v.value = '';
              v.customValue.clear();
            });
          }),
          const SizedBox(height: 10),
          _valuePicker(v),
          const SizedBox(height: 12),
          if (v.dependentType.isEmpty)
            TextButton.icon(
              onPressed: () async {
                final t = await _pickType('', exclude: v.type);
                if (t == null) return;
                _changed(() {
                  v.dependentType = t;
                  v.dependentValues = [];
                });
              },
              icon: const Icon(LucideIcons.plus, size: 16),
              label: const Text('Add a second option (e.g. Size)'),
            )
          else ...[
            _typeField(
              'Second option',
              v.dependentType,
              () async {
                final t = await _pickType(v.dependentType, exclude: v.type);
                if (t == null || t == v.dependentType) return;
                _changed(() {
                  v.dependentType = t;
                  v.dependentValues = [];
                });
              },
              onClear: () => _changed(() {
                v.dependentType = '';
                v.dependentValues = [];
              }),
            ),
            const SizedBox(height: 10),
            _dependentPicker(v),
            const SizedBox(height: 6),
            const Text(
              'Stock and price below apply to every option in this row.',
              style: TextStyle(color: PublishStyle.muted, fontSize: 11.5),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: PublishField(
                  label: 'Stock',
                  hint: '0',
                  controller: v.stockController,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => widget.onChanged(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PublishField(
                  label: 'Price',
                  hint: '0',
                  controller: v.priceController,
                  keyboardType: TextInputType.number,
                  prefixText: '₹ ',
                  onChanged: (_) => widget.onChanged(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 44,
                  height: 44,
                  color: Colors.white,
                  child: v.uploading
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : v.imageUrl.isNotEmpty
                          ? Image.network(v.imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(
                                  LucideIcons.image,
                                  color: PublishStyle.soft))
                          : const Icon(LucideIcons.image,
                              size: 18, color: PublishStyle.soft),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: v.uploading ? null : () => _pickImage(v),
                child: Text(v.imageUrl.isEmpty
                    ? 'Add photo (optional)'
                    : 'Change photo'),
              ),
              if (v.imageUrl.isNotEmpty)
                IconButton(
                  onPressed: () => _changed(() {
                    v.imageUrl = '';
                    v.imageFileName = '';
                  }),
                  icon: const Icon(LucideIcons.x,
                      size: 16, color: PublishStyle.soft),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < widget.variants.length; i++) ...[
          _row(i),
          const SizedBox(height: 10),
        ],
        PublishAddButton(
          label: 'Add variant',
          onTap: () {
            final last = widget.variants.isEmpty ? null : widget.variants.last;
            _changed(() => widget.variants.add(StoreVariantDraft(
                  type: last?.type ?? 'Color',
                  dependentType: last?.dependentType ?? '',
                  dependentValues: [...?last?.dependentValues],
                )));
          },
        ),
      ],
    );
  }
}

class _TypePickerSheet extends StatefulWidget {
  final String current;
  final List<String> recommended;
  final List<String> others;
  const _TypePickerSheet({
    required this.current,
    required this.recommended,
    required this.others,
  });

  @override
  State<_TypePickerSheet> createState() => _TypePickerSheetState();
}

class _TypePickerSheetState extends State<_TypePickerSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    bool match(String t) => _q.isEmpty || t.toLowerCase().contains(_q);
    final rec = widget.recommended.where(match).toList();
    final oth = widget.others.where(match).toList();
    Widget tile(String t) => ListTile(
          dense: true,
          title: Text(t,
              style: const TextStyle(
                  color: PublishStyle.ink, fontWeight: FontWeight.w700)),
          trailing: t == widget.current
              ? const Icon(LucideIcons.check, color: PublishStyle.teal)
              : null,
          onTap: () => Navigator.of(context).pop(t),
        );
    Widget head(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(t,
              style: const TextStyle(
                  color: PublishStyle.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w800)),
        );
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                autofocus: false,
                decoration: InputDecoration(
                  hintText: 'Search variant types',
                  prefixIcon: const Icon(LucideIcons.search, size: 18),
                  filled: true,
                  fillColor: PublishStyle.fieldFill,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (t) => setState(() => _q = t.trim().toLowerCase()),
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  if (rec.isNotEmpty) ...[
                    head('Recommended for this category'),
                    for (final t in rec) tile(t),
                  ],
                  if (oth.isNotEmpty) ...[
                    head('All types'),
                    for (final t in oth) tile(t),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────── colour wheel ───────────────────────────

String _normalizeHex(String raw) {
  var hex = raw.trim();
  if (!hex.startsWith('#')) hex = '#$hex';
  if (!mkIsHexColor(hex)) return '';
  if (hex.length == 4) {
    hex = '#${hex[1]}${hex[1]}${hex[2]}${hex[2]}${hex[3]}${hex[3]}';
  }
  return hex.toUpperCase();
}

Color _parseHex(String hex) =>
    mkColorSwatch(_normalizeHex(hex)) ?? const Color(0xFF8B5E3C);

String _toHex(Color c) {
  String h(double v) =>
      (v * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  return '#${h(c.r)}${h(c.g)}${h(c.b)}'.toUpperCase();
}

/// Colour wheel + hex input + the named-colour swatches. Returns a hex
/// (stored as the variant value; buyers see the nearest colour name).
Future<String?> showStoreHexColorPicker(BuildContext context,
    {required String initial}) {
  var picked = _parseHex(initial);
  final hexController = TextEditingController(text: _normalizeHex(initial));
  return showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialog) => Theme(
        data: ThemeData.light(useMaterial3: true),
        child: AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          content: SizedBox(
            width: 280,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ColorPicker(
                    pickerColor: picked,
                    onColorChanged: (c) => setDialog(() {
                      picked = c;
                      hexController.text = _toHex(c);
                    }),
                    enableAlpha: false,
                    displayThumbColor: true,
                    pickerAreaHeightPercent: 0.7,
                    labelTypes: const [],
                    pickerAreaBorderRadius: BorderRadius.circular(8),
                  ),
                  const SizedBox(height: 8),
                  Text('Buyers see: ${mkColorName(_toHex(picked))}',
                      style: const TextStyle(
                          color: PublishStyle.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: hexController,
                    decoration: const InputDecoration(
                      hintText: '#8B5E3C',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    style: const TextStyle(
                        fontFamily: 'monospace', fontWeight: FontWeight.w700),
                    onChanged: (v) {
                      final n = _normalizeHex(v);
                      if (n.isNotEmpty) setDialog(() => picked = _parseHex(n));
                    },
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final hex in kMkNamedColors.values)
                        GestureDetector(
                          onTap: () => setDialog(() {
                            picked = _parseHex(hex);
                            hexController.text = _normalizeHex(hex);
                          }),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: _parseHex(hex),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _toHex(picked) == _normalizeHex(hex)
                                    ? PublishStyle.teal
                                    : Colors.black12,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: PublishStyle.teal),
              onPressed: () => Navigator.of(context).pop(_toHex(picked)),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    ),
  );
}

// ─────────────────────────── tag picker ───────────────────────────

/// Optional multi-select of active admin tags for a listing
/// (`type`: product | service). Sends tag *names*.
class StoreTagPicker extends StatefulWidget {
  final String type;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  const StoreTagPicker({
    super.key,
    required this.type,
    required this.selected,
    required this.onChanged,
  });

  @override
  State<StoreTagPicker> createState() => _StoreTagPickerState();
}

class _StoreTagPickerState extends State<StoreTagPicker> {
  late Future<List<MkTag>> _future = MkTags.instance.load(widget.type);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MkTag>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator(minHeight: 2),
          );
        }
        final tags = snap.data ?? const <MkTag>[];
        // Keep tags already on the listing even if no longer active.
        final names = [
          ...tags.map((t) => t.name),
          ...widget.selected.where((n) => !tags.any((t) => t.name == n)),
        ];
        if (names.isEmpty) {
          return Row(
            children: [
              const Expanded(
                child: Text('No tags available right now.',
                    style:
                        TextStyle(color: PublishStyle.muted, fontSize: 12.5)),
              ),
              TextButton(
                onPressed: () => setState(() =>
                    _future = MkTags.instance.load(widget.type, force: true)),
                child: const Text('Retry'),
              ),
            ],
          );
        }
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final n in names)
              FilterChip(
                label: Text(n),
                selected: widget.selected.contains(n),
                showCheckmark: true,
                selectedColor: (MkTags.instance.colorOf(n) ?? PublishStyle.teal)
                    .withValues(alpha: 0.18),
                side: BorderSide(
                    color:
                        MkTags.instance.colorOf(n) ?? PublishStyle.fieldBorder),
                labelStyle: const TextStyle(
                    color: PublishStyle.ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700),
                backgroundColor: Colors.white,
                onSelected: (on) {
                  final next = {...widget.selected};
                  on ? next.add(n) : next.remove(n);
                  widget.onChanged(next);
                },
              ),
          ],
        );
      },
    );
  }
}
