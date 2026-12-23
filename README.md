<p align="center"><img src="ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png" alt="XRR" width="72"></p>

# AutoGLM XRR

一个支持流式回答的移动问答助手。阅读文章时用快捷指令提问，想接着聊就打开分享面板，切换应用后还可以试用画中画。

**[下载未签名 IPA](https://github.com/Enoogo/AutoGLM-XRR/releases/download/v0.1.11/AutoGLM-XRR-0.1.11-unsigned.ipa)**　·　[版本与校验文件](https://github.com/Enoogo/AutoGLM-XRR/releases)　·　[构建记录](https://github.com/Enoogo/AutoGLM-XRR/actions)　·　[反馈问题](https://github.com/Enoogo/AutoGLM-XRR/issues)

> [!IMPORTANT]
> iPhone 需要 iOS 26.0 或更高版本。下载的是 **未签名 ARM64 真机包**，普通 iPhone 需要自行签名才能安装。要使用分享问答，请同时签名两个扩展并配置共享 App Group。[查看签名清单](#安装与签名)

| **问答首页** | **选择模式** | **边生成边阅读** |
| :---: | :---: | :---: |
| <a href="Pictures/home.png"><img src="Pictures/home.png" width="250" alt="尚未联网的离线演示首页"></a> | <a href="Pictures/modes.png"><img src="Pictures/modes.png" width="250" alt="设置里的 iOS 交互模式选择器"></a> | <a href="Pictures/answer.png"><img src="Pictures/answer.png" width="250" alt="问答页展示流式回答和停止按钮"></a> |

除标明为 Android 模拟器的图片外，截图由项目的 [Flutter 界面测试](tool/manual_capture_test.dart) 使用本地样例数据渲染，保存在 [Pictures](Pictures)。点图可以放大。系统画中画、分享面板和灵动岛需要在签名后的设备上验证。

## 按使用场景选择

| 你的目标 | 推荐入口 | 能做什么 |
| --- | --- | --- |
| 在另一款 App 中输入一个问题 | [快捷卡片](#快捷卡片) | 通过系统输入框提问，完成后看答案、翻页。 |
| 想在当前页面看着资料连续追问 | [分享问答](#分享问答) | 分享文字、网页地址或图片，输入问题，长按选中文字，连续追问。面板关闭后回到原页面。 |
| 想一边操作其他 App 一边看新内容 | [画中画阅读](#画中画阅读) | 窗口显示最新文字，播放控件暂停或继续阅读。新问题通过快捷指令输入。 |
| 只想知道生成到哪了 | [实时活动](#实时活动) | 从锁屏或灵动岛查看进度，暂停阅读或停止请求。 |
| 只在 XRR 里使用 | [应用内对话](#应用内对话) | 不需要悬浮窗授权，可直接提问和回看历史。 |
| 在 Android 上跨应用打字 | [Android 悬浮窗](#android-悬浮窗) | 拖动窗口、收起成球、直接输入和停止。 |

XRR 不会自动操控手机，也不会自行读取其他应用的屏幕。只有你明确选择分享或把图片传给快捷指令，模型才可能收到该图片。

## 安装与签名

1. 到 [Releases](https://github.com/Enoogo/AutoGLM-XRR/releases) 下载 `AutoGLM-XRR-0.1.11-unsigned.ipa` 和 `SHA256SUMS`。GitHub 自动附带的源码压缩包用于开发。
2. 在签名前核对下载摘要。Windows 可用下方命令，输出应与 `SHA256SUMS` 中的摘要相同。签名会改变文件内容，请在签名前比较。
3. 在自己的签名环境里为主程序和扩展配置证书与描述文件。确保工具支持嵌套扩展，并保留 `PlugIns` 目录。只在自己的设备或可信的签名环境使用证书，勿将私钥上传到本仓库。
4. 安装完成后先打开一次主应用，再配置快捷指令、分享菜单和实时活动。

```powershell
Get-FileHash -Algorithm SHA256 .\AutoGLM-XRR-0.1.11-unsigned.ipa
```

| 包内路径 | 默认 Bundle ID | 用途 |
| --- | --- | --- |
| `Payload/Runner.app` | `com.enoogo.xrr` | Flutter 主界面、快捷指令和画中画 |
| `Runner.app/PlugIns/AskShare.appex` | `com.enoogo.xrr.AskShare` | 从其他 App 的分享菜单提问 |
| `Runner.app/PlugIns/StatusWidget.appex` | `com.enoogo.xrr.StatusWidget` | 实时活动与灵动岛 |

三个目标默认使用 `group.com.enoogo.xrr`。共享组同时用于设置、问答记录和钥匙串。若使用自己的共享组，请在签名前把主程序和两个扩展的 `Info.plist` 里 `XRRAppGroup` 改成同一个组名，并确保重签时给三个目标配置匹配的 App Groups 权限与描述文件。源码构建时也要同步修改三个 `.entitlements`。只改 Bundle ID 不会自动更新共享组。没有共享组时，主应用可使用私有存储，分享扩展会显示签名提示。参考 [Apple App Groups 配置](https://developer.apple.com/documentation/xcode/configuring-app-groups)。

## 第一次使用

1. **先体验演示。** 默认启用离线演示。点首页的一条示例，把它填入输入框，再点向上箭头。演示只生成固定的示例文字，不会向模型发送请求。
2. **试试暂停和停止。** 生成时点「暂停阅读」，等待几秒再点「继续阅读」。接着试试直接发送一个新问题，旧回答应停止更新。
3. **连接模型。** 点底部「设置」，滑到「模型服务」。填好下表各项，关闭「离线演示」，点右上角「保存」。
4. **验证结果。** 输入「请把 18 × 7 的结果用中文写出来」。如果仍看到离线演示说明，先检查开关是否保存。图片问答需要另外确认模型支持图片输入。

| **连接模型** | **调整隐私设置** | **暂停阅读** |
| :---: | :---: | :---: |
| <a href="Pictures/provider.png"><img src="Pictures/provider.png" width="250" alt="模型服务开关、基础地址、模型名称和密钥"></a> | <a href="Pictures/privacy.png"><img src="Pictures/privacy.png" width="250" alt="关闭保留历史记录时的确认弹窗"></a> | <a href="Pictures/paused.png"><img src="Pictures/paused.png" width="250" alt="冻结中的回答，显示继续阅读和停止生成"></a> |

| 设置 | 填写方式 |
| --- | --- |
| API 基础地址 | 使用兼容 Chat Completions 的 HTTPS 地址，例如 `https://api.openai.com/v1`。客户端会补齐 `/chat/completions`。不要把密钥放在网址中。 |
| 模型名称 | 填写服务商分配的模型 ID，确认你的账户有调用权限。 |
| API 密钥 | 仅填密钥内容，应用会添加 Bearer 前缀。原地址下留空可沿用旧值。换地址时需要重新填写。 |
| 系统提示词 | 示例「先给一句结论，然后分三步解释。每步尽量短。」画中画下短段落更易阅读。 |

真实调用可能产生费用。主应用和分享面板的追问会向服务端发送当前问题、系统提示词和最多四轮已完成的文字上下文。若要避免带入先前问题，请先点「新对话」。关闭保存历史不会阻止当前对话在内存中使用上下文。

## 模式切换

点底部 **设置 → 交互模式**。每一行右侧的开关负责独立启用或关闭入口，允许同时打开多种模式。点击已启用的卡片标题会把它设为首页主入口，最后点 **保存**。首页深色横条会显示「多模式入口」以及所有已启用的模式。切换关闭画中画模式会关闭阅读窗口，关闭实时活动模式会结束活动，其他入口仍然保留。

| **画中画与字号** | **允许分享问答** | **查看使用说明** |
| :---: | :---: | :---: |
| <a href="Pictures/reader-options.png"><img src="Pictures/reader-options.png" width="250" alt="画中画阅读设置及字号滑块"></a> | <a href="Pictures/share.png"><img src="Pictures/share.png" width="250" alt="分享问答模式和分享开关"></a> | <a href="Pictures/share-guide.png"><img src="Pictures/share-guide.png" width="250" alt="点击首页模式提示后弹出的操作说明"></a> |

### 多模式共存

推荐按设备和场景同时打开入口。例如同时启用 **快捷卡片 + 画中画阅读 + 实时活动**，可以用快捷指令发问，画中画阅读完整回答，灵动岛显示字数并提供停止按钮。再启用 **分享问答** 后，可以在另一个 App 的分享面板里输入更长的追问。每个入口都连接同一个当前会话，停止生成会同步影响已开启的显示层。

如果只想使用一个入口，关闭其余开关即可。应用不会因为启用某个入口就自动弹出画中画或打开分享面板，画中画仍需前台点击开启，分享问答仍需从系统分享菜单主动调用。

### 快捷卡片

目标是在阅读其他 App 时也能打字提问。用系统的「请求输入」收集文字，用 XRR 的「询问 XRR」动作返回答案。

1. 首次安装后打开一次 XRR，在设置中选「快捷卡片」并保存。
2. 打开 iPhone 自带的「快捷指令」，点 **＋** 新建指令。添加 **请求输入**，将类型设为文本，提示可写「想问什么？」。
3. 接着添加 **询问 XRR**。点它的「问题」参数，选上一步「请求输入」的输出。只想问文字时，请留空「附带图片」。
4. 把这条快捷指令命名为「随手问」。先在快捷指令里点运行，按提示确认授权，输入一个短问题，检查返回的结果。在支持的系统界面，长回答可以通过「上一页」「下一页」翻阅。
5. 打开系统「设置 → 辅助功能 → 触控 → 轻点背面」，把「轻点两下」分配给「随手问」。也可以在支持的机型把它分配给操作按钮。如果习惯小白点，可在「辅助触控」的自定操作列表中查看该指令是否可选。
6. 将「轻点三下」分配给另一条只含 **停止 XRR 生成** 的指令。需要打断时先停止，再双击输入新问题。「切换 XRR 阅读暂停」可另存为独立指令。

**附带截图时**，新建另一条快捷指令，把系统「截屏」放在最前面，保留截图变量，再添加「请求输入」。给「询问 XRR」分别指定问题文本和截图变量。先在无敏感信息的页面测试。输入框出现前截屏，可以避免把键盘和提示框一起发送。只在确实需要图像时使用这条指令。

每次通过「询问 XRR」提交的问题都单独开始。0.1.4 发布包使用 Xcode 26.6 构建。只在使用新版 SDK 编译且系统支持时，源码才启用 iOS 27 的 LongRunningIntent。若耗时较长的快捷指令中断，请改用分享面板或主应用。系统展示方式和是否需要确认由入口、设备锁定状态及系统策略决定。参考 [Apple 请求输入](https://support.apple.com/zh-cn/guide/shortcuts/apd68b5c9161/ios) 和 [轻点背面](https://support.apple.com/zh-cn/guide/iphone/iphaa57e7885/ios)。

### 画中画阅读

1. 在「设置 → 交互模式」启用 **画中画阅读**。它可以和实时活动、分享问答同时启用。拖动滑块选择字号，点保存。
2. 在 XRR 首页点深色横条右端的 **开启**，等待系统画中画出现。必须从前台主动开启。小窗不会在后台自行弹出。
3. 发送问题后切换到其他应用，或从其他 App 使用前面创建的「随手问」。小窗绘制最近的文字，长回答会向上滚动。
4. 用系统手势调整窗口位置和大小。轻点窗口唤出播放控件，暂停或恢复文字刷新。点系统关闭键只收起阅读器，结束生成请使用停止指令。
5. 要回看完整内容，请到主应用「历史」查看。暂停阅读期间仍会接收文本，恢复时显示最新进度，可能跳过中间几行。

这是实验功能。小窗内没有键盘、可选择文本或任意自定义按钮。系统可能暂停后台网络或媒体会话。锁屏、接听电话、启动其他视频或网络切换后，可能需要回到主应用重新开启。详见 [Apple 画中画操作说明](https://support.apple.com/zh-cn/guide/iphone/iphcc3587b5d/ios)。

### 分享问答

适合需要在同一张面板里输入文字、追问或停止的场景。面板展开时暂时占用当前界面。

1. 确认「设置 → 允许分享问答」已打开。这个开关独立于主要显示模式。若提示缺少共享 App Group，先检查签名。
2. 在相册分享一张图片，或在支持分享功能的 App 里分享文字或链接。从系统分享菜单选择 **询问 XRR**，首次可到「更多」中查找。一次只选一项。分享网址只传入地址，不会自动抓取网页正文。
3. 核对输入材料和目标服务。只希望发送提问文字时，关闭附带材料的开关。发送图片需要支持图片的模型。
4. 输入「把这段材料整理成三个要点」，点 **发送**。回答显示在面板内，可滚动、选择文字、停止生成及继续追问。下一次发送默认不重复附带原材料。
5. 点 **新对话** 清除本轮上下文，点 **完成** 停止当前请求并返回原 App。扩展可能因系统内存或运行时间限制而提前结束。

### 实时活动

在设置中启用 **实时活动**。它可以和画中画、快捷卡片、分享问答同时启用。建议先从主应用发送问题，进入其他应用后，在支持的机型上长按灵动岛，或到锁屏查看进度。展开后有「暂停阅读」「停止生成」按钮。

默认显示状态与已显示的字数。开启「显示回答片段」后，锁屏也可能展示回答末尾的文字。实时活动按间隔更新，系统决定最终刷新时机。若需逐字阅读，使用画中画或主界面。

### 应用内对话

直接在底部输入问题。发送完成后继续输入即为追问。点右上角的新对话按钮清除当前上下文。已经保存的历史仍可回看。

| 控件 | 实际效果 |
| --- | --- |
| 暂停阅读 | 冻结当前文字，网络请求继续。模型仍可能产生费用。 |
| 继续阅读 | 立即显示这段时间内已收到的内容。 |
| 停止生成 | 取消客户端请求，保留已显示或已收到的部分内容。服务端是否同步停止取决于服务商。 |
| 正在生成时发送新问题 | 中断旧请求并显示新一轮回答。要确保不带入之前的对话，可先点「新对话」。 |
| 编辑后重问 | 把原问题填回输入框，可修改后发送。不会自动附上之前的图片。 |

### Android 悬浮窗

| **点开启** | **允许显示在上层** | **在小窗打字** |
| :---: | :---: | :---: |
| <a href="Pictures/android.png"><img src="Pictures/android.png" width="250" alt="Android 首页悬浮窗入口"></a> | <a href="Pictures/android-allowed.png"><img src="Pictures/android-allowed.png" width="250" alt="系统设置中已允许 XRR 在其他应用上层显示"></a> | <a href="Pictures/android-type.png"><img src="Pictures/android-type.png" width="250" alt="键盘弹出后在桌面悬浮窗输入问题"></a> |

Android 8.0 及以上可选「悬浮窗」或「应用内对话」。在首页点「开启」，按系统引导给 AutoGLM XRR 授予「显示在其他应用上层」权限。返回应用后再点一次「开启」。

- 拖动标题栏移动窗口，点 **−** 收起为加号，再点 **＋** 展开。
- 在底部输入框直接提问，使用「暂停阅读」「停止生成」「新对话」切换操作。
- 设置中的「悬浮窗启动时只显示圆球」可让跨应用启动先保持隐蔽，需要时点圆球展开。通知栏同时提供「暂停/继续」和「停止生成」，不必回到应用就能打断回答。点 **×** 或通知中的「关闭悬浮窗」结束显示。悬浮窗拖动后会记住位置，下次启动继续使用。无需 Shizuku，也无需安装辅助输入法。

| **暂停阅读** | **恢复后看完整回答** | **收起为加号** |
| :---: | :---: | :---: |
| <a href="Pictures/android-frozen.png"><img src="Pictures/android-frozen.png" width="250" alt="问题回答显示一部分时暂停"></a> | <a href="Pictures/android-finished.png"><img src="Pictures/android-finished.png" width="250" alt="离线演示显示完整回答和三项控制"></a> | <a href="Pictures/android-ball.png"><img src="Pictures/android-ball.png" width="250" alt="桌面只保留可拖动的加号"></a> |

上面两组图中的系统设置、软键盘和桌面窗口均来自 Android 15 模拟器，使用离线演示。Android 的输入框和悬浮球只适用于 Android。iPhone 上请用分享面板输入，或通过快捷指令向已开启的阅读窗口发送问题。


## 配置档与任务模板

### 模型配置档

在设置页的 **模型配置档** 卡片点「保存当前为配置档」，为当前 API 地址、模型和提示词起名。密钥不会写入配置档。点列表项目会把配置重新填入编辑框，复制按钮可以生成副本，右侧垃圾桶删除配置档。适合在本地模型、云端模型和不同提示词之间快速切换。

### 任务模板

在设置页的 **任务模板** 卡片点「添加任务模板」，保存常用问题文字。列表里的编辑按钮可以修改名称和内容。回到首页，输入框右侧的书签按钮可以选择模板，发送前仍可修改。模板不会自动提交，也不会保存图片或密钥。

<a href="Pictures/profiles-templates.png"><img src="Pictures/profiles-templates.png" width="250" alt="模型配置档和任务模板设置"></a>

## 语音输入与高级参数

首页输入框右侧的麦克风按钮支持一次性语音输入。点一下开始，说完后等待识别结果填入输入框，再手动点发送。再次点麦克风可取消。应用不会默认后台持续监听，也不会自动上传录音文件。iOS 首次使用需要麦克风和语音识别授权，Android 使用系统语音识别界面。

设置中的 **慢工出细活模式** 会在模型名称包含 DeepSeek Flash 时附加最高推理参数。响应时间和费用可能增加。非对应模型不会强行添加这个参数。

同一处还可以填写可选的 **最大输出 Token 数、温度和 Top-P**。留空会完全省略对应字段，让服务商使用默认值。最大输出范围为 1 到 1000000，温度范围为 0 到 2，Top-P 范围为 0 到 1。部分推理模型不接受温度或 Top-P，遇到参数错误时清空相应输入再试。

## 连接测试与导出

设置中的 **测试连接** 会发送一条最小文字请求并显示 HTTP 结果。它不会发送历史问题、图片或录音。离线演示模式只提示未联网。

历史详情支持复制、系统分享和填回输入框。历史页右上角可以把全部记录导出为 Markdown 或 JSON，便于归档和迁移。设置页可以导出一份隐藏密钥的配置快照，也可以把 JSON 粘贴回来恢复表单，检查无误后再保存。调试日志支持单独导出和清空，分享前请检查问题文字、模型地址和错误信息。

## 历史记录

| **实时活动模式** | **选择一条记录** | **重新使用问题** |
| :---: | :---: | :---: |
| <a href="Pictures/island.png"><img src="Pictures/island.png" width="250" alt="应用内实时活动模式入口与已完成回答"></a> | <a href="Pictures/history.png"><img src="Pictures/history.png" width="250" alt="本机历史记录的时间、状态与内容"></a> | <a href="Pictures/detail.png"><img src="Pictures/detail.png" width="250" alt="问答详情可选择、复制或填回输入框"></a> |

- 在「历史」中选择记录，点右上角复制回答，也可点「填回输入框」修改问题。历史最多保留最近 40 次有文字回答的请求，原图不写入记录。
- 点列表右上角的垃圾桶并确认，可清空记录并停止当前任务。关闭「保留问答记录」并保存也会删除已有记录。
- 密钥由 iOS 钥匙串或 Android Keystore 保护。模型地址、提示词、历史和分享文本可能涉及隐私，反馈故障前请先检查。

## 常见问题

| 情况 | 建议 |
| --- | --- |
| 能下载 IPA 但装不上 | 核对 iOS 版本、设备、签名、三个 Bundle ID、描述文件与扩展。未签名包不能直接安装。 |
| 分享菜单里看不到 XRR | 打开一次主应用，改为只分享一张图片或一段文字，检查「更多」，确认签名工具保留了 AskShare 扩展。 |
| 设置提示共享组不可用 | 确认每个目标的 App Groups 权限、描述文件和实际组名一致。重新签名前先检查嵌套应用标识。 |
| 快捷指令没有返回卡片 | 在「快捷指令」里手动运行一次，给「问题」指定文本输入并允许系统显示结果。长时间无响应时检查网络和服务额度。 |
| 画中画不能开启或停止更新 | 确认当前在前台、系统允许画中画、没有其他播放会话。必要时切回快捷卡片。 |
| 灵动岛没有出现 | 在系统设置中允许实时活动。没有灵动岛的设备可查看锁屏。请先从 XRR 主界面发起。 |
| 提示 401、403、404 或 429 | 分别检查密钥、调用权限、地址与模型、额度与限流。只发送简短的纯文本问题进行排查。 |
| 图片问答失败 | 确认模型支持 `image_url`，尝试单张小于 25 MB 的普通照片。不要发送隐私页面。 |

## 开发与验证

使用 Flutter 3.50.4、Dart 3.14.4。iOS 构建需要 macOS 和支持 iOS 26 SDK 的 Xcode。Android 使用 JDK 17。

```sh
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter build ios --release --no-codesign
```

[GitHub Actions](.github/workflows/build.yml) 负责 macOS 编译、IPA 打包和 Flutter 检查。打包脚本会核对 ARM64 可执行文件、两个扩展、版本号与 Flutter 框架。`v*` 标签通过检查后才发布未签名 IPA 与校验文件。Android 调试构建可从成功运行的 Actions 页面下载。

[报告问题](https://github.com/Enoogo/AutoGLM-XRR/issues)时请附设备型号、系统版本、交互模式、问题复现步骤和已脱敏的错误信息。


## ⭐ Star History

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/Enoogo/star-history/data/data/AutoGLM-XRR/star-history-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset="https://raw.githubusercontent.com/Enoogo/star-history/data/data/AutoGLM-XRR/star-history.svg" />
  <img alt="Star History Chart" src="https://raw.githubusercontent.com/Enoogo/star-history/data/data/AutoGLM-XRR/star-history.svg" />
</picture>
