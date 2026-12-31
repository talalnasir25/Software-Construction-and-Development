import 'package:flutter/material.dart';

import '../../data/carp_api.dart';
import '../../domain/offer.dart';
import '../../domain/ride.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import '../widgets/common.dart';
import '../widgets/data_builder.dart';
import '../widgets/offer_widgets.dart';
import '../widgets/trip_fields.dart';

/// The rides that this driver offers. Riders near the route find them in the chat and in the booking form.
class DriverOffersScreen extends StatelessWidget {
  const DriverOffersScreen({super.key});

  Future<void> _remove(BuildContext context, Offer offer) async {
    final app = AppScope.read(context);
    await runAction(context, () => app.api.removeOffer(offer.id), success: 'Offer removed.');
    app.ridesChanged();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: DataBuilder<List<Offer>>(
            every: const Duration(seconds: 10),
            load: (api) => api.myOffers(),
            builder: (context, offers) => PageList(top: Gap.s, children: [
              if (offers.isEmpty)
                const EmptyView(
                  icon: Icons.add_road,
                  title: 'You offer no rides',
                  message: 'Are you driving somewhere anyway? Offer the ride, and riders near your route can take it.',
                ),
              for (final offer in offers) ...[
                OfferCard(key: ValueKey(offer.id), offer, isMine: true, onRemove: () => _remove(context, offer)),
                const SizedBox(height: Gap.m),
              ],
            ]),
          ),
        ),
        Constrained(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, Gap.m),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const OfferRideScreen())),
                icon: const Icon(Icons.add),
                label: const Text('Offer a ride'),
              ),
            ),
          ),
        ),
      ]);
}

/// Where a driver enters the route and the time of an offer.
class OfferRideScreen extends StatefulWidget {
  const OfferRideScreen({super.key});

  @override
  State<OfferRideScreen> createState() => _OfferRideScreenState();
}

class _OfferRideScreenState extends State<OfferRideScreen> {
  Place? _pickup;
  Place? _dropoff;
  TripTime _time = const TripTime();

  Future<void> _save() async {
    final pickup = _pickup, dropoff = _dropoff, pickupAt = _time.moment;
    if (pickup == null || dropoff == null) {
      return showMessage(context, 'Please choose a pickup and a drop-off place.', isError: true);
    }
    if (pickupAt == null) return showMessage(context, 'Please choose a time.', isError: true);
    final app = AppScope.read(context);
    final isSaved = await runAction(
      context,
      () => app.api.offerRide(pickup: pickup, dropoff: dropoff, pickupAt: pickupAt),
      success: 'Riders can find your offer now.',
    );
    if (!isSaved || !mounted) return;
    Navigator.pop(context);
    app.ridesChanged();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Offer a ride'), actions: const [ThemeToggleButton(), SizedBox(width: Gap.s)]),
        body: SafeArea(
          child: PageList(children: [
            PlacesCard(
              pickup: _pickup,
              dropoff: _dropoff,
              onChanged: (pickup, dropoff) => setState(() {
                _pickup = pickup;
                _dropoff = dropoff;
              }),
            ),
            const SectionTitle('When'),
            TimeButtons(value: _time, onChanged: (time) => setState(() => _time = time)),
            const SizedBox(height: Gap.l),
            Text(
              'Riders near this route see your name, your vehicle and your phone number. '
              'Who takes the ride gets it at once, for the normal fare.',
              style: TextStyle(color: context.colors.onSurfaceVariant),
            ),
            const SizedBox(height: Gap.l),
            BusyButton(label: 'Offer this ride', icon: Icons.check, onPressed: _save),
          ]),
        ),
      );
}
