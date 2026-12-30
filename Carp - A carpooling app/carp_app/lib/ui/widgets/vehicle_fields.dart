import 'package:flutter/material.dart';

import '../../domain/account.dart';
import '../../theme/app_theme.dart';
import 'common.dart';

/// What the user has typed about a vehicle so far.
class VehicleDraft {
  VehicleDraft([Vehicle? vehicle])
      : type = vehicle?.type ?? VehicleType.car,
        seats = vehicle?.seats ?? 4,
        model = TextEditingController(text: vehicle?.model),
        color = TextEditingController(text: vehicle?.color),
        plate = TextEditingController(text: vehicle?.plate);

  VehicleType type;
  int seats;
  final TextEditingController model;
  final TextEditingController color;
  final TextEditingController plate;

  Vehicle get vehicle =>
      Vehicle(type: type, model: model.text.trim(), color: color.text.trim(), plate: plate.text.trim(), seats: seats);

  void dispose() {
    model.dispose();
    color.dispose();
    plate.dispose();
  }
}

/// The vehicle part of a form, used by sign up and by the profile.
class VehicleFields extends StatefulWidget {
  const VehicleFields({super.key, required this.draft, required this.maxPassengers});

  final VehicleDraft draft;
  final Map<VehicleType, int> maxPassengers;

  @override
  State<VehicleFields> createState() => _VehicleFieldsState();
}

class _VehicleFieldsState extends State<VehicleFields> {
  int _max(VehicleType type) => widget.maxPassengers[type] ?? 1;

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VehicleTypePicker(
          value: draft.type,
          onChanged: (type) => setState(() {
            draft.type = type;
            draft.seats = _max(type);
          }),
        ),
        const SizedBox(height: Gap.m),
        TextFormField(
          controller: draft.model,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: 'Model',
            hintText: draft.type == VehicleType.car ? 'e.g. Suzuki Alto' : 'e.g. Honda CD 70',
          ),
          validator: notEmpty('the vehicle model'),
        ),
        const SizedBox(height: Gap.m),
        TextFormField(
          controller: draft.color,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: 'Colour', hintText: 'e.g. White'),
          validator: notEmpty('the vehicle colour'),
        ),
        const SizedBox(height: Gap.m),
        TextFormField(
          controller: draft.plate,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(labelText: 'Number plate', hintText: 'e.g. LEA-1234'),
          validator: notEmpty('the number plate'),
        ),
        if (_max(draft.type) > 1) ...[
          const SizedBox(height: Gap.m),
          NumberStepper(
            icon: Icons.event_seat_outlined,
            title: 'Seats for passengers',
            value: draft.seats,
            max: _max(draft.type),
            onChanged: (seats) => setState(() => draft.seats = seats),
          ),
        ],
      ],
    );
  }
}
