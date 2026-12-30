import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/utils/multi_window_manager.dart';
import 'package:get/get.dart';

import 'session_badge_view.dart';

/// Operator and running session time for the coloured box of a
/// peer card; [compact] is for the small icon box of the list views.
Widget sessionBadge(String id, {bool compact = false}) {
  if (!isDesktop) return const SizedBox.shrink();
  sessionWatch.start();
  return Obx(() {
    final list = sessionWatch.sessions[id] ?? const [];
    if (list.isEmpty) return const SizedBox.shrink();
    return SessionBadgeView(sessions: list, compact: compact);
  });
}
