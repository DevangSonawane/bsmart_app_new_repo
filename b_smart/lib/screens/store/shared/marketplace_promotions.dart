/// Admin-managed marketplace tags and promo banners (Tags, Banners &
/// Variants spec): models, cached loaders, the tag badge, and the banner
/// `ctaLink` deep-link resolver.
library;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../api/phase2_store_api.dart';
import '../../../utils/url_helper.dart';
import 'marketplace_figma_home.dart' show MkColors;
import 'marketplace_font.dart';

// ─────────────────────────── tags ───────────────────────────

class MkTag {
  final String id;
  final String name;
  final String type; // product | service
  final Color? color;
  const MkTag({
    required this.id,
    required this.name,
    required this.type,
    this.color,
  });

  factory MkTag.fromJson(Map<String, dynamic> m) => MkTag(
        id: '${m['_id'] ?? m['id'] ?? ''}',
        name: '${m['name'] ?? ''}'.trim(),
        type: '${m['type'] ?? ''}'.trim(),
        color: mkParseHexColor('${m['color'] ?? ''}'),
      );
}

Color? mkParseHexColor(String raw) {
  var h = raw.trim();
  if (!h.startsWith('#')) return null;
  h = h.substring(1);
  if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
  if (h.length != 6) return null;
  final v = int.tryParse(h, radix: 16);
  return v == null ? null : Color(0xFF000000 | v);
}

/// Tag names stored on a listing (`tags: [String]`).
List<String> mkTagsOf(Map<String, dynamic> raw) {
  final t = raw['tags'];
  if (t is! List) return const [];
  return [
    for (final e in t)
      if (e is String && e.trim().isNotEmpty)
        e.trim()
      else if (e is Map && '${e['name'] ?? ''}'.trim().isNotEmpty)
        '${e['name']}'.trim(),
  ];
}

/// Active tags from `GET /api/marketplace-tags?type=`, cached per type.
class MkTags extends ChangeNotifier {
  MkTags._();
  static final MkTags instance = MkTags._();

  final Map<String, List<MkTag>> _byType = {};
  final Map<String, Future<List<MkTag>>> _pending = {};

  List<MkTag> of(String type) => _byType[type] ?? const [];

  Future<List<MkTag>> load(String type, {bool force = false}) {
    if (!force && _byType.containsKey(type)) {
      return Future.value(_byType[type]!);
    }
    return _pending[type] ??= () async {
      try {
        final list = await Phase2StoreApi().marketplaceTags(type: type);
        final tags = list
            .map(MkTag.fromJson)
            .where((t) => t.name.isNotEmpty)
            .toList(growable: false);
        _byType[type] = tags;
        notifyListeners();
        return tags;
      } catch (_) {
        return of(type);
      } finally {
        _pending.remove(type);
      }
    }();
  }

  Future<void> loadAll() async {
    await Future.wait([load('product'), load('service')]);
  }

  /// Admin colour for a tag name, from whichever type list has it.
  Color? colorOf(String name) {
    final n = name.toLowerCase();
    for (final list in _byType.values) {
      for (final t in list) {
        if (t.name.toLowerCase() == n) return t.color;
      }
    }
    return null;
  }
}

/// Small coloured badge for a listing tag ("25% off", "New").
class MkTagBadge extends StatelessWidget {
  final String name;
  final double fontSize;
  const MkTagBadge(this.name, {super.key, this.fontSize = 10});

  @override
  Widget build(BuildContext context) {
    final color = MkTags.instance.colorOf(name) ?? MkColors.brand;
    final onColor =
        color.computeLuminance() > 0.6 ? MkColors.ink : Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: mkFont(
            fontSize: fontSize, fontWeight: FontWeight.w600, color: onColor),
      ),
    );
  }
}

// ─────────────────────────── banners ───────────────────────────

class MkPromoBanner {
  final String title;
  final String highlight;
  final String description;
  final String ctaText;
  final String ctaLink;
  final String imageUrl;
  final Color? backgroundColor;
  final bool dark;
  final String size; // large | small (free-form)

  const MkPromoBanner({
    required this.title,
    required this.highlight,
    required this.description,
    required this.ctaText,
    required this.ctaLink,
    required this.imageUrl,
    required this.backgroundColor,
    required this.dark,
    required this.size,
  });

  bool get isLarge => size.toLowerCase() != 'small';

  factory MkPromoBanner.fromJson(Map<String, dynamic> m) => MkPromoBanner(
        title: '${m['title'] ?? ''}'.trim(),
        highlight: '${m['highlight'] ?? ''}'.trim(),
        description: '${m['description'] ?? ''}'.trim(),
        ctaText: '${m['ctaText'] ?? m['cta_text'] ?? ''}'.trim(),
        ctaLink: '${m['ctaLink'] ?? m['cta_link'] ?? ''}'.trim(),
        imageUrl: mkFileUrlOf(m['image']),
        backgroundColor: mkParseHexColor('${m['backgroundColor'] ?? ''}'),
        dark: '${m['theme'] ?? ''}'.toLowerCase() == 'dark',
        size: '${m['size'] ?? 'large'}'.trim(),
      );
}

/// Big top hero carousel slide (`GET /api/marketplace-hero-slides`):
/// title / description / image, no link.
class MkHeroSlide {
  final String title;
  final String description;
  final String imageUrl;
  const MkHeroSlide(this.title, this.description, this.imageUrl);

  factory MkHeroSlide.fromJson(Map<String, dynamic> m) => MkHeroSlide(
        '${m['title'] ?? ''}'.trim(),
        '${m['description'] ?? ''}'.trim(),
        mkFileUrlOf(m['image']),
      );
}

String mkFileUrlOf(dynamic image) {
  if (image is String) {
    return image.trim().isEmpty ? '' : UrlHelper.absoluteUrl(image.trim());
  }
  if (image is Map) {
    for (final k in const ['fileUrl', 'file_url', 'url', 'secure_url']) {
      final v = '${image[k] ?? ''}'.trim();
      if (v.isNotEmpty && v != 'null') return UrlHelper.absoluteUrl(v);
    }
  }
  return '';
}

class MkPromotions {
  MkPromotions._();

  static List<MkPromoBanner>? _banners;
  static List<MkHeroSlide>? _slides;
  static DateTime? _at;

  static bool get _fresh =>
      _at != null &&
      DateTime.now().difference(_at!) < const Duration(minutes: 5);

  static List<MkPromoBanner> get banners => _banners ?? const [];
  static List<MkHeroSlide> get heroSlides => _slides ?? const [];

  /// Loads both lists; failures leave them empty (the home keeps its
  /// built-in sections).
  static Future<void> load({bool force = false}) async {
    if (!force && _fresh) return;
    final api = Phase2StoreApi();
    final results = await Future.wait([
      api.marketplaceBanners().catchError((_) => <Map<String, dynamic>>[]),
      api.marketplaceHeroSlides().catchError((_) => <Map<String, dynamic>>[]),
    ]);
    _banners = results[0]
        .map(MkPromoBanner.fromJson)
        .where((b) =>
            b.title.isNotEmpty ||
            b.highlight.isNotEmpty ||
            b.imageUrl.isNotEmpty)
        .toList(growable: false);
    _slides = results[1]
        .map(MkHeroSlide.fromJson)
        .where((s) => s.title.isNotEmpty || s.imageUrl.isNotEmpty)
        .toList(growable: false);
    _at = DateTime.now();
  }
}

// ─────────────────────────── deep links ───────────────────────────

/// What a banner's `ctaLink` resolves to.
sealed class MkMarketLink {
  const MkMarketLink();
}

class MkCategoryLink extends MkMarketLink {
  final String category;
  const MkCategoryLink(this.category);
}

class MkTagLink extends MkMarketLink {
  final String tag;
  const MkTagLink(this.tag);
}

/// `/market?tags=a,b`: applied in place on the main marketplace screen.
class MkTagsLink extends MkMarketLink {
  final List<String> tags;
  const MkTagsLink(this.tags);
}

class MkInternalLink extends MkMarketLink {
  final String path;
  const MkInternalLink(this.path);
}

class MkExternalLink extends MkMarketLink {
  final Uri uri;
  const MkExternalLink(this.uri);
}

/// Spec rule: a leading `/` is an internal path (match
/// `/market/category/:name`, `/market/tag/:name` and `/market?tags=...`
/// first, then any other in-app route); anything else is an external URL.
MkMarketLink? mkParseMarketLink(String raw) {
  final link = raw.trim();
  if (link.isEmpty) return null;
  if (!link.startsWith('/')) {
    final uri = Uri.tryParse(link.contains('://') ? link : 'https://$link');
    return uri == null ? null : MkExternalLink(uri);
  }
  final uri = Uri.tryParse(link);
  if (uri == null) return MkInternalLink(link);
  final seg = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  // pathSegments are already percent-decoded ("25%25%20off" → "25% off").
  if (seg.length == 3 && seg[0] == 'market' && seg[1] == 'category') {
    return MkCategoryLink(seg[2]);
  }
  if (seg.length == 3 && seg[0] == 'market' && seg[1] == 'tag') {
    return MkTagLink(seg[2]);
  }
  if (seg.length == 1 && seg[0] == 'market') {
    final tags = (uri.queryParameters['tags'] ?? '')
        .split(',')
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    if (tags.isNotEmpty) return MkTagsLink(tags);
    return const MkInternalLink('/store');
  }
  return MkInternalLink(link);
}

/// Opens a banner `ctaLink`. [onTagsInPlace] applies a multi-tag filter
/// on the marketplace home; without it the tags open in Search.
Future<void> mkOpenMarketLink(
  BuildContext context,
  String raw, {
  void Function(List<String> tags)? onTagsInPlace,
}) async {
  final link = mkParseMarketLink(raw);
  if (link == null) return;
  final nav = Navigator.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  switch (link) {
    case MkCategoryLink(:final category):
      nav.pushNamed('/store/search', arguments: {'category': category});
    case MkTagLink(:final tag):
      nav.pushNamed('/store/search', arguments: {'tags': tag});
    case MkTagsLink(:final tags):
      if (onTagsInPlace != null) {
        onTagsInPlace(tags);
      } else {
        nav.pushNamed('/store/search', arguments: {'tags': tags.join(',')});
      }
    case MkInternalLink(:final path):
      try {
        await nav.pushNamed(path);
      } catch (_) {
        messenger?.showSnackBar(
          const SnackBar(
              content: Text("This page isn't available in the app.")),
        );
      }
    case MkExternalLink(:final uri):
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication)
          .catchError((_) => false);
      if (!ok) {
        messenger?.showSnackBar(
          const SnackBar(content: Text("Couldn't open the link.")),
        );
      }
  }
}
