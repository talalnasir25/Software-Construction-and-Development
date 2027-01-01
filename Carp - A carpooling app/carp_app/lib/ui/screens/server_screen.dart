import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/server_settings.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import '../widgets/common.dart';

/// Connects the app to the PC that runs Carp. Shown at the first start, and
/// later from the login and profile screens.
class ServerScreen extends StatefulWidget {
  const ServerScreen({super.key, this.address, this.onDone});

  /// An address from a QR code. It is only filled in: the user decides to connect.
  final String? address;

  /// What "Continue" does. Without it, the screen just closes.
  final VoidCallback? onDone;

  @override
  State<ServerScreen> createState() => _ServerScreenState();
}

class _ServerScreenState extends State<ServerScreen> {
  final _address = TextEditingController();
  String? _error;
  int? _places; // set after a successful connection
  bool _isLoggedOut = false; // a login only counts for one address

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_address.text.isEmpty) _address.text = widget.address ?? AppScope.read(context).api.baseUrl;
  }

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    FocusScope.of(context).unfocus();
    final app = AppScope.read(context);
    final address = ServerSettings.clean(_address.text);
    setState(() {
      _places = null;
      _error = address == null ? "This doesn't look like an address. Example: 192.168.1.10:3000" : null;
    });
    if (address == null) return;
    final wasLoggedIn = app.user != null;
    try {
      final places = await app.connect(address);
      if (mounted) {
        setState(() {
          _address.text = address;
          _places = places;
          _isLoggedOut = wasLoggedIn && app.user == null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant);

    return Scaffold(
      appBar: AppBar(title: const Text('Server'), actions: const [ThemeToggleButton(), SizedBox(width: Gap.s)]),
      body: SafeArea(
        child: Constrained(
          maxWidth: 420,
          child: ListView(
            padding: const EdgeInsets.all(Gap.l),
            children: [
              CircleAvatar(
                radius: 36,
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Icon(Icons.dns_outlined, size: 36, color: theme.colorScheme.onPrimaryContainer),
              ),
              const SizedBox(height: Gap.m),
              Text('Connect to Carp',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: Gap.s),
              Text(widget.address == null
                      ? 'Run start.cmd on the PC. It shows a code to scan and the address to type here.'
                      : 'Is this the address that start.cmd shows on your PC? Then tap the button.',
                  textAlign: TextAlign.center, style: muted),
              const SizedBox(height: Gap.l),
              TextField(
                controller: _address,
                keyboardType: TextInputType.url,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Server address',
                  hintText: '192.168.1.10:3000',
                  prefixIcon: Icon(Icons.link),
                ),
                onSubmitted: (_) => _connect(),
              ),
              const SizedBox(height: Gap.m),
              BusyButton(label: 'Test and save', icon: Icons.wifi_tethering, onPressed: _connect),
              const SizedBox(height: Gap.l),
              if (_error != null)
                Card(
                  color: theme.colorScheme.errorContainer,
                  child: ListTile(
                    leading: Icon(Icons.cloud_off_outlined, color: theme.colorScheme.onErrorContainer),
                    title: Text(_error!, style: TextStyle(color: theme.colorScheme.onErrorContainer)),
                    subtitle: Text('At home the phone needs the same Wi-Fi as the PC. Anywhere else, use the internet address.',
                        style: TextStyle(color: theme.colorScheme.onErrorContainer)),
                  ),
                ),
              if (_places != null) ...[
                Card(
                  child: ListTile(
                    leading: Icon(Icons.check_circle, color: context.palette.success),
                    title: const Text('Connected'),
                    subtitle: Text('Carp knows $_places places in Islamabad and Rawalpindi.'
                        '${_isLoggedOut ? ' This is another address, so please log in again.' : ''}'),
                  ),
                ),
                const SizedBox(height: Gap.m),
                FilledButton(
                  onPressed: widget.onDone ?? () => Navigator.of(context).pop(),
                  child: const Text('Continue'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
