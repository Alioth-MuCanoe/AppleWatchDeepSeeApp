# DeepSeek for Apple Watch

一个尽量简单、但把"公式能不能看清"当正经事处理的手表端 DeepSeek 对话应用。

- **手表上直接对话**：点输入框用手表键盘（涂写 / 听写 / 手写）打字，流式接收回复，可中途停止。
- **iPhone 填 Key，手表收 Key**：在 iPhone 端填 API Key、选模型、调随机性，一键推送到手表；手表没唤醒也会在其下次启动时送达。
- **数学/科学字符专门处理**：既约束模型输出 Unicode 公式，客户端也保留一层 LaTeX→Unicode 兜底，并且只用系统字体稳定覆盖的字符集，不出豆腐块。

## 环境要求

| 项目 | 要求 |
| --- | --- |
| Xcode | 15.0 或更高（用到了 iOS 17 / watchOS 10 SDK） |
| iPhone | iOS 17 及以上 |
| Apple Watch | watchOS 10 及以上 |
| 账号 | 免费 Apple ID 即可真机调试；长期使用建议付费开发者账号 |

## 快速开始

1. 打开 `DeepSeekWatch.xcodeproj`。
2. 两个 target 都要签一次名：`DeepSeekWatch` 与 `DeepSeekWatch Watch App` → *Signing & Capabilities* → 选自己的 Team。Bundle Identifier 冲突时按第 3 步改。
3. **改 Bundle ID 只需要改一处**：项目级 Build Settings → *User-Defined* → `APP_BUNDLE_ID`。iOS 用的就是它，Watch 端自动拼成 `$(APP_BUNDLE_ID).watchkitapp`，Watch 的 `Info.plist` 里 `WKCompanionAppBundleIdentifier` 也引用它，不用手动对齐三处。
4. 真机运行：先跑 iPhone 端（会把 Watch App 一起装到手表），再在手表上打开。
5. iPhone 端填 Key → 点"保存并同步到手表" → 回到手表，顶部橙色提示消失即可开始对话。

> 模拟器也能跑，但 WatchConnectivity 在模拟器上偶尔抽风；真机最省事。

## 打包成 ipa

先讲清一件事：**ipa 里的二进制只能由 macOS 上的 Xcode 用 iOS/watchOS SDK 编译**，Windows 上没有替代方案，签名工具（Sideloadly、AltStore、爱思助手）本身也只会重签已有包，不会替你编译。所以这一步需要一台 Mac，或者一次 GitHub Actions。

### 路线 A：有 Mac

```bash
cd DeepSeekWatchApp
bash tools/build_ipa.sh
# 产物：build/DeepSeekWatch-unsigned.ipa
```

脚本做四件事：`xcodebuild` 关签名编译、确认主 App 的 `Watch/` 目录里有手表端、组 `Payload/`、压成 ipa。

### 路线 B：没有 Mac

把这个目录作为仓库根目录推到 GitHub（`.github/workflows/build-ipa.yml` 必须在仓库根下），在 Actions 里手动触发 **Build unsigned IPA**，跑完在 artifact 里下载 `DeepSeekWatch-unsigned-ipa`。Runner 是 `macos-14`，自带 Xcode 15。

### 拿到 ipa 之后

- **重签安装**：Sideloadly / AltStore / 爱思助手的"签名安装"，填入你自己的 Apple ID 或证书。未签名包里没有 `_CodeSignature` 与描述文件，属正常现象。
- **手表端**：它内嵌在 `DeepSeekWatch.app/Watch/` 下，签名工具需要一并重签整个嵌套结构，否则主 App 能开、手表端起不来。免费 Apple ID 对 watchOS 嵌套重签的兼容性不稳，长期使用建议付费开发者账号。
- **有开发者账号想直接出签名包**：

```bash
xcodebuild -project DeepSeekWatch.xcodeproj -scheme DeepSeekWatch \
  -configuration Release -destination 'generic/platform=iOS' \
  -archivePath build/DeepSeekWatch.xcarchive archive \
  DEVELOPMENT_TEAM=<你的TeamID> -allowProvisioningUpdates

xcodebuild -exportArchive -archivePath build/DeepSeekWatch.xcarchive \
  -exportPath build/export \
  -exportOptionsPlist tools/ExportOptions.plist \
  -allowProvisioningUpdates
```

`tools/ExportOptions.plist` 里把 `YOUR_TEAM_ID` 换成自己的即可。

## 用法

- **输入**：点底部输入框 → 手表系统输入界面 → 涂写/听写/键盘 → 右下角"发送"或键盘上的发送键。
- **停止**：生成中右侧会出现停止按钮，点了保留已收到的内容。
- **新对话**：右上角 `square.and.pencil`。
- **测试连接**：iPhone 端"诊断 → 测试连接"，会直接打一次接口，能立刻区分"Key 错"还是"网络问题"。

## 公式显示怎么保证的

手表屏小、字体回退也保守，所以做了四层：

1. **提示词先约束**（`Shared/DeepSeekConfig.swift` 的 `defaultSystemPrompt`）
   要求模型先结论、短句、公式只用 Unicode（`x²`、`√(a²+b²)`、`∑`、`∫`、`mol·L⁻¹`），禁止 `\frac`、`$...$` 这类 LaTeX 语法，不输出表格。

2. **客户端 LaTeX→Unicode 兜底**（`Shared/MathUnicode.swift`）
   模型不听话时的安全网，覆盖：
   `\frac{a}{b}` → `a/b`、`\sqrt{x}` → `√(x)`、`x^2` → `x²`、`H_2O` → `H₂O`、`\alpha` → `α`、`\le` → `≤`、`\int_0^1` → `∫₀¹`、`\left( \right)`、`\begin{aligned}`、`\text{}` 等。

3. **只用可靠字符集**
   上标只用 `⁰¹²³⁴⁵⁶⁷⁸⁹⁺⁻⁼⁽⁾ⁿⁱ`，下标只用 `₀₁₂₃₄₅₆₇₈₉₊₋₌₍₎`，希腊字母与运算符也只挑 SF Pro 稳定覆盖的。映射不到的一律退化成 `^(...)` / `_(...)`——宁可朴素，绝不显示成空框。

4. **流式期间不转换**
   打字过程中显示原文，一条回复结束后才做整段转换，避免半截 `\frac{` 让文字忽隐忽现。

`tools/selfcheck_math.py` 是这套规则的等价 Python 移植，改了映射表可以直接跑，20 个用例覆盖常见写法：

```bash
python tools/selfcheck_math.py
```

## Key 是怎么过去的

- iPhone：Key 存 Keychain（失败才退回 UserDefaults），配置整份 JSON 编码成 `Data`。
- 传输：`WCSession.updateApplicationContext`（系统加密通道，且手表 App 没启动也会缓存投递），手表在线时再补一发 `sendMessage` 走即时通道。
- 手表：收到后 `ConfigStore` 落盘，同时更新界面状态。
- 反向兜底：手表本地没有 Key 且 iPhone 可达时，会主动 `requestConfig` 要一次。

没有任何第三方服务器参与，Key 不落在本仓库、不落日志。

## 常见问题

**手表一直显示"尚未同步 API Key"**
先确认 iPhone 端状态行：显示"尚未在手表上安装本应用"就去 iPhone 的 Watch App 里安装；显示"手表未唤醒"就把手表 App 打开一次（applicationContext 会补投）；两边都正常但仍不同步，重启两台设备的 App 再试。

**测试连接报 401 / 402**
401 是 Key 无效或过期，402 是余额不足。这两类错误在 `Shared/APIClient.swift` 里已经翻成了中文提示。

**选 deepseek-reasoner 后要等很久**
它先推理再输出，手表上体感就是"思考中…"停留更久。日常问答用 `deepseek-chat`。

**手表提示网络异常**
手表走 iPhone 的蓝牙/Wi-Fi 转发，iPhone 断网时手表也断。可以先在 iPhone 端跑一次"测试连接"确认链路。

**Xcode 工程打不开**
工程文件由 `tools/make_project.py` 生成（见下），理论上直接可用。若你的 Xcode 版本较老读不动，仓库里另附了 `project.yml`，装 `xcodegen` 后执行 `xcodegen generate` 可重新生成一份工程。

## 目录

```
DeepSeekWatchApp/
├── DeepSeekWatch.xcodeproj/      工程文件（脚本生成，含共享 scheme）
├── DeepSeekWatch/                iPhone 端：填 Key、同步、诊断
│   ├── PhoneContentView.swift
│   ├── PhoneWatchLink.swift
│   └── Info.plist / Assets.xcassets
├── DeepSeekWatch Watch App/      watchOS 端：对话界面
│   ├── ChatView.swift            列表 + 输入区 + 气泡
│   ├── ChatViewModel.swift       流式接收、取消、上下文截断
│   ├── WatchLink.swift           WCSession 收配置
│   ├── RichTextView.swift
│   └── Info.plist / Assets.xcassets
├── Shared/                       两端共用
│   ├── DeepSeekConfig.swift      配置模型 + 默认提示词 + 传输格式
│   ├── ConfigStore.swift         Keychain / UserDefaults 持久化
│   ├── APIClient.swift           SSE 流式与一次性请求
│   ├── MathUnicode.swift         LaTeX→Unicode
│   ├── RichText.swift            Markdown 轻量化 + AttributedString
│   └── ChatMessage.swift
└── tools/
    ├── build_ipa.sh              生成未签名 ipa（需 macOS）
    ├── ExportOptions.plist       已签名导出用（填 Team ID）
    ├── make_project.py           生成 .xcodeproj（含自检）
    ├── make_assets.py            生成图标与资源目录
    └── selfcheck_math.py         公式转换用例
```

仓库根目录下另有 `.github/workflows/build-ipa.yml`，用于没有 Mac 时在 GitHub Actions 上出包。

## 已知限制

- 会话只保留最近 12 条作为上下文，不做长期记忆；App 重启后不保存历史。
- 表格会被压成普通文本行（提示词已要求模型不要输出表格）。
- 流式过程中显示的是原始文本，结束后才是排版后的富文本。
- 若要把最低版本降到 iOS 16 / watchOS 9，需要替换 `.defaultScrollAnchor` 与双参数 `onChange` 这两处 API。
