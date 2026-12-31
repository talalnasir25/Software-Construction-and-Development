import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/carp_api.dart';
import '../../domain/account.dart';
import '../../domain/ride.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import '../widgets/common.dart';
import '../widgets/data_builder.dart';
import '../widgets/ride_widgets.dart';
import 'ride_details_screen.dart';

/// The rides of a rider or a driver: what comes next, and what is over.
class MyRidesScreen extends StatelessWidget {
  const MyRidesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDriver = AppScope.of(context).user!.role == Role.driver;
    return DefaultTabController(
      length: 2,
      child: Column(children: [
        const TabBar(tabs: [Tab(text: 'Upcoming'), Tab(text: 'History')]),
        Expanded(
          child: TabBarView(children: [
            _RideList(
              load: (api) => api.upcomingRides(),
              isDriver: isDriver,
              emptyTitle: 'No upcoming rides',
              emptyMessage: isDriver ? 'Rides you accept show up here.' : 'Rides you book show up here.',
            ),
            _RideList(
              load: (api) => api.pastRides(),
              isDriver: isDriver,
              emptyTitle: 'Nothing here yet',
              emptyMessage: 'Completed and cancelled rides show up here.',
            ),
          ]),
        ),
      ]),
    );
  }
}

class _RideList extends StatelessWidget {
  const _RideList({required this.load, required this.isDriver, required this.emptyTitle, required this.emptyMessage});

  final Future<List<Ride>> Function(ApiClient api) load;
  final bool isDriver;
  final String emptyTitle;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) => DataBuilder<List<Ride>>(
        every: const Duration(seconds: 10),
        load: load,
        builder: (context, rides) => PageList(top: Gap.m, children: [
          if (rides.isEmpty) EmptyView(icon: Icons.receipt_long_outlined, title: emptyTitle, message: emptyMessage),
          for (final ride in rides) ...[
            RideCard(
              ride,
              person: isDriver ? ride.rider.name : ride.driver?.name,
              canRate: ride.status == RideStatus.completed && ride.ratingBy(isDriver ? Role.driver : Role.rider) == null,
              onTap: () => RideDetailsScreen.open(context, ride.id),
            ),
            const SizedBox(height: Gap.m),
          ],
        ]),
      );
}
