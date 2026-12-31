import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../domain/offer.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import 'common.dart';
import 'ride_widgets.dart';

/// Shows a phone number. A tap opens the phone app with it.
class CallButton extends StatelessWidget {
  const CallButton(this.phone, {super.key});

  final String phone;

  Future<void> _call(BuildContext context) async {
    var isOpen = false;
    try {
      isOpen = await launchUrl(Uri(scheme: 'tel', path: phone.replaceAll(RegExp('[^0-9+]'), '')));
    } on Exception {
      // For example a tablet without a phone app.
    }
    if (!isOpen && context.mounted) showMessage(context, 'Please call $phone.');
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
        onPressed: () => _call(context),
        icon: const Icon(Icons.call_outlined, size: 18),
        label: Text(phone, style: const TextStyle(fontWeight: FontWeight.w700)),
      );
}

/// An offered ride: for riders with the driver and "Take this ride", for its driver with "Remove".
class OfferCard extends StatelessWidget {
  const OfferCard(this.offer, {super.key, this.isMine = false, this.onTake, this.onRemove});

  final Offer offer;

  /// The driver looks at an own offer.
  final bool isMine;
  final Future<void> Function()? onTake;
  final Future<void> Function()? onRemove;

  static String _far(double km) => km == 0 ? 'exactly there' : '$km km away';

  @override
  Widget build(BuildContext context) {
    final muted = context.colors.onSurfaceVariant;
    final driver = offer.driver;
    final (pickupKm, dropoffKm) = (offer.pickupKm, offer.dropoffKm);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Gap.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Text(formatDateTime(offer.pickupAt),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: Gap.s),
            Text(rs(offer.fare), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: Gap.m),
          RouteLines(pickup: offer.pickup, dropoff: offer.dropoff),
          if (pickupKm != null && dropoffKm != null) ...[
            const SizedBox(height: Gap.s),
            Text(
              'Pickup ${_far(pickupKm)}, drop-off ${_far(dropoffKm)}',
              style: TextStyle(color: context.palette.highlightText, fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: Gap.m),
          Row(children: [
            Icon(vehicleIcon(offer.vehicleType), size: 18, color: muted),
            const SizedBox(width: Gap.s),
            Expanded(
              child: Text(
                isMine
                    ? '${offer.distanceKm} km · up to ${passengersText(offer.seats)}'
                    : '${driver.name}, ${driver.rating ?? 'no ratings yet'}\n${driver.vehicle}',
                style: TextStyle(color: muted),
              ),
            ),
          ]),
          if (!isMine && driver.phone != null)
            Align(alignment: Alignment.centerLeft, child: CallButton(driver.phone!)),
          if (!offer.isFree) ...[
            const SizedBox(height: Gap.s),
            Text('Not available any more', style: TextStyle(color: muted, fontWeight: FontWeight.w600)),
          ],
          if (onTake != null && offer.isFree) ...[
            const SizedBox(height: Gap.s),
            BusyButton(label: 'Take this ride', icon: Icons.check, onPressed: onTake),
          ],
          if (onRemove != null) ...[
            const SizedBox(height: Gap.m),
            BusyButton(label: 'Remove', icon: Icons.close, outlined: true, onPressed: onRemove),
          ],
        ]),
      ),
    );
  }
}
