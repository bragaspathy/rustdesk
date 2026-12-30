import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/agent/connected_sessions.dart';
import 'package:flutter_hbb/agent/session_badge_view.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the operator and the seconds running',
      (tester) async {
    var now = DateTime(2026, 12, 15, 12, 30);
    await tester.pumpWidget(MaterialApp(
      home: Material(
        child: SessionBadgeView(
          now: () => now,
          sessions: [
            ConnectedSession(
              agentName: 'Alice',
              startedAt: DateTime(2026, 12, 15, 11, 45),
              isMain: true,
            ),
            ConnectedSession(
              agentName: 'Alice',
              startedAt: DateTime(2026, 12, 15, 12, 20),
              isMain: false,
            ),
          ],
        ),
      ),
    ));

    expect(find.text('Alice \u00b7 00:45:00 +1'), findsOneWidget);

    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Alice \u00b7 00:45:01 +1'), findsOneWidget);
  });

  testWidgets('hover detail shows two users with own session time and main/sub',
      (tester) async {
    final now = DateTime(2026, 12, 15, 12, 30);
    await tester.pumpWidget(MaterialApp(
      home: Material(
        child: Center(
          child: SessionBadgeView(
            now: () => now,
            sessions: [
              ConnectedSession(
                agentName: 'Alice',
                startedAt: DateTime(2026, 12, 15, 11, 45),
                isMain: true,
              ),
              ConnectedSession(
                agentName: 'Bob',
                startedAt: DateTime(2026, 12, 15, 12, 20),
                isMain: false,
              ),
            ],
          ),
        ),
      ),
    ));

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await tester.pump();

    await gesture.moveTo(tester.getCenter(find.byType(SessionBadgeView)));
    await tester.pump(const Duration(seconds: 1));

    expect(find.textContaining('Alice (main) \u00b7 00:45:00'), findsOneWidget);
    expect(find.textContaining('Bob (sub) \u00b7 00:10:00'), findsOneWidget);
  });
}
