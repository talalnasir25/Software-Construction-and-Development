import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/carp_api.dart';
import '../../domain/chat.dart';
import '../../domain/ride.dart';
import '../../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/data_builder.dart';
import '../widgets/offer_widgets.dart';
import '../widgets/ride_widgets.dart';
import 'home_shell.dart';
import 'ride_details_screen.dart';

const _examples = [
  'I want to go from PWD to COMSATS',
  'Kal subah 8 baje G-11 se NUST',
  'Show my rides',
];

/// Booking by chat. The AI agent runs on the PC. This screen only shows the
/// messages, and a ride card comes from the saved ride, never from the AI's words.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with AutoReload {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final _newest = GlobalKey();

  Chat? _chat;
  ApiException? _loadError;
  int _request = 0;

  /// The message that is on its way, or that could not be sent.
  String? _sending;
  String _requestKey = '';
  String? _sendError;
  bool _isLate = false; // the answer takes longer than usual

  bool get _isWaiting => _sending != null && _sendError == null;

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// The ride cards show how the rides are now, for example after a driver accepted.
  @override
  Duration get reloadEvery => const Duration(seconds: 10);

  @override
  Future<void> reload() async {
    if (_isWaiting) return; // the answer brings the newest messages anyway
    final request = ++_request; // a newer request makes older answers worthless
    try {
      final chat = await app.api.chat();
      if (!mounted || request != _request) return;
      setState(() {
        // "Can't reach the server", but the message had arrived and only the answer got lost?
        final lastKnown = _chat?.messages.lastOrNull?.id ?? 0;
        if (chat.messages.any((message) => message.isMine && message.id > lastKnown && message.text == _sending)) {
          _sending = _sendError = null;
        }
        _chat = chat;
        _loadError = null;
      });
    } on ApiException catch (error) {
      if (mounted && request == _request) setState(() => _loadError = error);
    }
  }

  // ----------------------------------------------------------------- Sending

  void _submit([String? text]) {
    final message = (text ?? _text.text).trim();
    if (message.isEmpty || _isWaiting) return;
    if (text == null) _text.clear();
    _requestKey = newRequestKey();
    _send(message);
  }

  /// Also used to try again. The key stays the same then, so the ride is never booked twice.
  Future<void> _send(String message) async {
    _request++;
    setState(() {
      _sending = message;
      _sendError = null;
      _isLate = false;
    });
    _scrollDown();
    final late = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => _isLate = true);
    });
    try {
      final messages = await app.api.sendChat(message, _requestKey);
      if (!mounted) return;
      setState(() {
        final all = {for (final each in [...?_chat?.messages, ...messages]) each.id: each}; // nothing twice
        _chat = Chat(isAvailable: true, messages: [...all.values]);
        _sending = null;
      });
      if (messages.last.ride != null) app.ridesChanged();
    } on ApiException catch (error) {
      if (mounted) setState(() => _sendError = error.message);
    } finally {
      late.cancel();
    }
    _showAnswer();
  }

  void _giveUp() {
    _text.text = _sending ?? '';
    setState(() => _sending = _sendError = null);
  }

  Future<void> _startOver() async {
    final isDone = await runAction(context, app.api.newChat);
    if (!isDone || !mounted) return;
    _request++;
    setState(() {
      _chat = Chat(isAvailable: _chat?.isAvailable ?? true, messages: const []);
      _sending = _sendError = null;
    });
  }

  // The list is upside down, so its newest message is at 0.
  void _scrollDown() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
  }

  /// A long answer, for example with several rides, is shown from its start.
  void _showAnswer() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final answer = _newest.currentContext;
        if (answer == null || _sending != null) return _scrollDown();
        // 1 is the top, because the list is upside down. A short answer stays at the bottom.
        Scrollable.ensureVisible(answer, alignment: 1, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      });

  // -------------------------------------------------------------- The screen

  @override
  Widget build(BuildContext context) {
    final chat = _chat;
    if (chat == null) {
      return _loadError == null
          ? const LoadingView()
          : ErrorView(
              message: _loadError!.message,
              onRetry: () {
                setState(() => _loadError = null);
                reload();
              },
            );
    }
    final lines = [
      for (final (index, message) in chat.messages.indexed)
        _MessageLine(
          message,
          key: index == chat.messages.length - 1 ? _newest : null,
          // Old questions keep their text, but not their buttons.
          onChoice: index == chat.messages.length - 1 && _sending == null ? _submit : null,
        ),
      if (_sending != null) _Bubble(isMine: true, child: Text(_sending!)),
      if (_isWaiting) _Working(isLate: _isLate),
      if (_sendError != null) _Problem(_sendError!, onRetry: () => _send(_sending!), onGiveUp: _giveUp),
    ];

    return Constrained(
      child: Column(children: [
        if (!chat.isAvailable) _AiIsOff(onRetry: reload),
        Expanded(
          child: lines.isEmpty
              ? _Welcome(onExample: chat.isAvailable ? _submit : null)
              : ListView.separated(
                  controller: _scroll,
                  reverse: true,
                  padding: const EdgeInsets.all(Gap.m),
                  itemCount: lines.length,
                  separatorBuilder: (_, _) => const SizedBox(height: Gap.m),
                  itemBuilder: (_, index) => lines[lines.length - 1 - index],
                ),
        ),
        _InputBar(
          controller: _text,
          onSend: _isWaiting ? null : _submit,
          onStartOver: chat.messages.isEmpty || _isWaiting ? null : _startOver,
        ),
      ]),
    );
  }
}

// -------------------------------------------------------------- Messages

class _Bubble extends StatelessWidget {
  const _Bubble({required this.isMine, required this.child});

  final bool isMine;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    const round = Radius.circular(Gap.radius);
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: 0.85,
        child: Align(
          alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: isMine ? scheme.primary : context.palette.card,
              border: isMine ? null : Border.all(color: scheme.outlineVariant),
              borderRadius: BorderRadius.only(
                topLeft: round,
                topRight: round,
                bottomLeft: isMine ? round : const Radius.circular(4),
                bottomRight: isMine ? const Radius.circular(4) : round,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: 12),
              child: DefaultTextStyle.merge(
                style: TextStyle(color: isMine ? scheme.onPrimary : scheme.onSurface),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A message, with the ride it booked and the quick answers below it.
class _MessageLine extends StatelessWidget {
  const _MessageLine(this.message, {super.key, this.onChoice});

  final ChatMessage message;
  final void Function(String choice)? onChoice;

  @override
  Widget build(BuildContext context) {
    final ride = message.ride;
    final onChoice = this.onChoice;
    final buttons = message.choices.skip(message.offers.length); // the others are on the offers
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Bubble(isMine: message.isMine, child: Text(message.text)),
      if (ride != null) ...[
        const SizedBox(height: Gap.s),
        RideCard(
          ride,
          person: ride.driver?.name,
          onTap: () => RideDetailsScreen.open(context, ride.id),
          action: ride.status == RideStatus.requested || ride.status == RideStatus.accepted
              ? CancelRideButton(ride)
              : null,
        ),
      ],
      for (final (index, offer) in message.offers.indexed) ...[
        const SizedBox(height: Gap.s),
        OfferCard(offer, onTake: onChoice == null ? null : () async => onChoice(message.choices[index])),
      ],
      if (onChoice != null && buttons.isNotEmpty) ...[
        const SizedBox(height: Gap.s),
        Wrap(spacing: Gap.s, children: [
          for (final choice in buttons) _QuickAnswer(choice, onTap: onChoice),
        ]),
      ],
    ]);
  }
}

/// A button that sends its own text. A long text, like a whole ride, takes several lines.
class _QuickAnswer extends StatelessWidget {
  const _QuickAnswer(this.text, {required this.onTap});

  final String text;
  final void Function(String text)? onTap;

  @override
  Widget build(BuildContext context) => ActionChip(
        label: Text(text, softWrap: true, maxLines: 8),
        onPressed: onTap == null ? null : () => onTap!(text),
      );
}

class _Working extends StatelessWidget {
  const _Working({required this.isLate});

  final bool isLate;

  @override
  Widget build(BuildContext context) => _Bubble(
        isMine: false,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: Gap.m),
          Flexible(child: Text(isLate ? 'Still working on it...' : 'One moment...')),
        ]),
      );
}

/// The message could not be answered: try again, or use the form.
class _Problem extends StatelessWidget {
  const _Problem(this.message, {required this.onRetry, required this.onGiveUp});

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onGiveUp;

  @override
  Widget build(BuildContext context) {
    final color = context.colors.onErrorContainer;
    return Card(
      color: context.colors.errorContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.m, Gap.m, Gap.m, Gap.s),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(message, style: TextStyle(color: color)),
          Wrap(children: [
            TextButton(onPressed: onRetry, child: const Text('Try again')),
            TextButton(
              onPressed: () {
                onGiveUp();
                HomeShell.open(context, HomeTab.book);
              },
              child: const Text('Use the form'),
            ),
          ]),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------- Around the chat

class _Welcome extends StatelessWidget {
  const _Welcome({this.onExample});

  final void Function(String text)? onExample;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          child: EmptyView(
            icon: Icons.auto_awesome,
            title: 'Where do you want to go?',
            message: 'Write it in English or Roman Urdu. I show you rides near your route, or post your ride for all drivers.',
            action: Column(children: [
              for (final example in _examples) _QuickAnswer(example, onTap: onExample),
            ]),
          ),
        ),
      );
}

class _AiIsOff extends StatelessWidget {
  const _AiIsOff({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final color = context.colors.onTertiaryContainer;
    return Material(
      color: context.colors.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text("Chat booking isn't available right now. The booking form still works.", style: TextStyle(color: color)),
          Wrap(alignment: WrapAlignment.end, children: [
            TextButton(onPressed: onRetry, child: const Text('Try again')),
            TextButton(onPressed: () => HomeShell.open(context, HomeTab.book), child: const Text('Use the form')),
          ]),
        ]),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({required this.controller, required this.onSend, required this.onStartOver});

  final TextEditingController controller;
  final VoidCallback? onSend;
  final VoidCallback? onStartOver;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Gap.s, Gap.s, Gap.s, Gap.s),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          IconButton(tooltip: 'New chat', icon: const Icon(Icons.add_comment_outlined), onPressed: onStartOver),
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 4,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.send,
              decoration: const InputDecoration(hintText: 'From, to, day and time', counterText: ''),
              onSubmitted: (_) => onSend?.call(),
            ),
          ),
          const SizedBox(width: Gap.s),
          IconButton.filled(tooltip: 'Send', icon: const Icon(Icons.send), onPressed: onSend),
        ]),
      );
}
