import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/agent/services_tab.dart';
import 'package:flutter_hbb/agent/system_info.dart';
import 'package:flutter_test/flutter_test.dart';

String _wrap(Object json) =>
    '$kDataStart\r\n${base64.encode(utf8.encode(jsonEncode(json)))}\r\n$kDataEnd';

void main() {
  test('parses services with escape codes, wrapping, and macOS shape', () {
    final encoded = _wrap({
      'services': [
        {
          'name': 'Print Spooler',
          'id': 'Spooler',
          'running': true,
          'status': 'Running'
        },
        {'name': 'com.apple.Finder', 'running': false},
        {'name': ' ', 'id': ''},
        null,
      ]
    });
    final wrapped = encoded.replaceAllMapped(
        RegExp('.{25}'), (m) => '${m[0]}\x1b[K\r\n\x1b[1;1H');
    final raw =
        'PS C:\\> ${kServiceCommands['Windows']}\r\n$wrapped\r\nPS C:\\> ';

    final list = ServiceInfo.parseList(raw)!;
    expect(list, hasLength(2));
    expect(list[0].name, 'Print Spooler');
    expect(list[0].id, 'Spooler');
    expect(list[0].running, isTrue);
    expect(list[1].name, 'com.apple.Finder');
    expect(list[1].running, isFalse);
  });

  test('returns null until end marker and throws on damaged data', () {
    for (final cmd in kServiceCommands.values) {
      expect(ServiceInfo.parseList(cmd), isNull);
    }
    expect(ServiceInfo.parseList('$kDataStart e30='), isNull);
    expect(() => ServiceInfo.parseList('$kDataStart!!$kDataEnd'),
        throwsFormatException);
    expect(() => ServiceInfo.parseList(_wrap([1])), throwsFormatException);
  });

  testWidgets('displays services and filters by running/stopped and text',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    const sample = [
      ServiceInfo('Print Spooler',
          id: 'Spooler', running: true, status: 'Running'),
      ServiceInfo('Windows Update',
          id: 'wuauserv', running: false, status: 'Stopped'),
    ];

    await tester.pumpWidget(const MaterialApp(
      home: Material(child: ServicesTab(services: sample)),
    ));

    expect(find.text('2 services'), findsOneWidget);
    expect(find.text('Print Spooler'), findsOneWidget);
    expect(find.text('Windows Update'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Running'));
    await tester.pump();
    expect(find.text('1 of 2 matching'), findsOneWidget);
    expect(find.text('Print Spooler'), findsOneWidget);
    expect(find.text('Windows Update'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Stopped'));
    await tester.pump();
    expect(find.text('Windows Update'), findsOneWidget);
    expect(find.text('Print Spooler'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'spooler');
    await tester.pump();
    expect(find.text('Print Spooler'), findsOneWidget);
    expect(find.text('Windows Update'), findsNothing);
  });
}
