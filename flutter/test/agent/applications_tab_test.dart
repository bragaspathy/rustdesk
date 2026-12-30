import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/agent/applications_tab.dart';
import 'package:flutter_hbb/agent/system_info.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final sample = SystemInfo.parse(
      File('test/agent/system_info_windows.txt').readAsStringSync())!;

  testWidgets('lists applications and filters by name, publisher, and clear',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Material(child: ApplicationsTab(apps: sample.apps)),
    ));

    expect(find.text('3 installed'), findsOneWidget);
    expect(find.text('Café Müller 2.0'), findsOneWidget);
    expect(find.text('Google Chrome'), findsOneWidget);
    expect(find.text('143.0.1'), findsOneWidget);
    expect(find.text('Google LLC'), findsOneWidget);
    expect(find.text('No Version Tool'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'chrome');
    await tester.pump();
    expect(find.text('1 of 3 matching'), findsOneWidget);
    expect(find.text('Google Chrome'), findsOneWidget);
    expect(find.text('Café Müller 2.0'), findsNothing);
    expect(find.text('No Version Tool'), findsNothing);

    await tester.enterText(find.byType(TextField), '  EXAMPLE gmbh ');
    await tester.pump();
    expect(find.text('1 of 3 matching'), findsOneWidget);
    expect(find.text('Café Müller 2.0'), findsOneWidget);
    expect(find.text('Google Chrome'), findsNothing);

    await tester.enterText(find.byType(TextField), 'nonexistent');
    await tester.pump();
    expect(find.text('0 of 3 matching'), findsOneWidget);
    expect(find.text('No matching applications.'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump();
    expect(find.text('3 installed'), findsOneWidget);
    expect(find.text('Google Chrome'), findsOneWidget);
    expect(find.text('Café Müller 2.0'), findsOneWidget);
    expect(find.text('No Version Tool'), findsOneWidget);
  });

  testWidgets('shows empty state when no applications are reported',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Material(child: ApplicationsTab(apps: [])),
    ));
    expect(find.text('0 installed'), findsOneWidget);
    expect(find.text('No applications reported.'), findsOneWidget);
  });
}
