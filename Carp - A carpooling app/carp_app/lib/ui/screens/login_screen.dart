import 'package:flutter/material.dart';

import '../../domain/rules.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import '../widgets/common.dart';
import 'forgot_password_screen.dart';
import 'server_screen.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    final app = AppScope.read(context);
    await runAction(context, () => app.login(_email.text, _password.text));
  }

  void _open(Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final demoLogins = AppScope.of(context).rules?.demoLogins ?? const <DemoLogin>[];

    return Scaffold(
      appBar: AppBar(actions: [
        IconButton(
          tooltip: 'Server address',
          icon: const Icon(Icons.dns_outlined),
          onPressed: () => _open(const ServerScreen()),
        ),
        const ThemeToggleButton(),
        const SizedBox(width: Gap.s),
      ]),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Gap.l),
            child: Constrained(
              maxWidth: 420,
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CircleAvatar(
                      radius: 40,
                      backgroundColor: scheme.primary,
                      child: Icon(Icons.directions_car_filled, size: 40, color: scheme.onPrimary),
                    ),
                    const SizedBox(height: Gap.m),
                    Text('Carp',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, color: scheme.primary)),
                    Text('Your ride in Islamabad, booked in one sentence.',
                        textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
                    const SizedBox(height: Gap.xl),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.alternate_email)),
                      validator: notEmpty('your email'),
                    ),
                    const SizedBox(height: Gap.m),
                    PasswordField(controller: _password, onSubmitted: _login),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => _open(ForgotPasswordScreen(email: _email.text.trim())),
                        child: const Text('Forgot password?'),
                      ),
                    ),
                    const SizedBox(height: Gap.s),
                    BusyButton(label: 'Log in', icon: Icons.login, onPressed: _login),
                    const SizedBox(height: Gap.s),
                    TextButton(onPressed: () => _open(const SignupScreen()), child: const Text('New here? Create an account')),
                    if (demoLogins.isNotEmpty) ...[
                      const SizedBox(height: Gap.m),
                      _DemoLogins(
                        demoLogins,
                        onSelected: (login) {
                          _email.text = login.email;
                          _password.text = login.password;
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fills in a ready-made account. Only shown when the demo data is loaded.
class _DemoLogins extends StatelessWidget {
  const _DemoLogins(this.logins, {required this.onSelected});

  final List<DemoLogin> logins;
  final ValueChanged<DemoLogin> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onTertiaryContainer;
    return Card(
      color: theme.colorScheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(Gap.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.info_outline, size: 18, color: color),
            const SizedBox(width: Gap.s),
            Text('Demo accounts', style: theme.textTheme.titleSmall?.copyWith(color: color)),
          ]),
          const SizedBox(height: Gap.xs),
          Text('Tap one to fill it in, then log in.', style: TextStyle(color: color)),
          const SizedBox(height: Gap.s),
          Wrap(spacing: Gap.s, children: [
            for (final login in logins) ActionChip(label: Text(login.label), onPressed: () => onSelected(login)),
          ]),
        ]),
      ),
    );
  }
}
