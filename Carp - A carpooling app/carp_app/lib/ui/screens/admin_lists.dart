import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/carp_api.dart';
import '../../domain/account.dart';
import '../../domain/admin.dart';
import '../../domain/ride.dart';
import '../../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/data_builder.dart';
import '../widgets/ride_widgets.dart';
import 'ride_details_screen.dart';

/// All rides of all people, newest first.
class AdminRidesScreen extends StatelessWidget {
  const AdminRidesScreen({super.key});

  @override
  Widget build(BuildContext context) => _FilteredList<RideStatus, Ride>(
        filters: {for (final status in RideStatus.values) status: status.label},
        load: (api, status, limit) => api.allRides(status: status, limit: limit),
        name: 'rides',
        icon: Icons.receipt_long_outlined,
        item: (context, ride) => RideCard(
          ride,
          person: [ride.rider.name, ?ride.driver?.name].join(' with '),
          onTap: () => RideDetailsScreen.open(context, ride.id),
        ),
      );
}

/// All riders and drivers, newest first.
class AdminUsersScreen extends StatelessWidget {
  const AdminUsersScreen({super.key});

  @override
  Widget build(BuildContext context) => _FilteredList<Role, Member>(
        filters: const {Role.rider: 'Riders', Role.driver: 'Drivers'},
        load: (api, role, limit) => api.allUsers(role: role, limit: limit),
        name: 'users',
        icon: Icons.people_outline,
        item: (_, member) => _MemberCard(member),
      );
}

class _MemberCard extends StatelessWidget {
  const _MemberCard(this.member);

  final Member member;

  @override
  Widget build(BuildContext context) {
    final user = member.user;
    final vehicle = user.vehicle;
    final isDriver = user.role == Role.driver;
    final muted = TextStyle(color: context.colors.onSurfaceVariant);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Gap.m),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          UserAvatar(user.name),
          const SizedBox(width: Gap.m),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(user.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(user.email, style: muted, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(user.phone, style: muted),
              if (vehicle != null) Text('${vehicle.color} ${vehicle.model} · ${vehicle.plate}', style: muted),
            ]),
          ),
          const SizedBox(width: Gap.s),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            StatusPill(isDriver ? 'Driver' : 'Rider', color: isDriver ? context.palette.highlightText : context.colors.primary),
            const SizedBox(height: Gap.s),
            Text('${member.rideCount} ride${member.rideCount == 1 ? '' : 's'}', style: const TextStyle(fontWeight: FontWeight.w600)),
            if (user.rating != null) Text('${user.rating}', style: muted),
            if (isDriver) Text(user.isOnline ? 'Online' : 'Offline', style: muted),
          ]),
        ]),
      ),
    );
  }
}

/// A list with filter chips on top and "Show more" at the end.
class _FilteredList<F extends Object, T> extends StatefulWidget {
  const _FilteredList({required this.filters, required this.load, required this.name, required this.icon, required this.item});

  final Map<F, String> filters;
  final Future<Newest<T>> Function(ApiClient api, F? filter, int limit) load;

  /// "rides" or "users"
  final String name;
  final IconData icon;
  final Widget Function(BuildContext context, T item) item;

  @override
  State<_FilteredList<F, T>> createState() => _FilteredListState<F, T>();
}

class _FilteredListState<F extends Object, T> extends State<_FilteredList<F, T>> {
  static const _step = 30;
  F? _filter; // null means all
  int _limit = _step;

  void _show(F? filter) => setState(() {
        _filter = filter;
        _limit = _step;
      });

  @override
  Widget build(BuildContext context) => Column(children: [
        SizedBox(
          height: 56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Gap.m),
            children: [
              for (final (filter, label) in [(null, 'All'), for (final entry in widget.filters.entries) (entry.key, entry.value)])
                Padding(
                  padding: const EdgeInsets.only(right: Gap.s),
                  child: Center(
                    child: ChoiceChip(label: Text(label), selected: filter == _filter, onSelected: (_) => _show(filter)),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: DataBuilder<Newest<T>>(
            key: ValueKey(_filter),
            reloadWhen: _limit,
            every: const Duration(seconds: 15),
            load: (api) => widget.load(api, _filter, _limit),
            builder: (context, list) => PageList(children: [
              if (list.items.isEmpty) EmptyView(icon: widget.icon, title: 'No ${widget.name} here'),
              for (final item in list.items) ...[widget.item(context, item), const SizedBox(height: Gap.m)],
              if (list.items.isNotEmpty)
                Text(
                  '${list.items.length} of ${list.total} ${widget.name}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.colors.onSurfaceVariant),
                ),
              if (list.items.length < list.total)
                TextButton(onPressed: () => setState(() => _limit += _step), child: const Text('Show more')),
            ]),
          ),
        ),
      ]);
}
