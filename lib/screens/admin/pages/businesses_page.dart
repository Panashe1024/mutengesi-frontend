import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../constants/colors.dart';
import '../widgets/admin_cards.dart';
import '../widgets/empty_state.dart';
import '../widgets/frozen_number_table.dart';

enum SortOrder { asc, desc }

class BusinessesPage extends StatefulWidget {
  const BusinessesPage({
    super.key,
    required this.items,
    required this.branches,
    required this.searchKeyword,
    required this.onAdd,
    required this.onDelete,
  });

  final List<Map<String, dynamic>> items;
  final List<Map<String, dynamic>> branches;
  final String searchKeyword;

  final VoidCallback onAdd;
  final ValueChanged<Map<String, dynamic>> onDelete;

  @override
  State<BusinessesPage> createState() => _BusinessesPageState();
}

class _BusinessesPageState extends State<BusinessesPage> {
  String ownerFilter = 'All';
  String websiteFilter = 'All';
  String branchesRange = 'Any';
  SortOrder sortOrder = SortOrder.asc;

  int pageSize = 10;
  int pageIndex = 1;

  List<Map<String, dynamic>> get _source =>
      widget.items.isNotEmpty ? widget.items : _dummyBusinesses();
  List<Map<String, dynamic>> get _branches =>
      widget.branches.isNotEmpty ? widget.branches : _dummyBranches();

  bool _keywordMatch(Map<String, dynamic> m, String keyword) {
    if (keyword.isEmpty) return true;
    final k = keyword.toLowerCase();
    final derived = 'online offline branches website owner business'.toLowerCase();
    final base = m.values.map((v) => (v ?? '').toString().toLowerCase()).join(' ');
    return ('$base $derived').contains(k);
  }

  int _branchCountForBusiness(String businessName) {
    final target = businessName.trim().toLowerCase();
    return _branches.where((br) {
      final company = (br['company_name'] ??
              br['business_name'] ??
              br['company'] ??
              '')
          .toString()
          .trim()
          .toLowerCase();
      return company == target;
    }).length;
  }

  bool _rangeMatch(int value, String range) {
    switch (range) {
      case '1-10':
        return value >= 1 && value <= 10;
      case '10-20':
        return value >= 10 && value <= 20;
      case '20+':
        return value >= 20;
      default:
        return true;
    }
  }

  double _filterWidth(BuildContext context, double desktopWidth) {
    final w = MediaQuery.sizeOf(context).width;
    if (w < 360) return max(150, w - 64);
    if (w < 500) return min(190, w - 64);
    if (w < 900) return 220;
    if (w < 1100) return 240;
    return desktopWidth;
  }

  @override
  Widget build(BuildContext context) {
    final source = _source;

    final owners = <String>{};
    for (final b in source) {
      final o = (b['owner_name'] ?? '').toString().trim();
      if (o.isNotEmpty) owners.add(o);
    }

    final afterFilters = source.where((b) {
      final owner = (b['owner_name'] ?? '').toString().trim();
      final website = (b['website'] ?? '').toString().trim();
      final name = (b['business_name'] ?? b['name'] ?? '').toString();
      final branchesCount = _branchCountForBusiness(name);

      final matchOwner = ownerFilter == 'All' || owner == ownerFilter;
      final matchWebsite = websiteFilter == 'All' ||
          (websiteFilter == 'Has Website' && website.isNotEmpty) ||
          (websiteFilter == 'No Website' && website.isEmpty);
      final matchBranches = _rangeMatch(branchesCount, branchesRange);

      return matchOwner && matchWebsite && matchBranches;
    }).toList();

    final keyword = widget.searchKeyword.trim();
    final filtered =
        afterFilters.where((b) => _keywordMatch(b, keyword)).toList();

    filtered.sort((a, b) {
      final an =
          (a['business_name'] ?? a['name'] ?? '').toString().toLowerCase();
      final bn =
          (b['business_name'] ?? b['name'] ?? '').toString().toLowerCase();
      return sortOrder == SortOrder.asc ? an.compareTo(bn) : bn.compareTo(an);
    });

    final totalPages = max(1, (filtered.length / pageSize).ceil());
    pageIndex = pageIndex.clamp(1, totalPages);
    final start = (pageIndex - 1) * pageSize;
    final pageRows = filtered.skip(start).take(pageSize).toList();

    return SectionCard(
      title: 'Businesses',
      subtitle: 'Filters + Search + Sorting + Pagination',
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
                  width: _filterWidth(context, 300),
                  child: _Drop(
                    label: 'Owner',
                    value: ownerFilter,
                    items: ['All', ...owners.toList()..sort()],
                    onChanged: (v) => setState(() {
                      ownerFilter = v;
                      pageIndex = 1;
                    }),
                    icon: Icons.person_rounded,
                  ),
                ),
                SizedBox(
                  width: _filterWidth(context, 220),
                  child: _Drop(
                    label: 'Website',
                    value: websiteFilter,
                    items: const ['All', 'Has Website', 'No Website'],
                    onChanged: (v) => setState(() {
                      websiteFilter = v;
                      pageIndex = 1;
                    }),
                    icon: Icons.language_rounded,
                  ),
                ),
                SizedBox(
                  width: _filterWidth(context, 230),
                  child: _Drop(
                    label: 'Branches',
                    value: branchesRange,
                    items: const ['Any', '1-10', '10-20', '20+'],
                    onChanged: (v) => setState(() {
                      branchesRange = v;
                      pageIndex = 1;
                    }),
                    icon: Icons.storefront_rounded,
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
              title: 'No businesses found',
              subtitle: 'Try changing filters or search keywords.',
              icon: Icons.search_off_rounded,
            )
          else
            _BusinessesTable(
              rows: pageRows,
              rowNumberOffset: start,
              onDelete: widget.onDelete,
              branchCount: _branchCountForBusiness,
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

class _BusinessesTable extends StatelessWidget {
  const _BusinessesTable({
    required this.rows,
    required this.rowNumberOffset,
    required this.onDelete,
    required this.branchCount,
  });

  final List<Map<String, dynamic>> rows;
  final int rowNumberOffset;
  final ValueChanged<Map<String, dynamic>> onDelete;
  final int Function(String businessName) branchCount;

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
              veryDarkPurple.withValues(alpha: 0.04),
              deepPurple.withValues(alpha: 0.03),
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

            final name = (b['business_name'] ?? b['name'] ?? '-').toString();
            final owner = (b['owner_name'] ?? '-').toString();
            final email = (b['email'] ?? '-').toString();
            final phone = (b['phone'] ?? '-').toString();
            final website = (b['website'] ?? '-').toString();
            final branches = branchCount(name).toString();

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
                              _LogoAvatar(item: b, seed: name, size: 54),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  name,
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
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),

                          _InfoLine(icon: Icons.person_rounded, label: owner),
                          const SizedBox(height: 8),
                          _InfoLine(icon: Icons.email_rounded, label: email),
                          const SizedBox(height: 8),
                          _InfoLine(icon: Icons.phone_rounded, label: phone),
                          const SizedBox(height: 8),
                          _InfoLine(icon: Icons.language_rounded, label: website.isEmpty ? 'No website' : website),
                          const SizedBox(height: 10),
                          _SmallPill(icon: Icons.storefront_rounded, text: '$branches Branches', color: vibrantOrange),
                        ],
                      ),
                    ),
                  ),
                  // ✅ number only mobile/tablet
                  Positioned(left: 0, top: 0, child: _FloatingBadge(number: rowNumberOffset + i + 1)),
                ],
              ),
            );
          },
        ),
      );
    }

    // Desktop: Frozen # column table
    return FrozenNumberTable(
      rowCount: rows.length,
      rowNumberText: (i) => '${rowNumberOffset + i + 1}',
      headerCells: const [
        Text('Business'),
        Text('Owner'),
        Text('Email'),
        Text('Phone'),
        Text('Website'),
        Text('Branches'),
        Text(''),
      ],
      buildRowCells: (i) {
        final b = rows[i];

        final name = (b['business_name'] ?? b['name'] ?? '-').toString();
        final owner = (b['owner_name'] ?? '-').toString();
        final email = (b['email'] ?? '-').toString();
        final phone = (b['phone'] ?? '-').toString();
        final website = (b['website'] ?? '-').toString();
        final branches = branchCount(name).toString();

        return [
          Row(
            children: [
              _LogoAvatar(item: b, seed: name, size: 34),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: Text(name, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          Text(owner, overflow: TextOverflow.ellipsis),
          Text(email, overflow: TextOverflow.ellipsis),
          Text(phone, overflow: TextOverflow.ellipsis),
          Text(website, overflow: TextOverflow.ellipsis),
          _Pill(value: branches, color: vibrantOrange),
          IconButton(
            onPressed: () => onDelete(b),
            icon: const Icon(Icons.delete_outline_rounded, color: errorRed),
          ),
        ];
      },
    );
  }
}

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
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Text('$number', style: GoogleFonts.poppins(fontWeight: FontWeight.w800, color: veryDarkPurple, fontSize: 12)),
    );
  }
}

class _LogoAvatar extends StatelessWidget {
  const _LogoAvatar({required this.item, required this.seed, required this.size});

  final Map<String, dynamic> item;
  final String seed;
  final double size;

  @override
  Widget build(BuildContext context) {
    final logoBytes = item['logo_bytes'];
    final logoUrl = (item['logo_url'] ?? '').toString().trim();
    final forceNoLogo = item['force_no_logo'] == true;

    ImageProvider? img;
    if (logoBytes is Uint8List) img = MemoryImage(logoBytes);
    if (img == null && logoUrl.isNotEmpty) img = NetworkImage(logoUrl);

    final fallback = NetworkImage(
      'https://api.dicebear.com/9.x/bottts/png?seed=${Uri.encodeComponent(seed)}',
    );

    return CircleAvatar(
      radius: size / 2,
      backgroundColor: deepPurple.withValues(alpha: 0.12),
      backgroundImage: (!forceNoLogo) ? (img ?? fallback) : null,
      child: forceNoLogo ? const Icon(Icons.image_not_supported_rounded, color: deepPurple, size: 18) : null,
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.value, required this.color});
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: color.withValues(alpha: 0.10),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Text(value, style: GoogleFonts.poppins(color: color, fontWeight: FontWeight.w800, fontSize: 12)),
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

/* Dummy businesses + branches */
List<Map<String, dynamic>> _dummyBusinesses() {
  final base = [
    {
      'business_name': 'Mbare Hardware',
      'owner_name': 'Tafadzwa Moyo',
      'email': 'tafadzwa@mbarehardware.co.zw',
      'phone': '+263 77 123 4567',
      'website': 'mbarehardware.co.zw',
      'logo_url': 'https://api.dicebear.com/9.x/bottts/png?seed=MbareHardware',
    },
    {
      'business_name': 'Sunrise Grocery',
      'owner_name': 'Ruvimbo Chuma',
      'email': 'ruvimbo@sunrise.co.zw',
      'phone': '+263 71 222 9090',
      'website': '',
      'force_no_logo': true,
    },
    {
      'business_name': 'Kwekwe Bottle Store',
      'owner_name': 'Tawanda Ndlovu',
      'email': 'tawanda@kwekwebottle.co.zw',
      'phone': '+263 78 900 1122',
      'website': 'kwekwebottle.co.zw',
      'logo_url': 'https://api.dicebear.com/9.x/bottts/png?seed=KwekweBottle',
    },
    {
      'business_name': 'Byo Tech Mart',
      'owner_name': 'Nokuthula Sibanda',
      'email': 'noku@byotech.co.zw',
      'phone': '+263 77 333 9090',
      'website': 'byotech.co.zw',
      'logo_url': 'https://api.dicebear.com/9.x/bottts/png?seed=ByoTech',
    },
  ];

  final expanded = <Map<String, dynamic>>[];
  for (int i = 0; i < 40; i++) {
    final b = Map<String, dynamic>.from(base[i % base.length]);
    b['business_name'] = '${b['business_name']} ${i + 1}';
    if (i % 7 == 0) b['force_no_logo'] = true;
    expanded.add(b);
  }
  return expanded;
}

List<Map<String, dynamic>> _dummyBranches() {
  final branches = <Map<String, dynamic>>[];
  for (int i = 0; i < 160; i++) {
    branches.add({'company_name': 'Byo Tech Mart ${(i % 30) + 1}', 'name': 'Branch ${i + 1}'});
  }
  for (int i = 0; i < 40; i++) {
    branches.add({'company_name': 'Mbare Hardware ${(i % 30) + 1}', 'name': 'Outlet ${i + 1}'});
  }
  return branches;
}