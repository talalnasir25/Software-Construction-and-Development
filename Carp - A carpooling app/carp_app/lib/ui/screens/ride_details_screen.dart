import 'package:flutter/material.dart';

import '../../data/carp_api.dart';
import '../../domain/account.dart';
import '../../domain/ride.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import '../format.dart';
import '../widgets/common.dart';
import '../widgets/data_builder.dart';
import '../widgets/offer_widgets.dart';
import '../widgets/rating_widgets.dart';
import '../widgets/ride_map.dart';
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
            Text(_explain(details, role), style: Theme.of(context).textTheme.bodyLarge),
          ]),
        ),
      ),
      if (ride.status == RideStatus.completed && role != Role.admin) ...[
        const SizedBox(height: Gap.m),
        RatingCard(ride, role: role),
      ],
      if (details.map != null) ...[
        const SizedBox(height: Gap.m),
        RideMapCard(details, role: role),
      ],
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
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ListTile(
              leading: UserAvatar(person.name),
              title: Text(person.name),
              subtitle: Text(['${person.rating ?? 'No ratings yet'}', ?person.vehicle].join('\n')),
            ),
            if (person.phone case final phone?)
              Padding(padding: const EdgeInsets.fromLTRB(60, 0, Gap.m, Gap.s), child: CallButton(phone)),
          ]),
        ),
      ],
      if (role == Role.admin && (ride.byRider != null || ride.byDriver != null)) ...[
        const SectionTitle('Ratings'),
        Card(
          child: Column(children: [
            if (ride.byRider case final rating?) GivenRatingTile(rating, by: 'From the rider'),
            if (ride.byDriver case final rating?) GivenRatingTile(rating, by: 'From the driver'),
          ]),
        ),
      ],
      const SectionTitle('History'),
      Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: Gap.s),
          child: Column(children: [
            for (final event in details.events)
              InfoRow(event.driverLeft ? 'Driver cancelled' : _eventNames[event.status]!, formatDateTime(event.at)),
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
String _explain(RideDetails details, Role role) {
  final ride = details.ride;
  final isDriver = role == Role.driver;
  final time = sayDateTime(ride.pickupAt);
  return switch (ride.status) {
    RideStatus.requested => details.events.last.driverLeft
        ? 'The driver had to cancel. Other drivers can see this request again.'
        : 'Drivers can see this request now. This page updates by itself.',
    RideStatus.accepted => isDriver
        ? 'Pick up ${ride.rider.name} $time.'
        : '${ride.driver!.name} comes $time.',
    RideStatus.started => isDriver ? 'Tap "Complete ride" when you have arrived.' : 'The ride has started. Have a good trip!',
    RideStatus.completed => isDriver ? 'You have arrived. The rider pays you in cash.' : 'You have arrived. Please pay the driver in cash.',
    RideStatus.cancelled => switch (ride.cancelReason) {
        'no_driver' => 'No driver accepted this request in time.',
        'driver' => isDriver ? 'You cancelled this ride.' : 'The driver cancelled this ride.',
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
      (Role.rider, RideStatus.requested || RideStatus.accepted) => CancelRideButton(ride),
      (Role.driver, RideStatus.accepted) => Row(children: [
          Expanded(
            child: BusyButton(label: 'Cancel', icon: Icons.close, outlined: true, onPressed: () => _cancelAsDriver(context)),
          ),
          const SizedBox(width: Gap.m),
          Expanded(
            child: BusyButton(
              label: 'Start ride',
              icon: Icons.play_arrow,
              onPressed: () => _change(context, api.startRide, 'Ride started.'),
            ),
          ),
        ]),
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

  Future<void> _cancelAsDriver(BuildContext context) async {
    final app = AppScope.read(context);
    final isEarly = details.ride.pickupAt.isAfter(DateTime.now());
    final isSure = await confirmDialog(
      context,
      title: 'Cancel this ride?',
      message: isEarly
          ? "Other drivers can then take it. You can't take it again."
          : 'The pickup time is over, so this ends the ride. Use it if the rider did not come.',
      confirmLabel: 'Cancel ride',
      cancelLabel: 'Keep ride',
    );
    if (!isSure || !context.mounted) return;

    Ride? changed;
    await runAction(context, () async => changed = await app.api.cancelRide(details.ride.id), success: 'Ride cancelled.');
    // Now it belongs to the other drivers, so there is nothing left to see on this page.
    if (changed?.status == RideStatus.requested && context.mounted) Navigator.pop(context);
    app.ridesChanged();
  }

  Future<void> _change(BuildContext context, Future<Ride> Function(int id) change, String success) async {
    final app = AppScope.read(context);
    await runAction(context, () => change(details.ride.id), success: success);
    app.ridesChanged(); // also after an error: the ride may look different by now
  }
}
