import 'package:flutter/material.dart';

import 'data/api_client.dart';
import 'data/in_memory_repository.dart';
import 'data/server_settings.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';
import 'ui/app_state.dart';
import 'ui/screens/home_shell.dart';
import 'ui/screens/login_screen.dart';
import 'ui/screens/server_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final theme = await ThemeController.load(); // saved light/dark choice
  final api = ApiClient(baseUrl: await ServerSettings.load());
  runApp(CarpApp(state: AppState(InMemoryCarpRepository(), theme: theme, api: api)));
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
  late bool _needsServer = AppScope.read(context).api.baseUrl.isEmpty;

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    if (_needsServer) return ServerScreen(onDone: () => setState(() => _needsServer = false));
    // No fade animation here: a fading-out home screen would rebuild with
    // user == null after logout and crash.
    return user == null ? const LoginScreen() : HomeShell(key: ValueKey(user.id));
  }
}
