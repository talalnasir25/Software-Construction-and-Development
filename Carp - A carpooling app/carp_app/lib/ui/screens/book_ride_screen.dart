import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/carp_api.dart';
import '../../domain/account.dart';
import '../../domain/offer.dart';
import '../../domain/ride.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import '../format.dart';
import '../widgets/common.dart';
import '../widgets/offer_widgets.dart';
import '../widgets/ride_widgets.dart';
import '../widgets/trip_fields.dart';
import 'ride_details_screen.dart';

/// Booking by hand: places, date and time, vehicle, fare, confirm.
class BookRideScreen extends StatefulWidget {
  const BookRideScreen({super.key});

  @override
  State<BookRideScreen> createState() => _BookRideScreenState();
}

class _BookRideScreenState extends State<BookRideScreen> {
  Place? _pickup;
  Place? _dropoff;
  TripTime _time = const TripTime();
  VehicleType _vehicle = VehicleType.car;
  int _passengers = 1;

  FareEstimate? _estimate;
  String? _estimateError;
  List<Offer> _offers = const [];

  /// Goes along with the booking and only changes when the form changes. So
  /// trying the same booking again, after a lost connection, still saves one ride.
  String _requestKey = newRequestKey();

  void _change(VoidCallback update) => setState(() {
        update();
        _requestKey = newRequestKey();
      });

  // -------------------------------------------------------- Fare and booking

  Future<void> _loadFare() async {
    final pickup = _pickup, dropoff = _dropoff;
    setState(() {
      _estimate = null;
      _estimateError = null;
      _offers = const [];
    });
    if (pickup == null || dropoff == null) return;
    final api = AppScope.read(context).api;
    FareEstimate? estimate;
    var offers = const <Offer>[];
    String? error;
    try {
      (estimate, offers) = await (api.estimateFare(pickup, dropoff), api.offersNear(pickup, dropoff)).wait;
    } on ParallelWaitError<Object?, (AsyncError?, AsyncError?)> catch (e) {
      final problem = (e.errors.$1 ?? e.errors.$2)!.error;
      if (problem is! ApiException) rethrow;
      error = problem.message;
    }
    if (!mounted || pickup != _pickup || dropoff != _dropoff) return; // the places changed in the meantime
    setState(() {
      _estimate = estimate;
      _estimateError = error;
      _offers = offers;
    });
  }

  /// Takes the ride of a driver nearby instead of booking an own one.
  Future<void> _take(Offer offer) async {
    final isSure = await confirmDialog(
      context,
      title: 'Take this ride?',
      message: '${offer.driver.name} drives from ${offer.pickup.name} to ${offer.dropoff.name}, ${sayDateTime(offer.pickupAt)}, '
          'for ${rs(offer.fare)} and ${passengersText(_passengers)}.',
      confirmLabel: 'Take ride',
      cancelLabel: 'Not now',
    );
    if (!isSure || !mounted) return;
    final app = AppScope.read(context);
    Ride? ride;
    await runAction(context, () async => ride = await app.api.takeOffer(offer.id, passengers: _passengers, requestKey: _requestKey));
    if (!mounted) return;
    app.ridesChanged();
    if (ride == null) return _loadFare(); // somebody else was faster
    _clear();
    RideDetailsScreen.open(context, ride!.id);
  }

  void _clear() => _change(() {
        _pickup = null;
        _dropoff = null;
        _estimate = null;
        _offers = const [];
        _time = const TripTime();
      });

  Future<void> _book() async {
    final pickup = _pickup, dropoff = _dropoff, pickupAt = _time.moment, estimate = _estimate;
    if (pickup == null || dropoff == null) {
      return showMessage(context, 'Please choose a pickup and a drop-off place.', isError: true);
    }
    if (pickupAt == null) return showMessage(context, 'Please choose a time.', isError: true);
    if (estimate == null) return showMessage(context, _estimateError ?? 'The fare is still loading.', isError: true);

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _ConfirmSheet(
        pickup: pickup,
        dropoff: dropoff,
        pickupAt: pickupAt,
        passengers: _passengers,
        vehicle: _vehicle,
        estimate: estimate,
      ),
    );
    if (confirmed != true || !mounted) return;

    final app = AppScope.read(context);
    Ride? ride;
    await runAction(context, () async {
      ride = await app.api.bookRide(
        pickup: pickup,
        dropoff: dropoff,
        pickupAt: pickupAt,
        passengers: _passengers,
        vehicleType: _vehicle,
        requestKey: _requestKey,
      );
    });
    if (ride == null || !mounted) return;
    app.ridesChanged();
    _clear();
    RideDetailsScreen.open(context, ride!.id);
  }

  // -------------------------------------------------------------- The screen

  @override
  Widget build(BuildContext context) {
    final maxPassengers = AppScope.of(context).rules?.maxPassengers[_vehicle] ?? 1;

    return PageList(children: [
      PlacesCard(
        pickup: _pickup,
        dropoff: _dropoff,
        onChanged: (pickup, dropoff) {
          _change(() {
            _pickup = pickup;
            _dropoff = dropoff;
          });
          _loadFare();
        },
      ),
      const SectionTitle('When'),
      TimeButtons(value: _time, onChanged: (time) => _change(() => _time = time)),
      const SectionTitle('Vehicle'),
      SizedBox(
        width: double.infinity,
        child: VehicleTypePicker(
          value: _vehicle,
          labels: {for (final MapEntry(key: type, value: fare) in (_estimate?.fares ?? const {}).entries) type: rs(fare)},
          onChanged: (type) => _change(() {
            _vehicle = type;
            _passengers = min(_passengers, AppScope.read(context).rules?.maxPassengers[type] ?? 1);
          }),
        ),
      ),
      if (maxPassengers > 1) ...[
        const SizedBox(height: Gap.m),
        NumberStepper(
          icon: Icons.group_outlined,
          title: 'Passengers',
          value: _passengers,
          max: maxPassengers,
          onChanged: (count) => _change(() => _passengers = count),
        ),
      ],
      if (_pickup != null && _dropoff != null) ...[
        const SizedBox(height: Gap.m),
        _FareCard(estimate: _estimate, vehicle: _vehicle, error: _estimateError, onRetry: _loadFare),
      ],
      const SizedBox(height: Gap.l),
      BusyButton(label: 'Book this ride', icon: Icons.check, onPressed: _book),
      if (_offers.isNotEmpty) ...[
        const SectionTitle('Or take a ride nearby'),
        for (final offer in _offers) ...[
          OfferCard(key: ValueKey(offer.id), offer, onTake: () => _take(offer)),
          const SizedBox(height: Gap.m),
        ],
      ],
    ]);
  }
}

class _FareCard extends StatelessWidget {
  const _FareCard({required this.estimate, required this.vehicle, required this.error, required this.onRetry});

  final FareEstimate? estimate;
  final VehicleType vehicle;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final color = context.colors.onTertiaryContainer;
    final estimate = this.estimate;
    return Card(
      color: context.colors.tertiaryContainer,
      child: ListTile(
        leading: Icon(error == null ? Icons.payments_outlined : Icons.cloud_off_outlined, color: color),
        title: Text(
          error ?? (estimate == null ? 'Calculating the fare...' : 'Estimated fare: ${rs(estimate.fares[vehicle]!)}'),
          style: TextStyle(color: color, fontWeight: FontWeight.w700),
        ),
        subtitle: estimate == null
            ? null
            : Text('${estimate.distanceKm} km. You pay the driver in cash.', style: TextStyle(color: color)),
        trailing: error == null ? null : IconButton(tooltip: 'Try again', icon: const Icon(Icons.refresh), onPressed: onRetry),
      ),
    );
  }
}

/// Everything once more before the ride is really booked.
class _ConfirmSheet extends StatelessWidget {
  const _ConfirmSheet({
    required this.pickup,
    required this.dropoff,
    required this.pickupAt,
    required this.passengers,
    required this.vehicle,
    required this.estimate,
  });

  final Place pickup;
  final Place dropoff;
  final DateTime pickupAt;
  final int passengers;
  final VehicleType vehicle;
  final FareEstimate estimate;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.m),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Is everything right?',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: Gap.m),
            RouteLines(pickup: pickup, dropoff: dropoff, showAreas: true),
            const Divider(height: Gap.xl),
            InfoRow('Pickup time', formatDateTime(pickupAt)),
            InfoRow('Vehicle', vehicle.label),
            InfoRow('Passengers', '$passengers'),
            InfoRow('Distance', '${estimate.distanceKm} km'),
            InfoRow('Estimated fare', rs(estimate.fares[vehicle]!), strong: true),
            const SizedBox(height: Gap.m),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.check),
              label: const Text('Confirm booking'),
            ),
            const SizedBox(height: Gap.s),
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Change something')),
          ]),
        ),
      );
}
