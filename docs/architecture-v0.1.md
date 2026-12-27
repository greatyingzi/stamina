# Stamina v0.1 架构说明

> 状态：v0.1 落地版 · 2026-12-27
> 配套设计：design-v0.1.md + design-r2.md

## 1. 组件

| 组件 | 位置 | 职责 |
|---|---|---|
| Stamina.app | /Applications/Stamina.app | 菜单栏应用（LSUIElement），全部 UI、会话状态、设置、计时、低电量 |
| StaminaHelper | Stamina.app/Contents/MacOS/StaminaHelper | 根特权 LaunchDaemon；唯一职责是持有 lid lease 时执行 pmset -a disablesleep 1 / 0 |
| LaunchDaemon plist | /Library/LaunchDaemons/com.greatyingzi.stamina.helper.plist | 由安装脚本写入；Label com.greatyingzi.stamina.helper；MachServices 同名；RunAtLoad/KeepAlive |
| 登录项 LaunchAgent | ~/Library/LaunchAgents/com.greatyingzi.stamina.login.plist | 由 LoginItemManager 写/删；RunAtLoad + Aqua；启动 Stamina 可执行文件 |
| 偏好 | ~/Library/Preferences/com.greatyingzi.stamina.plist | UserDefaults 标准域（应用内键） |

### 应用内部模块（同一可执行目标）

- AppModel（@MainActor ObservableObject）：isActive、endDate、remainingSeconds、activeDurationID、设置、battery、lid lease/helper 状态、selectedSettingsTab；Timer 驱动倒计时与 15s 维护。
- SleepAssertionController：IOPMAssertionCreateWithName 持有/释放 3 种断言：PreventUserIdleSystemSleep（总是）、PreventSystemSleep（lid awake ON 时，AC 兜底）、PreventUserIdleDisplaySleep（Let display sleep OFF 时）。
- LidHelperClient：NSXPCConnection(machServiceName: "com.greatyingzi.stamina.helper")，协议 StaminaLidHelperProtocol（acquireLease / releaseLease / ping）。
- LidHelperInstaller：运行 /usr/bin/osascript -e 'do shell script "<bundle>/Contents/Resources/install-helper.sh" with administrator privileges'；成功后写 plist、bootstrap、kickstart，并把旧手动 setup 的 disablesleep 清 0。
- LidSleepPolicy：封装 pending journal 与 pmset runner；测试用可注入 runner。
- LoginItemManager：见下。
- StatusBarController：NSStatusItem + NSPopover + 右键 NSMenu；图标 SF Symbol cup.and.saucer / .fill，template；倒计时标题；单实例。
- SettingsWindowController：NSWindow + NSHostingView(SettingsView) 580×580。
- 其它：DurationOption、SelfTests、PreviewRenderer、SystemActions。

## 2. 权限模型与为什么需要 helper

- 用户态 IOPMAssertion：
  - PreventUserIdleSystemSleep 只防空闲，**不防合盖**（IOKit header 明写 “system may still sleep for lid close”）。
  - PreventSystemSleep 用户态兜底，文档说仅 AC；合盖在电池上仍会睡。
  - 两者都不能让电池上的合盖不睡。
- 机器级 pmset -a disablesleep 1（内核 SleepDisabled）可以阻止 clamshell sleep，且不碰显示器/锁屏状态。写入需要 root。
- 因此 v0.1 采用：小特权 helper 持 lease 时设置 disablesleep=1；无 lease 时 0。会话的 idle/display/lid 断言仍由用户态持有，保证 helper 不可用时至少有 idle 防睡。

## 3. Helper 生命周期

1. 安装：应用 UI → LidHelperInstaller → osascript 管理员密码提示一次 → install-helper.sh：
   - 写入 /Library/LaunchDaemons/com.greatyingzi.stamina.helper.plist（ProgramArguments 指向 /Applications/Stamina.app/Contents/MacOS/StaminaHelper；MachServices 同名；RunAtLoad/KeepAlive）
   - launchctl bootout 旧 service（ignore）→ bootstrap system → kickstart
   - pmset -a disablesleep 0（清理以前的 SleepDisabled=1）
   - echo STAMINA_HELPER_INSTALLED
2. 启动：launchd 以 root 启动 StaminaHelper；若 /Library/Application Support/Stamina/lid-awake.pending 存在（上次 helper/app 崩溃或重启），先 pmset -a disablesleep 0，再删除 pending。
3. 监听：NSXPCListener(machServiceName: "com.greatyingzi.stamina.helper")；对每个连接校验 NSRunningApplication(pid).bundleIdentifier == com.greatyingzi.stamina。
4. acquire：该连接的 lease UUID 入 Set；若之前 Set 为空 → LidSleepPolicy.enable()：写 pending → pmset 1 → 读 exit code；失败则删 pending 并返回 false。否则（已有 lease）直接 true。
5. release / connection invalidate：移除 UUID；若 Set 变空 → LidSleepPolicy.disable()：pmset 0 → 成功后删 pending。
6. 崩溃：
   - App 崩溃 → XPC 连接 invalidate → helper 移除 lease → 若为空 pmset 0。
   - Helper 崩溃 → launchd KeepAlive 重启 → pending 文件存在 → 先 pmset 0；应用连接失效后由 tick 每 15s 重试 acquire。
   - 重启机器 → pending 文件在 /Library/Application Support/Stamina（持久） → helper 启动先恢复 0；App 登录自启后自动会话再 acquire。
7. 多实例：App 启动前查 NSRunningApplication(withBundleIdentifier) 排除自身；有另一个 Stamina 则 exit(0)。保证只有一份 assertions/lease。

## 4. 登录自启：为什么不用 SMAppService.mainApp

- 实测（macOS 26.7.5，ad-hoc 签名、无 Developer ID、应用在 /Applications）：SMAppService.mainApp.status 返回 .notFound (3)，register() 无法建立登录项；sfltool dumpbtm 也看不到 Stamina。
- 实现改用 ~/Library/LaunchAgents/com.greatyingzi.stamina.login.plist（RunAtLoad + LimitLoadToSessionType=Aqua），由 LoginItemManager.enable/disable 写/删并 launchctl bootstrap/bootout gui/<uid>/<label>。
- bootstrap 时 RunAtLoad 会在应用已运行时再启动一份；单实例检查让新进程立即退出，避免两份 Stamina。
- 该登录项在 System Settings → Login Items & Extensions 里可见/可关；不需要管理员密码。
- 局限：应用移动位置后需重新开关一次以重写 plist；卸载时删除该 plist（README 提供命令）。

## 5. 设置与默认值

- UserDefaults 键：allowDisplaySleep、showCountdownInMenuBar、autoStartOnLaunch、defaultDurationID、stopAtLowBattery、lowBatteryThreshold、keepAwakeWithLidClosed、launchAtLoginPreference。
- 代码内默认（缺失键时）：true / true / true / "indefinite" / true / 20 / true / true。即用户确认的个人配置。
- launchAtLoginPreference 默认 true；首次启动 AppDelegate 调 applyLaunchAtLoginDefaultIfNeeded → LoginItemManager.enable 写登录 Agent。
- App 退出/崩溃时，IOPM assertions 随进程释放；helper lease 由 XPC invalidate 释放。

## 6. 控制入口（测试/自动化）

- URL scheme：stamina://start[?duration=30m]、stamina://stop、stamina://toggle、stamina://settings?tab=general|behavior|about、stamina://display?value=on|off、stamina://lid?value=on|off、stamina://install-helper、stamina://refresh、stamina://quit。
- CLI（同一二进制）：Stamina --command start:1h 等会把命令转成上述 URL，通过 /usr/bin/open 发给正在运行的 App（实测 DistributedNotificationCenter 方案本机不可靠，故改用 URL）。
- 诊断：Stamina --diagnose（登录状态、默认设置、helper plist 是否已安装）；Stamina --selftest（内置自测）。
- 注：在应用不在 /Applications 的裸 .build 可执行文件中运行 --diagnose，Bundle.main.bundleIdentifier 为 nil，SMAppService 状态无意义；从 /Applications/Stamina.app/Contents/MacOS/Stamina 运行才有意义。

## 7. 安全与隐私

- helper 只执行固定路径 /usr/bin/pmset 和固定参数 (-a disablesleep 1|0)；空环境 + PATH；无 shell、无网络、无文件读取（只有自己的 pending/journal）。
- helper 只接受 bundle id 为 com.greatyingzi.stamina 的客户端连接；这是 v0.1 的廉价校验，不构成强安全边界。v0.2 可换签名 requirement。
- 无遥测、无账号；应用与 helper 均 ad-hoc 签名（无 Developer ID/公证）；分发方式为 GitHub Releases 的 zip + 安装说明（首次可能需 xattr 去 quarantine）；Homebrew tap 可后续加。
- helper 的 pmset 1 会让内核 SleepDisabled=1；当会话停止时变 0。若用户自己用别的工具设置 SleepDisabled，Stamina 会接管（安装脚本先清 0，Stop 置 0）。

## 8. 构建与测试

- 工具链：CommandLineTools Swift 6.2.1；SwiftPM 6.0 manifest（swiftLanguageModes [.v5]）；目标 macOS 13+。
- swift build → .build/release/Stamina 与 StaminaHelper；scripts/bundle.sh 组装 dist/Stamina.app（Info.plist、icns、resources）、ad-hoc codesign、verify。
- --selftest：断言矩阵（1/2/3 个 IOPMAssertion）、默认值、开关、计时、持久化、低电量阈值 clamp、helper ping、LidSleepPolicy journal（含失败/恢复）。
- 实测（锁定屏幕、本机 AC 状态）：
  - /Applications/Stamina.app 启动后 pmset -g assertions 出现 Stamina 的 PreventUserIdleSystemSleep + PreventSystemSleep，无 display 断言；Stop 后消失。
  - stamina://display?value=off 加 PreventUserIdleDisplaySleep；on 移除。
  - stamina://lid?value=off 移除 PreventSystemSleep；on 加回。
  - 登录项文件与 launchctl print gui/501/com.greatyingzi.stamina.login 存在；单实例 pgrep 只有一份。
  - helper 安装需要一次管理员密码；若未批准，lid 仅靠 AC 上的 PreventSystemSleep 兜底，UI 显示 helper 未运行。
- 实测（helper 已安装，v0.1.1）：
  - Stop → SleepDisabled 0、pending 清空；Start → SleepDisabled 1、pending 写入。
  - lid:off → helper release、SleepDisabled 0；lid:on → re-acquire、1。
  - 正常 Quit / kill -9 → XPC invalidate → helper 释放最后一个 lease（日志实测）→ SleepDisabled 0；重新打开后自动 acquire → 1。
  - helper 重启 live 测试需要 root kickstart（普通用户 Operation not permitted）；但 LidSleepPolicy 的“启动见 pending 先恢复 0”已由 selftest 覆盖，pending 文件在实测中确实存在。
  - 踩坑修复：早期用 lidAcquireInFlight 门控，helper 未装时首次 acquire 挂起导致 Stop/Start 后不重取 lease；已移除门控，改为 tick/refresh 重试 + XPC 错误重置连接 + invalidation 回调清零 lidLeaseActive。

## 9. 已知限制 / v0.2 候选

- helper 安装要一次管理员批准；未安装时电池上合盖仍会睡（UI 有提示）。
- 会话活动 + lid helper 时 SleepDisabled=1 会同时阻止 Apple 菜单立即 Sleep；要立即睡眠需先 Stop 会话。
- 合盖后物理显示器自然关闭；是否锁屏完全走 macOS 的 “Require password after display is off” 规则；Stamina 不调用锁屏/强制息屏。
- 进程异常杀、helper 重启、重启机器靠 pending journal + XPC invalidate；已设计自愈。
- 无通知、热键、日程、触发器；无自动更新；无公证；未做多语言。
