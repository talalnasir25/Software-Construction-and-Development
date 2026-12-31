import 'package:flutter/material.dart';

import '../../data/carp_api.dart';
import '../../domain/ride.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import '../format.dart';
import 'common.dart';

String passengersText(int count) => '$count passenger${count == 1 ? '' : 's'}';

class RideStatusPill extends StatelessWidget {
  const RideStatusPill(this.status, {super.key});

  final RideStatus status;

  @override
  Widget build(BuildContext context) => StatusPill(
        status.label,
        color: switch (status) {
          RideStatus.requested => context.palette.warningText,
          RideStatus.accepted => context.colors.primary,
          RideStatus.started => context.palette.highlightText,
          RideStatus.completed => context.palette.successText,
          RideStatus.cancelled => context.colors.onSurfaceVariant,
        },
      );
}

/// Pickup above drop-off, joined by a short line.
class RouteLines extends StatelessWidget {
  const RouteLines({super.key, required this.pickup, required this.dropoff, this.showAreas = false});

  final Place pickup;
  final Place dropoff;
  final bool showAreas;

  @override
  Widget build(BuildContext context) {
    Widget line(IconData icon, Color color, Place place) => Row(children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: Gap.m),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(place.name, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (showAreas) Text('${place.area}, ${place.city}', style: TextStyle(color: context.colors.onSurfaceVariant)),
            ]),
          ),
        ]);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      line(Icons.trip_origin, context.colors.primary, pickup),
      Container(
        width: 2,
        height: 12,
        margin: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        color: context.colors.outlineVariant,
      ),
      line(Icons.location_on, context.palette.highlight, dropoff),
    ]);
  }
}

/// A name on the left and its value on the right.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.strong = false});

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(color: context.colors.onSurfaceVariant)),
          const SizedBox(width: Gap.m),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: strong
                  ? Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)
                  : const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ]),
      );
}

/// One ride in a list.
class RideCard extends StatelessWidget {
  const RideCard(this.ride, {super.key, this.person, this.onTap, this.action, this.canRate = false});

  final Ride ride;

  /// Who is shown at the bottom, for example the driver's name.
  final String? person;
  final VoidCallback? onTap;

  /// A button under the ride, for example "Accept".
  final Widget? action;

  /// Shows a hint that a completed ride has no stars from this person yet.
  final bool canRate;

  @override
  Widget build(BuildContext context) {
    final muted = context.colors.onSurfaceVariant;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Gap.m),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Text(formatDateTime(ride.pickupAt),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: Gap.s),
              RideStatusPill(ride.status),
            ]),
            const SizedBox(height: Gap.m),
            RouteLines(pickup: ride.pickup, dropoff: ride.dropoff),
            const SizedBox(height: Gap.m),
            Row(children: [
              Icon(vehicleIcon(ride.vehicleType), size: 18, color: muted),
              const SizedBox(width: Gap.s),
              Expanded(
                child: Text([passengersText(ride.passengers), '${ride.distanceKm} km', ?person].join(' · '),
                    style: TextStyle(color: muted)),
              ),
              const SizedBox(width: Gap.s),
              if (ride.status != RideStatus.cancelled)
                Text(rs(ride.fare),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ]),
            if (canRate) ...[
              const SizedBox(height: Gap.s),
              Row(children: [
                Icon(Icons.star_outline_rounded, size: 18, color: context.palette.highlightText),
                const SizedBox(width: Gap.s),
                Text('Tap to rate this ride',
                    style: TextStyle(color: context.palette.highlightText, fontWeight: FontWeight.w600)),
              ]),
            ],
            if (action != null) ...[const SizedBox(height: Gap.m), action!],
          ]),
        ),
      ),
    );
  }
}

/// Asks first, with the fee that counts at this moment, and then cancels.
class CancelRideButton extends StatelessWidget {
  const CancelRideButton(this.ride, {super.key});

  final Ride ride;

  Future<void> _cancel(BuildContext context) async {
    final app = AppScope.read(context);
    RideDetails? details;
    final isLoaded = await runAction(context, () async => details = await app.api.rideDetails(ride.id));
    if (!isLoaded || !context.mounted) return;

    final fee = details!.cancelFeeNow;
    final isSure = await confirmDialog(
      context,
      title: 'Cancel this ride?',
      message: fee == 0 ? 'Cancelling is free.' : 'A driver has already accepted, so cancelling costs ${rs(fee)}.',
      confirmLabel: 'Cancel ride',
      cancelLabel: 'Keep ride',
    );
    if (!isSure || !context.mounted) return;

    await runAction(context, () => app.api.cancelRide(ride.id), success: 'Ride cancelled.');
    app.ridesChanged(); // also after an error: the ride may look different by now
  }

  @override
  Widget build(BuildContext context) => BusyButton(
        label: 'Cancel ride',
        icon: Icons.close,
        outlined: true,
        onPressed: () => _cancel(context),
      );
}
