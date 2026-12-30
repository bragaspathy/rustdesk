part of 'package:flutter_hbb/utils/multi_window_manager.dart';

/// Open remote/camera tabs per peer id in this client only.
class SessionWatch {
  final RxMap<String, List<ConnectedSession>> sessions =
      <String, List<ConnectedSession>>{}.obs;
  final PeerSessionTracker _tracker = PeerSessionTracker();
  Timer? _timer;

  /// Starts a 1s poll of this client's session windows; safe to call repeatedly.
  void start() {
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => refresh());
  }

  // File transfer, port forward and terminal windows do not answer
  // kWindowEventGetRemoteList, so they are not counted here.
  Future<void> refresh() async {
    final m = rustDeskWinManager;
    final activeByPeer = <String, List<String>>{};
    for (final id in [...m._remoteDesktopWindows, ...m._viewCameraWindows]) {
      if (!m._activeWindows.contains(id)) continue;
      try {
        final res = await DesktopMultiWindow.invokeMethod(
            id, kWindowEventGetRemoteList, null);
        if (res is! String || res.isEmpty) continue;
        final seenInWindow = <String, int>{};
        for (final raw in res.split(',')) {
          final peer = raw.trim();
          if (peer.isEmpty) continue;
          final idx = seenInWindow[peer] ?? 0;
          seenInWindow[peer] = idx + 1;
          activeByPeer.putIfAbsent(peer, () => []).add('$id#$idx');
        }
      } catch (_) {
        // window closing; skip it this round
      }
    }
    final next = _tracker.update(
      activeByPeer,
      agentName: gFFI.userModel.displayNameOrUserName,
    );
    sessions.assignAll(next);
  }
}

final sessionWatch = SessionWatch();
