// Creator store page (Figma "Creator store"), opened from the PEOPLE tab.
// Profile details come from the creator's store profile; listings are that
// creator's items in the live marketplace catalog.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../api/chat_api.dart';
import '../../../api/users_api.dart';
import '../../../models/feed_post_model.dart';
import '../../chat_conversation_screen.dart';
import '../../messaging_screen.dart';
import '../../reels_screen.dart';
import '../store_models.dart';
import '../store_profile_state.dart';
import 'marketplace_figma_home.dart';
import 'marketplace_people_section.dart';
import 'marketplace_tab_sections.dart';
import 'store_shared_widgets.dart';

enum _CreatorListing { all, products, services }

/// White top bar with outlined round buttons, used by the redesigned
/// detail screens (Creator store, Product/Service details…).
class MkTopBar extends StatelessWidget {
  final Widget? trailing;
  final String? title;
  const MkTopBar({super.key, this.trailing, this.title});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE3E7EF))),
      ),
      child: SizedBox(
        height: 77,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Row(
            children: [
              Semantics(
                button: true,
                label: 'Back',
                child: GestureDetector(
                  onTap: () => Navigator.of(context).maybePop(),
                  child: Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: const Color(0xFFFA3F5E), width: 1.5),
                    ),
                    child: SvgPicture.asset(
                        'assets/store/marketplace/header/back.svg',
                        width: 20,
                        height: 20),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: title == null
                    ? const SizedBox.shrink()
                    : Text(
                        title!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.notoSans(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: Colors.black,
                        ),
                      ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      ),
    );
  }
}

class MkRoundIconButton extends StatelessWidget {
  final IconData icon;
  final IconData? activeIcon;
  final bool active;
  final VoidCallback? onTap;

  /// Outline only, for buttons sitting on a tinted card.
  final bool transparent;
  const MkRoundIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.activeIcon,
    this.active = false,
    this.transparent = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: transparent ? Colors.transparent : Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFFA3F5E), width: 1.5),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          transitionBuilder: (child, a) =>
              ScaleTransition(scale: a, child: child),
          child: Icon(
            active ? (activeIcon ?? icon) : icon,
            key: ValueKey(active),
            size: 20,
            color: const Color(0xFFFA3F5E),
          ),
        ),
      ),
    );
  }
}

class MkCreatorPage extends StatefulWidget {
  final MkCreator creator;

  /// Seller's own "Preview Store" (Figma 1149:42785): Edit instead of
  /// Follow / Message.
  final VoidCallback? onEdit;
  const MkCreatorPage({super.key, required this.creator, this.onEdit});

  @override
  State<MkCreatorPage> createState() => _MkCreatorPageState();
}

class _MkCreatorPageState extends State<MkCreatorPage> {
  _CreatorListing _filter = _CreatorListing.all;
  bool _openingChat = false;

  /// The creator's bSparks (reels), most viewed first. Null while loading.
  List<FeedPost>? _reels;

  MkCreator get c => widget.creator;

  @override
  void initState() {
    super.initState();
    StoreProfileState.instance.addListener(_changed);
    StoreMockState.instance.addListener(_changed);
    MkFollowing.ids.addListener(_changed);
    unawaited(StoreProfileState.instance.ensureLoaded(c.id));
    unawaited(MkFollowing.load());
    unawaited(_loadReels());
  }

  @override
  void dispose() {
    StoreProfileState.instance.removeListener(_changed);
    StoreMockState.instance.removeListener(_changed);
    MkFollowing.ids.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _loadReels() async {
    try {
      final raw = await UsersApi().getUserPosts(c.id);
      final reels = <FeedPost>[];
      for (final m in raw) {
        try {
          final p = FeedPost.fromJson(m);
          if (p.mediaType == PostMediaType.reel) reels.add(p);
        } catch (_) {}
      }
      reels.sort((a, b) => b.views.compareTo(a.views));
      if (mounted) setState(() => _reels = reels);
    } catch (_) {
      if (mounted) setState(() => _reels = const []);
    }
  }

  Future<void> _toggleFollow() async {
    try {
      await MkFollowing.toggle(c.id);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update. Please try again.')),
      );
    }
  }

  Future<void> _openChat() async {
    if (_openingChat || c.id.isEmpty) return;
    setState(() => _openingChat = true);
    try {
      final conversation =
          await ChatApi().createOrGetConversation(participantId: c.id);
      if (!mounted) return;
      final convoId = (conversation['_id'] ?? conversation['id'])?.toString();
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => convoId == null || convoId.isEmpty
            ? const MessagingScreen()
            : ChatConversationScreen(
                conversationId: convoId,
                initialConversation: conversation,
              ),
      ));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Couldn't start a chat with ${c.name}.")),
      );
    } finally {
      if (mounted) setState(() => _openingChat = false);
    }
  }

  void _openReel(FeedPost reel) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ReelsScreen(initialReelId: reel.id),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreMockState.instance;
    final products =
        store.products.where((i) => mkOwnerIdOf(i.raw) == c.id).toList();
    final services =
        store.services.where((i) => mkOwnerIdOf(i.raw) == c.id).toList();
    final profile = StoreProfileState.instance.profileFor(c.id);
    final following =
        MkFollowing.isFollowing(c.id) || (profile?.isFollowing ?? false);

    final title = (profile?.storeType.trim().isNotEmpty ?? false)
        ? profile!.storeType.trim()
        : c.subtitle;
    final location = (profile?.serviceAreas ?? const <String>[])
        .where((s) => s.trim().isNotEmpty)
        .take(2)
        .join(', ');
    final about = profile?.about.trim() ?? '';
    final tags = c.categories.take(4).toList();
    final listing = switch (_filter) {
      _CreatorListing.all => [...products, ...services],
      _CreatorListing.products => products,
      _CreatorListing.services => services,
    };
    final reels = _reels;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          MkTopBar(title: widget.onEdit != null ? 'Preview Store' : 'Store'),
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: _ProfileCard(
                      creator: c,
                      title: title,
                      location: location,
                      about: about,
                      tags: tags,
                      followers: profile?.followersCount,
                      bSparks: reels?.length,
                      following: following,
                      chatBusy: _openingChat,
                      onFollow: _toggleFollow,
                      onMessage: _openChat,
                      onEdit: widget.onEdit,
                    ),
                  ),
                ),
                if (reels != null && reels.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _MostViewedStories(
                      reels: reels.take(10).toList(),
                      onOpen: _openReel,
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 32, 14, 16),
                    child: _ListingSegments(
                      selected: _filter,
                      all: products.length + services.length,
                      products: products.length,
                      services: services.length,
                      onSelected: (f) => setState(() => _filter = f),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: store.catalogLoading && listing.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 32),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      : listing.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(16),
                              child: StoreEmptyState(
                                icon: LucideIcons.store,
                                title: 'Nothing here yet',
                                body: switch (_filter) {
                                  _CreatorListing.products =>
                                    '${c.name} has no products listed.',
                                  _CreatorListing.services =>
                                    '${c.name} has no services listed.',
                                  _CreatorListing.all =>
                                    '${c.name} has not published anything yet.',
                                },
                              ),
                            )
                          : MkCompactGrid(items: listing, ownerUserId: c.id),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                      height: MediaQuery.of(context).padding.bottom + 32),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const String _creatorIcons = 'assets/store/marketplace/creator';

/// 345000 → "345k", 1200000 → "1.2M".
String _compactCount(int n) {
  String trim(double v) {
    final s = v.toStringAsFixed(v >= 100 ? 0 : 1);
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }

  if (n >= 1000000) return '${trim(n / 1000000)}M';
  if (n >= 1000) return '${trim(n / 1000)}k';
  return '$n';
}

TextStyle _segoe(double size,
        {FontWeight weight = FontWeight.w400,
        Color color = Colors.black,
        double? height}) =>
    GoogleFonts.notoSans(
        fontSize: size, fontWeight: weight, color: color, height: height);

/// Figma "Creator store" profile card (node 769:11776).
class _ProfileCard extends StatelessWidget {
  final MkCreator creator;
  final String title;
  final String location;
  final String about;
  final List<String> tags;
  final int? followers;
  final int? bSparks;
  final bool following;
  final bool chatBusy;
  final VoidCallback onFollow;
  final VoidCallback onMessage;
  final VoidCallback? onEdit;

  const _ProfileCard({
    required this.creator,
    required this.title,
    required this.location,
    required this.about,
    required this.tags,
    required this.followers,
    required this.bSparks,
    required this.following,
    required this.chatBusy,
    required this.onFollow,
    required this.onMessage,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final initial = creator.name.isEmpty
        ? '?'
        : creator.name.characters.first.toUpperCase();
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment(-0.78, -0.62),
          end: Alignment(0.78, 0.62),
          colors: [Color(0xFFFEDEE3), Color(0xFFDCD8FA)],
          stops: [0.016, 0.984],
        ),
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 80,
                height: 80,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: MkColors.brand),
                ),
                child: ClipOval(
                  child: creator.avatarUrl.isEmpty
                      ? ColoredBox(
                          color: const Color(0xFF1B1F4A),
                          child: Center(
                            child: Text(initial,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 26,
                                    fontWeight: FontWeight.w700)),
                          ),
                        )
                      : StoreItemImage(
                          imageUrl: creator.avatarUrl,
                          icon: LucideIcons.user,
                          fit: BoxFit.cover,
                          debugLabel: 'mk-creator-avatar',
                        ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      creator.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _segoe(20, weight: FontWeight.w600, height: 1.55),
                    ),
                  ),
                  if (creator.verified) ...[
                    const SizedBox(width: 5),
                    SvgPicture.asset('$_creatorIcons/verified.svg',
                        width: 20, height: 20),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Text(title, style: _segoe(14, height: 1.55)),
              if (location.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: Center(
                        child: SvgPicture.asset(
                            'assets/store/marketplace/header/location.svg',
                            width: 11.34,
                            height: 13.78),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _segoe(14, color: const Color(0xFF272B36))),
                    ),
                  ],
                ),
              ],
              if (about.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(about,
                    style: _segoe(16,
                        color: const Color(0xFF272B36), height: 1.45)),
              ],
              if (tags.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 9,
                  runSpacing: 8,
                  children: [
                    for (final t in tags)
                      Container(
                        height: 28,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF4E3AA),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          t,
                          style: GoogleFonts.notoSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF564003),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              _StatsRow(
                followers: followers,
                bSparks: bSparks,
                rating: creator.rating,
                reviews: creator.reviews,
              ),
              if (onEdit == null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _CardButton(
                        label: following ? 'Following' : 'Follow',
                        icon: following
                            ? const Icon(Icons.check_rounded,
                                size: 20, color: Colors.white)
                            : SvgPicture.asset('$_creatorIcons/follow_plus.svg',
                                width: 20, height: 20),
                        filled: true,
                        onTap: onFollow,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _CardButton(
                        label: 'Message',
                        icon: chatBusy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: MkColors.brand),
                              )
                            : SvgPicture.asset('$_creatorIcons/message.svg',
                                width: 16.08, height: 15.49),
                        filled: false,
                        onTap: chatBusy ? null : onMessage,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          Positioned(
            right: 0,
            top: 0,
            child: onEdit != null
                ? Material(
                    color: Colors.white,
                    shape: const StadiumBorder(),
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: onEdit,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 9),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('Edit',
                                style: GoogleFonts.notoSans(
                                    fontSize: 16, color: MkColors.ink)),
                            const SizedBox(width: 8),
                            const Icon(LucideIcons.squarePen, size: 18),
                          ],
                        ),
                      ),
                    ),
                  )
                : MkRoundIconButton(
                    icon: Icons.favorite_border_rounded,
                    activeIcon: Icons.favorite_rounded,
                    active: following,
                    transparent: true,
                    onTap: onFollow,
                  ),
          ),
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  final int? followers;
  final int? bSparks;
  final double? rating;
  final int reviews;
  const _StatsRow({
    required this.followers,
    required this.bSparks,
    required this.rating,
    required this.reviews,
  });

  @override
  Widget build(BuildContext context) {
    final value = _segoe(16,
        weight: FontWeight.w700, color: const Color(0xFFE53A56), height: 1.45);
    final label = _segoe(12, color: const Color(0xFF272B36), height: 1.45);
    Widget cell(Widget top, String caption) => Expanded(
          child: Column(
            children: [
              top,
              const SizedBox(height: 4),
              Text(caption, style: label, textAlign: TextAlign.center),
            ],
          ),
        );
    const divider =
        VerticalDivider(width: 1, thickness: 1, color: Color(0xFFE3E7EF));
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            cell(
                Text(followers == null ? '–' : _compactCount(followers!),
                    style: value),
                'Total Followers'),
            divider,
            const SizedBox(width: 8),
            cell(
                Text(bSparks == null ? '–' : _compactCount(bSparks!),
                    style: value),
                'bSparks'),
            divider,
            const SizedBox(width: 8),
            cell(
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(rating == null ? '–' : rating!.toStringAsFixed(1),
                      style: value),
                  if (rating != null) ...[
                    const SizedBox(width: 2),
                    Text('($reviews)',
                        style: _segoe(14,
                            color: const Color(0xFF747883), height: 1.45)),
                  ],
                ],
              ),
              'Ratings',
            ),
          ],
        ),
      ),
    );
  }
}

/// Figma "Button" M (48pt): filled pink or 1.5pt pink outline, label + icon.
class _CardButton extends StatelessWidget {
  final String label;
  final Widget icon;
  final bool filled;
  final VoidCallback? onTap;
  const _CardButton({
    required this.label,
    required this.icon,
    required this.filled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? MkColors.brand : Colors.transparent,
      shape: StadiumBorder(
        side: filled
            ? BorderSide.none
            : const BorderSide(color: MkColors.brand, width: 1.5),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: SizedBox(
          height: 48,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: GoogleFonts.notoSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: filled ? Colors.white : MkColors.brand,
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(width: 20, height: 20, child: Center(child: icon)),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Most Viewed Stories": the creator's reels by view count (Figma 963:26289).
class _MostViewedStories extends StatelessWidget {
  final List<FeedPost> reels;
  final ValueChanged<FeedPost> onOpen;
  const _MostViewedStories({required this.reels, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text('Most Viewed Stories',
                      style: _segoe(20, weight: FontWeight.w600)),
                ),
                GestureDetector(
                  onTap: () => onOpen(reels.first),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      'See All',
                      style: GoogleFonts.notoSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: MkColors.brand),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 175,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: reels.length,
              separatorBuilder: (_, __) => const SizedBox(width: 16),
              itemBuilder: (context, i) {
                final r = reels[i];
                final thumb = r.thumbnailUrl ??
                    (r.mediaUrls.isNotEmpty ? r.mediaUrls.first : '');
                return GestureDetector(
                  onTap: () => onOpen(r),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox(
                      width: 104,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          StoreItemImage(
                            imageUrl: thumb,
                            icon: LucideIcons.play,
                            fit: BoxFit.cover,
                            debugLabel: 'mk-creator-story',
                          ),
                          Center(
                            child: Container(
                              width: 30,
                              height: 30,
                              padding: const EdgeInsets.fromLTRB(6, 4, 4, 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.25),
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.5)),
                              ),
                              child: SvgPicture.asset('$_creatorIcons/play.svg',
                                  width: 16, height: 16),
                            ),
                          ),
                          if (r.views > 0)
                            Positioned(
                              right: 8,
                              bottom: 8,
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: Colors.black,
                                  borderRadius: BorderRadius.circular(37),
                                ),
                                child: Text(
                                  '${_compactCount(r.views).toUpperCase()} Views',
                                  style:
                                      _segoe(8, color: Colors.white, height: 1),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// All / Products / Services segmented control (Figma 963:26362).
class _ListingSegments extends StatelessWidget {
  final _CreatorListing selected;
  final int all;
  final int products;
  final int services;
  final ValueChanged<_CreatorListing> onSelected;
  const _ListingSegments({
    required this.selected,
    required this.all,
    required this.products,
    required this.services,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    Widget seg(_CreatorListing value, String label, int count) {
      final on = value == selected;
      return Expanded(
        child: GestureDetector(
          onTap: () => onSelected(value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: on ? MkColors.brand : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              boxShadow: on
                  ? const [
                      BoxShadow(
                          color: Color(0x33000000),
                          blurRadius: 5,
                          offset: Offset(0, 2)),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.notoSans(
                      fontSize: 16,
                      fontWeight: on ? FontWeight.w500 : FontWeight.w400,
                      color: on ? Colors.white : const Color(0xFF272B36),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  constraints: const BoxConstraints(minWidth: 20),
                  height: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: on ? Colors.white : const Color(0xFFE3E7EF),
                    borderRadius: BorderRadius.circular(9999),
                  ),
                  child: Text(
                    '$count',
                    style: GoogleFonts.notoSans(
                      fontSize: 12,
                      color: on ? MkColors.brand : Colors.black,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          seg(_CreatorListing.all, 'All', all),
          const SizedBox(width: 13),
          seg(_CreatorListing.products, 'Products', products),
          const SizedBox(width: 13),
          seg(_CreatorListing.services, 'Services', services),
        ],
      ),
    );
  }
}

/// Filter chip with a count badge (Creator store, Search results…).
class MkCountChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  const MkCountChip({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 40,
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
        decoration: ShapeDecoration(
          color: selected
              ? const Color(0xFFFA3F5E).withValues(alpha: 0.25)
              : Colors.white,
          shape: StadiumBorder(
            side: BorderSide(
              color:
                  selected ? const Color(0xFFFA3F5E) : const Color(0xFF272B36),
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: GoogleFonts.notoSans(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                color: selected ? const Color(0xFFFA3F5E) : MkColors.ink,
              ),
            ),
            const SizedBox(width: 4),
            Container(
              constraints: const BoxConstraints(minWidth: 20),
              height: 19,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected
                    ? const Color(0xFFFA3F5E)
                    : const Color(0xFFE3E7EF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: GoogleFonts.notoSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: selected ? Colors.white : const Color(0xFF272B36),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
