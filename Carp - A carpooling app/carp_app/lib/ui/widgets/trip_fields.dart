import 'package:flutter/material.dart';

import '../../domain/ride.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import '../format.dart';
import '../screens/place_search_screen.dart';

/// Pickup and drop-off, with a button that swaps them. Used by riders and drivers.
class PlacesCard extends StatelessWidget {
  const PlacesCard({super.key, required this.pickup, required this.dropoff, required this.onChanged});

  final Place? pickup;
  final Place? dropoff;
  final void Function(Place? pickup, Place? dropoff) onChanged;

  Future<void> _choose(BuildContext context, {required bool isPickup}) async {
    final place = await Navigator.of(context).push<Place>(
      MaterialPageRoute(builder: (_) => PlaceSearchScreen(title: isPickup ? 'Pickup' : 'Drop-off')),
    );
    if (place == null || !context.mounted) return;
    isPickup ? onChanged(place, dropoff) : onChanged(pickup, place);
  }

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: Row(children: [
          Expanded(
            child: Column(children: [
              _PlaceTile(
                icon: Icons.trip_origin,
                color: context.colors.primary,
                label: 'Pickup',
                place: pickup,
                onTap: () => _choose(context, isPickup: true),
              ),
              const Divider(height: 1, indent: 56),
              _PlaceTile(
                icon: Icons.location_on,
                color: context.palette.highlight,
                label: 'Drop-off',
                place: dropoff,
                onTap: () => _choose(context, isPickup: false),
              ),
            ]),
          ),
          IconButton(
            tooltip: 'Swap pickup and drop-off',
            icon: const Icon(Icons.swap_vert),
            onPressed: pickup == null && dropoff == null ? null : () => onChanged(dropoff, pickup),
          ),
          const SizedBox(width: Gap.s),
        ]),
      );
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

/// A day and a time on a clock in Islamabad. The day is today until another one is chosen.
class TripTime {
  const TripTime({this.chosenDay, this.time});

  final DateTime? chosenDay;
  final TimeOfDay? time;

  /// Also today again when the app stayed open overnight.
  DateTime get day {
    final today = DateUtils.dateOnly(islamabadClock(DateTime.now()));
    final chosen = chosenDay;
    return chosen == null || chosen.isBefore(today) ? today : chosen;
  }

  /// Null until a time is chosen.
  DateTime? get moment {
    final day = this.day, time = this.time;
    return time == null ? null : fromIslamabadClock(DateTime(day.year, day.month, day.day, time.hour, time.minute));
  }
}

class TimeButtons extends StatelessWidget {
  const TimeButtons({super.key, required this.value, required this.onChanged});

  final TripTime value;
  final ValueChanged<TripTime> onChanged;

  Future<void> _chooseDay(BuildContext context) async {
    final today = DateUtils.dateOnly(islamabadClock(DateTime.now()));
    final maxDaysAhead = AppScope.read(context).rules?.maxDaysAhead ?? 30;
    final day = await showDatePicker(
      context: context,
      currentDate: today,
      initialDate: value.day,
      firstDate: today,
      lastDate: today.add(Duration(days: maxDaysAhead)),
    );
    if (day != null && context.mounted) onChanged(TripTime(chosenDay: day, time: value.time));
  }

  Future<void> _chooseTime(BuildContext context) async {
    final time = await showTimePicker(
      context: context,
      initialTime: value.time ?? TimeOfDay.fromDateTime(islamabadClock(DateTime.now().add(const Duration(minutes: 30)))),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false), // always AM and PM, like the rest of the app
        child: child!,
      ),
    );
    if (time != null && context.mounted) onChanged(TripTime(chosenDay: value.chosenDay, time: time));
  }

  @override
  Widget build(BuildContext context) {
    final moment = value.moment;
    return Row(children: [
      Expanded(
        child: OutlinedButton.icon(
          onPressed: () => _chooseDay(context),
          icon: const Icon(Icons.calendar_today_outlined, size: 18),
          label: Text(formatDay(fromIslamabadClock(value.day))),
        ),
      ),
      const SizedBox(width: Gap.m),
      Expanded(
        child: OutlinedButton.icon(
          onPressed: () => _chooseTime(context),
          icon: const Icon(Icons.schedule, size: 18),
          label: Text(moment == null ? 'Choose a time' : formatTime(moment)),
        ),
      ),
    ]);
  }
}
