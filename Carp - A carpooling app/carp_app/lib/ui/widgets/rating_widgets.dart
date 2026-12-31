import 'package:flutter/material.dart';

import '../../data/carp_api.dart';
import '../../domain/account.dart';
import '../../domain/ride.dart';
import '../../theme/app_theme.dart';
import 'common.dart';

String _starsText(int stars) => '$stars star${stars == 1 ? '' : 's'}';

/// Five stars. With [onChanged] they are buttons.
class Stars extends StatelessWidget {
  const Stars(this.value, {super.key, this.onChanged, this.size = 20});

  final int value;
  final ValueChanged<int>? onChanged;
  final double size;

  @override
  Widget build(BuildContext context) {
    Icon star(int number) => Icon(
          number <= value ? Icons.star_rounded : Icons.star_outline_rounded,
          size: size,
          color: number <= value ? context.palette.highlight : context.colors.outline,
        );
    final onChanged = this.onChanged;
    final row = Row(mainAxisSize: MainAxisSize.min, children: [
      for (var number = 1; number <= 5; number++)
        if (onChanged == null)
          star(number)
        else
          IconButton(tooltip: _starsText(number), icon: star(number), onPressed: () => onChanged(number)),
    ]);
    if (onChanged != null) return FittedBox(fit: BoxFit.scaleDown, child: row); // also on small phones
    return Semantics(label: _starsText(value), excludeSemantics: true, child: row);
  }
}

/// After a ride: asks how it was, or shows the stars that this person gave.
class RatingCard extends StatelessWidget {
  const RatingCard(this.ride, {super.key, required this.role});

  final Ride ride;
  final Role role;

  @override
  Widget build(BuildContext context) {
    final given = ride.ratingBy(role);
    final other = role == Role.driver ? ride.rider : ride.driver!;
    final color = given == null ? context.colors.onTertiaryContainer : context.colors.onSurface;
    return Card(
      color: given == null ? context.colors.tertiaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.all(Gap.m),
        child: Column(children: [
          Text(
            given == null ? 'How was the ride with ${other.name}?' : 'You rated ${other.name}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
          Stars(
            given?.stars ?? 0,
            size: 36,
            onChanged: (stars) => showDialog<void>(
              context: context,
              builder: (_) => _RatingDialog(ride.id, name: other.name, stars: stars, comment: given?.comment),
            ),
          ),
          if (given?.comment case final comment?)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.xs),
              child: Text('"$comment"', textAlign: TextAlign.center, style: TextStyle(color: color)),
            ),
          Text(
            given == null ? 'Tap the stars to rate.' : 'Tap the stars to change it.',
            style: TextStyle(color: given == null ? color : context.colors.onSurfaceVariant),
          ),
        ]),
      ),
    );
  }
}

class _RatingDialog extends StatefulWidget {
  const _RatingDialog(this.rideId, {required this.name, required this.stars, this.comment});

  final int rideId;
  final String name;
  final int stars;
  final String? comment;

  @override
  State<_RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends State<_RatingDialog> {
  late int _stars = widget.stars;
  late final _comment = TextEditingController(text: widget.comment);

  static const _words = ['Very bad', 'Bad', 'Okay', 'Good', 'Great'];

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormDialog(
        title: 'Rate ${widget.name}',
        saveLabel: 'Send',
        onSave: (app) async {
          await app.api.rateRide(widget.rideId, stars: _stars, comment: _comment.text);
          app.ridesChanged();
        },
        fields: [
          Center(child: Stars(_stars, size: 36, onChanged: (stars) => setState(() => _stars = stars))),
          Text(_words[_stars - 1], textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: Gap.m),
          TextFormField(
            controller: _comment,
            minLines: 2,
            maxLines: 4,
            maxLength: 300,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Comment (optional)', helperMaxLines: 2, helperText: 'Only the admin can read it.'),
          ),
        ],
      );
}

/// For the admin: what one person said about the other.
class GivenRatingTile extends StatelessWidget {
  const GivenRatingTile(this.rating, {super.key, required this.by});

  final GivenRating rating;
  final String by;

  @override
  Widget build(BuildContext context) => ListTile(
        title: Text(by),
        subtitle: rating.comment == null ? null : Text('"${rating.comment}"'),
        trailing: Stars(rating.stars),
      );
}
