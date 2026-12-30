import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/agent/processes_tab.dart';
import 'package:flutter_hbb/agent/system_info.dart';
import 'package:flutter_test/flutter_test.dart';

String _wrap(Object json) =>
    '$kDataStart\r\n${base64.encode(utf8.encode(jsonEncode(json)))}\r\n$kDataEnd';

void main() {
  test('parses process list with escape codes, wrapping, and null CPU', () {
    final encoded = _wrap({
      'procs': [
        {'name': 'chrome', 'pid': 1234, 'cpu': 12.5, 'mem': 1610612736},
        {'name': 'MsMpEng', 'pid': 400, 'cpu': null, 'mem': 503316480},
        {'name': ' ', 'pid': 1, 'cpu': 0, 'mem': 1024},
        null,
      ]
    });
    final wrapped = encoded.replaceAllMapped(
        RegExp('.{29}'), (m) => '${m[0]}\x1b[K\r\n\x1b[2;1H');
    final raw =
        'PS C:\\> ${kProcessCommands['Windows']}\r\n$wrapped\r\nPS C:\\> ';

    final procs = ProcessInfo.parseList(raw)!;
    expect(procs, hasLength(2));
    expect(procs[0].name, 'chrome');
    expect(procs[0].pid, 1234);
    expect(procs[0].cpu, 12.5);
    expect(procs[0].mem, 1610612736);
    expect(procs[1].name, 'MsMpEng');
    expect(procs[1].cpu, isNull);
  });

  test('returns null until end marker and throws on damaged data', () {
    for (final cmd in kProcessCommands.values) {
      expect(ProcessInfo.parseList(cmd), isNull);
    }
    expect(ProcessInfo.parseList('$kDataStart e30='), isNull);
    expect(() => ProcessInfo.parseList('$kDataStart!!$kDataEnd'),
        throwsFormatException);
    expect(() => ProcessInfo.parseList(_wrap([1])), throwsFormatException);
  });

  test('reads macOS-shaped output', () {
    final procs = ProcessInfo.parseList(_wrap({
      'procs': [
        {'name': 'Safari', 'pid': 50, 'cpu': 3.2, 'mem': 104857600},
      ]
    }))!;
    expect(procs.single.name, 'Safari');
    expect(procs.single.cpu, 3.2);
    expect(procs.single.mem, 104857600);
  });

  testWidgets('displays processes, sorts by CPU/memory/name, and filters',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    const sample = [
      ProcessInfo('chrome', pid: 10, cpu: 12.4, mem: 1610612736),
      ProcessInfo('MsMpEng', pid: 20, cpu: null, mem: 524288000),
      ProcessInfo('code', pid: 30, cpu: 2.0, mem: 209715200),
    ];

    await tester.pumpWidget(const MaterialApp(
      home: Material(child: ProcessesTab(processes: sample)),
    ));

    expect(find.text('3 processes'), findsOneWidget);
    expect(find.text('chrome'), findsOneWidget);
    expect(find.text('12.4%'), findsOneWidget);
    expect(find.text('1.5 GB'), findsOneWidget);
    expect(find.text('MsMpEng'), findsOneWidget);
    expect(find.text('-'), findsOneWidget);
    expect(find.text('500 MB'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'cod');
    await tester.pump();
    expect(find.text('1 of 3 matching'), findsOneWidget);
    expect(find.text('code'), findsOneWidget);
    expect(find.text('chrome'), findsNothing);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump();
    expect(find.text('3 processes'), findsOneWidget);

    await tester.tap(find.text('Name'));
    await tester.pump();
    expect(find.text('Name ^'), findsOneWidget);
  });
}
