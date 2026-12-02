// Creator store page (Figma "Creator store"), opened from the PEOPLE tab.
// Profile details come from the creator's store profile; listings are that
// creator's items in the live marketplace catalog.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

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
              MkRoundIconButton(
                icon: LucideIcons.chevronLeft,
                onTap: () => Navigator.of(context).maybePop(),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: title == null
                    ? const SizedBox.shrink()
                    : Text(
                        title!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.sourceSans3(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: MkColors.ink,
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
  const MkRoundIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.activeIcon,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white,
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
  const MkCreatorPage({super.key, required this.creator});

  @override
  State<MkCreatorPage> createState() => _MkCreatorPageState();
}

class _MkCreatorPageState extends State<MkCreatorPage> {
  _CreatorListing _filter = _CreatorListing.all;

  MkCreator get c => widget.creator;

  @override
  void initState() {
    super.initState();
    StoreProfileState.instance.addListener(_changed);
    StoreMockState.instance.addListener(_changed);
    MkFollowing.ids.addListener(_changed);
    unawaited(StoreProfileState.instance.ensureLoaded(c.id));
    unawaited(MkFollowing.load());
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

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          MkTopBar(
            trailing: MkRoundIconButton(
              icon: Icons.favorite_border_rounded,
              activeIcon: Icons.favorite_rounded,
              active: following,
              onTap: _toggleFollow,
            ),
          ),
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                    child: _ProfileCard(
                      creator: c,
                      title: title,
                      location: location,
                      about: about,
                      tags: tags,
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        MkCountChip(
                          label: 'All',
                          count: products.length + services.length,
                          selected: _filter == _CreatorListing.all,
                          onTap: () =>
                              setState(() => _filter = _CreatorListing.all),
                        ),
                        const SizedBox(width: 10),
                        MkCountChip(
                          label: 'Products',
                          count: products.length,
                          selected: _filter == _CreatorListing.products,
                          onTap: () => setState(
                              () => _filter = _CreatorListing.products),
                        ),
                        const SizedBox(width: 10),
                        MkCountChip(
                          label: 'Services',
                          count: services.length,
                          selected: _filter == _CreatorListing.services,
                          onTap: () => setState(
                              () => _filter = _CreatorListing.services),
                        ),
                      ],
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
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

class _ProfileCard extends StatelessWidget {
  final MkCreator creator;
  final String title;
  final String location;
  final String about;
  final List<String> tags;
  const _ProfileCard({
    required this.creator,
    required this.title,
    required this.location,
    required this.about,
    required this.tags,
  });

  @override
  Widget build(BuildContext context) {
    final meta = GoogleFonts.sourceSans3(fontSize: 14, color: MkColors.ink);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFEDEE3), Color(0xFFDCD8FA)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            height: 80,
            child: FittedBox(child: MkRingAvatar(creator: creator)),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Flexible(
                child: Text(
                  creator.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.sourceSans3(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: MkColors.ink,
                  ),
                ),
              ),
              if (creator.verified) ...[
                const SizedBox(width: 5),
                const Icon(Icons.verified, size: 20, color: Color(0xFF22A447)),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(title,
              style: GoogleFonts.roboto(fontSize: 14, color: MkColors.ink)),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.star_rounded,
                        size: 17, color: Color(0xFFFFA01B)),
                    const SizedBox(width: 1),
                    Text(
                      '${(creator.rating ?? 0).toStringAsFixed(1)} (${creator.reviews})',
                      style: meta,
                    ),
                  ],
                ),
              ),
              if (location.isNotEmpty) ...[
                Container(
                  width: 5,
                  height: 5,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: const BoxDecoration(
                      color: Colors.black, shape: BoxShape.circle),
                ),
                Flexible(
                  child: Text(location,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: meta.copyWith(color: const Color(0xFF272B36))),
                ),
              ],
            ],
          ),
          if (about.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              about,
              style: GoogleFonts.roboto(
                fontSize: 16,
                color: const Color(0xFF272B36),
                height: 1.44,
              ),
            ),
          ],
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 9,
              runSpacing: 8,
              children: [
                for (final t in tags)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFACF4FC),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      t,
                      style: GoogleFonts.roboto(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF272B36),
                      ),
                    ),
                  ),
              ],
            ),
          ],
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
              style: GoogleFonts.roboto(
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
                style: GoogleFonts.roboto(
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
