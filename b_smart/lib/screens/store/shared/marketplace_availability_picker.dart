// Date / time / duration / location picker from the Figma "Select
// Availability" screen and "Change Availability" sheet.
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'marketplace_detail_widgets.dart';
import 'marketplace_figma_home.dart';

TextStyle _label() => GoogleFonts.roboto(
    fontSize: 16, fontWeight: FontWeight.w500, color: MkColors.ink);

/// "10:00 AM" → "10 AM", "10:30 AM" stays.
String mkShortTime(String label) => label.replaceAll(':00 ', ' ');

class MkAvailabilityPicker extends StatelessWidget {
  final List<DateTime> dates;
  final DateTime selectedDate;
  final bool Function(DateTime) isDateUnavailable;
  final ValueChanged<DateTime> onDateSelected;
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
                title: Text(d.replaceAll('-', ' to '),
                    style: GoogleFonts.roboto(fontSize: 16)),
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

  Widget _dropdown(String text, VoidCallback onTap,
          {bool placeholder = false}) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: MkDetail.pageBg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.roboto(
                        fontSize: placeholder ? 16 : 15, color: MkColors.ink)),
              ),
              const Icon(LucideIcons.chevronDown,
                  size: 22, color: MkColors.ink),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Select Date', style: _label())),
            GestureDetector(
              onTap: onMonthTap,
              behavior: HitTestBehavior.opaque,
              child: Row(
                children: [
                  Text(DateFormat('MMMM yyyy').format(selectedDate),
                      style: GoogleFonts.roboto(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: MkColors.brand)),
                  const SizedBox(width: 6),
                  const Icon(LucideIcons.chevronDown,
                      size: 20, color: MkColors.brand),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 76,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: dates.length,
            separatorBuilder: (_, __) => const SizedBox(width: 20),
            itemBuilder: (context, i) {
              final d = dates[i];
              final off = isDateUnavailable(d);
              final sel = _sameDay(d, selectedDate);
              final color = sel
                  ? MkColors.brand
                  : off
                      ? MkDetail.grey2
                      : MkColors.ink;
              final deco = off ? TextDecoration.lineThrough : null;
              return GestureDetector(
                onTap: off ? null : () => onDateSelected(d),
                child: Container(
                  width: 53,
                  decoration: BoxDecoration(
                    color: sel
                        ? MkColors.brand.withValues(alpha: 0.12)
                        : off
                            ? MkDetail.pageBg
                            : Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: sel
                          ? MkColors.brand
                          : off
                              ? MkDetail.pageBg
                              : MkDetail.grey,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Text(DateFormat('EEE').format(d),
                          style: GoogleFonts.roboto(
                              fontSize: 12, color: color, decoration: deco)),
                      Text('${d.day}',
                          style: GoogleFonts.roboto(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              color: color,
                              decoration: deco)),
                      Text(DateFormat('MMM').format(d),
                          style: GoogleFonts.roboto(
                              fontSize: 12, color: color, decoration: deco)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        Text('Select Time', style: _label()),
        const SizedBox(height: 12),
        if (dayUnavailableMessage != null)
          Text(dayUnavailableMessage!,
              style: GoogleFonts.roboto(fontSize: 14, color: MkColors.brand))
        else if (times.isEmpty)
          Text('No time slots on this day.',
              style: GoogleFonts.roboto(fontSize: 14, color: MkDetail.grey))
        else
          Wrap(
            spacing: 12,
            runSpacing: 16,
            children: [
              for (final t in times)
                GestureDetector(
                  onTap: () => onTimeSelected(t),
                  // No `alignment`: it would stretch each pill to full width.
                  child: Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 13),
                    decoration: ShapeDecoration(
                      color: t == selectedTime
                          ? MkColors.brand.withValues(alpha: 0.12)
                          : Colors.white,
                      shape: StadiumBorder(
                        side: BorderSide(
                            color: t == selectedTime
                                ? MkColors.brand
                                : MkColors.ink),
                      ),
                    ),
                    child: Text(mkShortTime(t),
                        style: GoogleFonts.roboto(
                            fontSize: 14,
                            color: t == selectedTime
                                ? MkColors.brand
                                : MkColors.ink)),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 16),
        Text('Durations', style: _label()),
        const SizedBox(height: 12),
        _dropdown(
            selectedDuration == null
                ? 'Choose Durations'
                : selectedDuration!.replaceAll('-', ' to '),
            () => _pickDuration(context),
            placeholder: selectedDuration == null),
        const SizedBox(height: 16),
        Text('Location', style: _label()),
        const SizedBox(height: 12),
        _dropdown(
          (locationLabel ?? '').trim().isEmpty
              ? 'Select Location'
              : locationLabel!,
          onLocationTap,
          placeholder: (locationLabel ?? '').trim().isEmpty,
        ),
      ],
    );
  }
}
