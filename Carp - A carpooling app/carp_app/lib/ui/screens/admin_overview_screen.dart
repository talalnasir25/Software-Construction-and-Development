import 'package:flutter/material.dart';

import '../../data/carp_api.dart';
import '../../domain/admin.dart';
import '../../domain/ride.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../widgets/common.dart';
import '../widgets/data_builder.dart';

/// The admin's first page: how many people, rides and rupees.
class AdminOverviewScreen extends StatelessWidget {
  const AdminOverviewScreen({super.key});

  @override
  Widget build(BuildContext context) => DataBuilder<AdminSummary>(
        every: const Duration(seconds: 10),
        load: (api) => api.adminSummary(),
        builder: (context, summary) => PageList(children: [
          _TileRow([
            _Tile(icon: Icons.local_taxi_outlined, label: 'Rides', value: withCommas(summary.rides), note: '${summary.ridesByChat} booked by chat'),
            _Tile(icon: Icons.payments_outlined, label: 'Commission', value: rs(summary.commission), note: 'from ${rs(summary.fares)} in fares'),
          ]),
          const SizedBox(height: Gap.m),
          _TileRow([
            _Tile(icon: Icons.person_outline, label: 'Riders', value: withCommas(summary.riders), note: 'with an account'),
            _Tile(icon: Icons.badge_outlined, label: 'Drivers', value: withCommas(summary.drivers), note: '${summary.driversOnline} online now'),
          ]),
          const SectionTitle('Rides by status'),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: Gap.s),
              child: Column(children: [
                for (final MapEntry(key: status, value: count) in summary.ridesByStatus.entries)
                  _StatusRow(status: status, count: count, total: summary.rides),
              ]),
            ),
          ),
        ]),
      );
}

/// Tiles side by side, all with the height of the tallest one. With very large text they are below each other.
class _TileRow extends StatelessWidget {
  const _TileRow(this.tiles);

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(1) > 1.5) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: Gap.m, children: tiles);
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.m,
        children: [for (final tile in tiles) Expanded(child: tile)],
      ),
    );
  }
}

/// One headline number.
class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.label, required this.value, required this.note});

  final IconData icon;
  final String label;
  final String value;
  final String note;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = context.colors.onSurfaceVariant;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Gap.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 18, color: context.colors.primary),
            const SizedBox(width: Gap.s),
            Expanded(child: Text(label, style: text.labelLarge?.copyWith(color: muted))),
          ]),
          const SizedBox(height: Gap.s),
          // Long amounts get smaller instead of wrapping.
          FittedBox(child: Text(value, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700))),
          const SizedBox(height: Gap.xs),
          Text(note, style: text.bodySmall?.copyWith(color: muted)),
        ]),
      ),
    );
  }
}

/// A status with its number, and a bar that shows its share of all rides.
class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.status, required this.count, required this.total});

  final RideStatus status;
  final int count;
  final int total;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Gap.s),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(status.label)),
              Text(withCommas(count), style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 6),
            FractionallySizedBox(
              widthFactor: total == 0 ? 0 : count / total,
              child: Container(
                height: 8,
                decoration: BoxDecoration(
                  color: context.colors.primary,
                  borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
                ),
              ),
            ),
          ]),
        ),
      );
}
