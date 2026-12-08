// Order follow-up screens (Figma Mobile › "Cancel product", "Cancel
// product 2", "Return product", "Replace product", "Cancel services",
// "Reschedule services").
//
// Cancelling uses the real cancel endpoints. The backend has no return,
// replacement or reschedule endpoints yet, so those screens send the
// request to the seller as a chat message and say so plainly.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../api/chat_api.dart';
import '../store_address_book.dart';
import '../store_models.dart';
import '../store_order_tracking_page.dart';
import '../store_saved_address_page.dart';
import '../visitor_service_booking_flow_page.dart' show mkServiceSlotLabels;
import 'marketplace_availability_picker.dart';
import 'marketplace_creator_page.dart' show MkTopBar;
import 'marketplace_detail_cards.dart';
import 'marketplace_detail_widgets.dart';
import 'marketplace_figma_home.dart';
import 'store_money.dart';
import 'store_shared_widgets.dart';

enum MkOrderAction { cancel, returnItem, replace }

Map<String, dynamic>? _asMap(dynamic v) =>
    v is Map ? v.map((k, val) => MapEntry(k.toString(), val)) : null;

/// Seller / provider user id of an order or booking, or ''.
String mkSellerIdOfOrder(TrackingOrder o) {
  final items = o.raw['items'];
  final first = items is List && items.isNotEmpty ? _asMap(items.first) : null;
  for (final v in [
    o.raw['seller'],
    o.raw['seller_id'],
    o.raw['provider'],
    o.raw['provider_id'],
    _asMap(o.raw['service'])?['user_id'],
    _asMap(first?['product'])?['user_id'],
    first?['seller'],
    first?['seller_id'],
  ]) {
    if (v is String && v.trim().isNotEmpty) return v.trim();
    final m = _asMap(v);
    final id = '${m?['_id'] ?? m?['id'] ?? ''}'.trim();
    if (id.isNotEmpty) return id;
  }
  return '';
}

String _sellerNameOf(TrackingOrder o) {
  final items = o.raw['items'];
  final first = items is List && items.isNotEmpty ? _asMap(items.first) : null;
  for (final c in [
    _asMap(o.raw['seller']),
    _asMap(o.raw['provider']),
    _asMap(_asMap(o.raw['service'])?['user_id']),
    _asMap(_asMap(first?['product'])?['user_id']),
  ]) {
    final n = '${c?['full_name'] ?? c?['name'] ?? c?['username'] ?? ''}'.trim();
    if (n.isNotEmpty) return n;
  }
  return '';
}

/// Sends [text] to the order's seller. Returns false when that fails.
Future<bool> _messageSeller(TrackingOrder o, String text) async {
  final id = mkSellerIdOfOrder(o);
  if (id.isEmpty) return false;
  try {
    final convo = await ChatApi().createOrGetConversation(participantId: id);
    final convoId = '${convo['_id'] ?? convo['id'] ?? ''}';
    if (convoId.isEmpty) return false;
    await ChatApi().sendMessage(conversationId: convoId, payload: {
      'text': text,
      'mediaUrl': '',
      'mediaType': 'none',
    });
    return true;
  } catch (_) {
    return false;
  }
}

String _orderRef(TrackingOrder o) =>
    o.id.length > 8 ? o.id.substring(o.id.length - 8).toUpperCase() : o.id;

/// Item summary card at the top of every follow-up screen.
class _OrderItemCard extends StatelessWidget {
  final TrackingOrder order;
  final Widget? footer;
  const _OrderItemCard({required this.order, this.footer});

  @override
  Widget build(BuildContext context) {
    final seller = _sellerNameOf(order);
    final first = order.lines.isEmpty ? null : order.lines.first;
    final subCount = order.isService ? order.lines.length - 1 : 0;
    return MkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 60,
                  height: 60,
                  child: StoreItemImage(
                    imageUrl: order.imageUrl,
                    icon: order.isService
                        ? LucideIcons.briefcaseBusiness
                        : LucideIcons.package,
                    fit: BoxFit.cover,
                    debugLabel: 'mk-order-action',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (seller.isNotEmpty)
                      Text.rich(
                          TextSpan(children: [
                            const TextSpan(text: 'by '),
                            TextSpan(
                                text: seller,
                                style: const TextStyle(
                                    decoration: TextDecoration.underline)),
                          ]),
                          style: mkSegoe(12, color: const Color(0xFF555964))),
                    const SizedBox(height: 4),
                    Text(
                        order.isService
                            ? order.title
                            : (first?.title ?? order.title),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: mkSegoe(14, weight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(
                        order.isService
                            ? '${subCount > 0 ? subCount : 1} service${subCount > 1 ? 's' : ''} purchased'
                            : 'Qty ${first?.quantity ?? 1}',
                        style: mkSegoe(12, color: const Color(0xFF555964))),
                  ],
                ),
              ),
            ],
          ),
          if (footer != null) ...[
            const SizedBox(height: 8),
            const Divider(height: 1, color: Color(0xFFD9D9D9)),
            const SizedBox(height: 8),
            footer!,
          ],
        ],
      ),
    );
  }
}

class _ReasonTile extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _ReasonTile(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        button: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: selected ? MkColors.brand : const Color(0xFFC9CCD6)),
            ),
            child: Row(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                        color:
                            selected ? MkColors.brand : const Color(0xFF747883),
                        width: 2),
                  ),
                  child: selected
                      ? const DecoratedBox(
                          decoration: BoxDecoration(
                              color: MkColors.brand, shape: BoxShape.circle))
                      : null,
                ),
                const SizedBox(width: 10),
                Text(label,
                    style: mkSegoe(16,
                        weight: selected ? FontWeight.w600 : FontWeight.w400)),
              ],
            ),
          ),
        ),
      );
}

Widget _infoBox(List<String> lines) => Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFE6F4FA),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(LucideIcons.check,
                      size: 16, color: Color(0xFF0B6A8A)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(l,
                        style: mkSegoe(13, color: const Color(0xFF0B6A8A))),
                  ),
                ],
              ),
            ),
        ],
      ),
    );

Widget _bottomBar(BuildContext context, Widget child) => Container(
      padding: EdgeInsets.fromLTRB(
          16, 8, 16, MediaQuery.paddingOf(context).bottom + 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 5)],
      ),
      child: child,
    );

/// Cancel / return / replace one order part.
class MkOrderActionPage extends StatefulWidget {
  final TrackingOrder order;
  final MkOrderAction action;
  const MkOrderActionPage(
      {super.key, required this.order, required this.action});

  @override
  State<MkOrderActionPage> createState() => _MkOrderActionPageState();
}

class _MkOrderActionPageState extends State<MkOrderActionPage> {
  final _notes = TextEditingController();
  int _reason = 0;
  bool _busy = false;

  TrackingOrder get o => widget.order;

  List<String> get _reasons => switch (widget.action) {
        MkOrderAction.cancel when o.isService => const [
            'My plans changed',
            'Booked the wrong time',
            'Found another provider',
            'Other',
          ],
        MkOrderAction.cancel => const [
            'Ordered by mistake',
            'Found a better price',
            'Delivery is taking too long',
            'Changed my mind',
            'Other',
          ],
        MkOrderAction.returnItem => const [
            'Item arrived damaged',
            'Wrong item received',
            'Not as described',
            'Stopped working',
            'Changed my mind',
          ],
        MkOrderAction.replace => const [
            'Item arrived damaged',
            'Wrong item received',
            'Wrong size or colour',
            'Stopped working',
            'Other',
          ],
      };

  String get _title => switch (widget.action) {
        MkOrderAction.cancel => o.isService ? 'Cancel Service' : 'Cancel item',
        MkOrderAction.returnItem => 'Return item',
        MkOrderAction.replace => 'Replace item',
      };

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _busy = true);
    final reason = _reasons[_reason];
    final note = _notes.text.trim();
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    try {
      if (widget.action == MkOrderAction.cancel) {
        if (o.isService) {
          await StoreMockState.instance.cancelBuyerBooking(o.id);
        } else {
          await StoreMockState.instance.cancelBuyerOrder(o.id);
        }
        // Tell the seller why; the cancel endpoint takes no reason.
        await _messageSeller(o,
            'I cancelled order #${_orderRef(o)}. Reason: $reason${note.isEmpty ? '' : ' — $note'}');
        messenger.showSnackBar(const SnackBar(content: Text('Cancelled')));
        nav.pop(true);
      } else {
        final kind = widget.action == MkOrderAction.returnItem
            ? 'return'
            : 'replacement';
        final ok = await _messageSeller(o,
            'Hi! I’d like a $kind for order #${_orderRef(o)} (${o.title}). Reason: $reason${note.isEmpty ? '' : ' — $note'}');
        messenger.showSnackBar(SnackBar(
            content: Text(ok
                ? 'Your $kind request was sent to the seller in chat.'
                : "Couldn't reach the seller. Please try again.")));
        if (ok) nav.pop(true);
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cancel = widget.action == MkOrderAction.cancel;
    final showNotes = _reasons[_reason] == 'Other' || !cancel;
    final lines =
        o.isService && o.lines.length > 1 ? o.lines.skip(1).toList() : o.lines;
    return Scaffold(
      backgroundColor: MkDetail.pageBg,
      bottomNavigationBar: _bottomBar(
        context,
        MkPrimaryButton(
          label: switch (widget.action) {
            MkOrderAction.cancel => 'Cancel item',
            MkOrderAction.returnItem => 'Send return request',
            MkOrderAction.replace => 'Send replacement request',
          },
          busy: _busy,
          onTap: _submit,
        ),
      ),
      body: Column(
        children: [
          MkTopBar(title: _title),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _OrderItemCard(order: o),
                if (cancel && o.isService) ...[
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: () => Navigator.of(context).pushReplacement(
                        MaterialPageRoute<void>(
                            builder: (_) => MkReschedulePage(order: o))),
                    child: MkCard(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Need another time?',
                                    style:
                                        mkSegoe(18, weight: FontWeight.w600)),
                                Text('Reschedule instead and keep your booking',
                                    style: mkSegoe(12,
                                        color: const Color(0xFF555964))),
                              ],
                            ),
                          ),
                          const Icon(LucideIcons.chevronRight, size: 22),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                Text(
                    switch (widget.action) {
                      MkOrderAction.cancel => o.isService
                          ? 'Why are you cancelling?'
                          : 'Why you’re cancelling?',
                      _ => 'What went wrong?',
                    },
                    style: mkSegoe(18, weight: FontWeight.w600)),
                const SizedBox(height: 16),
                for (final (i, r) in _reasons.indexed) ...[
                  _ReasonTile(
                      label: r,
                      selected: i == _reason,
                      onTap: () => setState(() => _reason = i)),
                  const SizedBox(height: 14),
                ],
                if (showNotes) ...[
                  const SizedBox(height: 10),
                  MkNotesField(controller: _notes),
                ],
                const SizedBox(height: 16),
                MkCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                          widget.action == MkOrderAction.returnItem
                              ? 'Return Summary'
                              : widget.action == MkOrderAction.replace
                                  ? 'Replacement Summary'
                                  : 'Refund Summary',
                          style: mkSegoe(18, weight: FontWeight.w600)),
                      const SizedBox(height: 10),
                      for (final l in lines)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text('${l.title} × ${l.quantity}',
                                    style: mkSegoe(14,
                                        decoration: TextDecoration.underline,
                                        decorationStyle:
                                            TextDecorationStyle.dotted)),
                              ),
                              Text(formatStoreMoney(l.price * l.quantity),
                                  style: mkSegoe(14)),
                            ],
                          ),
                        ),
                      const Divider(height: 20, color: Color(0xFFC9CCD6)),
                      if (widget.action != MkOrderAction.replace)
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F5),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                    cancel
                                        ? 'You get back'
                                        : 'Refund if approved',
                                    style: mkSegoe(16)),
                              ),
                              Text(formatStoreMoney(o.amount),
                                  style: mkSegoe(20,
                                      weight: FontWeight.w600,
                                      color: MkColors.brand)),
                            ],
                          ),
                        ),
                      const SizedBox(height: 10),
                      _infoBox(cancel
                          ? const [
                              'Refunds go back automatically to how you paid.',
                            ]
                          : const [
                              'The seller reviews your request in chat.',
                              'You’ll hear back from them there.',
                            ]),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Figma "Reschedule services": pick a new slot and send it to the provider.
class MkReschedulePage extends StatefulWidget {
  final TrackingOrder order;
  const MkReschedulePage({super.key, required this.order});

  @override
  State<MkReschedulePage> createState() => _MkReschedulePageState();
}

class _MkReschedulePageState extends State<MkReschedulePage> {
  static const _fallbackSlots = [
    '9:00 AM',
    '10:00 AM',
    '11:00 AM',
    '12:00 PM',
    '2:00 PM',
    '3:00 PM',
    '4:00 PM',
    '5:00 PM',
  ];
  final _notes = TextEditingController();
  late DateTime _date = _dates.first;
  String? _time;
  String? _duration;
  bool _busy = false;

  List<DateTime> get _dates {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day + 1);
    return [for (var i = 0; i < 14; i++) start.add(Duration(days: i))];
  }

  Map<String, dynamic> get _serviceRaw =>
      _asMap(widget.order.raw['service']) ?? const {};

  List<String> _slots(DateTime d) =>
      mkServiceSlotLabels(_serviceRaw, d) ?? _fallbackSlots;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: _dates.first,
      lastDate: _dates.first.add(const Duration(days: 90)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _submit() async {
    if (_time == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pick a new time first.')));
      return;
    }
    setState(() => _busy = true);
    final o = widget.order;
    final when = '${MaterialLocalizations.of(context).formatMediumDate(_date)}'
        ' · $_time';
    final where = StoreAddressBook.instance.selected?.summaryLine;
    final note = _notes.text.trim();
    final ok = await _messageSeller(
        o,
        [
          'Hi! Could we reschedule booking #${_orderRef(o)} (${o.title}) to $when?',
          if (_duration != null)
            'Duration: ${_duration!.replaceAll('-', ' to ')}',
          if (where != null && where.isNotEmpty) 'Location: $where',
          if (note.isNotEmpty) 'Note: $note',
        ].join('\n'));
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok
            ? 'Reschedule request sent to the provider in chat.'
            : "Couldn't reach the provider. Please try again.")));
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final slot = o.raw['time_slot'];
    final date = DateTime.tryParse('${o.raw['booking_date'] ?? ''}');
    Widget info(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              Icon(icon, size: 16, color: const Color(0xFF272B36)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: mkSegoe(13, color: const Color(0xFF272B36))),
              ),
            ],
          ),
        );
    return Scaffold(
      backgroundColor: MkDetail.pageBg,
      bottomNavigationBar: _bottomBar(
        context,
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_time != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFDDF5DF),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                    '✓ Selected: ${MaterialLocalizations.of(context).formatShortMonthDay(_date)} · $_time',
                    style: mkSegoe(14, color: const Color(0xFF128A3E))),
              ),
              const SizedBox(height: 8),
            ],
            MkPrimaryButton(label: 'Confirm', busy: _busy, onTap: _submit),
          ],
        ),
      ),
      body: Column(
        children: [
          const MkTopBar(title: 'Reschedule'),
          Expanded(
            child: AnimatedBuilder(
              animation: StoreAddressBook.instance,
              builder: (context, _) => ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _OrderItemCard(
                    order: o,
                    footer: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Current Scheduled Info',
                            style: mkSegoe(14, weight: FontWeight.w600)),
                        if (date != null)
                          info(
                              LucideIcons.calendarDays,
                              [
                                MaterialLocalizations.of(context)
                                    .formatMediumDate(date),
                                if (slot is Map && slot['start'] != null)
                                  '${slot['start']}',
                              ].join(' · ')),
                        if (o.address.trim().isNotEmpty)
                          info(LucideIcons.mapPin,
                              o.address.replaceAll('\n', ', ')),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  MkCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        MkAvailabilityPicker(
                          dates: _dates,
                          selectedDate: _date,
                          isDateUnavailable: (d) => _slots(d).isEmpty,
                          onDateSelected: (d) => setState(() {
                            _date = d;
                            if (!_slots(d).contains(_time)) _time = null;
                          }),
                          onMonthTap: _pickDate,
                          times: _slots(_date),
                          selectedTime: _time,
                          onTimeSelected: (t) => setState(() => _time = t),
                          dayUnavailableMessage: null,
                          durations: const ['1-2 hrs', '2-3 hrs', '3-4 hrs'],
                          selectedDuration: _duration,
                          onDurationSelected: (d) =>
                              setState(() => _duration = d),
                          locationLabel:
                              StoreAddressBook.instance.selected?.summaryLine,
                          onLocationTap: () async {
                            final picked = await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const StoreSavedAddressPage(
                                    selectMode: true),
                              ),
                            );
                            if (picked != null) {
                              StoreAddressBook.instance.select(picked.id);
                            }
                          },
                        ),
                        const SizedBox(height: 24),
                        MkNotesField(controller: _notes),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
