import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../constants/colors.dart';
import '../widgets/admin_cards.dart';
import '../widgets/empty_state.dart';

enum SortOrder { asc, desc }

class BranchesPage extends StatefulWidget {
  const BranchesPage({
    super.key,
    required this.items,
    required this.searchKeyword,
    required this.onAdd,
    required this.onDelete,
  });

  final List<Map<String, dynamic>> items;
  final String searchKeyword;
  final VoidCallback onAdd;
  final ValueChanged<Map<String, dynamic>> onDelete;

  @override
  State<BranchesPage> createState() => _BranchesPageState();
}

class _BranchesPageState extends State<BranchesPage> {
  String cityFilter = 'All';
  String ownerFilter = 'All';
  String categoryFilter = 'All';
  String onlineFilter = 'All';
  SortOrder sortOrder = SortOrder.asc;

  int pageSize = 10;
  int pageIndex = 1;

  List<Map<String, dynamic>> get _source =>
      widget.items.isNotEmpty ? widget.items : _dummyBranches();

  bool _keywordMatchBranch(Map<String, dynamic> b, String keyword) {
    if (keyword.isEmpty) return true;
    final k = keyword.toLowerCase();

    final isOnline = (b['is_online'] == true);
    final derived = <String>[
      isOnline ? 'online' : 'offline',
      'status:${isOnline ? 'online' : 'offline'}',
    ].join(' ');

    final base = b.values.map((v) => (v ?? '').toString().toLowerCase()).join(' ');
    return ('$base $derived').contains(k);
  }

  double _filterWidth(BuildContext context, double desktopWidth) {
    final w = MediaQuery.sizeOf(context).width;
    if (w < 360) return max(150, w - 64);
    if (w < 500) return min(190, w - 64);
    if (w < 900) return 220;
    return desktopWidth;
  }

  @override
  Widget build(BuildContext context) {
    final source = _source;
    final keyword = widget.searchKeyword.trim();

    final cities = <String>{};
    final owners = <String>{};
    final categories = <String>{};

    for (final b in source) {
      final c = (b['city'] ?? '').toString().trim();
      final o = (b['owner_name'] ?? '').toString().trim();
      final cat = (b['category'] ?? '').toString().trim();
      if (c.isNotEmpty) cities.add(c);
      if (o.isNotEmpty) owners.add(o);
      if (cat.isNotEmpty) categories.add(cat);
    }

    List<String> uniqueSorted(Set<String> set) => (set.toList()..sort());

    final afterFilters = source.where((b) {
      final city = (b['city'] ?? '').toString().trim();
      final owner = (b['owner_name'] ?? '').toString().trim();
      final category = (b['category'] ?? '').toString().trim();
      final isOnline = b['is_online'] == true;

      final matchCity = cityFilter == 'All' || city == cityFilter;
      final matchOwner = ownerFilter == 'All' || owner == ownerFilter;
      final matchCategory = categoryFilter == 'All' || category == categoryFilter;
      final matchOnline = onlineFilter == 'All' ||
          (onlineFilter == 'Online' && isOnline) ||
          (onlineFilter == 'Offline' && !isOnline);

      return matchCity && matchOwner && matchCategory && matchOnline;
    }).toList();

    final filtered = afterFilters.where((b) => _keywordMatchBranch(b, keyword)).toList();

    filtered.sort((a, b) {
      final an = (a['name'] ?? '').toString().toLowerCase();
      final bn = (b['name'] ?? '').toString().toLowerCase();
      return sortOrder == SortOrder.asc ? an.compareTo(bn) : bn.compareTo(an);
    });

    final totalPages = max(1, (filtered.length / pageSize).ceil());
    pageIndex = pageIndex.clamp(1, totalPages);
    final start = (pageIndex - 1) * pageSize;
    final pageRows = filtered.skip(start).take(pageSize).toList();

    final safeCityItems = ['All', ...uniqueSorted(cities)];
    final safeOwnerItems = ['All', ...uniqueSorted(owners)];
    final safeCategoryItems = ['All', ...uniqueSorted(categories)];

    if (!safeCityItems.contains(cityFilter)) cityFilter = 'All';
    if (!safeOwnerItems.contains(ownerFilter)) ownerFilter = 'All';
    if (!safeCategoryItems.contains(categoryFilter)) categoryFilter = 'All';

    return SectionCard(
      title: 'Branches',
      subtitle: 'Search + Filters + Pagination',
      headerRight: AddButton(onPressed: widget.onAdd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SummaryRow(
            total: source.length,
            filtered: filtered.length,
            showingFrom: filtered.isEmpty ? 0 : start + 1,
            showingTo: min(start + pageRows.length, filtered.length),
          ),
          const SizedBox(height: 10),

          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: _filterWidth(context, 220),
                  child: _Drop(
                    label: 'City',
                    value: cityFilter,
                    icon: Icons.location_city_rounded,
                    items: safeCityItems,
                    onChanged: (v) => setState(() {
                      cityFilter = v;
                      pageIndex = 1;
                    }),
                  ),
                ),
                SizedBox(
                  width: _filterWidth(context, 260),
                  child: _Drop(
                    label: 'Owner',
                    value: ownerFilter,
                    icon: Icons.person_rounded,
                    items: safeOwnerItems,
                    onChanged: (v) => setState(() {
                      ownerFilter = v;
                      pageIndex = 1;
                    }),
                  ),
                ),
                SizedBox(
                  width: _filterWidth(context, 240),
                  child: _Drop(
                    label: 'Category',
                    value: categoryFilter,
                    icon: Icons.category_rounded,
                    items: safeCategoryItems,
                    onChanged: (v) => setState(() {
                      categoryFilter = v;
                      pageIndex = 1;
                    }),
                  ),
                ),
                SizedBox(
                  width: _filterWidth(context, 200),
                  child: _Drop(
                    label: 'Is Online',
                    value: onlineFilter,
                    icon: Icons.wifi_rounded,
                    items: const ['All', 'Online', 'Offline'],
                    onChanged: (v) => setState(() {
                      onlineFilter = v;
                      pageIndex = 1;
                    }),
                  ),
                ),
                SizedBox(
                  width: _filterWidth(context, 200),
                  child: _SortDrop(
                    value: sortOrder,
                    onChanged: (v) => setState(() {
                      sortOrder = v;
                      pageIndex = 1;
                    }),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          if (filtered.isEmpty)
            const EmptyState(
              title: 'No branches found',
              subtitle: 'Try changing filters or search keywords.',
              icon: Icons.search_off_rounded,
            )
          else
            _BranchesTable(
              rows: pageRows,
              rowNumberOffset: start,
              onDelete: widget.onDelete,
            ),

          const SizedBox(height: 12),
          _Pager(
            pageIndex: pageIndex,
            totalPages: totalPages,
            pageSize: pageSize,
            onPageSizeChanged: (v) => setState(() {
              pageSize = v;
              pageIndex = 1;
            }),
            onPrev: () => setState(() => pageIndex = max(1, pageIndex - 1)),
            onNext: () => setState(() => pageIndex = min(totalPages, pageIndex + 1)),
          ),
        ],
      ),
    );
  }
}

class _BranchesTable extends StatelessWidget {
  const _BranchesTable({
    required this.rows,
    required this.rowNumberOffset,
    required this.onDelete,
  });

  final List<Map<String, dynamic>> rows;
  final int rowNumberOffset;
  final ValueChanged<Map<String, dynamic>> onDelete;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final isMobileTablet = w < 900;

    if (isMobileTablet) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.black12),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              vibrantOrange.withValues(alpha: 0.05),
              deepPurple.withValues(alpha: 0.04),
              Colors.white,
            ],
          ),
        ),
        child: ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: rows.length,
          separatorBuilder: (_, __) => Divider(height: 1, color: Colors.black.withValues(alpha: 0.06)),
          itemBuilder: (_, i) {
            final b = rows[i];
            final branchName = (b['name'] ?? '-').toString();
            final company = (b['company_name'] ?? '-').toString();
            final owner = (b['owner_name'] ?? '-').toString();
            final cat = (b['category'] ?? '-').toString();
            final city = (b['city'] ?? '-').toString();
            final address = (b['address'] ?? '-').toString();
            final suburb = (b['suburb'] ?? '-').toString();
            final isOnline = b['is_online'] == true;

            return Padding(
              padding: const EdgeInsets.all(12),
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 16,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _BranchLogo(branch: b, seed: branchName, size: 56),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  branchName,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w800,
                                    color: veryDarkPurple,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () => onDelete(b),
                                icon: const Icon(Icons.delete_outline_rounded, color: errorRed),
                              )
                            ],
                          ),
                          const SizedBox(height: 10),

                          _InfoLine(icon: Icons.apartment_rounded, label: company),
                          const SizedBox(height: 8),
                          _InfoLine(icon: Icons.person_rounded, label: owner),
                          const SizedBox(height: 8),
                          _InfoLine(icon: Icons.category_rounded, label: cat),
                          const SizedBox(height: 8),
                          _InfoLine(icon: Icons.location_city_rounded, label: city),
                          const SizedBox(height: 8),
                          _InfoLine(icon: Icons.place_rounded, label: suburb),
                          const SizedBox(height: 8),
                          _InfoLine(icon: Icons.home_work_rounded, label: address),
                          const SizedBox(height: 10),
                          _SmallPill(
                            icon: isOnline ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                            text: isOnline ? 'Online' : 'Offline',
                            color: isOnline ? successGreen : errorRed,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ✅ number only mobile/tablet
                  Positioned(
                    left: 0,
                    top: 0,
                    child: _FloatingBadge(number: rowNumberOffset + i + 1),
                  ),
                ],
              ),
            );
          },
        ),
      );
    }

    // Desktop: scrollable table
    final vCtrl = ScrollController();
    final hCtrl = ScrollController();

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.black12),
        color: Colors.white,
      ),
      child: SizedBox(
        height: 560,
        child: Scrollbar(
          controller: vCtrl,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: vCtrl,
            child: Scrollbar(
              controller: hCtrl,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: hCtrl,
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowHeight: 46,
                  dataRowMinHeight: 64,
                  dataRowMaxHeight: 76,
                  headingTextStyle: GoogleFonts.poppins(
                    fontWeight: FontWeight.w700,
                    color: veryDarkPurple,
                    fontSize: 12,
                  ),
                  dataTextStyle: GoogleFonts.poppins(
                    color: Colors.black87,
                    fontSize: 12,
                  ),
                  columns: const [
                    DataColumn(label: Text('Branch')),
                    DataColumn(label: Text('Business')),
                    DataColumn(label: Text('Owner')),
                    DataColumn(label: Text('Category')),
                    DataColumn(label: Text('City')),
                    DataColumn(label: Text('Suburb')),
                    DataColumn(label: Text('Address')),
                    DataColumn(label: Text('Is Online')),
                    DataColumn(label: Text('')),
                  ],
                  rows: rows.map((b) {
                    final branchName = (b['name'] ?? '-').toString();
                    final company = (b['company_name'] ?? '-').toString();
                    final owner = (b['owner_name'] ?? '-').toString();
                    final cat = (b['category'] ?? '-').toString();
                    final city = (b['city'] ?? '-').toString();
                    final suburb = (b['suburb'] ?? '-').toString();
                    final address = (b['address'] ?? '-').toString();
                    final isOnline = b['is_online'] == true;

                    return DataRow(
                      cells: [
                        DataCell(Row(
                          children: [
                            _BranchLogo(branch: b, seed: branchName, size: 40),
                            const SizedBox(width: 10),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 220),
                              child: Text(branchName, overflow: TextOverflow.ellipsis),
                            ),
                          ],
                        )),
                        DataCell(Text(company)),
                        DataCell(Text(owner)),
                        DataCell(Text(cat)),
                        DataCell(Text(city)),
                        DataCell(Text(suburb)),
                        DataCell(Text(address)),
                        DataCell(_OnlinePill(isOnline: isOnline)),
                        DataCell(
                          IconButton(
                            onPressed: () => onDelete(b),
                            icon: const Icon(Icons.delete_outline_rounded, color: errorRed),
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/* Small helpers (no overflow) */
class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: deepPurple.withValues(alpha: 0.9)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(label, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 12)),
        ),
      ],
    );
  }
}

class _SmallPill extends StatelessWidget {
  const _SmallPill({required this.icon, required this.text, required this.color});
  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: color.withValues(alpha: 0.10),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 12, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingBadge extends StatelessWidget {
  const _FloatingBadge({required this.number});
  final int number;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: veryDarkPurple.withValues(alpha: 0.10),
        border: Border.all(color: veryDarkPurple.withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Text('$number', style: GoogleFonts.poppins(fontWeight: FontWeight.w800, color: veryDarkPurple, fontSize: 12)),
    );
  }
}

class _BranchLogo extends StatelessWidget {
  const _BranchLogo({required this.branch, required this.seed, required this.size});

  final Map<String, dynamic> branch;
  final String seed;
  final double size;

  @override
  Widget build(BuildContext context) {
    final logoBytes = branch['logo_bytes'];
    final logoUrl = (branch['logo_url'] ?? '').toString().trim();
    final forceNoLogo = branch['force_no_logo'] == true;

    ImageProvider? img;
    if (logoBytes is Uint8List) img = MemoryImage(logoBytes);
    if (img == null && logoUrl.isNotEmpty) img = NetworkImage(logoUrl);

    final fallback = NetworkImage(
      'https://api.dicebear.com/9.x/shapes/png?seed=${Uri.encodeComponent(seed)}',
    );

    return CircleAvatar(
      radius: size / 2,
      backgroundColor: vibrantOrange.withValues(alpha: 0.10),
      backgroundImage: (!forceNoLogo) ? (img ?? fallback) : null,
      child: forceNoLogo ? const Icon(Icons.image_not_supported_rounded, color: vibrantOrange, size: 18) : null,
    );
  }
}

class _OnlinePill extends StatelessWidget {
  const _OnlinePill({required this.isOnline});
  final bool isOnline;

  @override
  Widget build(BuildContext context) {
    final color = isOnline ? successGreen : errorRed;
    final label = isOnline ? 'Online' : 'Offline';
    final icon = isOnline ? Icons.wifi_rounded : Icons.wifi_off_rounded;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: color.withValues(alpha: 0.10),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(label, style: GoogleFonts.poppins(color: color, fontWeight: FontWeight.w800, fontSize: 12)),
        ],
      ),
    );
  }
}

class _Drop extends StatelessWidget {
  const _Drop({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.icon,
  });

  final String label;
  final String value;
  final List<String> items;
  final ValueChanged<String> onChanged;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final unique = items.toSet().toList();
    final safeValue = unique.contains(value) ? value : unique.first;

    return DropdownButtonFormField<String>(
      initialValue: safeValue,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.poppins(),
        prefixIcon: Icon(icon, color: deepPurple),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
      items: unique
          .map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins())))
          .toList(),
      onChanged: (v) => onChanged(v ?? safeValue),
    );
  }
}

class _SortDrop extends StatelessWidget {
  const _SortDrop({required this.value, required this.onChanged});
  final SortOrder value;
  final ValueChanged<SortOrder> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<SortOrder>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Sort',
        labelStyle: GoogleFonts.poppins(),
        prefixIcon: const Icon(Icons.sort_rounded, color: deepPurple),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
      items: const [
        DropdownMenuItem(value: SortOrder.asc, child: Text('A → Z')),
        DropdownMenuItem(value: SortOrder.desc, child: Text('Z → A')),
      ],
      onChanged: (v) => onChanged(v ?? value),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.total,
    required this.filtered,
    required this.showingFrom,
    required this.showingTo,
  });

  final int total;
  final int filtered;
  final int showingFrom;
  final int showingTo;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('Records:', style: GoogleFonts.poppins(color: Colors.black54, fontSize: 12)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: deepPurple.withValues(alpha: 0.08),
            border: Border.all(color: deepPurple.withValues(alpha: 0.14)),
          ),
          child: Text(
            '$filtered / $total',
            style: GoogleFonts.poppins(color: deepPurple, fontWeight: FontWeight.w800, fontSize: 12),
          ),
        ),
        Text(filtered == 0 ? '' : 'Showing $showingFrom–$showingTo',
            style: GoogleFonts.poppins(color: Colors.black54, fontSize: 12)),
      ],
    );
  }
}

class _Pager extends StatelessWidget {
  const _Pager({
    required this.pageIndex,
    required this.totalPages,
    required this.pageSize,
    required this.onPageSizeChanged,
    required this.onPrev,
    required this.onNext,
  });

  final int pageIndex;
  final int totalPages;
  final int pageSize;
  final ValueChanged<int> onPageSizeChanged;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 190,
          child: DropdownButtonFormField<int>(
            initialValue: pageSize,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Rows per page',
              labelStyle: GoogleFonts.poppins(),
              prefixIcon: const Icon(Icons.table_rows_rounded, color: deepPurple),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
            items: const [
              DropdownMenuItem(value: 10, child: Text('10')),
              DropdownMenuItem(value: 20, child: Text('20')),
              DropdownMenuItem(value: 50, child: Text('50')),
            ],
            onChanged: (v) => onPageSizeChanged(v ?? pageSize),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: Colors.white,
            border: Border.all(color: Colors.black12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(onPressed: pageIndex <= 1 ? null : onPrev, icon: const Icon(Icons.chevron_left_rounded)),
              Text('Page $pageIndex / $totalPages',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: veryDarkPurple)),
              IconButton(onPressed: pageIndex >= totalPages ? null : onNext, icon: const Icon(Icons.chevron_right_rounded)),
            ],
          ),
        ),
      ],
    );
  }
}

List<Map<String, dynamic>> _dummyBranches() {
  final cities = ['Harare', 'Bulawayo', 'Gweru', 'Kwekwe', 'Mutare', 'Masvingo'];
  final suburbs = ['CBD', 'Mkoba', 'Highfields', 'Ascot', 'Westlea', 'Hillside'];
  final cats = ['Hardware', 'Grocery', 'Bottle Store', 'Pharmacy', 'Butchery', 'Tech'];
  final owners = ['Tafadzwa Moyo', 'Ruvimbo Chuma', 'Tawanda Ndlovu', 'Nokuthula Sibanda', 'Blessing Chikore', 'Tariro Mashingaidze'];
  final businesses = ['Mbare Hardware', 'Sunrise Grocery', 'Kwekwe Bottle Store', 'Byo Tech Mart', 'Gweru Supplies', 'Mutare Fresh Market'];

  final list = <Map<String, dynamic>>[];
  for (int i = 0; i < 60; i++) {
    final city = cities[i % cities.length];
    final suburb = suburbs[i % suburbs.length];
    final cat = cats[i % cats.length];
    final owner = owners[i % owners.length];
    final business = '${businesses[i % businesses.length]} ${(i % 12) + 1}';

    list.add({
      'company_name': business,
      'name': 'Branch ${i + 1}',
      'owner_name': owner,
      'category': cat,
      'city': city,
      'suburb': suburb,
      'address': '${(12 + i) % 99} $suburb Road',
      'is_online': i % 3 != 0,
      if (i % 6 == 0)
        'force_no_logo': true
      else
        'logo_url': 'https://api.dicebear.com/9.x/shapes/png?seed=${Uri.encodeComponent('Branch${i + 1}')}',
    });
  }
  return list;
}