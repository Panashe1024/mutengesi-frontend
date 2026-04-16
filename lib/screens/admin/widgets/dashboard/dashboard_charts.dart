import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../../../constants/colors.dart';

/* -------------------------
   POS DUMMY ANALYTICS
-------------------------- */

class PosAnalytics {
  const PosAnalytics({
    required this.totalTransactionsToday,
    required this.totalSoldToday,
    required this.mostSoldProduct,
    required this.mostTransactionsMethod,
  });

  final int totalTransactionsToday;
  final String totalSoldToday;
  final String mostSoldProduct;
  final String mostTransactionsMethod;
}

PosAnalytics buildDummyPosAnalytics() {
  return const PosAnalytics(
    totalTransactionsToday: 128,
    totalSoldToday: '\$ 1,420.50',
    mostSoldProduct: 'Coke 500ml',
    mostTransactionsMethod: 'Mobile',
  );
}

/* -------------------------
  Companies registered (bar)
-------------------------- */

List<int> buildCompaniesRegisteredBarSeries({
  required List<Map<String, dynamic>> companies,
  required int fallbackTotal,
}) {
  final counts = List<int>.filled(12, 0);
  bool hasDates = false;

  for (final c in companies) {
    final raw = c['created_at'];
    DateTime? dt;
    if (raw is String) dt = DateTime.tryParse(raw);
    if (raw is DateTime) dt = raw;

    if (dt != null) {
      hasDates = true;
      counts[dt.month - 1] += 1;
    }
  }

  if (!hasDates) {
    final base = [2, 3, 4, 3, 5, 6, 5, 7, 6, 8, 7, 9];
    final boost = (fallbackTotal / 8).clamp(0.0, 4.0);
    return base.map((v) => (v + boost).round()).toList();
  }

  return counts;
}

class HoverBarChartJanDec extends StatefulWidget {
  const HoverBarChartJanDec({
    super.key,
    required this.values,
    required this.barColor,
  });

  final List<int> values;
  final Color barColor;

  @override
  State<HoverBarChartJanDec> createState() => _HoverBarChartJanDecState();
}

class _HoverBarChartJanDecState extends State<HoverBarChartJanDec> {
  int? hoverIndex;
  Offset? hoverPos;

  static const months = ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'];

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onExit: (_) => setState(() {
        hoverIndex = null;
        hoverPos = null;
      }),
      onHover: (e) {
        final box = context.findRenderObject() as RenderBox?;
        if (box == null) return;
        final local = box.globalToLocal(e.position);

        final i = _hitIndex(local.dx, box.size.width, widget.values.length);
        setState(() {
          hoverIndex = i;
          hoverPos = local;
        });
      },
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _JanDecHoverBarsPainter(
                values: widget.values,
                barColor: widget.barColor,
                hoverIndex: hoverIndex,
              ),
            ),
          ),
          if (hoverIndex != null && hoverPos != null)
            Positioned(
              left: _clampX(hoverPos!.dx, context),
              top: 8,
              child: _TooltipBubble(
                title: months[hoverIndex!],
                value: widget.values[hoverIndex!].toString(),
              ),
            ),
        ],
      ),
    );
  }

  int _hitIndex(double x, double width, int n) {
    if (n <= 1) return 0;
    const pad = 10.0;
    const gap = 8.0;
    final usable = math.max(1.0, width - pad * 2);
    final barW = math.max(6.0, (usable - gap * (n - 1)) / n);
    final slot = barW + gap;

    final lx = (x - pad).clamp(0.0, usable);
    return (lx / slot).floor().clamp(0, n - 1);
  }

  double _clampX(double x, BuildContext context) {
    final w = (context.findRenderObject() as RenderBox?)?.size.width ?? 0;
    return x.clamp(8.0, math.max(8.0, w - 150));
  }
}

class _JanDecHoverBarsPainter extends CustomPainter {
  _JanDecHoverBarsPainter({
    required this.values,
    required this.barColor,
    required this.hoverIndex,
  });

  final List<int> values;
  final Color barColor;
  final int? hoverIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    const padL = 10.0;
    const padR = 10.0;
    const padT = 10.0;
    const padB = 24.0;

    final w = math.max(1.0, size.width - padL - padR);
    final h = math.max(1.0, size.height - padT - padB);

    final maxV = values.reduce(math.max);
    final safeMax = maxV == 0 ? 1 : maxV;

    // subtle grid
    final gridPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.05)
      ..strokeWidth = 1;
    for (int i = 1; i <= 2; i++) {
      final y = padT + (h * i / 3);
      canvas.drawLine(Offset(padL, y), Offset(padL + w, y), gridPaint);
    }

    const gap = 8.0;
    final n = values.length;
    final barW = math.max(6.0, (w - gap * (n - 1)) / n);

    for (int i = 0; i < n; i++) {
      final v = values[i];
      final barH = (v / safeMax) * h;

      final x = padL + i * (barW + gap);
      final y = padT + (h - barH);

      final isHover = hoverIndex == i;
      final paint = Paint()
        ..style = PaintingStyle.fill
        ..color = isHover ? barColor : barColor.withValues(alpha: 0.75);

      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, barW, barH),
        const Radius.circular(10),
      );

      canvas.drawRRect(rrect, paint);

      if (isHover) {
        canvas.drawRRect(
          rrect.inflate(3),
          Paint()..color = barColor.withValues(alpha: 0.10),
        );
      }

      // month labels (tiny)
      final label = ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'][i];
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(fontSize: 10, color: Colors.black.withValues(alpha: 0.55), fontWeight: FontWeight.w600),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      tp.paint(canvas, Offset(x + (barW - tp.width) / 2, padT + h + 6));
    }
  }

  @override
  bool shouldRepaint(covariant _JanDecHoverBarsPainter oldDelegate) {
    return oldDelegate.values != values || oldDelegate.hoverIndex != hoverIndex;
  }
}

/* -------------------------
  Companies by location bars
-------------------------- */

class LocationBarItem {
  const LocationBarItem({required this.location, required this.count});
  final String location;
  final int count;
}

List<LocationBarItem> buildCompaniesByLocationBars({
  required List<Map<String, dynamic>> companies,
  required int fallbackTotal,
}) {
  final map = <String, int>{};
  bool hasCity = false;

  for (final c in companies) {
    final city = (c['city'] ?? c['location'] ?? '').toString().trim();
    if (city.isNotEmpty) {
      hasCity = true;
      map[city] = (map[city] ?? 0) + 1;
    }
  }

  if (!hasCity) {
    final base = <LocationBarItem>[
      const LocationBarItem(location: 'Harare', count: 12),
      const LocationBarItem(location: 'Bulawayo', count: 8),
      const LocationBarItem(location: 'Gweru', count: 6),
      const LocationBarItem(location: 'Mutare', count: 5),
      const LocationBarItem(location: 'Kwekwe', count: 4),
      const LocationBarItem(location: 'Masvingo', count: 3),
      const LocationBarItem(location: 'Chinhoyi', count: 3),
      const LocationBarItem(location: 'Bindura', count: 2),
    ];
    final boost = (fallbackTotal / 10).clamp(0, 6).toInt();
    return base.map((e) => LocationBarItem(location: e.location, count: e.count + boost)).toList();
  }

  final items = map.entries.map((e) => LocationBarItem(location: e.key, count: e.value)).toList()
    ..sort((a, b) => b.count.compareTo(a.count));

  return items.take(8).toList();
}

class HoverBarChartLocations extends StatefulWidget {
  const HoverBarChartLocations({super.key, required this.items});
  final List<LocationBarItem> items;

  @override
  State<HoverBarChartLocations> createState() => _HoverBarChartLocationsState();
}

class _HoverBarChartLocationsState extends State<HoverBarChartLocations> {
  int? hoverIndex;
  Offset? hoverPos;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onExit: (_) => setState(() {
        hoverIndex = null;
        hoverPos = null;
      }),
      onHover: (e) {
        final box = context.findRenderObject() as RenderBox?;
        if (box == null) return;

        final local = box.globalToLocal(e.position);
        final i = _hitIndex(local.dx, box.size.width, widget.items.length);

        setState(() {
          hoverIndex = i;
          hoverPos = local;
        });
      },
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _LocationBarsPainter(items: widget.items, hoverIndex: hoverIndex),
            ),
          ),
          if (hoverIndex != null && hoverPos != null)
            Positioned(
              left: _clampX(hoverPos!.dx, context),
              top: 8,
              child: _TooltipBubble(
                title: widget.items[hoverIndex!].location,
                value: widget.items[hoverIndex!].count.toString(),
              ),
            ),
        ],
      ),
    );
  }

  int? _hitIndex(double x, double width, int n) {
    if (n == 0) return null;
    const pad = 10.0;
    const gap = 10.0;
    final usable = math.max(1.0, width - pad * 2);
    final barW = math.max(6.0, (usable - gap * (n - 1)) / n);
    final slot = barW + gap;
    final lx = (x - pad).clamp(0.0, usable);
    return (lx / slot).floor().clamp(0, n - 1);
  }

  double _clampX(double x, BuildContext context) {
    final w = (context.findRenderObject() as RenderBox?)?.size.width ?? 0;
    return x.clamp(8.0, math.max(8.0, w - 160));
  }
}

class _LocationBarsPainter extends CustomPainter {
  _LocationBarsPainter({required this.items, required this.hoverIndex});
  final List<LocationBarItem> items;
  final int? hoverIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (items.isEmpty) return;

    const padL = 10.0;
    const padR = 10.0;
    const padT = 10.0;
    const padB = 22.0;

    final w = math.max(1.0, size.width - padL - padR);
    final h = math.max(1.0, size.height - padT - padB);

    final maxV = items.map((e) => e.count).reduce(math.max);
    final safeMax = maxV == 0 ? 1 : maxV;

    final gridPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.05)
      ..strokeWidth = 1;
    for (int i = 1; i <= 2; i++) {
      final y = padT + (h * i / 3);
      canvas.drawLine(Offset(padL, y), Offset(padL + w, y), gridPaint);
    }

    const gap = 10.0;
    final n = items.length;
    final barW = math.max(6.0, (w - gap * (n - 1)) / n);

    for (int i = 0; i < n; i++) {
      final v = items[i].count.toDouble();
      final barH = (v / safeMax) * h;

      final x = padL + i * (barW + gap);
      final y = padT + (h - barH);

      final isHover = hoverIndex == i;
      final paint = Paint()
        ..style = PaintingStyle.fill
        ..color = isHover ? kBlack : kBlack.withValues(alpha: 0.75);

      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, barW, barH),
        const Radius.circular(8),
      );

      canvas.drawRRect(rrect, paint);

      if (isHover) {
        canvas.drawRRect(
          rrect.inflate(3),
          Paint()..color = kBlack.withValues(alpha: 0.08),
        );
      }

      final tp = TextPainter(
        text: TextSpan(
          text: _short(items[i].location),
          style: TextStyle(fontSize: 10, color: Colors.black.withValues(alpha: 0.55), fontWeight: FontWeight.w600),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: barW + gap);

      tp.paint(canvas, Offset(x + (barW - tp.width) / 2, padT + h + 6));
    }
  }

  String _short(String s) {
    final lower = s.toLowerCase();
    if (lower.contains('harare')) return 'Hre';
    if (lower.contains('bulawayo')) return 'Byo';
    if (lower.contains('gweru')) return 'Gweru';
    if (lower.contains('kwekwe')) return 'Kwekwe';
    if (lower.contains('mutare')) return 'Mutare';
    if (lower.contains('masvingo')) return 'Masv';
    if (lower.contains('chinhoyi')) return 'Chin';
    if (lower.contains('bindura')) return 'Bind';
    return s.length <= 6 ? s : s.substring(0, 6);
  }

  @override
  bool shouldRepaint(covariant _LocationBarsPainter oldDelegate) {
    return oldDelegate.items != items || oldDelegate.hoverIndex != hoverIndex;
  }
}

/* -------------------------
  Tooltip bubble
-------------------------- */

class _TooltipBubble extends StatelessWidget {
  const _TooltipBubble({required this.title, required this.value});
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 160,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: kBlack,
        boxShadow: [
          BoxShadow(
            color: kBlack.withValues(alpha: 0.18),
            blurRadius: 14,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: white80,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: kWhite,
                  fontWeight: FontWeight.w900,
                ),
          ),
        ],
      ),
    );
  }
}