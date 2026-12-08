// Date / time / duration / location picker from the Figma "Select
// Availability" screen (760:19417) and "Change Availability" sheet (817:1676).
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'marketplace_detail_cards.dart' show mkSegoe;
import 'marketplace_figma_home.dart';

const String _icons = 'assets/store/marketplace/detail';
const Color _chipBorder = Color(0xFF747883);
const Color _muted = Color(0xFF555964);
const Color _offText = Color(0xFF989CAB);
const Color _fieldBg = Color(0xFFF1F5F5);

TextStyle _label() => mkSegoe(18, weight: FontWeight.w600);

/// "10:00 AM" → "10 AM", "10:30 AM" stays.
String mkShortTime(String label) => label.replaceAll(':00 ', ' ');

/// Hour of day (0–23) of a "10:30 AM" label, or null.
int? _hourOf(String label) {
  final m = RegExp(r'(\d{1,2})(?::\d{2})?\s*([AP]M)', caseSensitive: false)
      .firstMatch(label);
  if (m == null) return null;
  var h = int.parse(m.group(1)!) % 12;
  if (m.group(2)!.toUpperCase() == 'PM') h += 12;
  return h;
}

/// Figma "Add Notes (optional)" block: 150pt field, 0/500 counter.
class MkNotesField extends StatelessWidget {
  final TextEditingController controller;
  const MkNotesField({super.key, required this.controller});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text.rich(TextSpan(children: [
            TextSpan(text: 'Add Notes ', style: _label()),
            TextSpan(text: '(optional)', style: mkSegoe(16, color: _muted)),
          ])),
          const SizedBox(height: 16),
          Container(
            height: 150,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _fieldBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: TextField(
              controller: controller,
              maxLines: null,
              expands: true,
              maxLength: 500,
              textAlignVertical: TextAlignVertical.top,
              style: mkSegoe(14, color: MkColors.ink, height: 1.45),
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                counterText: '',
                hintText: 'Please describe...',
                hintStyle: mkSegoe(14,
                    color: const Color(0xFF747883), height: 1.45),
              ),
            ),
          ),
          const SizedBox(height: 8),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, v, _) => Text('${v.text.length}/500',
                textAlign: TextAlign.right,
                style: mkSegoe(14, color: _muted, height: 1.45)),
          ),
        ],
      );
}

class MkAvailabilityPicker extends StatelessWidget {
  final List<DateTime> dates;
  final DateTime selectedDate;
  final bool Function(DateTime) isDateUnavailable;
  final ValueChanged<DateTime> onDateSelected;

  /// Opens a full calendar (month label and calendar button).
  final VoidCallback onMonthTap;
  final List<String> times;
  final String? selectedTime;
  final ValueChanged<String> onTimeSelected;
  final String? dayUnavailableMessage;
  final List<String> durations;
  final String? selectedDuration;
  final ValueChanged<String> onDurationSelected;
  final String? locationLabel;
  final VoidCallback onLocationTap;

  const MkAvailabilityPicker({
    super.key,
    required this.dates,
    required this.selectedDate,
    required this.isDateUnavailable,
    required this.onDateSelected,
    required this.onMonthTap,
    required this.times,
    required this.selectedTime,
    required this.onTimeSelected,
    required this.dayUnavailableMessage,
    required this.durations,
    required this.selectedDuration,
    required this.onDurationSelected,
    required this.locationLabel,
    required this.onLocationTap,
  });

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _pickDuration(BuildContext context) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            for (final d in durations)
              ListTile(
                title: Text(d.replaceAll('-', ' to '), style: mkSegoe(16)),
                trailing: d == selectedDuration
                    ? const Icon(LucideIcons.check, color: MkColors.brand)
                    : null,
                onTap: () => Navigator.of(context).pop(d),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked != null) onDurationSelected(picked);
  }

  Widget _dropdown(String text, VoidCallback onTap) => Semantics(
        button: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: _fieldBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: mkSegoe(16, color: MkColors.ink)),
                ),
                const SizedBox(width: 8),
                SvgPicture.asset('$_icons/chevron_down_brand.svg',
                    width: 20,
                    height: 20,
                    colorFilter:
                        const ColorFilter.mode(MkColors.ink, BlendMode.srcIn)),
              ],
            ),
          ),
        ),
      );

  Widget _dateChip(DateTime d) {
    final off = isDateUnavailable(d);
    final sel = _sameDay(d, selectedDate);
    final deco = off ? TextDecoration.lineThrough : null;
    final small = sel ? MkColors.brand : (off ? _offText : _muted);
    final big = sel ? MkColors.brand : (off ? _offText : Colors.black);
    return Semantics(
      button: true,
      selected: sel,
      enabled: !off,
      label: DateFormat('EEEE d MMMM').format(d),
      child: GestureDetector(
        onTap: off ? null : () => onDateSelected(d),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: sel
                ? MkColors.brand.withValues(alpha: 0.1)
                : off
                    ? _fieldBg
                    : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: off
                ? null
                : Border.all(color: sel ? MkColors.brand : _chipBorder),
          ),
          child: SizedBox(
            width: 35,
            child: ExcludeSemantics(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(DateFormat('EEE').format(d),
                      style: mkSegoe(12,
                          color: small, height: 1.4, decoration: deco)),
                  const SizedBox(height: 5),
                  Text('${d.day}',
                      style: mkSegoe(16,
                          weight: FontWeight.w600,
                          color: big,
                          height: 1.4,
                          decoration: deco)),
                  const SizedBox(height: 5),
                  Text(DateFormat('MMM').format(d),
                      style: mkSegoe(12,
                          color: small, height: 1.4, decoration: deco)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _timeGrid(List<String> slots) => LayoutBuilder(builder: (context, c) {
        final w = (c.maxWidth - 20) / 3;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final t in slots)
              Semantics(
                button: true,
                selected: t == selectedTime,
                child: GestureDetector(
                  onTap: () => onTimeSelected(t),
                  child: Container(
                    width: w,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: t == selectedTime
                          ? MkColors.brand.withValues(alpha: 0.1)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color:
                              t == selectedTime ? MkColors.brand : _chipBorder),
                    ),
                    child: Text(mkShortTime(t),
                        style: mkSegoe(14,
                            color: t == selectedTime
                                ? MkColors.brand
                                : Colors.black)),
                  ),
                ),
              ),
          ],
        );
      });

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<String>>{
      'Morning': [],
      'Afternoon': [],
      'Evening': [],
    };
    for (final t in times) {
      final h = _hourOf(t) ?? 9;
      groups[h < 12 ? 'Morning' : (h < 17 ? 'Afternoon' : 'Evening')]!.add(t);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Select Date', style: _label())),
            GestureDetector(
              onTap: onMonthTap,
              behavior: HitTestBehavior.opaque,
              child: SizedBox(
                height: 40,
                child: Row(
                  children: [
                    Text(DateFormat('MMMM yyyy').format(selectedDate),
                        style: GoogleFonts.roboto(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: MkColors.brand)),
                    const SizedBox(width: 8),
                    SvgPicture.asset('$_icons/chevron_down_brand.svg',
                        width: 20, height: 20),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 76,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: dates.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, i) =>
                      Center(child: _dateChip(dates[i])),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Semantics(
                button: true,
                label: 'Open calendar',
                child: GestureDetector(
                  onTap: onMonthTap,
                  child: Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x33000000),
                            blurRadius: 5,
                            offset: Offset(0, 2)),
                      ],
                    ),
                    child: SvgPicture.asset('$_icons/calendar.svg',
                        width: 24, height: 24),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text('Select Time', style: _label()),
        const SizedBox(height: 16),
        if (dayUnavailableMessage != null)
          Text(dayUnavailableMessage!,
              style: mkSegoe(14, color: MkColors.brand))
        else if (times.isEmpty)
          Text('No time slots on this day.',
              style: mkSegoe(14, color: _muted))
        else
          for (final (i, e) in groups.entries
              .where((e) => e.value.isNotEmpty)
              .indexed) ...[
            if (i > 0) const SizedBox(height: 16),
            Text(e.key, style: mkSegoe(16, color: MkColors.brand)),
            const SizedBox(height: 16),
            _timeGrid(e.value),
          ],
        const SizedBox(height: 24),
        Text('Durations', style: _label()),
        const SizedBox(height: 10),
        _dropdown(
            selectedDuration == null
                ? 'Choose Durations'
                : selectedDuration!.replaceAll('-', ' to '),
            () => _pickDuration(context)),
        const SizedBox(height: 24),
        Text('Location', style: _label()),
        const SizedBox(height: 10),
        _dropdown(
          (locationLabel ?? '').trim().isEmpty
              ? 'Select Location'
              : locationLabel!,
          onLocationTap,
        ),
      ],
    );
  }
}
