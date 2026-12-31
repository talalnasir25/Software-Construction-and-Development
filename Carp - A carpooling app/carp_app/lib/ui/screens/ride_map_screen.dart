import 'package:flutter/material.dart';

import '../../data/carp_api.dart';
import '../../domain/account.dart';
import '../../domain/ride.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import '../widgets/common.dart';
import '../widgets/data_builder.dart';
import '../widgets/ride_map.dart';

/// The map of a ride on the full screen. It follows the driver by itself.
class RideMapScreen extends StatelessWidget {
  const RideMapScreen({super.key, required this.rideId});

  final int rideId;

  static void open(BuildContext context, int rideId) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => RideMapScreen(rideId: rideId)));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Map'), actions: const [ThemeToggleButton(), SizedBox(width: Gap.s)]),
        body: SafeArea(
          child: DataBuilder<RideDetails>(
            every: const Duration(seconds: 5),
            load: (api) => api.rideDetails(rideId),
            builder: (context, details) => Column(children: [
              Expanded(child: RideMapView(details, canMove: true)),
              RideMapInfo(details, role: AppScope.of(context).user?.role ?? Role.rider),
            ]),
          ),
        ),
      );
}
