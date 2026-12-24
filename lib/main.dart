import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

typedef Data = Map<String, dynamic>;
Data fields(dynamic raw) => Map<String, dynamic>.from(raw ?? const {});

const bridge = MethodChannel('com.enoogo.xrr/assistant');
const teal = Color(0xff006c61);
const ink = Color(0xff132e34);
const muted = Color(0xff53686c);
const soft = Color(0xffe6f5f1);
const paper = Color(0xfff6f8f7);

class PanelMode {
  final String key, title, subtitle, guide;
  final IconData icon;
  const PanelMode(this.key, this.title, this.subtitle, this.guide, this.icon);
}

const modes = [
  PanelMode(
    'card',
    '快捷卡片',
    '在当前页面提问，翻页看答案',
    '打开系统「快捷指令」，新建一条指令。先加「请求输入」，类型选文本，再加「询问 XRR」，把上一步的内容填入问题。将这条指令绑定到操作按钮或「辅助功能 → 触控 → 轻点背面」。回答结束后可在系统卡片上翻页。',
    Icons.bolt_rounded,
  ),
  PanelMode(
    'reader',
    '画中画阅读',
    '跨应用看实时回答 · 实验功能',
    '先在这里点「开启画中画」。切回原来的应用，再通过「询问 XRR」快捷指令发问。系统播放键可暂停和恢复阅读。小窗内不能输入或选中文字。点关闭只会收起小窗。后台刷新取决于系统的媒体会话。',
    Icons.picture_in_picture_alt_rounded,
  ),
  PanelMode(
    'share',
    '分享问答',
    '选择文字或图片，直接输入和追问',
    '在其他应用里分享一段文字、链接或一张图片，点「询问 XRR」。第一次可从「更多」启用。确认要发送的材料后再点发送。可继续追问、暂停和停止。完成后返回原页面。需要共享 App Group 签名。',
    Icons.ios_share_rounded,
  ),
  PanelMode(
    'island',
    '实时活动',
    '查看字数并在灵动岛停止生成',
    '从这里发问后切到其他应用。在支持的设备上长按灵动岛，或查看锁屏实时活动，可暂停阅读和停止当前请求。再次提问请用「询问 XRR」快捷指令。系统可能限制后台更新。',
    Icons.graphic_eq_rounded,
  ),
  PanelMode(
    'overlay',
    '悬浮窗',
    '直接在其他应用上方输入和追问',
    '首次开启时，请允许「显示在其他应用上层」，返回后再点开启。拖动标题栏移动，减号收起为悬浮球。输入新问题直接发送即可打断当前回答。× 关闭悬浮窗。',
    Icons.layers_outlined,
  ),
  PanelMode(
    'app',
    '应用内对话',
    '留在应用中阅读和追问',
    '直接输入问题。发送会沿用最近四轮已完成的上下文，点右上角「新对话」即可清空当前上下文。',
    Icons.forum_outlined,
  ),
];
List<PanelMode> available(bool ios) => modes
    .where((m) => ios ? m.key != 'overlay' : ['app', 'overlay'].contains(m.key))
    .toList();
List<String> configuredModes(Data config, bool ios) {
  final allowed = available(ios).map((m) => m.key).toSet();
  final raw = config['modes'];
  final values = raw is List
      ? raw.map((value) => value.toString()).where(allowed.contains).toList()
      : <String>[];
  final fallback = config['mode']?.toString();
  final result = <String>{
    ...values,
    if (values.isEmpty && fallback != null && allowed.contains(fallback))
      fallback,
  }.toList();
  if (result.isEmpty) {
    result.add(allowed.contains('app') ? 'app' : available(ios).first.key);
  }
  return result;
}

bool modeEnabled(Data config, bool ios, String key) =>
    configuredModes(config, ios).contains(key);

PanelMode selected(Data config, bool ios) {
  final active = configuredModes(config, ios);
  return available(ios).firstWhere(
    (m) => m.key == config['mode'] && active.contains(m.key),
    orElse: () => available(ios).firstWhere((m) => active.contains(m.key)),
  );
}

bool validEndpoint(String input) {
  final url = Uri.tryParse(input.trim());
  return url != null &&
      url.scheme == 'https' &&
      url.host.isNotEmpty &&
      url.userInfo.isEmpty &&
      !url.hasQuery &&
      !url.hasFragment;
}

String phase(Data turn) => turn['paused'] == true
    ? '阅读暂停'
    : const {
            'streaming': '生成中',
            'done': '已完成',
            'stopped': '已停止',
            'failed': '请求失败',
          }[turn['status']] ??
          '准备就绪';

void main() => runApp(const XrrApp());

class XrrApp extends StatelessWidget {
  final String? fontFamily;
  const XrrApp({super.key, this.fontFamily});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'AutoGLM XRR',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      fontFamily: fontFamily,
      colorScheme: ColorScheme.fromSeed(seedColor: teal)
          .copyWith(primary: teal, onSurface: ink, surface: Colors.white),
      scaffoldBackgroundColor: paper,
      appBarTheme: const AppBarTheme(
        backgroundColor: paper,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xffdce5e2)),
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: soft,
        height: 69,
      ),
    ),
    home: const Workspace(),
  );
}

class Workspace extends StatefulWidget {
  const Workspace({super.key});
  @override
  State<Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<Workspace> with WidgetsBindingObserver {
  final prompt = TextEditingController();
  final feed = ScrollController();
  bool initialized = false,
      ios = true,
      floating = false,
      shared = true,
      activities = true,
      sending = false,
      voiceListening = false;
  int page = 0;
  String failure = '', notice = '';
  Data config = {}, turn = {};
  List<Data> records = [];
  List<Data> profiles = [], templates = [];
  PanelMode get mode => selected(config, ios);
  bool get busy => turn['status'] == 'streaming';
  bool get paused => turn['paused'] == true;
  bool get demo => config['demo'] != false;

  Future<void> exportHistory() async {
    if (records.isEmpty) {
      toast('还没有可导出的问答记录');
      return;
    }
    final format = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.article_outlined),
              title: const Text('导出 Markdown'),
              subtitle: const Text('适合阅读、归档和发送给其他应用'),
              onTap: () => Navigator.pop(ctx, 'markdown'),
            ),
            ListTile(
              leading: const Icon(Icons.data_object_outlined),
              title: const Text('导出 JSON'),
              subtitle: const Text('保留时间、状态、问题和完整回答'),
              onTap: () => Navigator.pop(ctx, 'json'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || format == null) return;
    final text = format == 'json'
        ? const JsonEncoder.withIndent('  ').convert(records)
        : records
              .map((row) {
                final time = DateTime.fromMillisecondsSinceEpoch(
                  row['time'] as int,
                );
                return '## ${time.toLocal().toString().substring(0, 16)} · ${phase(row)}\n\n'
                    '**问题**\n\n${row['question']}\n\n'
                    '**回答**\n\n${row['answer']}';
              })
              .join('\n\n---\n\n');
    await bridge.invokeMethod('shareText', {
      'text': '# AutoGLM XRR 问答记录\n\n$text',
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    bridge.setMethodCallHandler((call) async {
      if (call.method == 'update' && mounted) {
        update(fields(call.arguments));
      }
      if (call.method == 'voiceResult' && mounted) {
        setState(() => voiceListening = false);
        final text = call.arguments?.toString() ?? '';
        prompt.text = text;
        prompt.selection = TextSelection.collapsed(offset: prompt.text.length);
        if (config['voiceAutoSend'] == true && text.trim().isNotEmpty) send();
      }
      if (call.method == 'voiceError' && mounted) {
        setState(() => voiceListening = false);
        toast(call.arguments?.toString() ?? '语音识别失败');
      }
    });
    refresh();
  }

  @override
  void dispose() {
    bridge.setMethodCallHandler(null);
    WidgetsBinding.instance.removeObserver(this);
    prompt.dispose();
    feed.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refresh();
    }
  }

  void update(Data data) {
    if (!mounted) return;
    final next = fields(data['current']);
    final shouldScroll =
        !feed.hasClients ||
        feed.position.extentAfter < 84 ||
        turn['id'] != next['id'];
    setState(() {
      turn = next;
      floating = data['floating'] == true;
      notice = data['notice'] ?? '';
      if (data.containsKey('config')) {
        config = fields(data['config']);
        ios = data['ios'] == true;
        shared = data['shared'] == true;
        activities = data['activities'] != false;
        records = ((data['turns'] ?? []) as List).map(fields).toList();
        profiles = ((data['profiles'] ?? []) as List).map(fields).toList();
        templates = ((data['templates'] ?? []) as List).map(fields).toList();
        initialized = true;
        failure = '';
      }
    });
    if (shouldScroll && !paused && page == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && feed.hasClients) {
          feed.jumpTo(feed.position.maxScrollExtent);
        }
      });
    }
  }

  Future<void> refresh() async {
    try {
      update(fields(await bridge.invokeMethod('snapshot')));
    } catch (e) {
      if (mounted) {
        setState(() {
          failure = '无法连接本机服务，请重新加载。';
        });
      }
    }
  }

  void toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<bool> action(String verb, [Data? args]) async {
    try {
      final out = await bridge.invokeMethod(verb, args);
      if (out is Map) {
        update(fields(out));
      } else {
        await refresh();
      }
      return true;
    } on PlatformException catch (e) {
      toast(e.message ?? '操作失败');
    } catch (e) {
      toast('操作暂时不可用。');
    }
    return false;
  }

  Future<void> send() async {
    final text = prompt.text.trim();
    if (text.isEmpty || sending) return;
    if (text.length > 16000) {
      toast('请将问题缩短到 16000 字以内。');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => sending = true);
    if (await action('send', {'question': text, 'fresh': busy})) {
      if (prompt.text.trim() == text) {
        prompt.clear();
      }
    }
    if (mounted) {
      setState(() => sending = false);
    }
  }

  Future<void> edit() async {
    final changes = await Navigator.push<Data>(
      context,
      MaterialPageRoute(
        builder: (_) => Preferences(
          data: config,
          ios: ios,
          shared: shared,
          activities: activities,
          profiles: profiles,
          templates: templates,
        ),
      ),
    );
    if (changes == null && mounted) {
      await refresh();
    } else if (changes != null && mounted && await action('save', changes)) {
      toast('设置已保存');
    }
  }

  void pick(int index) {
    if (index == 2) {
      edit();
      return;
    }
    setState(() => page = index);
    refresh();
  }

  Future<void> clearAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空本机记录？'),
        content: const Text('当前生成会停止，已保存的问答也会删除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await action('clear');
    }
  }

  Future<void> chooseTemplate() async {
    if (templates.isEmpty) {
      toast('还没有任务模板，请在设置中添加。');
      return;
    }
    final picked = await showModalBottomSheet<Data>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 20),
          children: [
            const ListTile(
              title: Text(
                '选择任务模板',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text('选中后仍可编辑，再点发送。'),
            ),
            for (final template in templates)
              ListTile(
                leading: const Icon(Icons.bookmark_outline, color: teal),
                title: Text(template['name']?.toString() ?? '未命名模板'),
                subtitle: Text(
                  template['content']?.toString() ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => Navigator.pop(ctx, template),
              ),
          ],
        ),
      ),
    );
    if (picked != null) {
      prompt.text = picked['content']?.toString() ?? '';
      prompt.selection = TextSelection.collapsed(offset: prompt.text.length);
    }
  }

  Future<void> voice() async {
    if (voiceListening) {
      await bridge.invokeMethod('voiceStop');
      if (mounted) setState(() => voiceListening = false);
      return;
    }
    final ok = await bridge.invokeMethod('voice');
    if (ok == true && mounted) setState(() => voiceListening = true);
  }

  void help() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              mode.title,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            Text(mode.guide, style: const TextStyle(height: 1.7)),
            if (ios && ['island', 'reader'].contains(mode.key)) ...[
              const SizedBox(height: 18),
              Text(modes.first.guide, style: const TextStyle(height: 1.6)),
            ],
            const SizedBox(height: 16),
            const Text(
              '暂停阅读会冻结文字，模型还在回答。停止生成会取消本次请求，服务端可能继续计算。',
              style: TextStyle(color: muted, height: 1.6),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                edit();
              },
              child: const Text('切换模式'),
            ),
          ],
        ),
      ),
    );
  }

  Widget panel() {
    final active = available(ios)
        .where((item) => modeEnabled(config, ios, item.key))
        .toList();
    final floatingMode = modeEnabled(config, ios, ios ? 'reader' : 'overlay');
    final panelTitle = active.length > 1 ? '多模式入口' : mode.title;
    final panelSubtitle = active.length > 1
        ? active.map((item) => item.title).join(' · ')
        : mode.subtitle;
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 4, 18, 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: ink,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(
            active.length > 1 ? Icons.hub_rounded : mode.icon,
            color: const Color(0xff8aead3),
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              onTap: help,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    panelTitle,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    floating ? '已开启 · 点此看用法' : panelSubtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xffbed6d4),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (floatingMode)
            TextButton(
              onPressed: () => action('floating'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xff9dfcdc),
              ),
              child: Text(floating ? '关闭' : '开启'),
            )
          else
            IconButton(
              onPressed: help,
              tooltip: '使用方法',
              icon: const Icon(Icons.info_outline, color: Colors.white70),
            ),
        ],
      ),
    );
  }

  Widget empty() {
    const examples = ['把一段复杂文字总结成三点', '帮我给今天的学习安排一个计划', '举个例子解释什么是边际成本'];
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      children: [
        const Align(alignment: Alignment.centerLeft, child: Brand(size: 48)),
        const SizedBox(height: 20),
        const Text(
          '想了解什么？',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          demo
              ? '当前为离线演示。可先体验流式阅读，也可以到设置连接模型。'
              : '当前使用 ${config["model"]}。仅发送你主动提交的内容。',
          style: const TextStyle(color: muted, fontSize: 14, height: 1.55),
        ),
        const SizedBox(height: 22),
        for (final example in examples)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              child: InkWell(
                borderRadius: BorderRadius.circular(15),
                onTap: () {
                  prompt.text = example;
                  prompt.selection = TextSelection.collapsed(
                    offset: example.length,
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          example,
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                      const Icon(
                        Icons.north_west_rounded,
                        size: 17,
                        color: muted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget answer() {
    final response = turn['answer'] as String? ?? '';
    return ListView(
      controller: feed,
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.79,
            ),
            decoration: BoxDecoration(
              color: soft,
              borderRadius: BorderRadius.circular(19),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: SelectableText(
              turn['question'] ?? '',
              style: const TextStyle(height: 1.5, fontSize: 16),
            ),
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            const Brand(size: 29),
            const SizedBox(width: 9),
            Text(
              phase(turn),
              style: const TextStyle(color: teal, fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            if (response.isNotEmpty)
              IconButton(
                tooltip: '复制回答',
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: response));
                  toast('已复制回答');
                },
                icon: const Icon(Icons.copy_rounded, size: 19),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (response.isNotEmpty)
          SelectableText(
            response,
            style: TextStyle(
              fontSize: (config['appFont'] as num? ?? 17).toDouble(),
              height: 1.7,
            ),
          )
        else if (busy)
          const LinearProgressIndicator(),
        if ((turn['error'] ?? '').isNotEmpty)
          Text(turn['error'], style: const TextStyle(color: Colors.red)),
        if (!busy)
          Row(
            children: [
              if (['failed', 'stopped'].contains(turn['status']))
                TextButton.icon(
                  onPressed: () {
                    prompt.text = turn['question'] ?? '';
                    send();
                  },
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('重试'),
                ),
              TextButton.icon(
                onPressed: () {
                  prompt.text = turn['question'] ?? '';
                },
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text('编辑后重问'),
              ),
            ],
          ),
      ],
    );
  }

  Widget compose() => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xffd5e1df)),
    ),
    padding: const EdgeInsets.fromLTRB(15, 6, 7, 6),
    margin: const EdgeInsets.fromLTRB(16, 6, 16, 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: TextField(
            controller: prompt,
            minLines: 1,
            maxLines: 5,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            decoration:
                InputDecoration.collapsed(
                  hintText: busy ? '新问题会打断当前生成' : '输入问题或追问',
                ).copyWith(
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  filled: false,
                ),
          ),
        ),
        IconButton(
          tooltip: '任务模板',
          onPressed: chooseTemplate,
          icon: const Icon(Icons.bookmarks_outlined, color: muted),
        ),
        IconButton(
          tooltip: voiceListening ? '停止录音' : '语音输入',
          onPressed: voice,
          icon: Icon(
            voiceListening
                ? Icons.stop_circle_outlined
                : Icons.mic_none_rounded,
            color: voiceListening ? Colors.deepOrange : muted,
          ),
        ),
        IconButton.filled(
          onPressed: sending ? null : send,
          tooltip: '发送',
          icon: const Icon(Icons.arrow_upward_rounded),
        ),
      ],
    ),
  );
  Widget history() {
    if (records.isEmpty) {
      return Center(
        child: Text(
          config['history'] == false ? '已关闭本机历史记录' : '还没有保存的回答',
          style: const TextStyle(color: muted),
        ),
      );
    }
    return ListView.separated(
      itemCount: records.length,
      padding: const EdgeInsets.all(18),
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final row = records[i];
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          child: ListTile(
            contentPadding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
            title: Text(
              row['question'],
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              '${DateTime.fromMillisecondsSinceEpoch(row["time"]).toString().substring(0, 16)}   ·   ${phase(row)}\n${row["answer"]}',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (ctx) => Scaffold(
                  appBar: AppBar(
                    title: const Text('问答记录'),
                    actions: [
                      IconButton(
                        tooltip: '复制',
                        onPressed: () => Clipboard.setData(
                          ClipboardData(text: row['answer']),
                        ),
                        icon: const Icon(Icons.copy_outlined),
                      ),
                      IconButton(
                        tooltip: '分享',
                        onPressed: () => bridge.invokeMethod('shareText', {
                          'text': '${row['question']}\n\n${row['answer']}',
                        }),
                        icon: const Icon(Icons.share_outlined),
                      ),
                    ],
                  ),
                  body: SafeArea(
                    child: ListView(
                      padding: const EdgeInsets.all(22),
                      children: [
                        SelectableText(
                          row['question'],
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                          ),
                        ),
                        const SizedBox(height: 20),
                        SelectableText(
                          row['answer'],
                          style: TextStyle(
                            fontSize: (config['appFont'] as num? ?? 17)
                                .toDouble(),
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: 24),
                        FilledButton.tonal(
                          onPressed: () {
                            prompt.text = row['question'];
                            Navigator.pop(ctx);
                            pick(0);
                          },
                          child: const Text('填回输入框'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!initialized) {
      return Scaffold(
        body: Center(
          child: failure.isEmpty
              ? const CircularProgressIndicator()
              : TextButton(onPressed: refresh, child: Text('$failure 重试')),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Flexible(
              child: Text(
                page == 0 ? 'AutoGLM XRR' : '历史记录',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.5,
                ),
              ),
            ),
            if (demo && page == 0 && MediaQuery.sizeOf(context).width >= 350)
              const Padding(
                padding: EdgeInsets.only(left: 9),
                child: Text('演示', style: TextStyle(fontSize: 12, color: teal)),
              ),
          ],
        ),
        actions: [
          if (page == 0)
            IconButton(
              tooltip: '新对话',
              onPressed: () {
                prompt.clear();
                action('reset');
              },
              icon: const Icon(Icons.add_comment_outlined),
            )
          else if (records.isNotEmpty) ...[
            IconButton(
              tooltip: '导出历史',
              onPressed: exportHistory,
              icon: const Icon(Icons.ios_share_outlined),
            ),
            IconButton(
              tooltip: '清空历史',
              onPressed: clearAll,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 810),
            child: page == 1
                ? history()
                : Column(
                    children: [
                      if (MediaQuery.sizeOf(context).height -
                              MediaQuery.viewInsetsOf(context).bottom >
                          470)
                        panel(),
                      if (notice.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            notice,
                            style: const TextStyle(color: Colors.deepOrange),
                          ),
                        ),
                      Expanded(child: turn['id'] == null ? empty() : answer()),
                      if (busy || paused)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            TextButton.icon(
                              onPressed: () => action('pause'),
                              icon: Icon(
                                paused
                                    ? Icons.play_arrow_rounded
                                    : Icons.pause_rounded,
                              ),
                              label: Text(paused ? '继续阅读' : '暂停阅读'),
                            ),
                            if (busy)
                              TextButton.icon(
                                onPressed: () => action('stop'),
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xffb74235),
                                ),
                                icon: const Icon(Icons.stop_rounded),
                                label: const Text('停止生成'),
                              ),
                          ],
                        ),
                      compose(),
                    ],
                  ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: page,
        onDestinationSelected: pick,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            label: '问答',
          ),
          NavigationDestination(icon: Icon(Icons.history_rounded), label: '历史'),
          NavigationDestination(icon: Icon(Icons.tune_rounded), label: '设置'),
        ],
      ),
    );
  }
}

class Brand extends StatelessWidget {
  final double size;
  const Brand({super.key, required this.size});
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: teal,
      borderRadius: BorderRadius.circular(size * .30),
    ),
    child: Icon(Icons.graphic_eq_rounded, size: size * .7, color: Colors.white),
  );
}

class Preferences extends StatefulWidget {
  final Data data;
  final bool ios, shared, activities;
  final List<Data> profiles, templates;
  const Preferences({
    super.key,
    required this.data,
    required this.ios,
    required this.shared,
    required this.activities,
    required this.profiles,
    required this.templates,
  });
  @override
  State<Preferences> createState() => _PreferencesState();
}

class _PreferencesState extends State<Preferences> {
  late final Data config = {...widget.data};
  late final url = TextEditingController(text: config['url']);
  late final model = TextEditingController(text: config['model']);
  late final instruction = TextEditingController(text: config['prompt']);
  late final maxTokens = TextEditingController(
    text: config['maxTokens']?.toString() ?? '',
  );
  late final temperature = TextEditingController(
    text: config['temperature']?.toString() ?? '',
  );
  late final topP = TextEditingController(
    text: config['topP']?.toString() ?? '',
  );
  late final historyLimit = TextEditingController(
    text: (config['historyLimit'] ?? 40).toString(),
  );
  late final contextTurns = TextEditingController(
    text: (config['contextTurns'] ?? 4).toString(),
  );
  late final timeoutSeconds = TextEditingController(
    text: (config['timeoutSeconds'] ?? 90).toString(),
  );
  late final appFont = TextEditingController(
    text: (config['appFont'] ?? 17).toString(),
  );
  late final wakeWords = TextEditingController(
    text: config['wakeWords'] ?? '你好小智',
  );
  final keyField = TextEditingController();
  final form = GlobalKey<FormState>();
  late List<Data> profiles = widget.profiles.map(fields).toList();
  late List<Data> templates = widget.templates.map(fields).toList();
  bool clearKey = false;
  bool hidden = true;
  bool testing = false;
  PanelMode get mode => selected(config, widget.ios);
  List<String> get activeModes => configuredModes(config, widget.ios);

  bool isModeEnabled(String key) => activeModes.contains(key);

  void toggleMode(PanelMode selectedMode, bool enabled) {
    final next = [...activeModes];
    if (enabled) {
      if (!next.contains(selectedMode.key)) next.add(selectedMode.key);
      config['mode'] = selectedMode.key;
    } else {
      next.remove(selectedMode.key);
      if (next.isEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('至少保留一种交互模式。')));
        return;
      }
      if (config['mode'] == selectedMode.key) config['mode'] = next.first;
    }
    config['modes'] = next;
    if (selectedMode.key == 'share') config['share'] = enabled;
    setState(() {});
  }

  @override
  void dispose() {
    url.dispose();
    model.dispose();
    instruction.dispose();
    maxTokens.dispose();
    temperature.dispose();
    topP.dispose();
    historyLimit.dispose();
    contextTurns.dispose();
    timeoutSeconds.dispose();
    appFont.dispose();
    wakeWords.dispose();
    keyField.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    final parsedMaxTokens = int.tryParse(maxTokens.text.trim());
    final parsedTemperature = double.tryParse(temperature.text.trim());
    final parsedTopP = double.tryParse(topP.text.trim());
    final parsedHistoryLimit = int.tryParse(historyLimit.text.trim());
    final parsedContextTurns = int.tryParse(contextTurns.text.trim());
    final parsedTimeout = int.tryParse(timeoutSeconds.text.trim());
    final parsedAppFont = int.tryParse(appFont.text.trim());
    if (maxTokens.text.trim().isNotEmpty &&
        (parsedMaxTokens == null ||
            parsedMaxTokens < 1 ||
            parsedMaxTokens > 1_000_000)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('最大输出 Token 数应为 1 到 1000000')),
      );
      return;
    }
    if (temperature.text.trim().isNotEmpty &&
        (parsedTemperature == null ||
            parsedTemperature < 0 ||
            parsedTemperature > 2)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('温度应为 0 到 2')));
      return;
    }
    if (topP.text.trim().isNotEmpty &&
        (parsedTopP == null || parsedTopP <= 0 || parsedTopP > 1)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Top-P 应大于 0 且不超过 1')));
      return;
    }
    if (parsedHistoryLimit == null ||
        parsedHistoryLimit < 1 ||
        parsedHistoryLimit > 200) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('历史记录数量应为 1 到 200')));
      return;
    }
    if (parsedContextTurns == null ||
        parsedContextTurns < 0 ||
        parsedContextTurns > 8) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('追问上下文轮数应为 0 到 8')));
      return;
    }
    if (parsedTimeout == null || parsedTimeout < 10 || parsedTimeout > 600) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('网络超时应为 10 到 600 秒')));
      return;
    }
    if (parsedAppFont == null || parsedAppFont < 12 || parsedAppFont > 30) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('应用内字号应为 12 到 30')));
      return;
    }
    final erases = widget.data['history'] == true && config['history'] == false;
    final removes =
        widget.data['hasKey'] == true &&
        keyField.text.trim().isEmpty &&
        (clearKey || url.text.trim() != widget.data['url']);
    if (erases || removes) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('保存这些更改？'),
          content: Text(
            [
              if (erases) '已保存的问答记录将从本机删除。',
              if (removes) '之前的 API 密钥将被移除。',
            ].join('\n'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('保存'),
            ),
          ],
        ),
      );
      if (!mounted || ok != true) return;
    }
    Navigator.pop(context, {
      ...config,
      'url': url.text.trim(),
      'model': model.text.trim(),
      'prompt': instruction.text.trim(),
      'maxTokens': parsedMaxTokens,
      'temperature': parsedTemperature,
      'topP': parsedTopP,
      'historyLimit': parsedHistoryLimit,
      'contextTurns': parsedContextTurns,
      'timeoutSeconds': parsedTimeout,
      'appFont': parsedAppFont,
      'wakeWords': wakeWords.text.trim(),
      'key': keyField.text.trim(),
      'clearKey': clearKey,
    });
  }

  Widget section(String name) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 22, 0, 10),
    child: Text(
      name,
      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
    ),
  );

  Future<String?> askName(String title, {String initial = ''}) async {
    final controller = TextEditingController(text: initial);
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: '名称'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    controller.dispose();
    return value?.isEmpty == true ? null : value;
  }

  Future<void> saveProfile() async {
    final name = await askName('保存模型配置档');
    if (name == null) return;
    final result = await bridge.invokeMethod('saveProfile', {
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'name': name,
      'url': url.text.trim(),
      'model': model.text.trim(),
      'prompt': instruction.text.trim(),
      'demo': config['demo'] == true,
    });
    if (result is Map) {
      profiles = ((result['profiles'] ?? []) as List).map(fields).toList();
      setState(() {});
    }
  }

  Future<void> duplicateProfile(Data profile) async {
    final result = await bridge.invokeMethod('saveProfile', {
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'name': '${profile['name'] ?? '未命名配置档'}（副本）',
      'url': profile['url']?.toString() ?? '',
      'model': profile['model']?.toString() ?? '',
      'prompt': profile['prompt']?.toString() ?? '',
      'demo': profile['demo'] == true,
    });
    if (result is Map) {
      profiles = ((result['profiles'] ?? []) as List).map(fields).toList();
      setState(() {});
    }
  }

  Future<void> addTemplate() async {
    final name = await askName('添加任务模板');
    if (!mounted || name == null) return;
    final contentController = TextEditingController();
    final content = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(name),
        content: TextField(
          controller: contentController,
          autofocus: true,
          minLines: 3,
          maxLines: 7,
          decoration: const InputDecoration(
            labelText: '任务内容',
            hintText: '例如：把这段内容总结成三个要点。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, contentController.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    contentController.dispose();
    if (content == null || content.isEmpty) return;
    final result = await bridge.invokeMethod('saveTemplate', {
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'name': name,
      'content': content,
    });
    if (result is Map) {
      templates = ((result['templates'] ?? []) as List).map(fields).toList();
      setState(() {});
    }
  }

  Future<void> editTemplate(Data template) async {
    final name = await askName(
      '编辑任务模板',
      initial: template['name']?.toString() ?? '',
    );
    if (!mounted || name == null) return;
    final contentController = TextEditingController(
      text: template['content']?.toString() ?? '',
    );
    final content = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(name),
        content: TextField(
          controller: contentController,
          autofocus: true,
          minLines: 3,
          maxLines: 7,
          decoration: const InputDecoration(labelText: '任务内容'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, contentController.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    contentController.dispose();
    if (content == null || content.isEmpty) return;
    final result = await bridge.invokeMethod('saveTemplate', {
      'id': template['id']?.toString(),
      'name': name,
      'content': content,
    });
    if (result is Map) {
      templates = ((result['templates'] ?? []) as List).map(fields).toList();
      setState(() {});
    }
  }

  Future<void> deleteStored(String kind, String id) async {
    final result = await bridge.invokeMethod(
      kind == 'profile' ? 'deleteProfile' : 'deleteTemplate',
      {'id': id},
    );
    if (result is Map) {
      if (kind == 'profile') {
        profiles = ((result['profiles'] ?? []) as List).map(fields).toList();
      } else {
        templates = ((result['templates'] ?? []) as List).map(fields).toList();
      }
      setState(() {});
    }
  }

  Future<void> exportLogs() async {
    final text = (await bridge.invokeMethod('getLogs'))?.toString() ?? '';
    if (!mounted) return;
    if (text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('还没有调试日志。')));
      return;
    }
    await bridge.invokeMethod('shareText', {'text': text});
  }

  Future<void> exportSettings() async {
    final safe = <String, dynamic>{
      ...config,
      'url': url.text.trim(),
      'model': model.text.trim(),
      'prompt': instruction.text.trim(),
      'maxTokens': maxTokens.text.trim(),
      'temperature': temperature.text.trim(),
      'topP': topP.text.trim(),
      'historyLimit': historyLimit.text.trim(),
      'contextTurns': contextTurns.text.trim(),
      'timeoutSeconds': timeoutSeconds.text.trim(),
      'appFont': appFont.text.trim(),
      'wakeWords': wakeWords.text.trim(),
      'key': '<已隐藏>',
      'hasKey': config['hasKey'] == true,
    };
    await bridge.invokeMethod('shareText', {
      'text': const JsonEncoder.withIndent('  ').convert(safe),
    });
  }

  Future<void> importSettings() async {
    final controller = TextEditingController();
    final raw = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('恢复设置快照'),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 8,
          maxLines: 14,
          decoration: const InputDecoration(
            hintText: '把之前导出的 JSON 粘贴到这里',
            alignLabelWithHint: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('填入'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || raw == null || raw.isEmpty) return;
    try {
      final imported = fields(jsonDecode(raw));
      if (!validEndpoint(imported['url']?.toString() ?? '') ||
          imported['model']?.toString().trim().isEmpty != false) {
        throw const FormatException('缺少有效的地址或模型名称');
      }
      url.text = imported['url'].toString();
      model.text = imported['model'].toString();
      instruction.text = imported['prompt']?.toString() ?? instruction.text;
      maxTokens.text = imported['maxTokens']?.toString() ?? '';
      temperature.text = imported['temperature']?.toString() ?? '';
      topP.text = imported['topP']?.toString() ?? '';
      historyLimit.text =
          imported['historyLimit']?.toString() ?? historyLimit.text;
      contextTurns.text =
          imported['contextTurns']?.toString() ?? contextTurns.text;
      timeoutSeconds.text =
          imported['timeoutSeconds']?.toString() ?? timeoutSeconds.text;
      appFont.text = imported['appFont']?.toString() ?? appFont.text;
      wakeWords.text = imported['wakeWords']?.toString() ?? wakeWords.text;
      imported.remove('key');
      imported.remove('hasKey');
      config.addAll(imported);
      setState(() {});
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('设置已填入，请检查后点击保存')));
    } catch (error) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('无法恢复设置：$error')));
    }
  }

  Future<void> clearLogs() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空调试日志？'),
        content: const Text('日志可能包含问题文字和服务错误，但不会保存 API 密钥。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (ok == true) await bridge.invokeMethod('clearLogs');
  }

  Future<void> clearAllData() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清除本机全部数据？'),
        content: const Text(
          '这会移除 API 密钥、问答历史、模型配置档、任务模板和调试日志，并恢复默认设置。此操作无法撤销。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('清除全部'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await bridge.invokeMethod('clearAllData');
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> testConnection() async {
    if (testing) return;
    if (!form.currentState!.validate()) return;
    setState(() => testing = true);
    try {
      final message = await bridge.invokeMethod('testConnection');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message?.toString() ?? '测试结束')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('连接测试失败：$error')));
      }
    } finally {
      if (mounted) setState(() => testing = false);
    }
  }

  Widget option(String key, String title, String detail) =>
      SwitchListTile.adaptive(
        title: Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 6),
        subtitle: Text(
          detail,
          style: const TextStyle(fontSize: 12, color: muted),
        ),
        value: config[key] == true,
        onChanged: (v) => setState(() {
          config[key] = v;
          if (key == 'share') {
            final next = [...activeModes];
            if (v) {
              if (!next.contains('share')) next.add('share');
              config['mode'] = 'share';
            } else {
              next.remove('share');
              if (next.isEmpty) {
                config['share'] = true;
                return;
              }
              if (mode.key == 'share') config['mode'] = next.first;
            }
            config['modes'] = next;
          }
        }),
      );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('设置'),
      actions: [TextButton(onPressed: save, child: const Text('保存'))],
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 36),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  section('交互模式（可同时启用多个）'),
                  const Text(
                    '每个模式都是独立入口。启用多个后，画中画、实时活动、分享面板和快捷指令可以并存。点击卡片标题会把它设为首页主入口。',
                    style: TextStyle(fontSize: 13, color: muted, height: 1.6),
                  ),
                  const SizedBox(height: 12),
                  for (final m in available(widget.ios))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: isModeEnabled(m.key) ? soft : Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        child: ListTile(
                          leading: Icon(m.icon, color: teal),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  m.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (mode.key == m.key)
                                const Text(
                                  '主入口',
                                  style: TextStyle(fontSize: 11, color: teal),
                                ),
                            ],
                          ),
                          subtitle: Text(
                            '${isModeEnabled(m.key) ? '已启用' : '未启用'} · ${m.subtitle}',
                            style: const TextStyle(fontSize: 12, color: muted),
                          ),
                          trailing: Switch.adaptive(
                            value: isModeEnabled(m.key),
                            onChanged: (value) => toggleMode(m, value),
                          ),
                          onTap: () => toggleMode(m, true),
                        ),
                      ),
                    ),
                  Text(
                    mode.guide,
                    style: const TextStyle(
                      fontSize: 13,
                      color: muted,
                      height: 1.65,
                    ),
                  ),
                  if (isModeEnabled('reader')) ...[
                    Text('阅读字号  ${config["font"]}'),
                    Slider(
                      value: (config['font'] as num? ?? 22).toDouble(),
                      min: 16,
                      max: 30,
                      divisions: 14,
                      onChanged: (value) =>
                          setState(() => config['font'] = value.round()),
                    ),
                  ],
                  section('应用内显示'),
                  TextFormField(
                    controller: appFont,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: '应用内回答字号',
                      helperText: '范围 12 到 30，影响首页回答和历史详情，不改变画中画字号。',
                    ),
                  ),
                  if (isModeEnabled('island')) ...[
                    option('preview', '显示回答片段', '开启后锁屏和灵动岛将显示回答末尾的部分内容。'),
                    if (!widget.activities)
                      TextButton(
                        onPressed: () => bridge.invokeMethod('settings'),
                        child: const Text('打开系统设置，允许实时活动'),
                      ),
                  ],
                  if (widget.ios) ...[
                    option('share', '允许分享问答', '可与其他模式同时使用。只在分享面板点发送后提交所选内容。'),
                    if (!widget.shared)
                      const Text(
                        '签名未启用共享 App Group。分享问答不可用，主应用仍可使用。',
                        style: TextStyle(color: Color(0xffb64724)),
                      ),
                  ],
                  section('模型服务'),
                  option('demo', '离线演示', '开启时仅产生示例文字。关闭后向下方服务发送提问和已选材料。'),
                  option(
                    'slowMode',
                    '慢工出细活模式',
                    '对支持的 DeepSeek Flash 模型请求更高推理档，响应可能更慢。',
                  ),
                  option(
                    'voiceAutoSend',
                    '语音识别后自动发送',
                    '关闭时只把识别结果填入输入框，开启后识别完成会立即提交问题。',
                  ),
                  if (!widget.ios) ...[
                    option(
                      'continuousListening',
                      '后台持续监听',
                      '开启前台麦克风服务，检测唤醒词后把后续语音当作新问题。会增加耗电。',
                    ),
                    if (config['continuousListening'] == true)
                      TextFormField(
                        controller: wakeWords,
                        decoration: const InputDecoration(
                          labelText: '唤醒词',
                          helperText: '多个唤醒词用英文逗号分隔，例如：你好小智,小助手',
                        ),
                      ),
                    option(
                      'concealOverlay',
                      '悬浮窗启动时只显示圆球',
                      'Android 开启悬浮窗后先显示可拖动的圆球，需要时点圆球展开完整面板。',
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: url,
                    autocorrect: false,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'API 基础地址',
                      helperText: '以 https:// 开头，可填至 /v1。更换地址会清除旧密钥。',
                      helperMaxLines: 2,
                    ),
                    validator: (v) => validEndpoint(v ?? '')
                        ? null
                        : '请使用不含账号、参数或密钥的 HTTPS 地址',
                  ),
                  Row(
                    children: [
                      const Text(
                        '提示词预设',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => setState(
                          () => instruction.text = '请用用户所用的语言回答。先给结论，再分点解释。',
                        ),
                        child: const Text('中文默认'),
                      ),
                      TextButton(
                        onPressed: () => setState(
                          () => instruction.text = 'Answer in the user language. Give the conclusion first, then explain the key points.',
                        ),
                        child: const Text('English'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 17),
                  TextFormField(
                    controller: model,
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: '模型名称'),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? '请输入服务商的模型 ID' : null,
                  ),
                  const SizedBox(height: 17),
                  TextFormField(
                    controller: keyField,
                    obscureText: hidden,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'API 密钥',
                      hintText: config['hasKey'] == true
                          ? '已保存，留空可沿用'
                          : '仅在服务需要时填写',
                      suffixIcon: IconButton(
                        tooltip: '切换密钥可见性',
                        icon: Icon(
                          hidden
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        onPressed: () => setState(() => hidden = !hidden),
                      ),
                    ),
                  ),
                  section('高级模型参数（可选）'),
                  const Text(
                    '留空时不发送这些字段，由服务商使用自己的默认值。不同模型对参数的支持范围可能不同。',
                    style: TextStyle(fontSize: 13, color: muted, height: 1.6),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: maxTokens,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: '最大输出 Token 数',
                      hintText: '例如 4096',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: temperature,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: '温度',
                            hintText: '0 到 2',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: topP,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Top-P',
                            hintText: '0 到 1',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: testing ? null : testConnection,
                    icon: const Icon(Icons.network_check_outlined),
                    label: Text(testing ? '测试中…' : '测试连接'),
                  ),
                  if (config['hasKey'] == true)
                    CheckboxListTile(
                      value: clearKey,
                      onChanged: (value) =>
                          setState(() => clearKey = value == true),
                      title: const Text('删除已保存的密钥'),
                    ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: instruction,
                    minLines: 2,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      labelText: '系统提示词',
                      alignLabelWithHint: true,
                    ),
                  ),
                  section('模型配置档'),
                  const Text(
                    '把常用的 API 地址、模型和提示词保存为配置档，切换时只需选择一条。密钥不会写入配置档。',
                    style: TextStyle(fontSize: 13, color: muted, height: 1.6),
                  ),
                  for (final profile in profiles)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.account_tree_outlined,
                        color: teal,
                      ),
                      title: Text(profile['name']?.toString() ?? '未命名配置档'),
                      subtitle: Text(
                        '${profile['model'] ?? ''} · ${profile['url'] ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () {
                        url.text = profile['url']?.toString() ?? url.text;
                        model.text = profile['model']?.toString() ?? model.text;
                        instruction.text =
                            profile['prompt']?.toString() ?? instruction.text;
                        config['demo'] = profile['demo'] == true;
                        setState(() {});
                      },
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: '复制配置档',
                            icon: const Icon(Icons.copy_all_outlined),
                            onPressed: () => duplicateProfile(profile),
                          ),
                          IconButton(
                            tooltip: '删除配置档',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => deleteStored(
                              'profile',
                              profile['id']?.toString() ?? '',
                            ),
                          ),
                        ],
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: saveProfile,
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('保存当前为配置档'),
                  ),
                  section('任务模板'),
                  const Text(
                    '模板只保存任务文字，不会自动执行。首页输入框旁的书签按钮可以快速填入。',
                    style: TextStyle(fontSize: 13, color: muted, height: 1.6),
                  ),
                  for (final template in templates)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.bookmark_outline, color: teal),
                      title: Text(template['name']?.toString() ?? '未命名模板'),
                      subtitle: Text(
                        template['content']?.toString() ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: '编辑模板',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => editTemplate(template),
                          ),
                          IconButton(
                            tooltip: '删除模板',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => deleteStored(
                              'template',
                              template['id']?.toString() ?? '',
                            ),
                          ),
                        ],
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: addTemplate,
                    icon: const Icon(Icons.add),
                    label: const Text('添加任务模板'),
                  ),
                  section('隐私与本机存储'),
                  option(
                    'history',
                    '保留问答记录',
                    '最多保留下方数量的问答。关闭将清空记录。原始图片不会写入历史。',
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: historyLimit,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: '最多保留的问答数量',
                      helperText: '范围 1 到 200，减少数量可以降低本机存储和隐私暴露。',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: contextTurns,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: '追问携带的上下文轮数',
                      helperText: '范围 0 到 8。设为 0 可让每次追问都从当前问题开始。',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: timeoutSeconds,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: '网络超时（秒）',
                      helperText: '范围 10 到 600。流式回答在这段时间内没有网络数据时会失败。',
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    '每次追问会附带上方设置的上下文轮数。更换模型、提示词或密钥后会结束当前会话。请只连接可信服务。',
                    style: TextStyle(fontSize: 13, color: muted, height: 1.6),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: clearAllData,
                    icon: const Icon(Icons.delete_forever_outlined),
                    label: const Text('清除本机全部数据'),
                  ),
                  section('调试日志'),
                  const Text(
                    '日志只用于排查连接和界面问题。分享前请检查问题内容和设备信息。',
                    style: TextStyle(fontSize: 13, color: muted, height: 1.6),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: exportLogs,
                          icon: const Icon(Icons.ios_share_outlined),
                          label: const Text('导出日志'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: clearLogs,
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('清空日志'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: exportSettings,
                          icon: const Icon(Icons.ios_share_outlined),
                          label: const Text('导出设置'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: importSettings,
                          icon: const Icon(Icons.content_paste_go_outlined),
                          label: const Text('恢复设置'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  FilledButton(onPressed: save, child: const Text('保存设置')),
                  const SizedBox(height: 14),
                  const Center(
                    child: Text(
                      'AutoGLM XRR   ·   0.1.7',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
