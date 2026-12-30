import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../domain/account.dart';
import '../../theme/app_theme.dart';
import '../../theme/theme_controller.dart';
import '../app_state.dart';
import '../widgets/common.dart';
import '../widgets/vehicle_fields.dart';
import 'server_screen.dart';

/// Who is logged in, plus the settings of the app.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final user = app.user!;
    final vehicle = user.vehicle;
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant);

    return PageList(children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(Gap.m),
          child: Row(children: [
            UserAvatar(user.name, radius: 32),
            const SizedBox(width: Gap.m),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(user.name, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                Text(user.email, style: muted, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(user.phone, style: muted),
              ]),
            ),
            IconButton(
              tooltip: 'Edit profile',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => showDialog<void>(context: context, builder: (_) => _ProfileDialog(user)),
            ),
          ]),
        ),
      ),
      if (vehicle != null) ...[
        const SectionTitle('Vehicle'),
        Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: Icon(vehicleIcon(vehicle.type)),
            title: Text('${vehicle.color} ${vehicle.model}'),
            subtitle: Text('${vehicle.plate} · ${vehicle.seats} seat${vehicle.seats == 1 ? '' : 's'} for passengers'),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () => showDialog<void>(context: context, builder: (_) => _VehicleDialog(vehicle)),
          ),
        ),
      ],
      const SectionTitle('Settings'),
      Card(
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          SwitchListTile(
            secondary: Icon(ThemeController.isDark(context) ? Icons.dark_mode : Icons.light_mode),
            title: const Text('Dark mode'),
            value: ThemeController.isDark(context),
            onChanged: app.theme.setDark,
          ),
          ListTile(
            leading: const Icon(Icons.dns_outlined),
            title: const Text('Server address'),
            subtitle: Text(app.api.baseUrl),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ServerScreen())),
          ),
        ]),
      ),
      const SizedBox(height: Gap.l),
      BusyButton(label: 'Log out', icon: Icons.logout, outlined: true, onPressed: app.logout),
      const SizedBox(height: Gap.l),
      Text('Places © OpenStreetMap contributors',
          textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.merge(muted)),
    ]);
  }
}

class _ProfileDialog extends StatefulWidget {
  const _ProfileDialog(this.user);

  final AppUser user;

  @override
  State<_ProfileDialog> createState() => _ProfileDialogState();
}

class _ProfileDialogState extends State<_ProfileDialog> {
  late final _name = TextEditingController(text: widget.user.name);
  late final _phone = TextEditingController(text: widget.user.phone);

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _FormDialog(
        title: 'Edit profile',
        onSave: (app) async => app.updateUser(await app.api.patch('/me', body: {'name': _name.text, 'phone': _phone.text})),
        fields: [
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Full name'),
            validator: notEmpty('your full name'),
          ),
          const SizedBox(height: Gap.m),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Mobile number', hintText: '0300-1234567'),
            validator: notEmpty('your mobile number'),
          ),
        ],
      );
}

class _VehicleDialog extends StatefulWidget {
  const _VehicleDialog(this.vehicle);

  final Vehicle vehicle;

  @override
  State<_VehicleDialog> createState() => _VehicleDialogState();
}

class _VehicleDialogState extends State<_VehicleDialog> {
  late final _draft = VehicleDraft(widget.vehicle);

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _FormDialog(
        title: 'Your vehicle',
        onSave: (app) async => app.updateUser(await app.api.put('/me/vehicle', body: _draft.vehicle.toJson())),
        fields: [VehicleFields(draft: _draft, maxPassengers: AppScope.of(context).rules?.maxPassengers ?? const {})],
      );
}

/// A small form that stays open, with the reason, when saving didn't work.
class _FormDialog extends StatefulWidget {
  const _FormDialog({required this.title, required this.fields, required this.onSave});

  final String title;
  final List<Widget> fields;
  final Future<void> Function(AppState app) onSave;

  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  final _form = GlobalKey<FormState>();
  String? _error;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _error = null);
    try {
      await widget.onSave(AppScope.read(context));
      if (mounted && ModalRoute.of(context)!.isCurrent) Navigator.pop(context);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(widget.title),
        content: SizedBox(
          width: 380,
          child: Form(
            key: _form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ...widget.fields,
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: Gap.m),
                  child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          BusyButton(label: 'Save', onPressed: _save),
        ],
      );
}
