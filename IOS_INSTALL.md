# AutoGLM XRR iOS 安装手册

这份手册面向第一次安装 IPA 的用户。按顺序阅读即可完成安装。推荐先看第一种方法，它适合 Windows 和 macOS，步骤最少。

> **当前版本**　AutoGLM XRR v0.1.19  
> **最低系统**　iOS 26.0  
> **安装包**　未签名 ARM64 IPA  
> **适用设备**　真实 iPhone 或 iPad。模拟器不能直接安装这个 IPA。

![Sideloadly 安装路线](Pictures/install-sideloadly-flow.svg)

## 先说结论

你下载的文件是未签名 IPA。它不能在 iPhone 的“文件”App 里直接点开，也不能直接拖到 iTunes 里安装。需要一个签名工具，用你的 Apple Account 临时签名后再安装。

| 方法 | 需要电脑 | 免费账号有效期 | 适合谁 | 推荐程度 |
| --- | --- | --- | --- | --- |
| Sideloadly | Windows 或 Mac | 通常 7 天 | 第一次安装，想少走弯路 | **首选** |
| AltStore Classic | Windows 或 Mac | 通常 7 天 | 想在手机里管理多个 IPA | 备用 |
| Xcode 自己签名 | Mac | 免费账号通常 7 天，付费开发者更长 | 想保留分享扩展、实时活动和 App Group | 功能最完整 |
| 第三方在线签名 | 通常不需要 | 取决于证书 | 不建议新手优先使用 | 风险较高 |

Apple 的 Personal Team 个人免费签名有数量和时间限制。Apple 官方说明个人团队最多可注册 10 个 App ID、3 台设备，每台设备最多安装 3 个 App，配置文件通常 7 天到期。Sideloadly 也说明 IPA 中的扩展会单独占用 App ID。XRR 包含主程序、分享扩展和实时活动扩展，因此可能比普通单体 App 更快遇到免费额度限制。参考 [Apple Developer 账号说明](https://developer.apple.com/help/account/basics/about-your-developer-account/) 和 [Sideloadly IPA 说明](https://sideloadly.io/guides/ipa-files/)。

## 方法一　Sideloadly 安装

这是最适合小白的方法。Windows 和 Mac 都可以使用。Sideloadly 官方下载地址是 [sideloadly.io](https://sideloadly.io/)。不要从视频评论区、网盘或不明网站下载修改版 Sideloadly。

### 你需要准备

1. 一台 Windows 电脑或 Mac。
2. 一根可以传输数据的 USB 线。
3. 一个 Apple Account。建议使用专门用于测试的 Apple Account，不要把密码交给陌生网站。
4. XRR IPA 文件。最新文件在 [v0.1.19 Release](https://github.com/Enoogo/AutoGLM-XRR/releases/tag/v0.1.19)。
5. 一个可以联网的 iPhone。首次签名和首次启动都需要联网验证。

### Windows 额外准备

Windows 需要 Apple 的设备通信组件。Sideloadly 官方建议使用 Apple 官网提供的桌面版 iTunes 和 iCloud，Microsoft Store 版可能造成设备识别或驱动问题。

1. 从 [Apple iTunes 下载页](https://www.apple.com/itunes/download/win64) 安装 iTunes。
2. 从 [Apple iCloud 下载页](https://support.apple.com/icloud) 安装 iCloud。
3. 如果电脑里已经安装 Microsoft Store 版本，先卸载，再安装 Apple 官网版本。
4. 安装完成后重启电脑。

### 第一步　下载 IPA 并核对文件

在 Release 页面下载下面两个文件

- `AutoGLM-XRR-0.1.19-unsigned.ipa`
- `SHA256SUMS`

把两个文件放到同一个文件夹。Windows PowerShell 中执行下面的命令

```powershell
Get-FileHash -Algorithm SHA256 .\AutoGLM-XRR-0.1.19-unsigned.ipa
Get-Content .\SHA256SUMS
```

把第一条命令输出的长字符串和 `SHA256SUMS` 里的字符串比较。两者不一样时不要安装，重新下载。签名工具会改变 IPA 内容，所以要在签名前核对原始文件。

### 第二步　连接 iPhone

1. 解锁 iPhone。
2. 用 USB 线连接电脑。
3. iPhone 弹出“信任此电脑”时点“信任”，输入锁屏密码。
4. 如果 Sideloadly 没有显示设备，打开 iTunes 看看设备是否出现。没有出现时更换数据线、USB 接口或重新安装 Apple 官网的 iTunes。

### 第三步　在 Sideloadly 中签名安装

1. 打开 Sideloadly。
2. 在设备下拉框里选择你的 iPhone。
3. 把 `AutoGLM-XRR-0.1.19-unsigned.ipa` 拖到 IPA 区域。
4. 在 Apple Account 输入框填写 Apple Account 邮箱。
5. 点击开始安装。
6. Sideloadly 要求密码时输入 Apple Account 密码。也可以使用 App 专用密码，具体取决于当前登录方式。
7. 开启双重认证时，在 Sideloadly 窗口输入 Apple 发送的验证码。
8. 等待窗口显示安装完成。首次安装不要拔掉 USB 线。

Sideloadly 官方说明可以使用免费或付费 Apple Account。免费账号安装的 App 通常需要每 7 天重新签名，Sideloadly 的自动刷新功能需要电脑在刷新时可访问 iPhone。参考 [Sideloadly 官方首页](https://sideloadly.io/) 和 [Sideloadly FAQ](https://sideloadly.io/faq)。

### 第四步　打开 Developer Mode

在 iOS 16 及更高版本上，侧载开发包通常需要开启 Developer Mode。

1. 打开 **设置**。
2. 进入 **隐私与安全性**。
3. 滑到底部，点 **Developer Mode** 或 **开发者模式**。
4. 打开开关并按提示重启。
5. 重启后再次确认开启。

如果找不到 Developer Mode，先确认 IPA 已经被安装到手机，再重新连接电脑安装一次。不同语言和系统版本的菜单名称可能略有区别。

### 第五步　信任并打开 XRR

第一次打开时，如果出现开发者不受信任的提示

1. 点取消，不要连续重试。
2. 打开 **设置 → 通用 → VPN 与设备管理**。
3. 在“开发者 App”或“企业级 App”区域点你的 Apple Account 或开发者名称。
4. 点 **信任**，按系统提示确认。
5. 返回桌面，再打开 AutoGLM XRR。

Apple 的官方信任流程也是进入“设置 → 通用 → VPN 与设备管理”后选择开发者。首次验证时需要联网。参考 [Apple 手动安装 App 的信任说明](https://support.apple.com/en-us/118254)。

![信任开发者的路径](Pictures/install-trust-flow.svg)

### 第六步　确认安装成功

打开 XRR 后按下面顺序测试

1. 首页能正常显示 AutoGLM XRR。
2. 点示例问题，确认离线演示能流式输出。
3. 进入设置，确认交互模式开关可以保存。
4. 先使用应用内对话。确认没问题后，再开启画中画、分享问答或实时活动。
5. 关闭离线演示，填入可信的 HTTPS 模型服务地址后再测试联网请求。

## 方法二　AltStore Classic

AltStore 适合想在手机里管理 IPA 的用户。首次安装 AltStore 仍然需要 Windows 或 Mac 和 AltServer。

![AltStore 安装路线](Pictures/install-altstore-flow.svg)

### Windows 安装 AltStore

1. 从 [AltStore 官方网站](https://altstore.io/) 下载 AltServer。
2. Windows 额外安装 Apple 官网版本的 iTunes 和 iCloud。
3. 用 USB 连接 iPhone，点“信任此电脑”。
4. 从 Windows 系统托盘打开 AltServer。
5. 选择 **Install AltStore**，再选择你的 iPhone。
6. 输入 Apple Account 和密码。需要验证码时按提示完成双重认证。
7. iPhone 出现 AltStore 后，打开 **设置 → 通用 → VPN 与设备管理**，信任对应开发者。
8. 开启 Developer Mode。
9. 把 XRR IPA 保存到 iPhone 的“文件”App。
10. 在 AltStore 的 **My Apps** 页面点右上角加号，选择 XRR IPA。
11. 等待 AltStore 完成签名和安装。

AltStore 官方说明，免费签名的 App 约 7 天后过期。AltStore 可以在同一 Wi‑Fi 下通过 AltServer 尝试自动刷新，因此电脑和手机需要处在同一网络，AltServer 也需要保持运行。参考 [AltStore Windows 安装说明](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows) 和 [AltStore 使用说明](https://faq.altstore.io/altstore-classic/your-altstore)。

### AltStore 安装失败时

- 先确认 AltServer、iTunes、iCloud 都来自官方来源。
- 保持手机解锁后重新连接 USB。
- 确认 AltServer 和手机在同一 Wi‑Fi。
- 在 AltStore 里删除已经过期的测试 App，再重新导入 XRR。
- 如果提示 App ID 或 App 数量达到上限，清理不用的侧载 App，或换用付费 Apple Developer Account。

## 方法三　Mac + Xcode 自己签名

这个方法最适合想完整使用分享扩展、App Group、实时活动和钥匙串共享的用户。它需要 Mac、Xcode 和 Apple Developer 账号，步骤比 Sideloadly 多。

### 适合什么情况

- Sideloadly 能装主 App，但分享菜单里没有“询问 XRR”。
- 灵动岛或实时活动不可用。
- 安装时出现 App Group、嵌套扩展或签名权限错误。
- 你希望用自己的 Bundle ID 和自己的 App Group。

### 源码签名步骤

1. 在 Mac 上安装最新版 Xcode。
2. 从 [AutoGLM-XRR 仓库](https://github.com/Enoogo/AutoGLM-XRR) 下载源码，或使用 `git clone`。
3. 打开 `ios/Runner.xcworkspace`，不要直接打开 `.xcodeproj`。
4. 在 Xcode 的 **Signing & Capabilities** 中选择你的 Team。
5. 为下面三个 Target 分别设置唯一 Bundle ID，并打开自动签名。

| Target | 默认 Bundle ID | 作用 |
| --- | --- | --- |
| Runner | `com.enoogo.xrr` | 主 App、快捷指令、画中画 |
| AskShare | `com.enoogo.xrr.AskShare` | 分享菜单问答 |
| StatusWidget | `com.enoogo.xrr.StatusWidget` | 实时活动和灵动岛 |

6. 给三个 Target 都添加同一个 App Group，例如 `group.example.xrr`。
7. 同步修改三个 Target 的 entitlements 和 `Info.plist` 中的 `XRRAppGroup`。
8. 用 USB 连接 iPhone，选择你的设备。
9. 开启 Developer Mode。
10. 点 Xcode 的运行按钮安装。

不要只给 Runner 签名。两个 `.appex` 扩展也必须签名，并且三个 Target 的 App Group 必须完全一致。只改 Bundle ID 不会自动修正 App Group。

Apple 的开发签名需要 App ID、开发证书、注册设备和 provisioning profile。参考 [Apple 创建开发 provisioning profile](https://developer.apple.com/help/account/provisioning-profiles/create-a-development-provisioning-profile/) 和 [Apple App Groups 配置](https://developer.apple.com/documentation/xcode/configuring-app-groups)。

## 方法四　第三方在线签名或手机端安装器

这类方法可能让你不用电脑，但不建议小白把它作为第一选择。

常见风险包括

- 证书随时被 Apple 撤销，App 突然打不开。
- 需要把 Apple Account 或设备信息交给第三方。
- 下载页面可能替换 IPA 或植入额外代码。
- 分享扩展、实时活动和 App Group 可能被重新签名破坏。
- “永久签名”“免掉证书”“无需 Apple 账号”的宣传通常不等于稳定可用。

如果仍然使用第三方服务，至少做到下面几点

1. 不使用主 Apple Account，使用专用测试账号。
2. 先下载 IPA 到本地，核对 SHA256，再交给签名工具。
3. 不安装要求输入 Apple 密码的陌生网页描述文件。
4. 不安装来源不明的企业证书或 MDM 描述文件。
5. 出现证书撤销时，删除 App 和描述文件，再改用 Sideloadly 或 AltStore。

## 免费账号、付费账号和企业签名的区别

| 方式 | 大致有效期 | 是否需要定期刷新 | 风险和限制 |
| --- | --- | --- | --- |
| 免费 Apple Account | 通常 7 天 | 需要 | App 数量和 App ID 数量有限，XRR 有两个扩展 |
| Apple Developer Program | 通常最长 1 年 | 通常不需要每 7 天刷新 | 需要付费会员、证书和设备配置 |
| 企业证书 | 取决于企业证书 | 证书可能被撤销 | 只适用于符合条件的组织，不建议个人购买“共享企业证书” |

XRR 的 IPA 不是 App Store 包。任何方法都必须先完成 Apple 签名，安装后仍然受 Apple 证书和 provisioning profile 规则约束。

## 安装成功后开启完整功能

### 主 App 和离线演示

先打开主 App，使用离线演示问一个简单问题。离线演示不会发送网络请求，适合先确认签名和界面正常。

### 画中画阅读

1. 进入 **设置 → 交互模式**。
2. 打开 **画中画阅读**。
3. 返回首页，点“开启”。
4. 发送问题后切换到其他 App。
5. 用系统播放控件暂停或继续阅读。

画中画窗口内不能直接输入新的问题。新问题请使用快捷指令、分享问答或返回主 App。

### 分享问答

1. 确认 **分享问答** 已开启。
2. 在其他 App 选择文字、链接或图片。
3. 点系统分享菜单中的 **询问 XRR**。
4. 输入问题后点发送。

如果主 App 能打开，但分享菜单里没有 XRR，通常是 AskShare 扩展没有被正确签名，或 App Group 不一致。优先使用“方法三”重新签名三个 Target。

### 实时活动和灵动岛

1. 在设置里开启 **实时活动**。
2. 从主 App 发起一次问题。
3. 切换到其他 App，查看锁屏或灵动岛。
4. 使用暂停和停止按钮控制当前请求。

实时活动是否出现还取决于设备型号、系统设置和当前系统资源。没有灵动岛的设备可以在锁屏查看活动。

## 常见问题排查

### 点 IPA 以后没有安装选项

这是正常现象。IPA 不是文档，未签名 IPA 不能在“文件”App 中直接安装。使用 Sideloadly、AltStore 或 Xcode 完成签名。

### Sideloadly 找不到 iPhone

1. 解锁 iPhone 并重新插拔 USB。
2. 在 iPhone 上点“信任此电脑”。
3. Windows 改用 Apple 官网版 iTunes 和 iCloud。
4. 更换数据线和 USB 接口。
5. 重启 Apple Mobile Device Service 后再试。

### 安装后显示“无法验证 App”

1. 确认 iPhone 已联网。
2. 打开 **设置 → 通用 → VPN 与设备管理**，信任对应开发者。
3. 确认 Developer Mode 已开启。
4. 用同一个 Apple Account 重新签名安装。
5. 如果证书过期，重新安装，不要只删除桌面图标。

### 显示“完整性无法验证”或 `0xe8008015`

这通常是签名、Bundle ID、设备 provisioning profile 或嵌套扩展不匹配。使用付费开发者账号重新签名，或按“方法三”在 Xcode 中给 Runner、AskShare、StatusWidget 三个 Target 同时签名。

### App 能打开，但分享扩展不见了

这是最常见的扩展签名问题。主 App、AskShare 和 StatusWidget 都必须出现在 IPA 中，并且三个 Target 的 App Group 必须相同。免费签名工具可能只能保证主 App 运行，无法提供所有共享能力。

### App 过了几天打不开

免费 Apple Account 的配置文件通常 7 天到期。用同一个 Apple Account 重新安装，或让 Sideloadly / AltServer 在到期前刷新。重新安装前先确认重要历史记录已经导出。

### 提示达到 App 数量或 App ID 上限

删除不用的侧载 App 和旧的开发项目，等待 Apple 的 7 天窗口更新，或者使用付费 Apple Developer Program。XRR 的两个扩展会额外消耗 App ID 名额。

### 画中画、实时活动和分享功能都不可用

先确认主 App 能正常打开。然后检查三个扩展是否被签名，以及 App Group 是否一致。只安装主 App 并不能恢复扩展能力。

## 安全检查清单

- 只从 [XRR GitHub Releases](https://github.com/Enoogo/AutoGLM-XRR/releases) 下载 IPA。
- 安装前核对 `SHA256SUMS`。
- Sideloadly 只从 [官方站点](https://sideloadly.io/) 下载。
- AltStore 只从 [官方站点](https://altstore.io/) 下载。
- 不要把 Apple 密码交给陌生网页或“永久签名”服务。
- 不要安装不明的企业证书和 MDM 描述文件。
- 先用离线演示验证安装，再填写模型 API 密钥。

## 官方资料

- [Apple Developer 账号和 Personal Team](https://developer.apple.com/help/account/basics/about-your-developer-account/)
- [Apple 手动安装 App 后建立信任](https://support.apple.com/en-us/118254)
- [Apple 创建开发 provisioning profile](https://developer.apple.com/help/account/provisioning-profiles/create-a-development-provisioning-profile/)
- [Apple 配置 App Groups](https://developer.apple.com/documentation/xcode/configuring-app-groups)
- [Sideloadly 官方网站](https://sideloadly.io/)
- [Sideloadly FAQ](https://sideloadly.io/faq)
- [AltStore Classic Windows 安装](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows)
- [AltStore Classic 使用说明](https://faq.altstore.io/altstore-classic/your-altstore)
