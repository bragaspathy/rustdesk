import 'dart:async';
import 'dart:convert';

import 'package:flutter_hbb/generated_bridge.dart'
    if (dart.library.html) 'package:flutter_hbb/web/bridge.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/terminal_model.dart';
import 'package:uuid/uuid.dart';

import 'system_info.dart';

const _kServiceIdKey = 'terminal-service-id';

// Far above the ids of visible terminal tabs, which count up from 1.
int _nextTerminalId = 1000000;

// Runs for one PC wait for each other: they share the peer option above.
final Map<String, Future<void>> _lastRun = {};

/// Runs [cmd] on the PC of [session] in a terminal that is never shown and
/// returns the raw output, ready for [decodeAgentData]. [cmd] must print its
/// data like [kSystemInfoCommands] do. Throws a text for the user, or a
/// [FormatException] when the data is damaged.
Future<String> runAgentDataCommand(FFI session, String cmd,
    {Duration timeout = const Duration(minutes: 2)}) {
  final run = (_lastRun[session.id] ?? Future.value())
      .then((_) => _run(session, session.id, cmd, timeout));
  _lastRun[session.id] = run.then((_) {}, onError: (_) {});
  return run;
}

// Talks to the Rust session directly. A second FFI object would overwrite
// state that the session window keeps per PC (display, permissions) and would
// show its own dialogs.
Future<String> _run(
    FFI session, String peerId, String cmd, Duration timeout) async {
  if (session.closed) throw 'The session is closed.';
  final connToken = bind.sessionGetConnToken(sessionId: session.sessionId);
  final loginMethod = bind.sessionGetCommonSync(
          sessionId: session.sessionId, key: 'login_method', param: '') ??
      '';
  final sessionId = Uuid().v4obj();
  final terminalId = _nextTerminalId++;
  final done = Completer<String>();
  final output = StringBuffer();
  var sent = false;

  void fail(Object error) {
    if (!done.isCompleted) done.completeError(error);
  }

  // Wide, so that the long command and its data wrap and scroll less.
  Future<void> open() => bind.sessionOpenTerminal(
      sessionId: sessionId, terminalId: terminalId, rows: 200, cols: 500);

  void onTerminal(Map<String, dynamic> evt) {
    switch (evt['type']) {
      case 'opened':
        if (sent) return;
        if (!TerminalModel.getSuccessFromEvt(evt)) {
          return fail('Could not open a terminal: ${evt['message']}');
        }
        // Never type into a terminal that somebody already uses.
        if ('${evt['message']}'.startsWith('Reconnected')) {
          return fail('The remote PC returned a terminal that is in use.');
        }
        sent = true;
        bind
            .sessionSendTerminalInput(
                sessionId: sessionId, terminalId: terminalId, data: '$cmd\r')
            .catchError(fail);
        break;
      case 'data':
        final chunk =
            utf8.decode(base64Decode(evt['data']), allowMalformed: true);
        output.write(chunk);
        // Only the markers hold an '@'; this skips re-reading on every chunk.
        if (done.isCompleted || !chunk.contains('@')) return;
        final text = output.toString();
        if (decodeAgentData(text) != null) done.complete(text);
        break;
      case 'closed':
        fail('The remote terminal closed before the data was complete.');
        break;
      case 'error':
        fail('Remote terminal error: ${evt['message']}');
        break;
    }
  }

  void onEvent(EventToUI message) {
    if (message is! EventToUI_Event) return;
    if (message.field0 == 'close') return fail('The connection was closed.');
    try {
      final Map<String, dynamic> evt = jsonDecode(message.field0);
      switch (evt['name']) {
        case 'peer_info':
          open().catchError(fail);
          break;
        case 'terminal_response':
          if (TerminalModel.getTerminalIdFromEvt(evt) == terminalId) {
            onTerminal(evt);
          }
          break;
        case 'msgbox':
          final type = '${evt['type']}';
          if (type.contains(RegExp('password|2fa|login'))) {
            fail('The remote PC asks for a password or code again. '
                'Reconnect to it and retry.');
          } else if (evt['title'] == 'Connection Error' ||
              type.contains(RegExp('error|restarting'))) {
            fail('${evt['title']}: ${evt['text']}');
          }
          break;
      }
    } catch (e) {
      fail(e);
    }
  }

  // With the saved id the remote PC would hand us the agent's own earlier
  // terminal, so hide the id from this connection and put it back at the end.
  final serviceId = bind.mainGetPeerOptionSync(id: peerId, key: _kServiceIdKey);
  bind.mainSetPeerOptionSync(id: peerId, key: _kServiceIdKey, value: '');
  StreamSubscription<EventToUI>? events;
  try {
    final error = bind.sessionAddSync(
      sessionId: sessionId,
      id: peerId,
      isFileTransfer: false,
      isViewCamera: false,
      isPortForward: false,
      isRdp: false,
      isTerminal: true,
      switchUuid: '',
      forceRelay: false,
      password: '',
      isSharedPassword: false,
      connToken: connToken,
      loginMethod: loginMethod,
    );
    if (error.isNotEmpty) throw error;
    events = bind
        .sessionStart(sessionId: sessionId, id: peerId)
        .listen(onEvent, onError: fail);
    // Joined the connection of an open terminal window: no peer_info follows.
    if (bind.sessionIsMultiUiSession(sessionId: sessionId)) {
      open().catchError(fail);
    }
    return await done.future.timeout(timeout,
        onTimeout: () => throw sent
            ? 'The remote PC did not send the data in time.'
            : 'Could not connect to the remote PC in time.');
  } finally {
    // Closed by name too: a persistent terminal outlives its connection.
    await bind.sessionCloseTerminal(
        sessionId: sessionId, terminalId: terminalId);
    await bind.sessionClose(sessionId: sessionId);
    events?.cancel();
    bind.mainSetPeerOptionSync(
        id: peerId, key: _kServiceIdKey, value: serviceId);
  }
}
