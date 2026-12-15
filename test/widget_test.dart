import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hydrosafe_mini/domain.dart';
import 'package:hydrosafe_mini/controller.dart';
import 'package:hydrosafe_mini/main.dart';
import 'package:hydrosafe_mini/api.dart';

import 'dart:async';

class MockRepo implements TankRepository {
  final result = Completer<Batch>();
  final sent = <String>[];
  @override
  Future<Batch> fetch(String token, int since) => result.future;
  @override
  Future<String> send(String token, String action) async {
    sent.add(action);
    return 'ok';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          platform,
          (call) async => call.method == 'load' ? <String, String>{} : null,
        );
  });
  test('automatic hysteresis and manual timeout', () {
    final sim = Simulator();
    final low = sim.step(Reading.demo(0, 9, false, true), 50);
    expect(low.on, isTrue);
    expect(sim.step(Reading.demo(0, 97, true, true), 50).on, isFalse);
    final manual = sim.step(
      Reading.demo(0, 40, false, false),
      100,
      action: '1',
    );
    expect(manual.on, isTrue);
    expect(sim.step(manual, 3100).on, isFalse);
    expect(
      sim.step(Reading.demo(0, 99, false, false), 5, action: '1').on,
      isFalse,
    );
  });
  test('ignore previous network response after switching source', () async {
    final api = MockRepo();
    final m = Monitor(api);
    await m.setToken('test');
    await m.source(false);
    api.result.complete((now: 0, items: <Reading>[]));
    await Future<void>.delayed(Duration.zero);
    expect(m.live, isFalse);
    expect(m.rows.length, 2881);
    await m.command('0');
    expect(api.sent, isEmpty);
    m.dispose();
  });
  test('device rejects stale commands', () async {
    final api = MockRepo();
    final m = Monitor(api);
    api.result.complete((
      now: 20000,
      items: [Reading.demo(1, 40, false, false)],
    ));
    await m.setToken('test');
    expect(m.stale, isTrue);
    await m.command('1');
    expect(api.sent, isEmpty);
    m.dispose();
  });
  test('events and calibrated CSV', () {
    final rows = [
      Reading.demo(0, 8, false, false),
      const Reading(1000, 50, 12, 144, true, false),
    ];
    expect(history(rows).first.title, 'Level air mencapai 50%');
    expect(csv(rows, 72), contains(',2.00,ON,'));
  });
  for (final width in [320.0, 390.0, 700.0]) {
    testWidgets('navigation and pump at width $width', (tester) async {
      tester.view.physicalSize = Size(width, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const HydroApp());
      await tester.pumpAndSettle();
      expect(find.text('Level air'), findsWidgets);
      await tester.tap(find.text('Manual'));
      await tester.pumpAndSettle();
      expect(find.text('Tes pompa 3 detik'), findsOneWidget);
      await tester.tap(find.text('Tes pompa 3 detik'));
      await tester.pumpAndSettle();
      expect(find.text('Matikan pompa'), findsOneWidget);
      for (final name in labels.skip(1)) {
        await tester.tap(find.text(name).last);
        await tester.pumpAndSettle();
        expect(find.text(name), findsWidgets);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
