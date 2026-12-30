import 'dart:convert';
import 'dart:io';

import 'package:flutter_hbb/agent/system_info.dart';
import 'package:flutter_test/flutter_test.dart';

String wrap(Object json) =>
    '$kDataStart\r\n${base64.encode(utf8.encode(jsonEncode(json)))}\r\n$kDataEnd';

void main() {
  final sample = File('test/agent/system_info_windows.txt').readAsStringSync();

  void checkSample(SystemInfo? info) {
    expect(info!.os, 'Microsoft Windows 11 Pro 10.0.26300');
    expect(info.cores, 10);
    expect(info.cpuLoad, 40);
    expect(info.ramTotal, 16794329088);
    expect(info.serial, 'SAMPLE123');
    expect(info.disks.map((d) => d.name), ['C:', 'D:']);
    expect(info.disks.first.label, isNull);
    expect(info.apps, hasLength(3));
    expect(info.apps.first.name, 'Café Müller 2.0');
    expect(info.apps.last.version, isNull);
  }

  test('reads the Windows sample', () => checkSample(SystemInfo.parse(sample)));

  test('copes with the echo, escape codes and line wrapping', () {
    final wrapped = sample.replaceAll(RegExp(r'\s'), '').replaceAllMapped(
        RegExp('.{37}'), (m) => '${m[0]}\x1b[K\r\n\x1b[12;1H');
    checkSample(SystemInfo.parse('\x1b]0;C:\\pwsh.exe\x07PS C:\\> '
        '\x1b[93m${kSystemInfoCommands['Windows']}\x1b[0m\r\n'
        '\x1b[?25l$wrapped\x1b[?25h\r\nPS C:\\> '));
  });

  test('is null until the end marker, and throws on damaged data', () {
    for (final command in kSystemInfoCommands.values) {
      expect(SystemInfo.parse(command), isNull);
    }
    expect(SystemInfo.parse(sample.split(kDataEnd).first), isNull);
    expect(() => SystemInfo.parse('$kDataStart!!$kDataEnd'),
        throwsFormatException);
    expect(() => SystemInfo.parse(wrap([1])), throwsFormatException);
  });

  test('copes with missing and wrongly typed fields', () {
    final info = SystemInfo.parse(wrap({
      'os': ' ',
      'cpu': null,
      'ram': {'total': 'x'},
      'disks': {},
      'apps': [null]
    }))!;
    expect(info.os, isNull);
    expect(info.cpuName, isNull);
    expect(info.ramTotal, isNull);
    expect(info.disks, isEmpty);
    expect(info.apps, isEmpty);
  });

  // Made up from known field names, not real Mac output.
  test('reads the macOS shape', () {
    final info = SystemInfo.parse(wrap({
      'os': 'macOS 15.1',
      'cpu': 'CPU usage: 3.50% user, 6.50% sys, 90.00% idle',
      'mem': 'System-wide memory free percentage: 25%',
      'sp': {
        'SPHardwareDataType': [
          {
            'machine_name': 'MacBook Pro',
            'chip_type': 'Apple M1',
            'number_processors': 'proc 8:4:4',
            'physical_memory': '16 GB'
          }
        ],
        'SPStorageDataType': [
          {'_name': 'Macintosh HD', 'mount_point': '/', 'size_in_bytes': 500},
          {'_name': 'Data', 'mount_point': '/System/Volumes/Data'}
        ],
        'SPApplicationsDataType': [
          {'_name': 'Safari', 'version': '18.1'}
        ]
      }
    }))!;
    expect(info.cores, 8);
    expect(info.cpuLoad, 10);
    expect(info.ramTotal, 16 * 1024 * 1024 * 1024);
    expect(info.ramFree, 4 * 1024 * 1024 * 1024);
    expect(info.disks.single.label, 'Macintosh HD');
    expect(info.apps.single.name, 'Safari');
  });
}
