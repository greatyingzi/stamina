# Stamina · R4 统一应用框架设计规划（多模块 · 核心功能）

> 状态：**R4 草稿，待确认**。只做架构/交互规划，尚未改代码。
> 日期：2026-12-27
> 关联：[R3 充电上限](design-r3-charge-limit.md)、[architecture-v0.1.md](architecture-v0.1.md)

## 0. 结论：要重做框架吗？

**要，但不是把 v0.1.1 全部推倒重写。** 应该做一次分阶段重构：

- **要重新设计**：应用外壳（一个托盘图标 + 多模块切换）、设置窗口（改为侧栏）、状态分层（把单个 AppModel 拆成 AppShell + 各 Module）、共享特权服务（helper 从“只做 lid”扩展为版本化 v2，承接充电/风扇 SMC）。
- **可以复用**：IOPM 断言逻辑、lid helper 的 XPC lease/journal 模式、登录项 LaunchAgent、单实例、偏好持久化、URL/CLI、ad-hoc bundle 与 release/tap 流程、现有 Awake 面板的视觉和交互。
- 不重做的地方：不改成 electron/Tauri；不引入动态插件加载器；不把 Rust macfan 二进制塞进新 app。迁移是“抽模块 → 加共享 SMC → 加模块 → 发布”，不是大爆炸重写。

如果直接往当前 AppModel 里再加充电、风扇，很快会变成一个 3000 行的超级类；所以框架应在新增模块之前先升级一次。

## 1. 产品原则

1. **一个应用**：一个 app bundle、一个安装、一个托盘图标、一个设置窗口、一个 root helper、一个 release/cask。
2. **每个模块只做核心功能**：
   - 每个模块用一句话说清核心，只保留完成该核心所必需的控件与设置；
   - 不做 AlDente 的放电/校准/健康/航行模式；不做 macfan 的温度曲线/传感器图表/预设/多语言扩展；
   - 想加新功能先问“这是核心还是甜点”，甜点进 backlog，不默认进 UI。
3. **内部模块，不是外部插件**：v0.2 用编译期注册的静态模块（Module protocol + ModuleRegistry），不做第三方 SDK/动态加载；未来新增模块=加一个目录+注册一行。
4. **共享特权层**：所有 root 操作（pmset、充电 CH0B、风扇 SMC）都走同一个 StaminaHelper；模块不各自装 daemon、不各自弹 sudo。
5. **故障回退**：每个模块的原因（充电停充、lid disablesleep、风扇手动转速）用 pending journal + XPC lease，连接断开/helper 重启/App 退出都恢复无害默认（充电允许、允许睡、风扇 Auto）。

## 2. 模块地图与核心范围（v0.2）

| 模块 | 一句话核心 | v0.2 保留 | 暂不纳入 |
|---|---|---|---|
| Awake | 让屏幕可睡、Mac 不睡（含合盖） | 会话开关、7 档时长、allow display sleep、lid awake、低电量停止、倒计时、登录自启/启动会话、右键菜单 | 日程、触发器、热键、通知、自定义图标 |
| Charging | 插电时把电池维持 80–85% 健康带 | Limit charging 开关；stop **85%**；resume **80%**；状态；helper 告警；AlDente 冲突提示 | 放电、校准、健康度报告、航行/高温保护、定时 |
| Fans (macfan) | 读风扇、Auto / 手动目标转速 | 当前 RPM/模式；Auto；Manual target RPM（全部风扇，夹紧 min/max）；写后读回校验 | 温度图表、曲线、预设、菜单栏显示温度、语言选项、启动时恢复上一个转速 |
| General | 应用级开关与信息 | 登录自启、helper 版本/状态、版本、Quit | 更新器、诊断面板（除已有 CLI） |
| About | 版本、GitHub、MIT | 同 v0.1.1 | — |

- Awake 现有全部个人默认不变（登录自启 ON、启动会话 ON、∞、允许息屏 ON、合盖休眠 ON、20% 低电停）。
- Charging 默认：Limit ON，stop **85%**，resume **80%**（滞回 5）。
- Fans 默认：Auto（系统控制）；手动转速只在运行时生效，退出/重启/sleep 后回到 system Auto。

## 3. 外壳与 UI

### 3.1 托盘与弹出面板：一个图标 + 模块切换

- 仍是单个 NSStatusItem；菜单栏图标沿用 Stamina 杯形模板（空闲/工作态区分可保留），只有 Awake 激活且开启倒计时时，标题才显示时间/∞。
- 左键弹出面板：顶部一行模块切换器（三格图标 + 齿轮）：
  - Awake（cup / cup.fill）
  - Charging（bolt.battery / battery.75）
  - Fans（fan / fan.fill）
  - 当前选中的模块内容替换显示；默认 Awake；不持久化选择。
- **Awake 面板**：基本沿用 v0.1.1 的 336×444 面板（状态卡、时长 chips、display sleep、lid awake、footer）。
- **Charging 面板**（紧凑，约 336×260）：状态行（Battery 82% · Holding · limit 85%）、Limit 开关、Stop 85% / Resume 80% 两个 stepper/picker、helper 状态；详细说明在 Settings→Charging。
- **Fans 面板**（紧凑，约 336×300）：当前各风扇 RPM + 模式；Auto / Manual 切换（segmented）；Manual 时一个 target RPM slider + Apply + 读回状态；min/max 范围标注；没有温度。
- Footer（保留）：“Screen & lock follow macOS.” + Quit；Charging/Fans 面板底部可显示各自 helper 状态。
- 右键菜单按模块分组子菜单（避免一长串）：
  - Keep Awake ▸ Start/Stop、durations、Let the Display Sleep、Keep Awake With Lid Closed
  - Charging ▸ Limit On/Off、Hold now、Charge now
  - Fans ▸ Auto、Set speed…
  - Settings…、About、Quit

### 3.2 设置窗口：侧栏 + 模块页

- 替换当前 580×580 的 TabView；窗口约 **720×560**，左侧 sidebar：
  - General
  - Awake
  - Charging
  - Fans
  - About
- 右侧 grouped Form，沿用 v0.1 视觉 token/样式；每个模块页只放自己的核心设置 + 状态 + helper 提示。
- 迁移现有设置：
  - General：Launch Stamina at login；helper 版本/更新按钮；版本。
  - Awake：Start a session when Stamina launches、default duration、show countdown、allow display sleep、lid awake、low battery、helper/helper reinstall？
  - Charging：limit 开关、stop/resume、状态、AlDente 警告、helper 版本要求。
  - Fans：Auto/Manual、target、当前 fan 列表、min/max、helper 状态。
  - About：同 v0.1.1。

### 3.3 模块页面/面板的实现形态

- 每个模块实现相同的接口（概念示意，具体命名实现时定）：

~~~swift
protocol StaminaModule {
    var id: ModuleID { get }
    var title: String { get }
    var symbolName: String { get }
    func makePopoverPanel() -> AnyView
    func makeSettingsPage() -> AnyView
}

@MainActor final class ModuleRegistry {
    let modules: [StaminaModule]   // 静态数组：Awake, Charging, Fans
    @Published var selected: ModuleID = .awake
}
~~~

- 模块的模型：AwakeModule（现有 AppModel 中的会话/setting 部分）、ChargeModule、FanModule；每个 @MainActor ObservableObject，独立 timer/刷新；互不直接引用。
- 共享服务通过 AppShell 注入：HelperClient、SMCClient（由 helper 转发）、BatteryMonitor、SettingsStore（按模块命名空间）、LoginItemManager、ModuleRegistry。

## 4. 架构分层

~~~text
┌──────────────────────────── Stamina.app (Swift/SwiftUI) ───────────────────────┐
│ AppShell (NSStatusItem / NSPopover / SettingsWindow / ModuleRegistry)        │
│   ├─ AwakeModule  (PowerAssertionController, SessionModel, Awake views)     │
│   ├─ ChargeModule (ChargeController: 85/80 hysteresis, Charge views)        │
│   └─ FanModule    (FanController: rpm/mode/manual, Fan views)               │
│ SharedServices: HelperClient(XPC), BatteryMonitor, SettingsStore, LoginItem │
└──────────────────────────────────────┬──────────────────────────────────────┘
                                       │ versioned XPC (protocol v2)
┌──────────────────────────────────────▼──────────────────────────────────────┐
│ StaminaHelper (root LaunchDaemon, /Library/PrivilegedHelperTools or app bundle) │
│   ├─ LidService     pmset -a disablesleep 1/0 + pending journal             │
│   ├─ ChargeService  AppleSMC CH0B 00/02 + readback + pending journal        │
│   ├─ FanService     AppleSMC fan keys read/write + clamp + readback         │
│   └─ SMCClient      open AppleSMC; read/write byte keys with type info      │
└─────────────────────────────────────────────────────────────────────────────┘
~~~

- **版本握手**：helper 增加 protocolVersion (2) + capabilities 位图；app 启动先查询。v1 helper：Awake 继续工作；Charging/Fans 显示 “Helper needs update — Reinstall helper…”；不崩溃。
- **单一 helper**：仍用原 label com.greatyingzi.stamina.helper、原 Mach service；升级时 bootout 旧 daemon → 写新 plist → bootstrap；pending journal 存在时新 helper 先恢复各域默认。
- **SMC 服务**（本机验证优先）：
  - 充电：CH0B (ui8) 00=allow / 02=inhibit；写后 readback；可选 CH0C 双保险；失败回滚 00。
  - 风扇：复用 macfan-rs 的 SMC key 表/selector 逻辑（F0Ac 当前、F0Mn/F0Mx 范围、F0Md 模式、F0Tg 目标等，以核对源码为准）；写后读回校验；失败回滚 Auto。
  - CH0B / 风扇键按机型键表 gate；不存在/不可写 → 模块显示 unsupported，保持默认状态。
- **充电控制器**（ChargeModule）：
  - 每 15s 读电池（IOKit），AC+ON+运行中生效；>=85 停充、<=80 复充、中间滞回；离电允许。
  - 退出/崩溃/helper 重启 → allow（helper lease 失效/pending 恢复）。
- **Lid 现有逻辑**不动；若是同一 XPC 连接，lid lease 与 charge lease 独立。
- **Fans**：写速度在 helper；app 只发 target；默认 Auto；退出/重启/sleep 后 OS 会回到 Auto；v0.2 不提供 restore-at-launch。
- **优先级**：Awake 与 Charging 的断言不能互相干扰；即使 Stopped Awake 会话，Charging 仍然有效（独立于会话，因为电池保护不依赖 keep-awake）。

## 5. 迁移阶段（每阶段可单独验收/回退）

### P0 · SMC spike（不改产品代码）
- 先退出/停用 AlDente 的充电控制（它当前在运行，必须避免抢键）。
- 用小程序以 ui8 读取 CH0B（解释 rsmc 的 no data），逐步：读当前值 → 写 02 → readback → 看 IsCharging/pmset → 写 00 → 恢复。
- 同时读 fan 键（F0Ac/F0Mn/F0Mx/F0Md/F0Tg）与 macfan CLI 对照；只读、不写。
- 结论：通过才进入 P2；不通过则充电模块设计回退。

### P1 · 框架外壳重构（不新增功能）
- Module protocol + ModuleRegistry；把现有 AppModel 拆出 AwakeModule/AppShell/共享 HelperClient；保留原 defaults 键与行为。
- 状态栏弹出面板加模块切换；Settings 改侧栏（General/Awake/About，Charging/Fans 暂为空占位）。
- 验证：v0.1.1 的开关/计时/lid/登录项/断言矩阵/默认值完全一致；selftest 全过。此阶段可先发内测或继续。

### P2 · helper v2 + Charging 模块（核心）
- 版本握手；StaminaHelper v2：SMCClient + ChargeService + pending journal；app 安装/升级 helper 提示 + 重装（一次管理员密码）。
- ChargingController + Charging panel + Charging settings（85/80）。
- AlDente 冲突告警（检测运行/helper 存在）；测试前停 AlDente 充电限制。
- 实测：85% 停充 readback；<=80% 复充；Quit/kill -9/helper 重启恢复 allow；on battery allow；Limit OFF allow；v0.1 回归。

### P3 · Fans 模块（核心）
- 把 macfan 的核心 SMC 风扇逻辑移植到 Swift helper（不嵌入 Rust 二进制；macfan 源码作为 key 表/语义参考）；与 macfan CLI 同机对照（读值一致、set/Auto 后 SMC 读回一致）。
- FanModule UI：popover 面板 + 设置页；Auto / Manual target RPM（全部风扇，clamp 各 fan min/max）。
- 不做温度/预设/曲线/语言。
- 验收：auto → manual → auto；退出/重启回 Auto；读回校验；SMC 失败回滚。

### P4 · 发布 v0.2.0
- README/架构/R4 文档更新；统一应用发布说明；v0.2.0 tag + release zip；Homebrew cask sync（版本 0.2.0）；依赖更新；
- macfan / old Stamina 保留兼容 → 迁移说明（macfan 继续可用；统一应用今后承接）。

### P5 · 可选：改名 / bundle ID 迁移
- 若最终不用 Stamina 名字：新 bundle id + 首次启动迁移 old defaults / 旧 LaunchAgent 清理 / 旧 helper label bootout + 新 helper 安装。此项会触碰用户数据路径，单独做并给回滚。

## 6. 复用 vs 重做

| 领域 | 处理 |
|---|---|
| IOPM 断言（idle/display/PreventSystemSleep） | 复用；封成 AwakeModule 的 PowerAssertionController |
| lid helper lease/journal/XPC/安装脚本 | 复用；扩展为 v2 共享 helper |
| 登录 Agent / 单实例 / URL scheme / CLI | 复用；URL 前缀沿用 stamina://（未来可加模块子域） |
| 设置默认值键 | 保留现有键（allowDisplaySleep、lid…）；新模块用新命名空间（charging.*、fans.*） |
| AppModel | 拆成 AppShell + AwakeModule + 共享 services；不保留超级类 |
| MenuBarView / SettingsView | 重写为壳 + module views；Awake 视觉复用 |
| macfan Rust SMC/CLI | 仅作为参考/ parity oracle；把核心风扇 SMC 读写移植到 Swift helper；macfan 仓库继续存在但不再新增 UI 功能 |
| macfan 温度/预设/语言 | v0.2 不纳入；未来按“核心-only”再议 |

## 7. 风险与缓解

1. **helper/app 版本错配**：v2 握手 + capabilities；旧 helper 时禁用新模块并提示升级，不崩。
2. **SMC 键因机型/固件不同**：键表 gate + readback + fail closed + 先 M1 Pro 验证；不支持就显示 unsupported。
3. **AlDente 抢 CH0B**：实现与测试前停掉 AlDente 充电控制；UI 橙色告警；只留一个写入者。
4. **拆 AppModel 造成回归**：P1 纯移动，不改 defaults 键/时序；每步跑 selftest + pmset 断言矩阵。
5. **风扇写入 root 权限 / 模型差异**：统一 helper 已有 root；clamp + readback；失败回 Auto；用 macfan CLI 对照验证。
6. **UI 变复杂**：模块切换只显示一个模块内容；设置侧栏；不把多个面板堆在同一个 popover。
7. **命名/bundle 迁移丢失数据**：先保留 Stamina/现 bundle id/现 helper label；改名放 P5 单独做。

## 8. 待你确认（本轮）

1. **产品名/仓库**：统一应用继续叫 **Stamina**、沿用 greatyingzi/stamina 仓库和 com.greatyingzi.stamina bundle id 吗？（先不改名最省事；想改名就放最后专门迁移）
2. **AlDente**：充电上限迁到 Stamina 后，是否同意先退出/停用 AlDente 的充电限制（甚至卸载），让 Stamina 独占 CH0B？
3. **Fans 核心范围**：只做 “当前 RPM + Auto + 手动目标 RPM（全部风扇，clamp）”——不做温度/预设/曲线/启动恢复，OK 吗？
4. **Charging 默认**：Limit ON / stop 85% / resume 80%，OK 吗？
5. **退出语义**：Stamina 退出/崩溃 → 充电恢复正常、风扇回 Auto、lid 回允许睡（建议），OK 吗？
6. **helper v2**：接受升级时再弹一次管理员密码框，然后按 P0→P4 分阶段推进；还是想先只看方案不动代码？
