import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../app_state.dart';
import '../widgets/common.dart';

/// First the email, then the code from that email and a new password.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.email = ''});

  final String email;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  final _password = TextEditingController();

  String? _sentTo; // null: no code was sent yet
  String? _demoCode; // demo accounts have no mailbox

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (_sentTo == null && !_form.currentState!.validate()) return;
    final app = AppScope.read(context);
    final email = _sentTo ?? _email.text.trim();
    String? demoCode;
    final isSent = await runAction(context, () async => demoCode = await app.sendResetCode(email));
    if (!isSent || !mounted) return;
    if (_sentTo != null && demoCode == null) {
      showMessage(context, 'If a minute has passed, a new code is on its way.');
    }
    setState(() {
      _sentTo = email;
      _demoCode = demoCode;
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final app = AppScope.read(context);
    // This logs in too, and then all pages above the first one close.
    await runAction(context, () => app.resetPassword(_sentTo!, _code.text, _password.text), success: 'Your new password is saved.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Forgot password'), actions: const [ThemeToggleButton(), SizedBox(width: Gap.s)]),
        body: SafeArea(
          child: Constrained(
            maxWidth: 420,
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, Gap.xl),
                children: _sentTo == null ? _askEmail() : _askCode(),
              ),
            ),
          ),
        ),
      );

  List<Widget> _askEmail() => [
        const Text('Enter the email of your account. We send you a code for a new password.'),
        const SizedBox(height: Gap.l),
        TextFormField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.alternate_email)),
          validator: notEmpty('your email'),
          onFieldSubmitted: (_) => _sendCode(),
        ),
        const SizedBox(height: Gap.l),
        BusyButton(label: 'Send code', icon: Icons.mail_outline, onPressed: _sendCode),
      ];

  List<Widget> _askCode() => [
        if (_demoCode case final code?)
          Card(
            color: context.colors.tertiaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(Gap.m),
              child: Text(
                'This demo account has no mailbox, so here is its code: $code',
                style: TextStyle(color: context.colors.onTertiaryContainer),
              ),
            ),
          )
        else
          Text('If $_sentTo has an account, a code is on its way. It works for 15 minutes. Please look in the spam folder too.'),
        const SizedBox(height: Gap.l),
        TextFormField(
          controller: _code,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: '6-digit code', prefixIcon: Icon(Icons.pin_outlined)),
          validator: notEmpty('the code'),
        ),
        const SizedBox(height: Gap.m),
        PasswordField(controller: _password, label: 'New password', helper: 'At least 8 characters', onSubmitted: _save),
        const SizedBox(height: Gap.l),
        BusyButton(label: 'Save and log in', icon: Icons.check, onPressed: _save),
        const SizedBox(height: Gap.s),
        TextButton(onPressed: _sendCode, child: const Text('Send a new code')),
        TextButton(onPressed: () => setState(() => _sentTo = null), child: const Text('Use another email')),
      ];
}
