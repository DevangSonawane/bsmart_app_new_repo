// Marketplace "Profile" tab and "Edit Profile" (Figma Mobile › "Profile"
// 1080:14601, "Edit Profile" 1187:25606).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../api/upload_api.dart';
import '../../api/users_api.dart';
import '../../models/auth/auth_user_model.dart';
import '../../services/auth/auth_service.dart';
import '../../services/wallet_service.dart';
import '../../theme/theme_scope.dart';
import '../../utils/url_helper.dart';
import 'shared/marketplace_creator_page.dart' show MkTopBar;
import 'shared/marketplace_detail_cards.dart';
import 'shared/marketplace_detail_widgets.dart';
import 'shared/marketplace_figma_home.dart';
import 'shared/marketplace_orders.dart';
import 'shared/store_shared_widgets.dart';
import 'store_address_book.dart';
import 'store_bcoins_page.dart';
import 'store_saved_address_page.dart';
import 'store_vouchers_page.dart';
import 'store_wishlist.dart';
import 'store_wishlist_screen.dart';

String _maskPhone(String phone) {
  final p = phone.replaceAll(RegExp(r'\s'), '');
  if (p.length < 6) return p;
  final digits = p.startsWith('+91') ? p.substring(3) : p;
  final prefix = p.startsWith('+91') ? '+91 ' : '';
  if (digits.length < 4) return p;
  return '$prefix${digits.substring(0, 2)}${'*' * (digits.length - 4)}${digits.substring(digits.length - 2)}';
}

/// Profile tab body (a sliver for the store home scroll view).
class MkProfileSection extends StatefulWidget {
  const MkProfileSection({super.key});

  @override
  State<MkProfileSection> createState() => _MkProfileSectionState();
}

class _MkProfileSectionState extends State<MkProfileSection> {
  late Future<AuthUser?> _user = AuthService().fetchCurrentUser();
  late final Future<int> _coins = WalletService().getCoinBalance();
  late final Future<PackageInfo> _info = PackageInfo.fromPlatform();

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Future<void> _edit(AuthUser user) async {
    final changed = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => MkEditProfilePage(user: user)));
    if (changed == true && mounted) {
      setState(() => _user = AuthService().fetchCurrentUser());
    }
  }

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            16, MediaQuery.paddingOf(context).top + 16, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FutureBuilder<AuthUser?>(
              future: _user,
              builder: (context, snap) => _ProfileHeader(
                user: snap.data,
                loading: snap.connectionState != ConnectionState.done,
                onEdit: snap.data == null ? null : () => _edit(snap.data!),
              ),
            ),
            const SizedBox(height: 24),
            Text('My Account', style: mkSegoe(20, weight: FontWeight.w600)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FutureBuilder<int>(
                    future: _coins,
                    builder: (context, snap) => _AccountTile(
                      icon: LucideIcons.coins,
                      tint: const Color(0xFFF7E3A1),
                      iconColor: const Color(0xFF6B4E00),
                      title: 'B-coins',
                      subtitle: snap.hasData ? '${snap.data} Available' : '—',
                      onTap: () => _open(const StoreBCoinsPage()),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _AccountTile(
                    icon: LucideIcons.tag,
                    tint: const Color(0xFFFCE1E5),
                    iconColor: MkColors.brand,
                    title: 'Vouchers',
                    subtitle: 'None yet',
                    onTap: () => _open(const StoreVouchersPage()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AnimatedBuilder(
                    animation: WishlistState.instance,
                    builder: (context, _) => _AccountTile(
                      icon: LucideIcons.heart,
                      tint: const Color(0xFFD6F3F8),
                      iconColor: const Color(0xFF0E8FA8),
                      title: 'Wishlist',
                      subtitle: '${WishlistState.instance.count} Saved',
                      onTap: () => _open(const StoreWishlistScreen()),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            AnimatedBuilder(
              animation: StoreAddressBook.instance,
              builder: (context, _) => _RowGroup(rows: [
                _RowData(
                  icon: LucideIcons.mapPin,
                  tint: const Color(0xFFD8F5DE),
                  iconColor: const Color(0xFF1E9E4A),
                  title: 'Saved Address',
                  subtitle: StoreAddressBook.instance.selected?.summaryLine ??
                      'Add a delivery address',
                  onTap: () => _open(const StoreSavedAddressPage()),
                ),
                _RowData(
                  icon: LucideIcons.scrollText,
                  tint: const Color(0xFFFDEBD3),
                  iconColor: const Color(0xFFE08A00),
                  title: 'My Orders',
                  subtitle: 'Track, manage and review your purchases',
                  onTap: () => _open(const MkMyOrdersPage()),
                ),
                _RowData(
                  icon: LucideIcons.bell,
                  tint: const Color(0xFFFCE1E5),
                  iconColor: MkColors.brand,
                  title: 'Notifications',
                  subtitle: 'Orders, offers and bookings',
                  onTap: () =>
                      Navigator.of(context).pushNamed('/notifications'),
                ),
                // Replaces "Store role" (audit 2026-12-10).
                _RowData(
                  icon: LucideIcons.sunMoon,
                  tint: const Color(0xFFE6E1FC),
                  iconColor: const Color(0xFF6B4FD8),
                  title: 'Change appearance',
                  subtitle: switch (ThemeScope.of(context).themeMode) {
                    ThemeMode.light => 'Light',
                    ThemeMode.dark => 'Dark',
                    ThemeMode.system => 'Follow system theme',
                  },
                  onTap: () => _showAppearanceSheet(context),
                ),
              ]),
            ),
            const SizedBox(height: 24),
            Text('Support & Legal',
                style: mkSegoe(20, weight: FontWeight.w600)),
            const SizedBox(height: 16),
            _RowGroup(rows: [
              _RowData(
                icon: LucideIcons.headphones,
                tint: const Color(0xFFD6ECFB),
                iconColor: const Color(0xFF1677C9),
                title: 'Help & Support',
                subtitle: 'Chat with us about an order',
                onTap: () =>
                    Navigator.of(context).pushNamed('/contact-support'),
              ),
              _RowData(
                icon: LucideIcons.fileText,
                tint: const Color(0xFFF6DDFA),
                iconColor: const Color(0xFFB531C9),
                title: 'Legal & Privacy',
                subtitle: 'Terms, privacy and cancellation',
                onTap: () => Navigator.of(context).pushNamed('/privacy'),
              ),
            ]),
            const SizedBox(height: 24),
            FutureBuilder<PackageInfo>(
              future: _info,
              builder: (context, snap) => Text(
                  snap.hasData ? 'Bsmart Version ${snap.data!.version}' : '',
                  textAlign: TextAlign.center,
                  style: mkSegoe(12, color: const Color(0xFF555964))),
            ),
          ],
        ),
      ),
    );
  }
}

/// Figma Profile (1080:14601) header: centred 60pt avatar, name and masked
/// phone on a pink-to-white card, white edit button top right.
class _ProfileHeader extends StatelessWidget {
  final AuthUser? user;
  final bool loading;
  final VoidCallback? onEdit;
  const _ProfileHeader(
      {required this.user, required this.loading, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final name = (user?.fullName ?? '').trim().isNotEmpty
        ? user!.fullName!.trim()
        : (user?.username ?? (loading ? '' : 'You'));
    final phone = (user?.phone ?? '').trim();
    final avatar = UrlHelper.absoluteUrl(user?.avatarUrl ?? '');
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFB3C0)),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFCD9DF), Colors.white],
        ),
      ),
      child: Stack(
        children: [
          // Full width so the column centres (it hugged the left edge).
          SizedBox(
            width: double.infinity,
            child: Column(
              children: [
                const SizedBox(height: 1),
                ClipOval(
                  child: SizedBox(
                    width: 60,
                    height: 60,
                    child: loading
                        ? const ColoredBox(color: Color(0xFFF1F5F5))
                        : StoreItemImage(
                            imageUrl: avatar,
                            icon: LucideIcons.user,
                            fit: BoxFit.cover,
                            debugLabel: 'mk-profile-avatar',
                          ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(name,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: mkSegoe(20, weight: FontWeight.w600)),
                if (phone.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(_maskPhone(phone),
                      style: mkSegoe(14, color: const Color(0xFF272B36))),
                ],
                const SizedBox(height: 4),
              ],
            ),
          ),
          if (onEdit != null)
            Positioned(
              right: 0,
              top: 0,
              child: Semantics(
                button: true,
                label: 'Edit profile',
                child: GestureDetector(
                  onTap: onEdit,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                        color: Colors.white, shape: BoxShape.circle),
                    child: const Icon(LucideIcons.squarePen,
                        size: 20, color: Color(0xFF3A3A3A)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Light / Dark / Follow system, backed by the app-wide [ThemeScope]
/// notifier (same setting as Settings › Appearance).
void _showAppearanceSheet(BuildContext context) {
  final notifier = ThemeScope.of(context);
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => ListenableBuilder(
      listenable: notifier,
      builder: (ctx, _) {
        Widget option(ThemeMode mode, IconData icon, String label) {
          final on = notifier.themeMode == mode;
          return InkWell(
            onTap: () {
              notifier.setThemeMode(mode);
              Navigator.of(ctx).pop();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Icon(icon, size: 22, color: MkColors.ink),
                  const SizedBox(width: 12),
                  Expanded(
                      child:
                          Text(label, style: mkSegoe(16, color: MkColors.ink))),
                  Icon(on ? Icons.radio_button_checked : Icons.radio_button_off,
                      size: 22,
                      color: on ? MkColors.brand : const Color(0xFF8A8D97)),
                ],
              ),
            ),
          );
        }

        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                child: Text('Change appearance',
                    style: mkSegoe(20, weight: FontWeight.w600)),
              ),
              option(ThemeMode.light, LucideIcons.sun, 'Light'),
              option(ThemeMode.dark, LucideIcons.moon, 'Dark'),
              option(ThemeMode.system, LucideIcons.smartphone,
                  'Follow system theme'),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    ),
  );
}

class _AccountTile extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _AccountTile({
    required this.icon,
    required this.tint,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            boxShadow: const [
              BoxShadow(color: Color(0x33000000), blurRadius: 5)
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                    color: tint, borderRadius: BorderRadius.circular(6)),
                child: Icon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Flexible(
                    child: Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: mkSegoe(16)),
                  ),
                  const Icon(LucideIcons.chevronRight, size: 18),
                ],
              ),
              Text(subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: mkSegoe(12, color: const Color(0xFF555964))),
            ],
          ),
        ),
      );
}

class _RowData {
  final IconData icon;
  final Color tint;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _RowData({
    required this.icon,
    required this.tint,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
}

class _RowGroup extends StatelessWidget {
  final List<_RowData> rows;
  const _RowGroup({required this.rows});

  @override
  Widget build(BuildContext context) => MkCard(
        child: Column(
          children: [
            for (final (i, r) in rows.indexed) ...[
              if (i > 0) const Divider(height: 1, color: Color(0xFFE6E6E6)),
              InkWell(
                onTap: r.onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                            color: r.tint, shape: BoxShape.circle),
                        child: Icon(r.icon, size: 22, color: r.iconColor),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(r.title, style: mkSegoe(16)),
                            Text(r.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: mkSegoe(12,
                                    color: const Color(0xFF555964))),
                          ],
                        ),
                      ),
                      const Icon(LucideIcons.chevronRight, size: 20),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      );
}

/// Figma "Edit Profile": photo, name, email (read-only: the profile API
/// can't change it) and contact.
class MkEditProfilePage extends StatefulWidget {
  final AuthUser user;
  const MkEditProfilePage({super.key, required this.user});

  @override
  State<MkEditProfilePage> createState() => _MkEditProfilePageState();
}

class _MkEditProfilePageState extends State<MkEditProfilePage> {
  late final _name = TextEditingController(text: widget.user.fullName ?? '');
  late final _phone = TextEditingController(text: widget.user.phone ?? '');
  late final _email = TextEditingController(text: widget.user.email);
  late String _avatar = UrlHelper.absoluteUrl(widget.user.avatarUrl ?? '');
  String? _newAvatarUrl;
  bool _uploading = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _changePhoto() async {
    final file = await ImagePicker()
        .pickImage(source: ImageSource.gallery, maxWidth: 1024);
    if (file == null) return;
    setState(() => _uploading = true);
    try {
      final res = await UploadApi().uploadAvatarBytes(
          bytes: await file.readAsBytes(), filename: file.name);
      final url = '${res['avatar_url'] ?? res['url'] ?? res['fileUrl'] ?? ''}';
      if (url.isNotEmpty && mounted) {
        setState(() {
          _newAvatarUrl = url;
          _avatar = UrlHelper.absoluteUrl(url);
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Couldn't upload the photo.")));
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Enter your full name.')));
      return;
    }
    setState(() => _saving = true);
    try {
      await UsersApi().updateUser(
        widget.user.id,
        fullName: _name.text.trim(),
        phone: _phone.text.trim(),
        avatarUrl: _newAvatarUrl,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Couldn't save: $e")));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(String label, Widget input) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text.rich(TextSpan(children: [
              TextSpan(
                  text: label, style: mkSegoe(16, weight: FontWeight.w600)),
              TextSpan(text: ' *', style: mkSegoe(16, color: MkColors.brand)),
            ])),
            const SizedBox(height: 8),
            input,
          ],
        ),
      );

  InputDecoration _deco(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: mkSegoe(14, color: const Color(0xFF555964)),
        filled: true,
        fillColor: const Color(0xFFF1F5F5),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: MkColors.brand)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      bottomNavigationBar: Container(
        padding: EdgeInsets.fromLTRB(
            16, 8, 16, MediaQuery.paddingOf(context).bottom + 8),
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 5)],
        ),
        child: Row(
          children: [
            Expanded(
              child: MkPrimaryButton(
                  label: 'Cancel',
                  outlined: true,
                  onTap: () => Navigator.of(context).maybePop()),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: MkPrimaryButton(
                  label: 'Save Changes',
                  busy: _saving,
                  onTap: _uploading ? null : _save),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          const MkTopBar(title: 'Edit Profile'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: GestureDetector(
                    onTap: _uploading ? null : _changePhoto,
                    child: Stack(
                      children: [
                        Container(
                          width: 100,
                          height: 100,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: MkColors.brand),
                          ),
                          child: ClipOval(
                            child: StoreItemImage(
                              imageUrl: _avatar,
                              icon: LucideIcons.user,
                              fit: BoxFit.cover,
                              debugLabel: 'mk-edit-avatar',
                            ),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 4,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                                color: MkColors.brand, shape: BoxShape.circle),
                            child: _uploading
                                ? const Padding(
                                    padding: EdgeInsets.all(9),
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: Colors.white))
                                : const Icon(LucideIcons.camera,
                                    size: 18, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: _uploading ? null : _changePhoto,
                    child: Text('Change Photo',
                        style: mkSegoe(18,
                            weight: FontWeight.w600, color: MkColors.brand)),
                  ),
                ),
                const SizedBox(height: 16),
                _field(
                    'Full Name',
                    TextField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        style: mkSegoe(14),
                        decoration: _deco('Enter Full Name'))),
                _field(
                    'Email',
                    TextField(
                        controller:
                            TextEditingController(text: widget.user.email),
                        readOnly: true,
                        style: mkSegoe(14, color: const Color(0xFF555964)),
                        decoration: _deco('Enter Email Address'))),
                _field(
                    'Contact',
                    TextField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        style: mkSegoe(14),
                        decoration: _deco('Enter Contact'))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
