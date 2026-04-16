import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../constants/colors.dart';
import '../widgets/admin_cards.dart';
import '../widgets/empty_state.dart';

enum SortOrder { asc, desc }

class OwnersPage extends StatefulWidget {
  const OwnersPage({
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
  State<OwnersPage> createState() => _OwnersPageState();
}

class _OwnersPageState extends State<OwnersPage> {
  SortOrder sortOrder = SortOrder.asc;
  String genderFilter = 'All';
  String businessesRange = 'Any';

  int pageSize = 10;
  int pageIndex = 1;

  List<Map<String, dynamic>> get _source =>
      widget.items.isNotEmpty ? widget.items : _dummyOwners();

  int _toInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse((v ?? '0').toString()) ?? 0;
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

  bool _keywordMatchOwner(Map<String, dynamic> o, String keyword) {
    if (keyword.isEmpty) return true;
    final k = keyword.toLowerCase();

    final derived = <String>[
      (o['gender'] ?? '').toString(),
      'online',
      'offline',
      'businesses:${_toInt(o['businesses'])}',
      'branches:${_toInt(o['branches'])}',
    ].join(' ').toLowerCase();

    final base = o.values.map((v) => (v ?? '').toString().toLowerCase()).join(' ');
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

    final genders = <String>{};
    for (final o in source) {
      final g = (o['gender'] ?? '').toString().trim();
      if (g.isNotEmpty) genders.add(g);
    }

    final afterFilters = source.where((o) {
      final g = (o['gender'] ?? '').toString().trim();
      final matchGender = genderFilter == 'All' || g == genderFilter;

      final bCount = _toInt(o['businesses']);
      final matchBusinesses = _rangeMatch(bCount, businessesRange);

      return matchGender && matchBusinesses;
    }).toList();

    final filtered = afterFilters.where((o) => _keywordMatchOwner(o, keyword)).toList();

    filtered.sort((a, b) {
      final an = (a['name'] ?? '').toString().toLowerCase();
      final bn = (b['name'] ?? '').toString().toLowerCase();
      return sortOrder == SortOrder.asc ? an.compareTo(bn) : bn.compareTo(an);
    });

    final totalPages = max(1, (filtered.length / pageSize).ceil());
    pageIndex = pageIndex.clamp(1, totalPages);
    final start = (pageIndex - 1) * pageSize;
    final pageRows = filtered.skip(start).take(pageSize).toList();

    return SectionCard(
      title: 'Owners',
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
                    label: 'Gender',
                    value: genderFilter,
                    icon: Icons.wc_rounded,
                    items: ['All', ...genders.toList()..sort()],
                    onChanged: (v) => setState(() {
                      genderFilter = v;
                      pageIndex = 1;
                    }),
                  ),
                ),
                SizedBox(
                  width: _filterWidth(context, 230),
                  child: _Drop(
                    label: 'Businesses',
                    value: businessesRange,
                    icon: Icons.apartment_rounded,
                    items: const ['Any', '1-10', '10-20', '20+'],
                    onChanged: (v) => setState(() {
                      businessesRange = v;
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
              title: 'No owners found',
              subtitle: 'Try changing filters or search keywords.',
              icon: Icons.search_off_rounded,
            )
          else
            _OwnersTable(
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

class _OwnersTable extends StatelessWidget {
  const _OwnersTable({
    required this.rows,
    required this.rowNumberOffset,
    required this.onDelete,
  });

  final List<Map<String, dynamic>> rows;
  final int rowNumberOffset;
  final ValueChanged<Map<String, dynamic>> onDelete;

  int _toInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse((v ?? '0').toString()) ?? 0;
  }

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
              deepPurple.withValues(alpha: 0.05),
              vibrantOrange.withValues(alpha: 0.04),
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
            final o = rows[i];
            final name = (o['name'] ?? '-').toString();
            final gender = (o['gender'] ?? '-').toString();
            final email = (o['email'] ?? '-').toString();
            final phone1 = (o['phone1'] ?? '-').toString();
            final phone2 = (o['phone2'] ?? '').toString();
            final businesses = _toInt(o['businesses']).toString();
            final branches = _toInt(o['branches']).toString();

            return Padding(
              padding: const EdgeInsets.all(12),
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.90),
                        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 16,
                            offset: const Offset(0, 8),
                          ),
                        ],
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // top row
                          Row(
                            children: [
                              _OwnerAvatar(owner: o, size: 56),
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
                                onPressed: () => onDelete(o),
                                icon: const Icon(Icons.delete_outline_rounded, color: errorRed),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),

                          _InfoLine(icon: Icons.wc_rounded, label: gender),
                          const SizedBox(height: 8),
                          _InfoLine(icon: Icons.email_rounded, label: email),
                          const SizedBox(height: 8),
                          _InfoLine(icon: Icons.phone_rounded, label: phone1),
                          if (phone2.trim().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            _InfoLine(icon: Icons.phone_in_talk_rounded, label: phone2),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(child: _SmallPill(icon: Icons.apartment_rounded, text: '$businesses Businesses', color: deepPurple)),
                              const SizedBox(width: 10),
                              Expanded(child: _SmallPill(icon: Icons.storefront_rounded, text: '$branches Branches', color: vibrantOrange)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ✅ number ONLY on mobile/tablet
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

    // Desktop: scrollable DataTable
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
                    DataColumn(label: Text('Owner')),
                    DataColumn(label: Text('Gender')),
                    DataColumn(label: Text('Email')),
                    DataColumn(label: Text('Phone 1')),
                    DataColumn(label: Text('Phone 2')),
                    DataColumn(label: Text('Businesses')),
                    DataColumn(label: Text('Branches')),
                    DataColumn(label: Text('')),
                  ],
                  rows: rows.map((o) {
                    final name = (o['name'] ?? '-').toString();
                    final gender = (o['gender'] ?? '-').toString();
                    final email = (o['email'] ?? '-').toString();
                    final phone1 = (o['phone1'] ?? '-').toString();
                    final phone2 = (o['phone2'] ?? '-').toString();
                    final businesses = _toInt(o['businesses']).toString();
                    final branches = _toInt(o['branches']).toString();

                    return DataRow(
                      cells: [
                        DataCell(Row(
                          children: [
                            _OwnerAvatar(owner: o, size: 40),
                            const SizedBox(width: 10),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 220),
                              child: Text(name, overflow: TextOverflow.ellipsis),
                            ),
                          ],
                        )),
                        DataCell(_GenderPill(gender: gender)),
                        DataCell(Text(email)),
                        DataCell(Text(phone1)),
                        DataCell(Text(phone2)),
                        DataCell(_Pill(value: businesses, color: deepPurple)),
                        DataCell(_Pill(value: branches, color: vibrantOrange)),
                        DataCell(
                          IconButton(
                            onPressed: () => onDelete(o),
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
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(fontSize: 12, color: Colors.black87),
          ),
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
      child: Text(
        '$number',
        style: GoogleFonts.poppins(fontWeight: FontWeight.w800, color: veryDarkPurple, fontSize: 12),
      ),
    );
  }
}

class _OwnerAvatar extends StatelessWidget {
  const _OwnerAvatar({required this.owner, required this.size});
  final Map<String, dynamic> owner;
  final double size;

  @override
  Widget build(BuildContext context) {
    final gender = (owner['gender'] ?? '').toString().toLowerCase().trim();
    final photoBytes = owner['photo_bytes'];
    final photoUrl = (owner['photo_url'] ?? '').toString().trim();
    final forceNoPhoto = owner['force_no_photo'] == true;

    ImageProvider? img;
    if (!forceNoPhoto) {
      if (photoBytes is Uint8List) img = MemoryImage(photoBytes);
      if (img == null && photoUrl.isNotEmpty) img = NetworkImage(photoUrl);
    }

    final maleIcon = Icons.man_rounded;
    final femaleIcon = Icons.woman_rounded;

    return CircleAvatar(
      radius: size / 2,
      backgroundColor: deepPurple.withValues(alpha: 0.12),
      backgroundImage: img,
      child: img == null
          ? Icon(gender == 'female' ? femaleIcon : maleIcon, color: deepPurple, size: size * 0.52)
          : null,
    );
  }
}

class _GenderPill extends StatelessWidget {
  const _GenderPill({required this.gender});
  final String gender;

  @override
  Widget build(BuildContext context) {
    final g = gender.toLowerCase();
    final color = g == 'female' ? vibrantOrange : deepPurple;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: color.withValues(alpha: 0.10),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Text(
        gender,
        style: GoogleFonts.poppins(color: color, fontWeight: FontWeight.w800, fontSize: 12),
      ),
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
      child: Text(
        value,
        style: GoogleFonts.poppins(color: color, fontWeight: FontWeight.w800, fontSize: 12),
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
      items: unique.map((e) {
        return DropdownMenuItem(
          value: e,
          child: Text(e, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins()),
        );
      }).toList(),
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
        Text(
          filtered == 0 ? '' : 'Showing $showingFrom–$showingTo',
          style: GoogleFonts.poppins(color: Colors.black54, fontSize: 12),
        ),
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
              Text(
                'Page $pageIndex / $totalPages',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: veryDarkPurple),
              ),
              IconButton(onPressed: pageIndex >= totalPages ? null : onNext, icon: const Icon(Icons.chevron_right_rounded)),
            ],
          ),
        ),
      ],
    );
  }
}

/* -------------------------
   Dummy owners (50 rows)
-------------------------- */
List<Map<String, dynamic>> _dummyOwners() {
  final photos = [
    'https://images.unsplash.com/photo-1563245110-4ba1be9ae814?auto=format&fit=crop&w=500&h=500&q=80',
    'https://images.unsplash.com/photo-1563995103864-d87d3c1fdd39?auto=format&fit=crop&w=500&h=500&q=80',
    'https://images.unsplash.com/photo-1542385151-efd9000785a0?auto=format&fit=crop&w=500&h=500&q=80',
    'https://images.unsplash.com/photo-1544723795-3fb6469f5b39?auto=format&fit=crop&w=500&h=500&q=80',
    'https://images.unsplash.com/photo-1544725176-7c40e5a71c5e?auto=format&fit=crop&w=500&h=500&q=80',
    'https://images.unsplash.com/photo-1524504388940-b1c1722653e1?auto=format&fit=crop&w=500&h=500&q=80',
  ];

  final namesMale = [
    'Tafadzwa Moyo',
    'Tawanda Ndlovu',
    'Blessing Chikore',
    'Kudzai Mavhinga',
    'Farai Nyoni',
    'Tanaka Dube',
    'Munyaradzi Zulu',
    'Tinashe Mupfumi',
  ];

  final namesFemale = [
    'Ruvimbo Chuma',
    'Nokuthula Sibanda',
    'Tariro Mashingaidze',
    'Chipo Dube',
    'Rudo Moyo',
    'Memory Zinhumwe',
    'Nyasha Chirwa',
    'Fadzai Moyo',
  ];

  final owners = <Map<String, dynamic>>[];
  for (int i = 0; i < 50; i++) {
    final isFemale = i % 2 == 1;
    final name = isFemale
        ? '${namesFemale[i % namesFemale.length]} ${i + 1}'
        : '${namesMale[i % namesMale.length]} ${i + 1}';
    final gender = isFemale ? 'Female' : 'Male';

    owners.add({
      'name': name,
      'gender': gender,
      'email': 'owner${i + 1}@mutengesi.co.zw',
      'phone1': '+263 7${(i % 9) + 1} ${(100 + i).toString().padLeft(3, '0')} ${(200 + i).toString().padLeft(3, '0')}',
      'phone2': (i % 5 == 0)
          ? ''
          : '+263 7${(i % 9) + 1} ${(300 + i).toString().padLeft(3, '0')} ${(400 + i).toString().padLeft(3, '0')}',
      'businesses': (i % 25) + 1,
      'branches': (i % 35) + 1,
      if (i % 8 == 0) 'force_no_photo': true else 'photo_url': photos[i % photos.length],
    });
  }
  return owners;
}