import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/agent/performance_tab.dart';
import 'package:flutter_hbb/agent/system_info.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final sample = SystemInfo.parse(
      File('test/agent/system_info_windows.txt').readAsStringSync())!;

  testWidgets('loads, shows the sample, and keeps it when a refresh fails',
      (tester) async {
    // The panel's width, and tall enough for the list to build every section.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 1400);
    addTearDown(tester.view.reset);

    var run = Completer<SystemInfo>();
    await tester.pumpWidget(MaterialApp(
      home: Material(
        child: AgentDataView<SystemInfo>(
          load: () => run.future,
          builder: (info) => PerformanceTab(info: info),
        ),
      ),
    ));
    expect(find.text('Reading data from the PC...'), findsOneWidget);

    run.complete(sample);
    await tester.pumpAndSettle();
    expect(find.text('Reading data from the PC...'), findsNothing);
    expect(find.text('40%'), findsOneWidget); // CPU load
    expect(find.text('15.6 GB'), findsOneWidget); // RAM
    expect(find.text('Disk C:'), findsOneWidget);
    expect(find.text('SAMPLE123'), findsOneWidget);
    expect(find.text(sample.os!), findsOneWidget);

    run = Completer<SystemInfo>();
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pump();
    run.completeError('The terminal closed.');
    await tester.pumpAndSettle();
    expect(find.text('The terminal closed.'), findsOneWidget);
    expect(find.text('SAMPLE123'), findsOneWidget);
  });

  testWidgets('shows a PC that reported nothing', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Material(
            child: PerformanceTab(
                info: SystemInfo.parse('$kDataStart e30= $kDataEnd')!))));
    expect(find.text('Memory'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });
}
