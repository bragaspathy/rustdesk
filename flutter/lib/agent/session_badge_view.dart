// Keep this file free of imports that lead to generated_bridge.dart, so its
// tests can run without the native Rust bridge build.
import 'dart:async';

import 'package:flutter/material.dart';

import 'connected_sessions.dart';

/// A session duration as hh:mm:ss.
String formatSessionElapsed(Duration elapsed) {
  final s = elapsed.isNegative ? 0 : elapsed.inSeconds;
  return [s ~/ 3600, s ~/ 60 % 60, s % 60]
      .map((n) => n.toString().padLeft(2, '0'))
      .join(':');
}

/// Operator and running time of the first session on a peer card; the hover
/// text lists every session of this client.
class SessionBadgeView extends StatefulWidget {
  final List<ConnectedSession> sessions;
  final bool compact;
  final DateTime Function() now;

  const SessionBadgeView(
      {Key? key,
      required this.sessions,
      this.compact = false,
      this.now = DateTime.now})
      : super(key: key);

  @override
  State<SessionBadgeView> createState() => _SessionBadgeViewState();
}

class _SessionBadgeViewState extends State<SessionBadgeView> {
  late final Timer _timer =
      Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sessions = widget.sessions;
    if (sessions.isEmpty) return const SizedBox.shrink();
    final now = widget.now();
    String time(ConnectedSession s) =>
        formatSessionElapsed(now.difference(s.startedAt));

    final first = sessions.first;
    final more = sessions.length > 1 ? ' +${sessions.length - 1}' : '';
    return Tooltip(
      message: [
        'Sessions from this client:',
        for (final s in sessions)
          '${s.agentName} (${s.role}) · ${time(s)}',
      ].join('\n'),
      child: Text(
        widget.compact
            ? time(first)
            : '${first.agentName} · ${time(first)}$more',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Colors.white,
          fontSize: widget.compact ? 8 : 12,
          fontWeight: FontWeight.w600,
          // Digits of one width, so the text does not jitter every second.
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
