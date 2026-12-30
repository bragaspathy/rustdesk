// Keep this file free of imports that lead to generated_bridge.dart, so its
// tests can run without the native Rust bridge build.

/// One active session to a peer from this client only (other agents' clients
/// are not visible here).
class ConnectedSession {
  final String agentName;
  final DateTime startedAt;
  final bool isMain;

  const ConnectedSession({
    required this.agentName,
    required this.startedAt,
    required this.isMain,
  });

  String get role => isMain ? 'main' : 'sub';
}

class _TrackedSession {
  String agentName;
  final DateTime startedAt;
  final int seq;
  _TrackedSession({
    required this.agentName,
    required this.startedAt,
    required this.seq,
  });
}

/// Tracks per-peer active sessions opened by this client across polls.
/// Sessions are ordered earliest-first; the first session is `main` and any
/// later concurrent sessions are `sub`.
class PeerSessionTracker {
  final DateTime Function() _now;
  int _seq = 0;
  final Map<String, Map<String, _TrackedSession>> _byPeer = {};

  PeerSessionTracker({DateTime Function()? now}) : _now = now ?? DateTime.now;

  /// Updates the tracked sessions from the current poll's [activeByPeer]
  /// (`peerId -> list of stable session keys in this client`).
  Map<String, List<ConnectedSession>> update(
    Map<String, List<String>> activeByPeer, {
    required String agentName,
  }) {
    final trimmed = agentName.trim();
    final label = trimmed.isEmpty ? 'This client' : trimmed;

    _byPeer.removeWhere((peer, _) => !activeByPeer.containsKey(peer));

    final result = <String, List<ConnectedSession>>{};
    for (final entry in activeByPeer.entries) {
      final peer = entry.key;
      final keys = entry.value.toSet();
      if (keys.isEmpty) {
        _byPeer.remove(peer);
        continue;
      }

      final tracked = _byPeer.putIfAbsent(peer, () => {});
      tracked.removeWhere((k, _) => !keys.contains(k));

      for (final k in entry.value) {
        final existing = tracked[k];
        if (existing != null) {
          existing.agentName = label;
        } else {
          tracked[k] = _TrackedSession(
            agentName: label,
            startedAt: _now(),
            seq: _seq++,
          );
        }
      }

      final ordered = tracked.values.toList()
        ..sort((a, b) {
          final byTime = a.startedAt.compareTo(b.startedAt);
          return byTime != 0 ? byTime : a.seq.compareTo(b.seq);
        });

      result[peer] = List<ConnectedSession>.unmodifiable([
        for (var i = 0; i < ordered.length; i++)
          ConnectedSession(
            agentName: ordered[i].agentName,
            startedAt: ordered[i].startedAt,
            isMain: i == 0,
          ),
      ]);
    }
    return Map<String, List<ConnectedSession>>.unmodifiable(result);
  }
}
