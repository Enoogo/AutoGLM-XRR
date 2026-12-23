import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xrr/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  Data config = {};
  Data turn = {};
  setUp(() {
    config = {
      'model': 'example',
      'url': 'https://api.example.com/v1',
      'mode': 'card',
      'demo': true,
      'history': true,
      'share': true,
      'font': 22,
    };
    calls.clear();
    turn = {};
    messenger.setMockMethodCallHandler(bridge, (call) async {
      calls.add(call);
      if (call.method == 'snapshot') {
        return {
          'ios': true,
          'shared': true,
          'config': config,
          'current': turn,
          'turns': [],
        };
      }
      if (call.method == 'save') {
        config = fields(call.arguments);
        return null;
      }
      if (call.method == 'send') {
        turn = {
          'id': calls.length.toString(),
          'question': call.arguments['question'],
          'answer': '部分回答',
          'status': 'streaming',
        };
      }
      if (call.method == 'pause') {
        turn['paused'] = turn['paused'] != true;
      }
      if (call.method == 'stop') {
        turn['status'] = 'stopped';
        turn['paused'] = false;
      }
      if (call.method == 'reset') {
        turn = {};
      }
      return {'current': turn};
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(bridge, null));

  test('Only HTTPS endpoints without inline credentials or query strings', () {
    expect(validEndpoint('https://example.com/v1'), isTrue);
    for (final url in [
      'http://example.com',
      'https://user:pass@example.org',
      'https://example.org?key=foo',
      'https://example.org/#api',
      'not a URL',
    ]) {
      expect(validEndpoint(url), isFalse);
    }
  });
  test('Picker separates system features by platform', () {
    expect(available(true).map((m) => m.key), [
      'card',
      'reader',
      'share',
      'island',
      'app',
    ]);
    expect(available(false).map((m) => m.key), ['overlay', 'app']);
    expect(selected({'mode': 'reader'}, false).key, 'app');
  });
  test('Multiple interaction modes remain enabled together', () {
    final config = <String, dynamic>{
      'mode': 'reader',
      'modes': ['reader', 'island', 'share', 'app'],
    };
    expect(configuredModes(config, true), ['reader', 'island', 'share', 'app']);
    expect(modeEnabled(config, true, 'reader'), isTrue);
    expect(modeEnabled(config, true, 'island'), isTrue);
    expect(modeEnabled(config, true, 'share'), isTrue);
    expect(selected(config, true).key, 'reader');
    expect(configuredModes({'mode': 'overlay'}, true), ['app']);
  });
  testWidgets('Saves choice and exposes the floating reader control', (
    tester,
  ) async {
    await tester.pumpWidget(const XrrApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('画中画阅读'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(config['mode'], 'reader');
    expect(find.text('开启'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Pause reading, replace current request, stop, and clear', (
    tester,
  ) async {
    await tester.pumpWidget(const XrrApp());
    await tester.pumpAndSettle();
    Future<void> sendText(String q) async {
      await tester.enterText(find.byType(TextField), q);
      await tester.tap(find.byTooltip('发送'));
      await tester.pumpAndSettle();
    }

    await sendText('第一个问题');
    expect(find.text('暂停阅读'), findsOneWidget);
    await tester.tap(find.text('暂停阅读'));
    await tester.pumpAndSettle();
    expect(find.text('继续阅读'), findsOneWidget);
    await sendText('新的问题');
    expect(calls.last.arguments['fresh'], true);
    expect(find.text('第一个问题'), findsNothing);
    await tester.tap(find.text('停止生成'));
    await tester.pumpAndSettle();
    expect(find.text('已停止'), findsOneWidget);
    await tester.tap(find.byTooltip('新对话'));
    await tester.pumpAndSettle();
    expect(find.text('想了解什么？'), findsOneWidget);
  });
  testWidgets('Narrow screens and empty history remain usable', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const XrrApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('历史'));
    await tester.pumpAndSettle();
    expect(find.text('还没有保存的回答'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
