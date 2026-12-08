import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'shared/marketplace_creator_page.dart';
import 'shared/marketplace_detail_widgets.dart';
import 'shared/marketplace_detail_cards.dart';
import 'shared/marketplace_figma_home.dart';
import 'shared/store_shared_widgets.dart';
import 'store_address_book.dart';

/// Saved addresses (Figma "Address" / "Select Location").
///
/// Manage mode (default): default + other addresses with edit/delete.
/// Select mode (`selectMode: true`): search, current location and a radio
/// list; picking returns the [ShipAddress] via `Navigator.pop` (checkout and
/// service booking).
class StoreSavedAddressPage extends StatefulWidget {
  final bool selectMode;

  const StoreSavedAddressPage({super.key, this.selectMode = false});

  @override
  State<StoreSavedAddressPage> createState() => _StoreSavedAddressPageState();
}

class _StoreSavedAddressPageState extends State<StoreSavedAddressPage> {
  String _query = '';
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    unawaited(StoreAddressBook.instance.ensureLoaded());
  }

  Future<void> _openForm({ShipAddress? initial}) async {
    final result = await showAddressFormDialog(context, initial: initial);
    if (result == null || !mounted) return;
    final book = StoreAddressBook.instance;
    try {
      if (initial == null || initial.id.isEmpty) {
        await book.add(result);
      } else {
        await book.update(initial.id, result);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(book.lastErrorMessage ?? 'Could not save address.')),
      );
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(initial == null || initial.id.isEmpty
              ? 'Address added.'
              : 'Address updated.')),
    );
  }

  Future<void> _confirmDelete(ShipAddress address) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Delete address?'),
        content: Text('Remove "${address.label}" (${address.summaryLine})?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(d).pop(false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(d).pop(true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await StoreAddressBook.instance.remove(address.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(StoreAddressBook.instance.lastErrorMessage ??
                'Could not delete address.')),
      );
    }
  }

  Future<void> _setDefault(ShipAddress address) async {
    try {
      await StoreAddressBook.instance.setDefault(address.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(StoreAddressBook.instance.lastErrorMessage ??
                'Could not set default address.')),
      );
    }
  }

  /// Reads the device location and opens the form pre-filled with it.
  Future<void> _useCurrentLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Location permission denied');
      }
      final pos = await Geolocator.getCurrentPosition();
      final places =
          await placemarkFromCoordinates(pos.latitude, pos.longitude);
      final p = places.isEmpty ? null : places.first;
      if (!mounted) return;
      await _openForm(
        initial: ShipAddress(
          id: '',
          label: 'Home',
          name: '',
          phone: '',
          line1: [p?.street, p?.subLocality]
              .where((e) => (e ?? '').trim().isNotEmpty)
              .join(', '),
          city: p?.locality ?? '',
          state: p?.administrativeArea ?? '',
          pincode: p?.postalCode ?? '',
          isDefault: false,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't get your current location.")),
      );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  bool _matches(ShipAddress a) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return [a.label, a.name, a.line1, a.city, a.state, a.pincode]
        .any((f) => f.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MkDetail.pageBg,
      // Figma "Address": add button pinned at the bottom (manage mode).
      bottomNavigationBar: widget.selectMode
          ? null
          : AnimatedBuilder(
              animation: StoreAddressBook.instance,
              builder: (context, _) => StoreAddressBook.instance.addresses
                      .isEmpty
                  ? const SizedBox.shrink()
                  : Container(
                      padding: EdgeInsets.fromLTRB(16, 8, 16,
                          MediaQuery.paddingOf(context).bottom + 8),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(color: Color(0x33000000), blurRadius: 5)
                        ],
                      ),
                      child: MkPrimaryButton(
                        label: 'Add more address',
                        icon: LucideIcons.plus,
                        onTap: () => _openForm(),
                      ),
                    ),
            ),
      body: Column(
        children: [
          MkTopBar(title: widget.selectMode ? 'Select Location' : 'Address'),
          Expanded(
            child: AnimatedBuilder(
              animation: StoreAddressBook.instance,
              builder: (context, _) {
                final book = StoreAddressBook.instance;
                final all = book.addresses.where(_matches).toList();
                final selectedId = book.selected?.id;
                Widget body;
                if (book.loading && book.addresses.isEmpty) {
                  body = const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator()),
                  );
                } else if (book.addresses.isEmpty && book.lastError != null) {
                  body = Column(
                    children: [
                      StoreEmptyState(
                        icon: LucideIcons.cloudOff,
                        title: "Couldn't load addresses",
                        body: book.lastErrorMessage ?? 'Please try again.',
                      ),
                      TextButton(
                          onPressed: book.refresh, child: const Text('Retry')),
                    ],
                  );
                } else if (book.addresses.isEmpty) {
                  body = const StoreEmptyState(
                    icon: LucideIcons.mapPin,
                    title: 'No saved addresses',
                    body:
                        'Add a delivery address so you can check out without typing it every time.',
                  );
                } else if (widget.selectMode) {
                  body = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Saved Addresses',
                          style: mkSegoe(18, weight: FontWeight.w600)),
                      const SizedBox(height: 16),
                      for (final a in all) ...[
                        _AddressCard(
                          address: a,
                          selected: a.id == selectedId,
                          compactActions: true,
                          onTap: () {
                            book.select(a.id);
                            Navigator.of(context).pop(a);
                          },
                          onEdit: () => _openForm(initial: a),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ],
                  );
                } else {
                  final def = book.addresses.where((a) => a.isDefault).toList();
                  final defaultAddress =
                      def.isNotEmpty ? def.first : book.addresses.first;
                  final others =
                      all.where((a) => a.id != defaultAddress.id).toList();
                  body = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Default Address',
                          style: mkSegoe(18, weight: FontWeight.w600)),
                      const SizedBox(height: 16),
                      _AddressCard(
                        address: defaultAddress,
                        selected: true,
                        highlighted: true,
                        onTap: () => book.select(defaultAddress.id),
                        onEdit: () => _openForm(initial: defaultAddress),
                        onDelete: book.saving
                            ? null
                            : () => _confirmDelete(defaultAddress),
                      ),
                      if (others.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Text('Other Address',
                            style: mkSegoe(18, weight: FontWeight.w600)),
                        const SizedBox(height: 16),
                        for (final a in others) ...[
                          _AddressCard(
                            address: a,
                            selected: false,
                            onTap: book.saving ? null : () => _setDefault(a),
                            onEdit: () => _openForm(initial: a),
                            onDelete:
                                book.saving ? null : () => _confirmDelete(a),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ],
                    ],
                  );
                }
                return ListView(
                  padding: EdgeInsets.fromLTRB(
                      16, 24, 16, MediaQuery.of(context).padding.bottom + 24),
                  children: [
                    if (widget.selectMode) ...[
                      Container(
                        height: 52,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: const [
                            BoxShadow(color: Color(0x1A000000), blurRadius: 8),
                          ],
                        ),
                        child: Row(
                          children: [
                            const Icon(LucideIcons.search,
                                size: 22, color: MkColors.ink),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                onChanged: (v) =>
                                    setState(() => _query = v.trim()),
                                style: GoogleFonts.notoSans(fontSize: 14),
                                decoration: InputDecoration(
                                  isDense: true,
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: EdgeInsets.zero,
                                  hintText: 'Search Location',
                                  hintStyle: GoogleFonts.notoSans(
                                      fontSize: 14, color: MkDetail.text2),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      GestureDetector(
                        onTap: _useCurrentLocation,
                        child: Container(
                          height: 50,
                          padding: const EdgeInsets.symmetric(horizontal: 9),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: MkColors.brand),
                          ),
                          child: Row(
                            children: [
                              _locating
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: MkColors.brand))
                                  : const Icon(LucideIcons.locateFixed,
                                      size: 22, color: MkColors.brand),
                              const SizedBox(width: 9),
                              Text('Use my current location',
                                  style: GoogleFonts.notoSans(
                                      fontSize: 14, color: MkColors.brand)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
                    ],
                    body,
                    if (widget.selectMode || book.addresses.isEmpty) ...[
                      const SizedBox(height: 8),
                      _AddMore(onTap: () => _openForm()),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AddMore extends StatelessWidget {
  final VoidCallback onTap;
  const _AddMore({required this.onTap});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: onTap,
          style: TextButton.styleFrom(
              padding: EdgeInsets.zero, foregroundColor: MkColors.brand),
          icon: const Icon(LucideIcons.plus, size: 22),
          label: Text('Add more address',
              style: GoogleFonts.notoSans(
                  fontSize: 14, fontWeight: FontWeight.w500)),
        ),
      );
}

class _AddressCard extends StatelessWidget {
  final ShipAddress address;
  final bool selected;
  final bool highlighted;
  final bool compactActions;
  final VoidCallback? onTap;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;
  const _AddressCard({
    required this.address,
    required this.selected,
    required this.onTap,
    required this.onEdit,
    this.onDelete,
    this.highlighted = false,
    this.compactActions = false,
  });

  @override
  Widget build(BuildContext context) {
    final muted = GoogleFonts.notoSans(
        fontSize: 14,
        color: MkDetail.text2.withValues(alpha: 0.75),
        height: 1.4);
    Widget circle(IconData icon, VoidCallback? tap, Color color) =>
        GestureDetector(
          onTap: tap,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: highlighted ? Colors.white : MkDetail.pageBg,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20, color: color),
          ),
        );
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: highlighted ? const Color(0xFFF2E1E3) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border:
              Border.all(color: highlighted ? MkColors.brand : MkDetail.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: selected ? MkColors.brand : MkDetail.grey,
                        width: 2),
                  ),
                  child: selected
                      ? const DecoratedBox(
                          decoration: BoxDecoration(
                              color: MkColors.brand, shape: BoxShape.circle))
                      : null,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(address.label,
                      style: mkSegoe(18, weight: FontWeight.w600)),
                ),
                if (compactActions)
                  GestureDetector(
                    onTap: onEdit,
                    child: Row(
                      children: [
                        Text('Edit',
                            style: GoogleFonts.notoSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: MkColors.ink)),
                        const SizedBox(width: 8),
                        const Icon(LucideIcons.squarePen,
                            size: 20, color: MkColors.ink),
                      ],
                    ),
                  )
                else ...[
                  circle(LucideIcons.squarePen, onEdit, MkColors.ink),
                  if (onDelete != null) ...[
                    const SizedBox(width: 16),
                    circle(LucideIcons.trash2, onDelete, MkColors.brand),
                  ],
                ],
              ],
            ),
            const SizedBox(height: 16),
            Text(address.name,
                style: GoogleFonts.notoSans(fontSize: 14, color: MkColors.ink)),
            const SizedBox(height: 8),
            Text(address.line1, style: muted),
            const SizedBox(height: 8),
            Text(
                [address.city, address.state]
                        .where((e) => e.trim().isNotEmpty)
                        .join(', ') +
                    (address.pincode.isEmpty ? '' : ' - ${address.pincode}'),
                style: muted),
            if (!compactActions && address.phone.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text.rich(TextSpan(children: [
                TextSpan(text: 'Mobile: ', style: muted),
                TextSpan(
                    text: address.phone,
                    style:
                        GoogleFonts.notoSans(fontSize: 14, color: MkColors.ink)),
              ])),
            ],
          ],
        ),
      ),
    );
  }
}

/// Add / edit address sheet (Figma "Edit / Add Address").
///
/// Returns the saved [ShipAddress], or null when dismissed.
Future<ShipAddress?> showAddressFormDialog(
  BuildContext context, {
  ShipAddress? initial,
}) {
  return showModalBottomSheet<ShipAddress>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => _AddressFormSheet(initial: initial),
  );
}

const _indianStates = [
  'Andhra Pradesh', 'Arunachal Pradesh', 'Assam', 'Bihar', 'Chhattisgarh',
  'Delhi', 'Goa', 'Gujarat', 'Haryana', 'Himachal Pradesh', 'Jammu and Kashmir',
  'Jharkhand', 'Karnataka', 'Kerala', 'Ladakh', 'Madhya Pradesh', 'Maharashtra',
  'Manipur', 'Meghalaya', 'Mizoram', 'Nagaland', 'Odisha', 'Puducherry',
  'Punjab', 'Rajasthan', 'Sikkim', 'Tamil Nadu', 'Telangana', 'Tripura',
  'Uttar Pradesh', 'Uttarakhand', 'West Bengal', //
];

class _AddressFormSheet extends StatefulWidget {
  final ShipAddress? initial;
  const _AddressFormSheet({required this.initial});

  @override
  State<_AddressFormSheet> createState() => _AddressFormSheetState();
}

class _AddressFormSheetState extends State<_AddressFormSheet> {
  late final TextEditingController _label;
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _line1;
  late final TextEditingController _city;
  late final TextEditingController _pincode;
  String? _state;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _label = TextEditingController(text: initial?.label ?? 'Home');
    _name = TextEditingController(text: initial?.name ?? '');
    _phone = TextEditingController(text: initial?.phone ?? '');
    _line1 = TextEditingController(text: initial?.line1 ?? '');
    _city = TextEditingController(text: initial?.city ?? '');
    _pincode = TextEditingController(text: initial?.pincode ?? '');
    final s = initial?.state.trim() ?? '';
    _state = s.isEmpty ? null : s;
  }

  @override
  void dispose() {
    _label.dispose();
    _name.dispose();
    _phone.dispose();
    _line1.dispose();
    _city.dispose();
    _pincode.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final phone = _phone.text.trim();
    final line1 = _line1.text.trim();
    final city = _city.text.trim();
    final pincode = _pincode.text.trim();
    if (name.isEmpty ||
        phone.isEmpty ||
        line1.isEmpty ||
        city.isEmpty ||
        pincode.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Fill name, phone, address, city and pincode.')),
      );
      return;
    }
    Navigator.of(context).pop(ShipAddress(
      id: widget.initial?.id ?? '',
      label: _label.text.trim().isEmpty ? 'Home' : _label.text.trim(),
      name: name,
      phone: phone,
      line1: line1,
      city: city,
      state: _state ?? '',
      pincode: pincode,
      isDefault: widget.initial?.isDefault ?? false,
    ));
  }

  InputDecoration _deco(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.notoSans(fontSize: 16, color: MkDetail.text2),
        filled: true,
        fillColor: const Color(0xFFE1E7E7),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: MkColors.brand),
        ),
      );

  Widget _field(String label, Widget input) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(label,
                style: GoogleFonts.notoSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: MkColors.ink)),
            const SizedBox(height: 8),
            input,
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final isNew = widget.initial == null || widget.initial!.id.isEmpty;
    final text = GoogleFonts.notoSans(fontSize: 16, color: MkColors.ink);
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            Center(
              child: Container(
                width: 64,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0xFFE3E7EF),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(isNew ? 'Add Address' : 'Edit Address',
                        style: GoogleFonts.notoSans(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: MkColors.ink)),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.of(context).maybePop(),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                          color: MkDetail.pageBg, shape: BoxShape.circle),
                      child: const Icon(LucideIcons.x,
                          size: 20, color: MkColors.brand),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, indent: 24, endIndent: 24),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _field(
                        'Full Name',
                        TextField(
                            controller: _name,
                            style: text,
                            decoration: _deco('Enter Full name'))),
                    _field(
                        'Mobile Number',
                        TextField(
                            controller: _phone,
                            style: text,
                            keyboardType: TextInputType.phone,
                            decoration: _deco('Enter mobile number'))),
                    _field(
                        'Street Address',
                        TextField(
                            controller: _line1,
                            style: text,
                            decoration: _deco('Enter Street Address'))),
                    _field(
                        'City',
                        TextField(
                            controller: _city,
                            style: text,
                            decoration: _deco('Enter City'))),
                    _field(
                      'State',
                      DropdownButtonFormField<String>(
                        initialValue:
                            _indianStates.contains(_state) ? _state : null,
                        isExpanded: true,
                        icon: const Icon(Icons.arrow_drop_down,
                            color: MkColors.ink),
                        decoration: _deco('Select State'),
                        style: text,
                        items: [
                          for (final s in _indianStates)
                            DropdownMenuItem(value: s, child: Text(s)),
                        ],
                        onChanged: (v) => setState(() => _state = v),
                      ),
                    ),
                    _field(
                        'Pincode',
                        TextField(
                            controller: _pincode,
                            style: text,
                            keyboardType: TextInputType.number,
                            decoration: _deco('Enter Pincode'))),
                    _field(
                        'Save as',
                        TextField(
                            controller: _label,
                            style: text,
                            decoration: _deco('Home / Office'))),
                  ],
                ),
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(
                  24, 12, 24, MediaQuery.of(context).padding.bottom + 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                      color: Color(0x1A000000),
                      blurRadius: 10,
                      offset: Offset(0, -2)),
                ],
              ),
              child: MkPrimaryButton(label: 'Save Address', onTap: _save),
            ),
          ],
        ),
      ),
    );
  }
}
