import 'package:flutter/material.dart';

import '../../data/carp_api.dart';
import '../../domain/ride.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import '../widgets/common.dart';
import '../widgets/data_builder.dart';
import '../widgets/ride_widgets.dart';
import 'ride_details_screen.dart';

/// Where a driver goes online and accepts requests. The backend only sends
/// requests that fit the driver's vehicle and free time.
class DriverRequestsScreen extends StatelessWidget {
  const DriverRequestsScreen({super.key});

  Future<void> _accept(BuildContext context, Ride ride) async {
    final app = AppScope.read(context);
    final accepted = await runAction(context, () => app.api.acceptRide(ride.id), success: 'Ride accepted.');
    app.ridesChanged(); // also after an error: another driver may have been faster
    if (accepted && context.mounted) RideDetailsScreen.open(context, ride.id);
  }

  @override
  Widget build(BuildContext context) {
    final online = AppScope.of(context).user!.isOnline;
    return Column(children: [
      Constrained(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.s),
          child: _OnlineSwitch(online),
        ),
      ),
      Expanded(
        child: online
            ? DataBuilder<List<Ride>>(
                every: const Duration(seconds: 5),
                load: (api) => api.openRequests(),
                builder: (_, requests) => PageList(top: Gap.s, children: [
                  if (requests.isEmpty)
                    const EmptyView(
                      icon: Icons.inbox_outlined,
                      title: 'No requests right now',
                      message: 'New ones show up here by themselves.',
                    ),
                  for (final ride in requests) ...[
                    RideCard(
                      key: ValueKey(ride.id),
                      ride,
                      person: '${ride.rider.name} ${ride.rider.rating ?? '(new)'}',
                      action: BusyButton(label: 'Accept', icon: Icons.check, onPressed: () => _accept(context, ride)),
                    ),
                    const SizedBox(height: Gap.m),
                  ],
                ]),
              )
            : const EmptyView(
                icon: Icons.bedtime_outlined,
                title: "You're offline",
                message: 'Go online to see ride requests.',
              ),
      ),
    ]);
  }
}

class _OnlineSwitch extends StatefulWidget {
  const _OnlineSwitch(this.online);

  final bool online;

  @override
  State<_OnlineSwitch> createState() => _OnlineSwitchState();
}

class _OnlineSwitchState extends State<_OnlineSwitch> {
  bool _busy = false;

  Future<void> _set(bool online) async {
    final app = AppScope.read(context);
    setState(() => _busy = true);
    await runAction(context, () async => app.updateUser(await app.api.put('/driver/online', body: {'online': online})));
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: SwitchListTile(
          secondary: Icon(
            widget.online ? Icons.wifi_tethering : Icons.wifi_tethering_off,
            color: widget.online ? context.palette.success : context.colors.onSurfaceVariant,
          ),
          title: Text(widget.online ? "You're online" : "You're offline"),
          subtitle: Text(widget.online ? 'Riders can find you' : 'You get no requests'),
          value: widget.online,
          onChanged: _busy ? null : _set,
        ),
      );
}
