import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import 'common.dart';

/// Loads data from the backend and shows loading, error or content.
///
/// It loads again when the user pulls the page down, when a ride changes in
/// this app, when the user comes back to the page, and every few seconds if
/// [every] is set. A hidden page does nothing, which saves battery and data.
class DataBuilder<T> extends StatefulWidget {
  const DataBuilder({super.key, required this.load, required this.builder, this.every});

  final Future<T> Function(ApiClient api) load;
  final Widget Function(BuildContext context, T data) builder;
  final Duration? every;

  @override
  State<DataBuilder<T>> createState() => _DataBuilderState<T>();
}

class _DataBuilderState<T> extends State<DataBuilder<T>> {
  late final AppState _app;
  late final AppLifecycleListener _lifecycle;
  Timer? _timer;

  T? _data;
  ApiException? _error;
  int _request = 0;
  bool _visible = false;
  bool _inFront = true; // false while another app is open

  @override
  void initState() {
    super.initState();
    _app = AppScope.read(context);
    _app.changes.addListener(_load);
    _lifecycle = AppLifecycleListener(
      onHide: () => _inFront = false,
      onShow: () {
        _inFront = true;
        if (_visible) _load();
      },
    );
    if (widget.every != null) {
      _timer = Timer.periodic(widget.every!, (_) {
        if (_visible && _inFront) _load();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hidden behind another tab, or behind another page?
    final visible = TickerMode.valuesOf(context).enabled && (ModalRoute.isCurrentOf(context) ?? true);
    if (visible && !_visible) _load();
    _visible = visible;
  }

  @override
  void dispose() {
    _app.changes.removeListener(_load);
    _lifecycle.dispose();
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_request; // a newer request makes older answers worthless
    T? data;
    ApiException? error;
    try {
      data = await widget.load(_app.api);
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
          _load();
        },
      );
    }
    return Column(children: [
      if (_error != null) _OfflineBanner(_error!.message),
      Expanded(child: RefreshIndicator(onRefresh: _load, child: widget.builder(context, data))),
    ]);
  }
}

/// Shown above old data when the newest request failed.
class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner(this.message);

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
