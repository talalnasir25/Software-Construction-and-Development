import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';

import 'data/server_settings.dart';
import 'theme/app_theme.dart';
import 'ui/app_state.dart';
import 'ui/screens/home_shell.dart';
import 'ui/screens/login_screen.dart';
import 'ui/screens/server_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(CarpApp(state: await AppState.load()));
}

class CarpApp extends StatelessWidget {
  const CarpApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state.theme,
        builder: (context, _) => MaterialApp(
          title: 'Carp',
          navigatorKey: state.navigator,
          scaffoldMessengerKey: state.messenger,
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: state.theme.mode,
          themeAnimationDuration: const Duration(milliseconds: 150),
          home: const _Root(),
        ),
      ),
    );
  }
}

/// Shows the server screen at the first start, then login or the main app.
class _Root extends StatefulWidget {
  const _Root();

  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> {
  late bool _needsServer = !AppScope.read(context).hasServer;
  String? _scanned; // the address from a QR code
  late final StreamSubscription<Uri> _links;

  @override
  void initState() {
    super.initState();
    _links = AppLinks().uriLinkStream.listen(_openLink);
  }

  @override
  void dispose() {
    _links.cancel();
    super.dispose();
  }

  /// carp://connect?url=... from the page behind the QR code.
  void _openLink(Uri link) {
    final address = ServerSettings.clean(link.queryParameters['url'] ?? '');
    if (link.host != 'connect' || address == null || !mounted) return;
    if (_needsServer) {
      setState(() => _scanned = address);
    } else {
      Navigator.of(context)
        ..popUntil((page) => page.isFirst)
        ..push(MaterialPageRoute<void>(builder: (_) => ServerScreen(address: address)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    if (_needsServer) {
      return ServerScreen(
        key: ValueKey(_scanned),
        address: _scanned,
        onDone: () => setState(() => _needsServer = false),
      );
    }
    // No fade animation here: a fading-out home screen would rebuild with
    // user == null after logout and crash.
    return user == null ? const LoginScreen() : HomeShell(key: ValueKey(user.id));
  }
}
