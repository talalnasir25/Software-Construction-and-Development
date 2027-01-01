import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../domain/account.dart';
import '../../theme/app_theme.dart';
import '../../theme/theme_controller.dart';
import '../app_state.dart';

// ------------------------------------------------------------------- Layout

/// Keeps a page readable on wide screens and full width on phones.
class Constrained extends StatelessWidget {
  const Constrained({super.key, required this.child, this.maxWidth = 720});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}

/// A scrolling page with the usual margins. It can always be pulled down to reload.
class PageList extends StatelessWidget {
  const PageList({super.key, required this.children, this.top = 0});

  final List<Widget> children;
  final double top;

  @override
  Widget build(BuildContext context) => Constrained(
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(Gap.m, top, Gap.m, Gap.xl),
          children: children,
        ),
      );
}

/// Two things at both ends of a line, or below each other if the text is too large for that.
class BothEnds extends StatelessWidget {
  const BothEnds(this.start, this.end, {super.key});

  final Widget start;
  final Widget? end;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Gap.m,
          runSpacing: Gap.xs,
          children: [start, ?end],
        ),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Gap.xs, Gap.l, Gap.xs, Gap.s),
        child: Text(
          text,
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary),
        ),
      );
}

// ---------------------------------------------------- Loading, empty, error

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) => const Center(child: CircularProgressIndicator());
}

class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.icon, required this.title, this.message, this.action});

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Gap.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: scheme.primaryContainer,
              child: Icon(icon, size: 36, color: scheme.onPrimaryContainer),
            ),
            const SizedBox(height: Gap.m),
            Text(title, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: Gap.s),
              Text(message!, textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
            ],
            if (action != null) ...[const SizedBox(height: Gap.m), action!],
          ],
        ),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => EmptyView(
        icon: Icons.cloud_off_outlined,
        title: 'Something went wrong',
        message: message,
        action: OutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Try again'),
        ),
      );
}

// -------------------------------------------------------------- Small parts

/// Sun/moon button for the app bar: one tap flips light <-> dark.
class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final dark = ThemeController.isDark(context);
    return IconButton(
      tooltip: dark ? 'Switch to light mode' : 'Switch to dark mode',
      icon: Icon(dark ? Icons.light_mode : Icons.dark_mode),
      onPressed: () => app.theme.setDark(!dark),
    );
  }
}

class UserAvatar extends StatelessWidget {
  const UserAvatar(this.name, {super.key, this.radius = 20});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.secondaryContainer,
      child: Text(
        initialsOf(name),
        style: TextStyle(color: scheme.onSecondaryContainer, fontWeight: FontWeight.w700, fontSize: radius * 0.75),
      ),
    );
  }
}

/// Small coloured label, for example "Accepted".
class StatusPill extends StatelessWidget {
  const StatusPill(this.text, {super.key, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12)),
      );
}

IconData vehicleIcon(VehicleType type) => type == VehicleType.car ? Icons.directions_car : Icons.two_wheeler;

// -------------------------------------------------------------- Form fields

/// A check for text fields: "Please enter your email."
FormFieldValidator<String> notEmpty(String what) =>
    (value) => (value == null || value.trim().isEmpty) ? 'Please enter $what.' : null;

class PasswordField extends StatefulWidget {
  const PasswordField({super.key, required this.controller, this.label = 'Password', this.helper, this.onSubmitted});

  final TextEditingController controller;
  final String label;
  final String? helper;
  final Future<void> Function()? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: widget.controller,
        obscureText: _hidden,
        decoration: InputDecoration(
          labelText: widget.label,
          helperText: widget.helper,
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(
            tooltip: _hidden ? 'Show password' : 'Hide password',
            icon: Icon(_hidden ? Icons.visibility : Icons.visibility_off),
            onPressed: () => setState(() => _hidden = !_hidden),
          ),
        ),
        validator: (value) => (value == null || value.isEmpty) ? 'Please enter a password.' : null,
        onFieldSubmitted: (_) => widget.onSubmitted?.call(),
      );
}

/// A row with minus and plus buttons, for seats and passengers.
class NumberStepper extends StatelessWidget {
  const NumberStepper({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text('At most $max'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton.filledTonal(
              tooltip: 'Less',
              onPressed: value > 1 ? () => onChanged(value - 1) : null,
              icon: const Icon(Icons.remove),
            ),
            SizedBox(
              width: 40,
              child: Text('$value', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
            ),
            IconButton.filledTonal(
              tooltip: 'More',
              onPressed: value < max ? () => onChanged(value + 1) : null,
              icon: const Icon(Icons.add),
            ),
          ]),
        ),
      );
}

class VehicleTypePicker extends StatelessWidget {
  const VehicleTypePicker({super.key, required this.value, required this.onChanged, this.labels = const {}});

  final VehicleType value;
  final ValueChanged<VehicleType> onChanged;

  /// Extra text per type, for example the fare.
  final Map<VehicleType, String> labels;

  @override
  Widget build(BuildContext context) => SegmentedButton<VehicleType>(
        showSelectedIcon: false,
        segments: [
          for (final type in VehicleType.values)
            ButtonSegment(
              value: type,
              icon: Icon(vehicleIcon(type)),
              label: Text(labels[type] == null ? type.label : '${type.label} · ${labels[type]}'),
            ),
        ],
        selected: {value},
        onSelectionChanged: (selected) => onChanged(selected.first),
      );
}

/// A button that shows a spinner and ignores taps while it is working.
class BusyButton extends StatefulWidget {
  const BusyButton({super.key, required this.label, required this.onPressed, this.icon, this.outlined = false});

  final String label;
  final IconData? icon;
  final Future<void> Function()? onPressed;
  final bool outlined;

  @override
  State<BusyButton> createState() => _BusyButtonState();
}

class _BusyButtonState extends State<BusyButton> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      await widget.onPressed!();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onPressed = widget.onPressed == null || _busy ? null : _run;
    final icon = _busy
        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
        : (widget.icon != null ? Icon(widget.icon) : null);
    final label = Text(widget.label);
    return widget.outlined
        ? OutlinedButton.icon(onPressed: onPressed, icon: icon, label: label)
        : FilledButton.icon(onPressed: onPressed, icon: icon, label: label);
  }
}

// ------------------------------------------------------- Messages, questions

void showMessage(BuildContext context, String text, {bool isError = false}) {
  final scheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text, style: isError ? TextStyle(color: scheme.onError) : null),
      backgroundColor: isError ? scheme.error : null,
    ));
}

/// Runs something that may fail and shows the result at the bottom of the screen.
/// Returns true if it worked.
Future<bool> runAction(BuildContext context, Future<void> Function() action, {String? success}) async {
  try {
    await action();
    if (success != null && context.mounted) showMessage(context, success);
    return true;
  } on ApiException catch (error) {
    if (context.mounted) showMessage(context, error.message, isError: true);
    return false;
  }
}

/// Simple yes/no question.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'No',
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(cancelLabel)),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(confirmLabel)),
      ],
    ),
  );
  return answer ?? false;
}

/// A small form that stays open, with the reason, when saving didn't work.
class FormDialog extends StatefulWidget {
  const FormDialog({super.key, required this.title, required this.fields, required this.onSave, this.saveLabel = 'Save'});

  final String title;
  final List<Widget> fields;
  final Future<void> Function(AppState app) onSave;
  final String saveLabel;

  @override
  State<FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<FormDialog> {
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
          BusyButton(label: widget.saveLabel, onPressed: _save),
        ],
      );
}
