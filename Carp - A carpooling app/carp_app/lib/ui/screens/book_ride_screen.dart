import 'dart:math';

import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/carp_api.dart';
import '../../domain/account.dart';
import '../../domain/ride.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import '../format.dart';
import '../widgets/common.dart';
import '../widgets/ride_widgets.dart';
import 'place_search_screen.dart';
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
  DateTime? _chosenDay;
  TimeOfDay? _time;
  VehicleType _vehicle = VehicleType.car;
  int _passengers = 1;

  FareEstimate? _estimate;
  String? _estimateError;

  /// Goes along with the booking and only changes when the form changes. So
  /// trying the same booking again, after a lost connection, still saves one ride.
  String _requestKey = newRequestKey();

  /// Today, until another day is chosen. Also today again when the app stayed open overnight.
  DateTime get _day {
    final today = DateUtils.dateOnly(islamabadClock(DateTime.now()));
    final chosen = _chosenDay;
    return chosen == null || chosen.isBefore(today) ? today : chosen;
  }

  DateTime? get _pickupAt {
    final day = _day, time = _time;
    return time == null ? null : fromIslamabadClock(DateTime(day.year, day.month, day.day, time.hour, time.minute));
  }

  void _change(VoidCallback update) => setState(() {
        update();
        _requestKey = newRequestKey();
      });

  // ----------------------------------------------------------------- Choices

  Future<void> _choosePlace({required bool isPickup}) async {
    final place = await Navigator.of(context).push<Place>(
      MaterialPageRoute(builder: (_) => PlaceSearchScreen(title: isPickup ? 'Pickup' : 'Drop-off')),
    );
    if (place == null || !mounted) return;
    _change(() => isPickup ? _pickup = place : _dropoff = place);
    await _loadFare();
  }

  Future<void> _swapPlaces() async {
    _change(() {
      final oldPickup = _pickup;
      _pickup = _dropoff;
      _dropoff = oldPickup;
    });
    await _loadFare();
  }

  Future<void> _chooseDay() async {
    final today = DateUtils.dateOnly(islamabadClock(DateTime.now()));
    final maxDaysAhead = AppScope.read(context).rules?.maxDaysAhead ?? 30;
    final day = await showDatePicker(
      context: context,
      currentDate: today,
      initialDate: _day,
      firstDate: today,
      lastDate: today.add(Duration(days: maxDaysAhead)),
    );
    if (day != null && mounted) _change(() => _chosenDay = day);
  }

  Future<void> _chooseTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _time ?? TimeOfDay.fromDateTime(islamabadClock(DateTime.now().add(const Duration(minutes: 30)))),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false), // always AM and PM, like the rest of the app
        child: child!,
      ),
    );
    if (time != null && mounted) _change(() => _time = time);
  }

  // -------------------------------------------------------- Fare and booking

  Future<void> _loadFare() async {
    final pickup = _pickup, dropoff = _dropoff;
    setState(() {
      _estimate = null;
      _estimateError = null;
    });
    if (pickup == null || dropoff == null) return;
    FareEstimate? estimate;
    String? error;
    try {
      estimate = await AppScope.read(context).api.estimateFare(pickup, dropoff);
    } on ApiException catch (e) {
      error = e.message;
    }
    if (!mounted || pickup != _pickup || dropoff != _dropoff) return; // the places changed in the meantime
    setState(() {
      _estimate = estimate;
      _estimateError = error;
    });
  }

  Future<void> _book() async {
    final pickup = _pickup, dropoff = _dropoff, pickupAt = _pickupAt, estimate = _estimate;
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
    _change(() {
      _pickup = null;
      _dropoff = null;
      _estimate = null;
      _chosenDay = null;
      _time = null;
    });
    RideDetailsScreen.open(context, ride!.id);
  }

  // -------------------------------------------------------------- The screen

  @override
  Widget build(BuildContext context) {
    final pickupAt = _pickupAt;
    final maxPassengers = AppScope.of(context).rules?.maxPassengers[_vehicle] ?? 1;

    return PageList(children: [
      Card(
        clipBehavior: Clip.antiAlias,
        child: Row(children: [
          Expanded(
            child: Column(children: [
              _PlaceTile(
                icon: Icons.trip_origin,
                color: context.colors.primary,
                label: 'Pickup',
                place: _pickup,
                onTap: () => _choosePlace(isPickup: true),
              ),
              const Divider(height: 1, indent: 56),
              _PlaceTile(
                icon: Icons.location_on,
                color: context.palette.highlight,
                label: 'Drop-off',
                place: _dropoff,
                onTap: () => _choosePlace(isPickup: false),
              ),
            ]),
          ),
          IconButton(
            tooltip: 'Swap pickup and drop-off',
            icon: const Icon(Icons.swap_vert),
            onPressed: _pickup == null && _dropoff == null ? null : _swapPlaces,
          ),
          const SizedBox(width: Gap.s),
        ]),
      ),
      const SectionTitle('When'),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _chooseDay,
            icon: const Icon(Icons.calendar_today_outlined, size: 18),
            label: Text(formatDay(fromIslamabadClock(_day))),
          ),
        ),
        const SizedBox(width: Gap.m),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _chooseTime,
            icon: const Icon(Icons.schedule, size: 18),
            label: Text(pickupAt == null ? 'Choose a time' : formatTime(pickupAt)),
          ),
        ),
      ]),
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
    ]);
  }
}

class _PlaceTile extends StatelessWidget {
  const _PlaceTile({required this.icon, required this.color, required this.label, required this.place, required this.onTap});

  final IconData icon;
  final Color color;
  final String label;
  final Place? place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: context.colors.onSurfaceVariant);
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(place?.name ?? label, style: place == null ? muted : const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(place == null ? 'Choose a place' : '${place!.area}, ${place!.city}', style: muted),
      onTap: onTap,
    );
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
