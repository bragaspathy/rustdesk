import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/agent/system_info.dart';
import 'package:flutter_hbb/agent/tool_commands.dart';
import 'package:flutter_hbb/agent/tools_view.dart';
import 'package:flutter_test/flutter_test.dart';

String _output(Map<String, String> json) =>
    '$kDataStart\r\n${base64.encode(utf8.encode(jsonEncode(json)))}\r\n$kDataEnd';

void main() {
  test('tool text is read from both platforms', () {
    expect(parseToolOutput('still running'), isNull);
    expect(parseToolOutput(_output({'text': 'a\r\nb'})), contains('b'));
    expect(
        parseToolOutput(_output({'b64': base64.encode(utf8.encode('é "x"'))})),
        'é "x"');
    expect(parseToolOutput(_output({'text': ''})), contains('no text'));
  });

  test('session-ending tools ask first and Mac lines fit the terminal', () {
    for (final tools in kToolCommands.values) {
      expect(tools.keys, containsAll(kToolWarnings.keys));
    }
    for (final cmd in kToolCommands['Mac OS']!.values) {
      expect(cmd.length, lessThan(1024));
    }
  });

  testWidgets('menu opens details; a dangerous tool waits for its button',
      (tester) async {
    var runs = 0;
    await tester.pumpWidget(MaterialApp(
      home: Material(
        child: SizedBox(
          width: 560,
          child: ToolsView(
            onClose: () {},
            tools: [
              ToolItem('One', Icons.info, (_) => const Text('first details')),
              ToolItem(
                  'Reboot',
                  Icons.power,
                  (_) => ToolOutputView(
                      label: 'Reboot',
                      warning: 'Restarts the PC.',
                      run: () async {
                        runs++;
                        return 'restarting';
                      })),
            ],
          ),
        ),
      ),
    ));
    expect(find.text('first details'), findsOneWidget);

    await tester.tap(find.text('Reboot'));
    await tester.pump();
    expect(find.text('Restarts the PC.'), findsOneWidget);
    expect(runs, 0);

    await tester.tap(find.text('Reboot now'));
    await tester.pumpAndSettle();
    expect(find.text('restarting'), findsOneWidget);
    expect(runs, 1);

    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.text('Restarts the PC.'), findsOneWidget);
    expect(runs, 1);
  });
}
