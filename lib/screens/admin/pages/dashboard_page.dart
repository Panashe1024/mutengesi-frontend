import 'package:flutter/material.dart';

import '../../../constants/colors.dart';
import '../widgets/admin_cards.dart';
import '../widgets/dashboard/dashboard_tiles.dart';
import '../widgets/dashboard/dashboard_charts.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.owners,
    required this.companies,
    required this.branches,
  });

  final List<Map<String, dynamic>> owners;
  final List<Map<String, dynamic>> companies;
  final List<Map<String, dynamic>> branches;

  @override
  Widget build(BuildContext context) {
    final onlineBranches = branches.where((b) => b['is_online'] == true).length;
    final offlineBranches = branches.length - onlineBranches;

    final trialExpired = [
      ...branches.where((b) => b['trial_expired'] == true),
      ...companies.where((c) => c['trial_expired'] == true),
    ].length;

    final pos = buildDummyPosAnalytics();

    // ✅ Companies registered -> BAR graph (hoverable)
    final barsJanDec = buildCompaniesRegisteredBarSeries(
      companies: companies,
      fallbackTotal: companies.length,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StatsRow(
          ownersCount: owners.length,
          companiesCount: companies.length,
          branchesCount: branches.length,
        ),
        const SizedBox(height: 14),

        ResponsiveTiles(
          minTileWidth: 360,
          children: [
            TileCard(
              title: 'Branch System',
              subtitle: 'Health & availability',
              accent: deepPurple,
              trailing: const Icon(Icons.hub_rounded, size: 18, color: veryDarkPurple),
              child: InfoList(lines: [
                InfoLine(label: 'Offline branches', value: '$offlineBranches'),
                InfoLine(label: 'Online branches', value: '$onlineBranches'),
                InfoLine(label: 'Trial expired', value: '$trialExpired'),
              ]),
            ),

            TileCard(
              title: 'Users',
              subtitle: 'Accounts & activity',
              accent: vibrantOrange,
              trailing: const Icon(Icons.people_alt_rounded, size: 18, color: veryDarkPurple),
              child: InfoList(lines: const [
                InfoLine(label: 'Total users', value: '48'),
                InfoLine(label: 'Active users', value: '34'),
                InfoLine(label: 'New today', value: '6'),
              ]),
            ),

            BlackTileCard(
              title: 'POS-Specific Analytics',
              subtitle: 'Today',
              trailing: const Icon(Icons.point_of_sale_rounded, color: kWhite, size: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _PosLine(label: 'Total Transactions today', value: pos.totalTransactionsToday.toString()),
                  _PosLine(label: 'Total sold Today', value: pos.totalSoldToday),
                  _PosLine(label: 'Most Sold Product', value: pos.mostSoldProduct),
                  _PosLine(label: 'Most transactions', value: pos.mostTransactionsMethod),
                ],
              ),
            ),

            TileCard(
              title: 'Companies by Location',
              subtitle: 'Zimbabwe (hover for values)',
              accent: Colors.black,
              trailing: const Icon(Icons.location_on_rounded, size: 18, color: veryDarkPurple),
              child: HoverBarChartLocations(
                items: buildCompaniesByLocationBars(companies: companies, fallbackTotal: companies.length),
              ),
            ),

            WideTileCard(
              title: 'Companies registered',
              subtitle: 'Jan – Dec (hover for values)',
              trailing: const _MiniLegend(),
              child: HoverBarChartJanDec(
                values: barsJanDec,
                barColor: deepPurple,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MiniLegend extends StatelessWidget {
  const _MiniLegend();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: 10,
          width: 10,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: deepPurple),
        ),
        const SizedBox(width: 8),
        Text(
          '2026',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.black54),
        ),
      ],
    );
  }
}

class _PosLine extends StatelessWidget {
  const _PosLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: white80, height: 1.2),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              value,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: kWhite,
                    fontWeight: FontWeight.w900,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}