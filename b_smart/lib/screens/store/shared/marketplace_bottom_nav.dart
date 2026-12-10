import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

/// One tab of [MarketplaceBottomNav]. An item with a null [svgAsset] is the
/// raised centre "+" button.
class MarketplaceNavEntry {
  final String? svgAsset;
  final String label;

  const MarketplaceNavEntry({required this.svgAsset, required this.label});

  bool get isCenter => svgAsset == null;
}

/// Figma "BNB-04" (Mobile › Home, node 1149:47471): white bar with a curved
/// notch, labelled tabs either side and a raised pink "+" button.
class MarketplaceBottomNav extends StatelessWidget {
  static const Color active = Color(0xFFFA3F5E);
  static const Color inactive = Color(0xFF555964);
  // Figma bar is 75pt; audit 2026-12-10 trims 10pt of bottom padding
  // (the 64pt tabs keep their size).
  static const double barHeight = 65;
  static const double _buttonRise = 13;
  static const double _notchGap = 103;

  final List<MarketplaceNavEntry> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const MarketplaceBottomNav({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final centerIndex = items.indexWhere((e) => e.isCenter);
    final left = centerIndex < 0 ? items : items.sublist(0, centerIndex);
    final right = centerIndex < 0
        ? <MarketplaceNavEntry>[]
        : items.sublist(centerIndex + 1);

    Widget tab(int index) => _NavTab(
          entry: items[index],
          selected: index == selectedIndex,
          onTap: () => onSelected(index),
        );

    return SizedBox(
      height: barHeight + _buttonRise + bottomInset,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            left: 0,
            right: 0,
            top: _buttonRise,
            bottom: 0,
            child: CustomPaint(painter: _NotchBarPainter()),
          ),
          // Figma: tabs in two groups (16pt from the edges) with a 103pt
          // gap for the notch. Each tab takes an equal share of its side, so
          // on phones narrower than 402pt the tabs never slide into the curve.
          Positioned(
            left: 16,
            right: 16,
            top: _buttonRise,
            height: barHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Row(children: [
                    for (var i = 0; i < left.length; i++)
                      Expanded(child: tab(i)),
                  ]),
                ),
                if (centerIndex >= 0) const SizedBox(width: _notchGap),
                Expanded(
                  child: Row(children: [
                    for (var i = 0; i < right.length; i++)
                      Expanded(child: tab(centerIndex + 1 + i)),
                  ]),
                ),
              ],
            ),
          ),
          if (centerIndex >= 0)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Center(
                child: _CenterButton(onTap: () => onSelected(centerIndex)),
              ),
            ),
        ],
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  final MarketplaceNavEntry entry;
  final bool selected;
  final VoidCallback onTap;

  const _NavTab({
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color =
        selected ? MarketplaceBottomNav.active : MarketplaceBottomNav.inactive;
    return Semantics(
      button: true,
      selected: selected,
      label: entry.label,
      child: InkResponse(
        onTap: selected ? null : onTap,
        radius: 36,
        // Figma "navigation/menu": 64pt tall, 10pt padding, 24pt icon,
        // 4pt gap, Roboto 14 label; top-aligned in the 75pt bar.
        child: SizedBox(
          height: 64,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              SvgPicture.asset(
                entry.svgAsset!,
                width: 24,
                height: 24,
                colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  entry.label,
                  maxLines: 1,
                  style: GoogleFonts.roboto(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                    color: color,
                    height: 16.4 / 14,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CenterButton extends StatelessWidget {
  final VoidCallback onTap;

  const _CenterButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Add',
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 50,
          height: 50,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Soft pink glow behind the button.
              Container(
                width: 46,
                height: 46,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: Color(0x99FA3F5E), blurRadius: 10),
                  ],
                ),
              ),
              Container(
                width: 50,
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: MarketplaceBottomNav.active,
                  border: Border.all(color: const Color(0xFFD21232), width: 2),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 5,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: SvgPicture.asset(
                  'assets/store/marketplace/nav/plus.svg',
                  width: 28,
                  height: 28,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// White bar whose top edge dips into a curve under the centre button. Curve
/// geometry is taken from the Figma "bg" vector (402 × 75, notch depth 51).
class _NotchBarPainter extends CustomPainter {
  const _NotchBarPainter();

  Path _path(Size size) {
    final cx = size.width / 2;
    return Path()
      ..moveTo(0, 0)
      ..lineTo(cx - 73, 0)
      ..cubicTo(cx - 58.64, 0, cx - 47.58, 12.30, cx - 40.96, 25.04)
      ..cubicTo(cx - 32.89, 40.54, cx - 17.57, 51, cx, 51)
      ..cubicTo(cx + 17.57, 51, cx + 32.89, 40.54, cx + 40.96, 25.04)
      ..cubicTo(cx + 47.58, 12.30, cx + 58.64, 0, cx + 73, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _path(size);
    // Figma drop shadow y −2, blur 5, softened to 12% black (audit).
    canvas.drawPath(
      path.shift(const Offset(0, -2)),
      Paint()
        ..color = const Color(0x1F000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _NotchBarPainter oldDelegate) => false;
}
