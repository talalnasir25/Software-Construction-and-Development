import 'package:flutter/material.dart';

import '../../domain/account.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import '../widgets/common.dart';
import '../widgets/vehicle_fields.dart';

/// New account for a rider, or for a driver with a vehicle.
class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _vehicle = VehicleDraft();
  Role _role = Role.rider;

  @override
  void dispose() {
    for (final controller in [_name, _email, _phone, _password]) {
      controller.dispose();
    }
    _vehicle.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    if (!_form.currentState!.validate()) return;
    final app = AppScope.read(context);
    await runAction(
      context,
      () => app.signUp(
        name: _name.text,
        email: _email.text,
        phone: _phone.text,
        password: _password.text,
        role: _role,
        vehicle: _role == Role.driver ? _vehicle.vehicle : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Create account'), actions: const [ThemeToggleButton(), SizedBox(width: Gap.s)]),
      body: SafeArea(
        child: Constrained(
          maxWidth: 420,
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, Gap.xl),
              children: [
                SegmentedButton<Role>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: Role.rider, label: Text('I need rides'), icon: Icon(Icons.person_pin_circle_outlined)),
                    ButtonSegment(value: Role.driver, label: Text('I drive'), icon: Icon(Icons.drive_eta_outlined)),
                  ],
                  selected: {_role},
                  onSelectionChanged: (selected) => setState(() => _role = selected.first),
                ),
                const SizedBox(height: Gap.l),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_outline)),
                  validator: notEmpty('your full name'),
                ),
                const SizedBox(height: Gap.m),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.alternate_email)),
                  validator: notEmpty('your email'),
                ),
                const SizedBox(height: Gap.m),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Mobile number',
                    hintText: '0300-1234567',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  validator: notEmpty('your mobile number'),
                ),
                const SizedBox(height: Gap.m),
                PasswordField(controller: _password, helper: 'At least 8 characters', onSubmitted: _signUp),
                if (_role == Role.driver) ...[
                  const SectionTitle('Your vehicle'),
                  VehicleFields(draft: _vehicle, maxPassengers: app.rules?.maxPassengers ?? const {}),
                ],
                const SizedBox(height: Gap.l),
                BusyButton(label: 'Create account', icon: Icons.check, onPressed: _signUp),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
