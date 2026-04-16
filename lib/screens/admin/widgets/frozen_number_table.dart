import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../constants/colors.dart';

/// Frozen first-column table:
/// - Left column (row numbers) stays fixed
/// - Right side scrolls horizontally
/// - Vertical scroll is shared so rows align
class FrozenNumberTable extends StatelessWidget {
  const FrozenNumberTable({
    super.key,
    required this.rowCount,
    required this.rowNumberText,
    required this.buildRowCells,
    required this.headerCells,
    this.rowHeight = 64,
    this.headerHeight = 46,
    this.leftWidth = 56,
    this.tableHeight = 560,
    this.minCellWidth = 140,
  });

  final int rowCount;
  final String Function(int index) rowNumberText;
  final List<Widget> headerCells;
  final List<Widget> Function(int index) buildRowCells;

  final double rowHeight;
  final double headerHeight;
  final double leftWidth;
  final double tableHeight;
  final double minCellWidth;

  @override
  Widget build(BuildContext context) {
    final vCtrl = ScrollController();
    final hCtrl = ScrollController();

    final headerTextStyle = GoogleFonts.poppins(
      fontWeight: FontWeight.w700,
      color: veryDarkPurple,
      fontSize: 12,
    );
    final cellTextStyle = GoogleFonts.poppins(
      color: Colors.black87,
      fontSize: 12,
    );

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.black12),
        color: Colors.white,
      ),
      child: SizedBox(
        height: tableHeight,
        child: Scrollbar(
          controller: vCtrl,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: vCtrl,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // LEFT: fixed number column
                SizedBox(
                  width: leftWidth,
                  child: Column(
                    children: [
                      _HeaderCell(
                        height: headerHeight,
                        child: Text('#', style: headerTextStyle),
                      ),
                      for (int i = 0; i < rowCount; i++)
                        _FixedCell(
                          height: rowHeight,
                          child: Center(child: _FloatingNumPill(rowNumberText(i))),
                        ),
                    ],
                  ),
                ),

                // RIGHT: horizontally scrollable columns
                Expanded(
                  child: Scrollbar(
                    controller: hCtrl,
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      controller: hCtrl,
                      scrollDirection: Axis.horizontal,
                      child: Column(
                        children: [
                          _HeaderRow(
                            height: headerHeight,
                            style: headerTextStyle,
                            minCellWidth: minCellWidth,
                            children: headerCells,
                          ),
                          for (int i = 0; i < rowCount; i++)
                            _Row(
                              height: rowHeight,
                              style: cellTextStyle,
                              minCellWidth: minCellWidth,
                              children: buildRowCells(i),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell({required this.height, required this.child});
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Colors.black.withValues(alpha: 0.06)),
          right: BorderSide(color: Colors.black.withValues(alpha: 0.06)),
        ),
      ),
      child: child,
    );
  }
}

class _FixedCell extends StatelessWidget {
  const _FixedCell({required this.height, required this.child});
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.black.withValues(alpha: 0.05)),
          right: BorderSide(color: Colors.black.withValues(alpha: 0.06)),
        ),
      ),
      child: child,
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({
    required this.height,
    required this.children,
    required this.style,
    required this.minCellWidth,
  });

  final double height;
  final List<Widget> children;
  final TextStyle style;
  final double minCellWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.black.withValues(alpha: 0.06)),
        ),
      ),
      child: Row(
        children: children
            .map((w) => _Cell(
                  minWidth: minCellWidth,
                  child: DefaultTextStyle(style: style, child: w),
                ))
            .toList(),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.height,
    required this.children,
    required this.style,
    required this.minCellWidth,
  });

  final double height;
  final List<Widget> children;
  final TextStyle style;
  final double minCellWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.black.withValues(alpha: 0.05)),
        ),
      ),
      child: Row(
        children: children
            .map((w) => _Cell(
                  minWidth: minCellWidth,
                  child: DefaultTextStyle(style: style, child: w),
                ))
            .toList(),
      ),
    );
  }
}

/// Cell with fixed padding; does NOT expand vertically beyond row height.
class _Cell extends StatelessWidget {
  const _Cell({required this.child, required this.minWidth});

  final Widget child;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minWidth: minWidth),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.centerLeft,
      child: child,
    );
  }
}

class _FloatingNumPill extends StatelessWidget {
  const _FloatingNumPill(this.value);
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: veryDarkPurple.withValues(alpha: 0.08),
        border: Border.all(color: veryDarkPurple.withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 3),
          )
        ],
      ),
      child: Text(
        value,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w800,
          color: veryDarkPurple,
          fontSize: 12,
        ),
      ),
    );
  }
}