import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/agent/events_tab.dart';
import 'package:flutter_hbb/agent/system_info.dart';
import 'package:flutter_test/flutter_test.dart';

String _wrap(Object json) =>
    '$kDataStart\r\n${base64.encode(utf8.encode(jsonEncode(json)))}\r\n$kDataEnd';

void main() {
  test('parses Windows events and denied logs with escape codes and wrapping',
      () {
    final encoded = _wrap({
      'events': [
        {
          'time': '2026-12-15 18:15:02',
          'log': 'System',
          'source': 'cdrom',
          'message': 'Bad block on device.',
        },
        {
          'time': '2026-12-15 18:10:00',
          'log': 'Application',
          'source': 'AppHang',
          'message': 'App stopped responding.',
        },
      ],
      'denied': ['Security'],
    });
    final wrapped = encoded.replaceAllMapped(
        RegExp('.{31}'), (m) => '${m[0]}\x1b[K\r\n\x1b[3;1H');
    final raw =
        'PS C:\\> ${kEventLogCommands['Windows']}\r\n$wrapped\r\nPS C:\\> ';

    final data = EventLogData.parse(raw)!;
    expect(data.events, hasLength(2));
    expect(data.events[0].source, 'cdrom');
    expect(data.events[0].log, 'System');
    expect(data.events[0].time, '2026-12-15 18:15:02');
    expect(data.events[1].message, 'App stopped responding.');
    expect(data.deniedLogs, ['Security']);
  });

  test('parses macOS ndjson shape and handles incomplete or damaged data', () {
    for (final cmd in kEventLogCommands.values) {
      expect(EventLogData.parse(cmd), isNull);
    }
    expect(EventLogData.parse('$kDataStart e30='), isNull);
    expect(() => EventLogData.parse('$kDataStart!!$kDataEnd'),
        throwsFormatException);

    final mac = EventLogData.parse(_wrap({
      'events': [
        {
          'timestamp': '2026-12-15 18:00:00.123456-0800',
          'subsystem': 'com.apple.Finder',
          'eventMessage': 'Failed to load icon',
        },
      ],
    }))!;
    expect(mac.events.single.source, 'com.apple.Finder');
    expect(mac.events.single.time, '2026-12-15 18:00:00');
    expect(mac.events.single.message, 'Failed to load icon');
  });

  test('reads denied logs as a list with gaps or as a single text', () {
    List<String> denied(Object? v) =>
        EventLogData.parse(_wrap({'events': [], 'denied': v}))!.deniedLogs;
    expect(denied(['System', null]), ['System']);
    expect(denied('System'), ['System']);
    expect(denied(null), isEmpty);
  });

  testWidgets('shows events, permission warning when denied, and filters',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    const data = EventLogData(
      events: [
        EventLogEntry(
          time: '2026-12-15 18:15:02',
          log: 'System',
          source: 'cdrom',
          message: 'Bad block on device.',
        ),
        EventLogEntry(
          time: '2026-12-15 18:10:00',
          log: 'Application',
          source: 'AppHang',
          message: 'App stopped responding.',
        ),
      ],
      deniedLogs: ['System'],
    );

    await tester.pumpWidget(const MaterialApp(
      home: Material(child: EventsTab(data: data)),
    ));

    expect(find.textContaining('Could not read System log(s)'), findsOneWidget);
    expect(find.text('cdrom'), findsOneWidget);
    expect(find.text('AppHang'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'block');
    await tester.pump();
    expect(find.text('1 of 2 matching'), findsOneWidget);
    expect(find.text('cdrom'), findsOneWidget);
    expect(find.text('AppHang'), findsNothing);
  });
}
