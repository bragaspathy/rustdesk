import 'package:flutter_hbb/agent/connected_sessions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('orders sessions earliest-first and marks only the first as main', () {
    var clock = DateTime(2026, 12, 15, 10, 0, 0);
    final tracker = PeerSessionTracker(now: () => clock);

    // First session opens at 10:00.
    var map = tracker.update(
      {'peer-1': ['1#0']},
      agentName: ' Alice ',
    );
    expect(map['peer-1'], hasLength(1));
    expect(map['peer-1']![0].agentName, 'Alice');
    expect(map['peer-1']![0].startedAt, DateTime(2026, 12, 15, 10, 0, 0));
    expect(map['peer-1']![0].isMain, isTrue);
    expect(map['peer-1']![0].role, 'main');

    // Second session opens at 10:05; first stays main, second is sub.
    clock = DateTime(2026, 12, 15, 10, 5, 0);
    map = tracker.update(
      {'peer-1': ['2#0', '1#0']},
      agentName: 'Alice',
    );
    expect(map['peer-1'], hasLength(2));
    expect(map['peer-1']![0].startedAt, DateTime(2026, 12, 15, 10, 0, 0));
    expect(map['peer-1']![0].isMain, isTrue);
    expect(map['peer-1']![1].startedAt, DateTime(2026, 12, 15, 10, 5, 0));
    expect(map['peer-1']![1].isMain, isFalse);
    expect(map['peer-1']![1].role, 'sub');

    // First session closes at 10:08; remaining session becomes main and keeps 10:05.
    clock = DateTime(2026, 12, 15, 10, 8, 0);
    map = tracker.update(
      {'peer-1': ['2#0']},
      agentName: 'Alice',
    );
    expect(map['peer-1'], hasLength(1));
    expect(map['peer-1']![0].startedAt, DateTime(2026, 12, 15, 10, 5, 0));
    expect(map['peer-1']![0].isMain, isTrue);

    // Third session opens at 10:12; 10:05 stays main, 10:12 is sub.
    clock = DateTime(2026, 12, 15, 10, 12, 0);
    map = tracker.update(
      {'peer-1': ['3#0', '2#0']},
      agentName: 'Alice',
    );
    expect(map['peer-1']![0].startedAt, DateTime(2026, 12, 15, 10, 5, 0));
    expect(map['peer-1']![0].isMain, isTrue);
    expect(map['peer-1']![1].startedAt, DateTime(2026, 12, 15, 10, 12, 0));
    expect(map['peer-1']![1].isMain, isFalse);

    // All sessions close.
    map = tracker.update({}, agentName: 'Alice');
    expect(map, isEmpty);
  });

  test('uses fallback label when agent name is empty and keeps deterministic order',
      () {
    final fixed = DateTime(2026, 12, 15, 11, 0, 0);
    final tracker = PeerSessionTracker(now: () => fixed);

    final map = tracker.update(
      {'peer-a': ['1#0', '1#1']},
      agentName: '   ',
    );
    expect(map['peer-a'], hasLength(2));
    expect(map['peer-a']![0].agentName, 'This client');
    expect(map['peer-a']![0].isMain, isTrue);
    expect(map['peer-a']![1].isMain, isFalse);
  });
}
