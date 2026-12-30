import 'package:flutter/material.dart';

import '../../data/carp_api.dart';
import '../../domain/account.dart';
import '../../domain/ride.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import '../format.dart';
import '../widgets/common.dart';
import '../widgets/data_builder.dart';
import '../widgets/ride_widgets.dart';

/// One ride with its status, fare, contact and history. Riders, drivers and
/// the admin use the same page. Only the buttons at the bottom differ.
class RideDetailsScreen extends StatelessWidget {
  const RideDetailsScreen({super.key, required this.rideId});

  final int rideId;

  static void open(BuildContext context, int rideId) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => RideDetailsScreen(rideId: rideId)));

  @override
  Widget build(BuildContext context) {
    final role = AppScope.of(context).user?.role ?? Role.rider;
    return Scaffold(
      appBar: AppBar(title: const Text('Ride details'), actions: const [ThemeToggleButton(), SizedBox(width: Gap.s)]),
      body: SafeArea(
        child: DataBuilder<RideDetails>(
          every: const Duration(seconds: 5),
          load: (api) => api.rideDetails(rideId),
          builder: (context, details) => Column(children: [
            Expanded(child: PageList(children: _content(context, details, role))),
            _Buttons(details, role),
          ]),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, RideDetails details, Role role) {
    final ride = details.ride;
    final commission = ride.commission;
    final people = [
      if (role != Role.rider) ('Rider', ride.rider),
      if (role != Role.driver && ride.driver != null) ('Driver', ride.driver!),
    ];

    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(Gap.m),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              RideStatusPill(ride.status),
              const Spacer(),
              if (ride.bookedByAi) StatusPill('Booked by chat', color: context.palette.highlightText),
            ]),
            const SizedBox(height: Gap.s),
            Text(_explain(ride, role), style: Theme.of(context).textTheme.bodyLarge),
          ]),
        ),
      ),
      const SizedBox(height: Gap.m),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(Gap.m),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            RouteLines(pickup: ride.pickup, dropoff: ride.dropoff, showAreas: true),
            const Divider(height: Gap.xl),
            InfoRow('Pickup time', formatDateTime(ride.pickupAt)),
            InfoRow('Vehicle', ride.vehicleType.label),
            InfoRow('Passengers', '${ride.passengers}'),
            InfoRow('Distance', '${ride.distanceKm} km'),
            if (ride.status == RideStatus.cancelled)
              InfoRow('Cancellation fee', rs(ride.cancelFee), strong: true)
            else
              InfoRow(ride.finalFare == null ? 'Estimated fare' : 'Fare', rs(ride.fare), strong: true),
            if (commission != null) ...[
              InfoRow("Carp's commission", rs(commission)),
              InfoRow(role == Role.driver ? 'You keep' : 'Driver keeps', rs(ride.fare - commission)),
            ],
          ]),
        ),
      ),
      for (final (title, person) in people) ...[
        SectionTitle(title),
        Card(
          child: ListTile(
            leading: UserAvatar(person.name),
            title: Text(person.name),
            subtitle: person.vehicle == null ? null : Text(person.vehicle!),
            trailing: person.phone == null
                ? null
                : SelectableText(person.phone!, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
      ],
      const SectionTitle('History'),
      Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: Gap.s),
          child: Column(children: [
            for (final event in details.events) InfoRow(_eventNames[event.status]!, formatDateTime(event.at)),
          ]),
        ),
      ),
    ];
  }
}

const _eventNames = {
  RideStatus.requested: 'Booked',
  RideStatus.accepted: 'Accepted',
  RideStatus.started: 'Started',
  RideStatus.completed: 'Completed',
  RideStatus.cancelled: 'Cancelled',
};

/// One sentence about what happens now.
String _explain(Ride ride, Role role) {
  final isDriver = role == Role.driver;
  final time = formatTime(ride.pickupAt);
  return switch (ride.status) {
    RideStatus.requested => 'Drivers can see this request now. This page updates by itself.',
    RideStatus.accepted => isDriver
        ? 'Pick up ${ride.rider.name} ${formatDay(ride.pickupAt).toLowerCase()} at $time.'
        : '${ride.driver!.name} comes ${formatDay(ride.pickupAt).toLowerCase()} at $time.',
    RideStatus.started => isDriver ? 'Tap "Complete ride" when you have arrived.' : 'The ride has started. Have a good trip!',
    RideStatus.completed => isDriver ? 'You have arrived. The rider pays you in cash.' : 'You have arrived. Please pay the driver in cash.',
    RideStatus.cancelled => switch (ride.cancelReason) {
        'no_driver' => 'No driver accepted this request in time.',
        _ => role == Role.rider ? 'You cancelled this ride.' : 'The rider cancelled this ride.',
      },
  };
}

/// What this person can do with the ride right now.
class _Buttons extends StatelessWidget {
  const _Buttons(this.details, this.role);

  final RideDetails details;
  final Role role;

  @override
  Widget build(BuildContext context) {
    final api = AppScope.read(context).api;
    final ride = details.ride;
    final button = switch ((role, ride.status)) {
      (Role.rider, RideStatus.requested || RideStatus.accepted) => BusyButton(
          label: 'Cancel ride',
          icon: Icons.close,
          outlined: true,
          onPressed: () => _cancel(context),
        ),
      (Role.driver, RideStatus.accepted) => BusyButton(
          label: 'Start ride',
          icon: Icons.play_arrow,
          onPressed: () => _change(context, api.startRide, 'Ride started.'),
        ),
      (Role.driver, RideStatus.started) => BusyButton(
          label: 'Complete ride',
          icon: Icons.flag_outlined,
          onPressed: () => _change(context, api.completeRide, 'Ride completed.'),
        ),
      _ => null,
    };
    if (button == null) return const SizedBox();
    return Constrained(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, Gap.m),
        child: SizedBox(width: double.infinity, child: button),
      ),
    );
  }

  Future<void> _change(BuildContext context, Future<Ride> Function(int id) change, String success) async {
    final app = AppScope.read(context);
    await runAction(context, () => change(details.ride.id), success: success);
    app.ridesChanged(); // also after an error: the ride may look different by now
  }

  Future<void> _cancel(BuildContext context) async {
    final fee = details.cancelFeeNow;
    final sure = await confirmDialog(
      context,
      title: 'Cancel this ride?',
      message: fee == 0 ? 'Cancelling is free.' : 'A driver has already accepted, so cancelling costs ${rs(fee)}.',
      confirmLabel: 'Cancel ride',
      cancelLabel: 'Keep ride',
    );
    if (sure && context.mounted) await _change(context, AppScope.read(context).api.cancelRide, 'Ride cancelled.');
  }
}
