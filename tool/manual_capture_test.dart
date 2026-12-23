// Run only when updating documentation, with a local Chinese font.
// flutter test --dart-define=XRR_FONT=/path/to/NotoSansSC.ttf tool/manual_capture_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xrr/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUpAll(() async {
    final family = FontLoader('XRR Manual');
    family.addFont(
      Future.value(
        ByteData.sublistView(
          File(const String.fromEnvironment('XRR_FONT')).readAsBytesSync(),
        ),
      ),
    );
    await family.load();
    final icons = FontLoader('MaterialIcons');
    icons.addFont(
      Future.value(
        ByteData.sublistView(
          File(
            "${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/materialicons-regular.otf",
          ).readAsBytesSync(),
        ),
      ),
    );
    await icons.load();
  });
  testWidgets('Illustrate modes with deterministic, local sample answers', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final capture = GlobalKey();
    final config = <String, dynamic>{
      'model': 'gpt-4o-mini',
      'url': 'https://api.openai.com/v1',
      'mode': 'card',
      'modes': ['card', 'reader', 'share', 'island', 'app'],
      'prompt': '请用用户所用的语言回答。先给结论，再解释要点。',
      'demo': true,
      'history': true,
      'share': true,
      'font': 22,
      'preview': false,
    };
    final first = <String, dynamic>{
      'question': '举个例子解释什么是边际成本',
      'answer': '多生产一个单位产品所增加的成本，就是边际成本。\n\n比如，面包店今天做 100 个面包花了 300 元，做 101 个需要 302 元。多做一个面包，新增成本就是 2 元。\n\n房租已经付过，额外的这一个面包主要用到面粉和电力。',
      'time': DateTime(2026, 12, 22, 15, 28).millisecondsSinceEpoch,
      'status': 'done',
      'id': 'ex1',
    };
    Data current = {};
    bool ios = true;
    messenger.setMockMethodCallHandler(bridge, (call) async {
      if (call.method == 'save') config.addAll(fields(call.arguments));
      return {
        'ios': ios,
        'shared': true,
        'activities': true,
        'config': config,
        'current': current,
        'profiles': [
          {
            'id': 'p1',
            'name': '演示模型',
            'url': 'https://api.openai.com/v1',
            'model': 'gpt-4o-mini',
            'prompt': '先给结论。',
            'demo': true,
          },
        ],
        'templates': [
          {'id': 't1', 'name': '三点总结', 'content': '把这段内容整理成三个要点。'},
          {'id': 't2', 'name': '制定计划', 'content': '根据我的目标制定一个可执行的计划。'},
        ],
        'turns': [
          first,
          {
            'question': '把明天的复习分成三个阶段',
            'answer': '上午先梳理提纲，下午做练习，晚上复盘。',
            'status': 'done',
            'time': DateTime(2026, 12, 21, 10, 30).millisecondsSinceEpoch,
          },
        ],
      };
    });
    Future<void> draw() async {
      await tester.pumpWidget(
        RepaintBoundary(
          key: capture,
          child: XrrApp(key: UniqueKey(), fontFamily: 'XRR Manual'),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(String title) async {
      await tester.tap(find.text(title).first);
      await tester.pumpAndSettle();
    }

    Future<void> snap(String name) async {
      await tester.pumpAndSettle();
      final boundary =
          capture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final encoded = (await image.toByteData(
          format: ui.ImageByteFormat.png,
        ))!;
        final out = File('Pictures/$name.png');
        out.parent.createSync(recursive: true);
        out.writeAsBytesSync(encoded.buffer.asUint8List());
        image.dispose();
      });
    }

    await draw();
    await snap('home');
    await tap('设置');
    await snap('modes');
    await tap('画中画阅读');
    await snap('reader-options');
    Future<void> scrollTo(String label) async {
      final scroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text(label).last,
        320,
        scrollable: scroll,
      );
      await Scrollable.ensureVisible(
        tester.element(find.text(label).last),
        alignment: .08,
      );
      await tester.pumpAndSettle();
    }

    await scrollTo('模型服务');
    await tap('离线演示');
    await snap('provider');
    await scrollTo('模型配置档');
    await snap('profiles-templates');
    await scrollTo('隐私与本机存储');
    await tap('保留问答记录');
    await tap('保存设置');
    await snap('privacy');
    config['demo'] = false;
    config['mode'] = 'reader';
    current = {...first, 'status': 'streaming', 'paused': false};
    await draw();
    await snap('answer');
    current = {...current, 'paused': true};
    await draw();
    await snap('paused');
    current = {...first};
    config['mode'] = 'island';
    await draw();
    await snap('island');
    await tap('历史');
    await snap('history');
    await tap('举个例子解释什么是边际成本');
    await snap('detail');
    config['mode'] = 'share';
    current = {};
    await draw();
    await tap('设置');
    await snap('share');
    await draw();
    await tester.tap(find.text('多模式入口'));
    await tester.pumpAndSettle();
    await snap('share-guide');
    config['mode'] = 'overlay';
    ios = false;
    await draw();
    await snap('android');
  });
}
