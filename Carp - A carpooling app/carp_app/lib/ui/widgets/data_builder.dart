import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import 'common.dart';

/// Calls [reload] when the page appears, when a ride changes in this app, when
/// the user comes back from another app, and every few seconds if [reloadEvery]
/// is set. A hidden page does nothing, which saves battery and data.
mixin AutoReload<W extends StatefulWidget> on State<W> {
  late final AppState app;
  late final AppLifecycleListener _lifecycle;
  Timer? _timer;
  bool _isVisible = false;
  bool _isInFront = true; // false while another app is open

  Duration? get reloadEvery => null;

  Future<void> reload();

  @override
  void initState() {
    super.initState();
    app = AppScope.read(context);
    app.changes.addListener(reload);
    _lifecycle = AppLifecycleListener(
      onHide: () => _isInFront = false,
      onShow: () {
        _isInFront = true;
        if (_isVisible) reload();
      },
    );
    if (reloadEvery case final every?) {
      _timer = Timer.periodic(every, (_) {
        if (_isVisible && _isInFront) reload();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hidden behind another tab, or behind another page?
    final isVisible = TickerMode.valuesOf(context).enabled && (ModalRoute.isCurrentOf(context) ?? true);
    if (isVisible && !_isVisible) reload();
    _isVisible = isVisible;
  }

  @override
  void dispose() {
    app.changes.removeListener(reload);
    _lifecycle.dispose();
    _timer?.cancel();
    super.dispose();
  }
}

/// Loads data from the backend and shows loading, error or content.
/// The user can also pull the page down to load it again.
class DataBuilder<T> extends StatefulWidget {
  const DataBuilder({super.key, required this.load, required this.builder, this.every, this.reloadWhen});

  final Future<T> Function(ApiClient api) load;
  final Widget Function(BuildContext context, T data) builder;
  final Duration? every;

  /// Loads again when this value changes. The old data stays until then.
  final Object? reloadWhen;

  @override
  State<DataBuilder<T>> createState() => _DataBuilderState<T>();
}

class _DataBuilderState<T> extends State<DataBuilder<T>> with AutoReload {
  T? _data;
  ApiException? _error;
  int _request = 0;

  @override
  Duration? get reloadEvery => widget.every;

  @override
  void didUpdateWidget(DataBuilder<T> old) {
    super.didUpdateWidget(old);
    if (widget.reloadWhen != old.reloadWhen) reload();
  }

  @override
  Future<void> reload() async {
    final request = ++_request; // a newer request makes older answers worthless
    T? data;
    ApiException? error;
    try {
      data = await widget.load(app.api);
    } on ApiException catch (e) {
      error = e;
    }
    if (!mounted || request != _request) return;
    setState(() {
      _error = error;
      if (error == null) _data = data;
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) {
      if (_error == null) return const LoadingView();
      return ErrorView(
        message: _error!.message,
        onRetry: () {
          setState(() => _error = null);
          reload();
        },
      );
    }
    // On the main screen, HomeShell already says that the PC can't be reached.
    final isSaid = !app.isOnline.value && (ModalRoute.of(context)?.isFirst ?? false);
    return Column(children: [
      if (_error != null && !isSaid) _OldDataBanner(_error!.message),
      Expanded(child: RefreshIndicator(onRefresh: reload, child: widget.builder(context, data))),
    ]);
  }
}

/// Shown above old data when the newest request failed.
class _OldDataBanner extends StatelessWidget {
  const _OldDataBanner(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: Gap.s),
        child: Row(children: [
          Icon(Icons.cloud_off_outlined, size: 18, color: scheme.onErrorContainer),
          const SizedBox(width: Gap.s),
          Expanded(child: Text(message, style: TextStyle(color: scheme.onErrorContainer))),
        ]),
      ),
    );
  }
}
