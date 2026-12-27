# Stamina · v0.1 产品与 UI 设计

> 状态：**R1 历史稿（已确认）；R2 变更见 [design-r2.md](design-r2.md)**。
> 工作名：**Stamina** — 咖啡因减半：屏幕可以睡，Mac 不休眠。
> 日期：2026-12-27

## 0. 为什么值得自己做

已有同类：Amphetamine（免费、功能很多）、KeepingYouAwake（把“Allow the display to sleep”藏在 Advanced 设置里）、老牌 Caffeine（默认让**屏幕也**常亮）。但它们都偏向“通用防睡眠”或功能大而全。

Stamina 的差异不是堆功能，而是把一个具体诉求做到位：

- **默认主行为：允许息屏、允许锁屏，只阻止空闲休眠**（经典 Caffeine 恰好相反：屏幕也不睡）。
- 面板只放 4 件事：开/关、时长、是否允许息屏、锁屏/立即息屏。
- 一个开关即可切到“经典 Caffeine 模式”（不允许息屏），同一个 App 两种性格。
- 原生、轻、无特权 helper、无遥测、MIT 开源。
- 不做“另一个 Amphetamine”：v0.1 不碰触发器、日程、热键、合盖不休眠。

## 1. 设计原则

1. **一屏一焦点**：弹窗里唯一的视觉主角是状态卡——现在到底“睡不睡”。
2. **默认即正确**：允许屏幕休眠默认 ON；锁屏从不被 Stamina 阻止。
3. **设置收在设置里**：弹窗只放高频 4 件事，不把偏好项铺满面板。
4. **状态三重编码**：图标形状（空杯/满杯）+ 文字 + 颜色，不只靠颜色。
5. **克制**：不碰合盖休眠、不碰手动 Sleep；优先级低于系统电源设置。
6. **原生感**：SF 字体、系统颜色/材质、浅/深色自适应、键盘可达、VoiceOver 有标签。

## 2. 功能范围

### v0.1（P0）
- 会话开/关（Start / Stop / Toggle）。
- 7 档时长：10m · 30m · 1h · 2h · 4h · 8h · ∞；会话中点击可重置计时。
- 允许屏幕休眠开关（默认 ON）；OFF 时额外持有显示器断言（Caffeine 模式）。
- 菜单栏图标状态切换；可选在菜单栏显示剩余时间。
- 左键：弹出面板；右键：上下文菜单。
- 快捷按钮：Lock Screen（按系统方式锁屏）、Display Off（立即息屏）、Quit。
- 设置：登录时启动、启动时自动开始会话、默认时长、菜单栏倒计时、低电量自动停止 + 阈值。
- 设置持久化；退出/崩溃后断言自动释放（恢复系统默认）。
- 无特权 helper、无遥测、无账号；MIT。

### v0.2 / 候选（本轮不做）
- 会话结束/低电量停止的通知。
- 全局热键。
- 定时计划（如工作日 9:00–18:00）。
- 触发器（某个 App 运行、接电源、外接显示器、Wi-Fi……）。
- 合盖不休眠（需 pmset disablesleep / 管理员授权）。
- 自定义菜单栏图标、多语言、自动更新。

### 非目标
- 电池充电管理、补齐“屏幕永远常亮”为主卖点、Windows/Linux 版本。

## 3. 状态与行为（功能逻辑）

### 3.1 会话状态机

~~~text
        Start / 点击时长 / 启动时自动开始
 Idle ─────────────────────────────────▶ Active (timed | indefinite)
   ▲                                         │
   └──────────── 到期 / 点 Stop / 低电量 ──────┘
   ▲                                         │
   └──────────── 退出 App / 崩溃（断言释放）──┘
~~~

- 计时用**绝对结束时间（endDate）**，不是累加秒数；到期即停。
- 会话中点击时长 chip / 右键时长：以新时长从现在重新计时。
- 低电量停止：仅在**电池供电、未充电、电量 ≤ 阈值**时触发；接电时不触发。
- 设置改动实时生效；切换“允许屏幕休眠”时立即换断言，不必重启会话。
- 会话状态不跨重启恢复；“启动时自动开始会话”负责重启后自动开启。

### 3.2 断言矩阵（这是整个 App 的核心，必须准确）

| 会话 | 允许屏幕休眠 | 持有的 IOPMAssertion |
|---|---|---|
| 关闭 | 任意 | 无 |
| 开启 | ON（默认） | PreventUserIdleSystemSleep |
| 开启 | OFF（Caffeine 模式） | PreventUserIdleSystemSleep + PreventUserIdleDisplaySleep |

- 只持有 **PreventUserIdleSystemSleep** 时：屏幕照常按系统设置变暗、锁屏、息屏；主机不因空闲休眠。
- 不持有 **PreventUserIdleDisplaySleep** 时：允许有效。
- 断言不阻断：Apple 菜单“睡眠”、合盖、手动立即睡眠。
- 进程退出/崩溃：系统自动释放断言，Mac 回到默认行为。

## 4. 菜单栏图标

| 状态 | 图标 | 标题文字（仅当“在菜单栏显示剩余时间”= ON） | Tooltip |
|---|---|---|---|
| 空闲 | 空心咖啡杯（SF Symbol cup.and.saucer，template） | 无 | Stamina — idle |
| 会话中·定时 | 实心杯（cup.and.saucer.fill） | 1h 58m（<1h: 59m；<1m: 59s；∞ 会话: ∞） | Stamina — keeping the Mac awake |
| 会话中·无限 | 实心杯 | ∞ | Stamina — keeping the Mac awake |

- 图标是 template image，自动适配深浅菜单栏；不自定义彩色。
- countdown 用等宽数字、12pt semibold；三态文字与图标一起变化，关闭倒计时显示则只留图标。
- 左键 → 打开/关闭弹出面板；右键 → 上下文菜单。面板自动关闭不影响会话。

## 5. 左键弹出面板（核心界面）

**尺寸：336 × 384 pt**，内容 padding 18，section 间距 14。系统 popover 外壳（圆角 14、带小三角）；背景 = 系统 windowBackgroundColor + 左上角焦糖色 16% → 透明渐变。

~~~text
┌──────────────────────────────────────────┐
│  ▣  Stamina                           ⚙   │
│     Screen off is fine. Sleep is not.    │
│                                          │
│  ┌────────────────────────────────────┐  │
│  │ ◉  Mac is awake               Stop │  │
│  │    Ends 13:42 · 1h 58m left     │  │
│  └────────────────────────────────────┘  │
│                                          │
│  KEEP AWAKE FOR                 tap to restart │
│  [10m] [30m] [1h●] [2h] [4h] [8h] [∞]    │
│                                          │
│  ┌────────────────────────────────────┐  │
│  │ ☾  Let the display sleep      (ON) │  │
│  │    Screen may dim, lock and turn off. │
│  └────────────────────────────────────┘  │
│                                          │
│  [Lock Screen] [Display Off]      Quit   │
└──────────────────────────────────────────┘
~~~

### 5.1 头部（header）
- 左边：App 标记 40 × 40（圆角 11，焦糖→咖啡渐变，奶油色咖啡杯），阴影极轻。
- 中间：标题 Stamina，20pt bold rounded；副标题 “Screen off is fine. Sleep is not.”，11.5pt secondary，单行。
- 右边：齿轮按钮 28 × 28，圆角 8；默认背景 primary 6%，按下 14%；图标 SF gearshape 14 medium，secondary。
- 间距：logo 与文字 11；文字与按钮 8 以上。

### 5.2 状态卡（唯一主角）
- 容器：padding 14，圆角 18；HStack 间距 12。
- 左：46 × 46 圆形图标底；空闲 → primary 6%，moon.zzz.fill secondary；活动 → 白 18%，cup.and.saucer.fill 白。
- 中：主标题 16pt semibold；副标题 12pt。
  - 空闲：“Normal sleep” / “Display and Mac can sleep.”
  - 定时：“Mac is awake” / “Ends {time} · {countdown} left”
  - 无限：“Mac is awake” / “Until you stop it”
- 右：按钮 13pt semibold，h-padding 14 / v-padding 7，Capsule。
  - 空闲：背景焦糖强色 #9A4F27，白字 “Start”。
  - 活动：背景白 92%，espresso 字 “Stop”。
- 空闲卡：primary 6% 底 + primary 6% 1px 描边 + 深色主文字；
- 活动卡：渐变 **#B05A28 → #63331B**（top-leading → bottom-trailing），白色主文字，白色 92% 副文字，白 16% 1px 描边。改用更深的渐变是为了让白字对比度 ≥ 4.5。

### 5.3 时长 chips
- 标题：“KEEP AWAKE FOR” 10.5pt semibold，字距 1.2，secondary；右侧活动时出现 “tap to restart” 10pt secondary。
- 7 个等宽 chip 一行，间距 6；高 30，圆角 8，12pt rounded semibold。
  - 未选中：primary 7% 底，主文字 85%。
  - 选中（当前会话时长）：#9A4F27 底，白字。
  - hover / pressed：轻微 opacity（实现阶段用原生按压态）。
- 点击任意 chip：空闲 → 用该时长开始；活动 → 重置为此时长。无限用 “∞” 字符。

### 5.4 允许屏幕休眠行
- 容器：padding 10，圆角 13，primary 4% 底；HStack 间距 10。
- 左：30 × 30 圆角 9 图标底，焦糖 14% = #C06B32；moon.fill 13pt。
- 中：标题 13pt medium “Let the display sleep”；说明 11pt secondary：
  - ON：“Screen may dim, lock and turn off.”
  - OFF：“Screen stays on — Caffeine mode.”
- 右：原生小开关（31 × 19 视觉），tint = 焦糖 #C06B32。
- 状态即开关：不需要额外“锁屏”开关——锁屏永不被 Stamina 阻止，随系统设置。

### 5.5 底部按钮
- “Lock Screen” 与 “Display Off”：圆角 9，padding h10 / v7，primary 6% 底；icon 11pt semibold + 文字 11.5pt medium，primary 82%。
- 最右 “Quit”：无底色文字按钮，11.5pt secondary；与左边按钮间至少 4 的弹性间距。
- 两个按钮均为即点即用，不改变会话状态。

### 5.6 面板状态
1. **空闲**：灰卡 + moon.zzz + “Start”；chip 全未选。
2. **定时中**：渐变卡 + 倒计时 + “Stop”；选中 chip 高亮。
3. **无限中**：渐变卡 + “Until you stop it”；∞ chip 高亮。
4. **屏幕常亮模式**：渐变卡不变；display 行说明变成 “Screen stays on — Caffeine mode.”，开关为 OFF（暗示）。

## 6. 右键上下文菜单

~~~text
Stop Keeping Awake                  ← 空闲时为 Start Keeping Awake
Keep Awake For ▸  [10m 30m 1h✓ 2h 4h 8h ∞]
────────────────────────────
✓ Let the Display Sleep
────────────────────────────
Settings…                       ⌘,
About Stamina
Quit Stamina                      ⌘Q
~~~

- 第一项动态（开始/停止），随时反映当前会话状态；会话中当前时长在子菜单打勾。
- “Let the Display Sleep” 为可勾选项，对应 allowDisplaySleep。
- Settings… 打开设置并聚焦 General（About Stamina 打开 About tab）。
- 所有项目 default target 为 App 自己的 controller，无外部依赖。

## 7. 设置窗口

**窗口：580 × 520 pt**，标题 “Stamina Settings”，3 个 tab：General · Behavior · About。采用 macOS 分组表单（grouped Form）外观，浅/深色自适应。

### 7.1 General

- **Startup**
  - Launch Stamina at login — 开关，默认 OFF；使用 SMAppService；状态 requiresApproval 时下方橙色小字“Approve Stamina in System Settings › General › Login Items.”；未安装在 /Applications 时提示。
  - Start a session when Stamina launches — 开关，默认 OFF；文案解释使用默认时长、包括登录启动时。
- **Menu bar**
  - Show remaining time in the menu bar — 开关，默认 ON。
- **Default session**
  - Default duration — 下拉 Picker：10m / 30m / 1h / 2h / 4h / 8h / Indefinite，默认 1h。
  - 说明：Start、菜单栏和“启动时自动开始会话”都用这个时长。

### 7.2 Behavior

- **Display**
  - Let the display sleep during a session — 开关，默认 ON。
  - 说明：“Stamina blocks only idle system sleep; the screen keeps its normal display-sleep and lock-screen schedule. Turn this off to keep the display awake like classic Caffeine.”
- **Battery**
  - Stop when the battery is low — 开关，默认 ON。
  - Stop at — 20%（默认），Slider 5–80%，步进 5；右侧显示“Battery: 91% · charging / on battery”小字。
  - 说明：只在电池供电、未充电时生效。
- **Good to know**
  - 退出或崩溃后断言自动释放，Mac 回到默认睡眠行为。
  - 合盖、Apple 菜单“睡眠”仍会睡眠。
  - 无特权 helper、无数据收集、无账号。

### 7.3 About

- Stamina 标记 86 × 86；
- 标题 Stamina 28pt bold rounded；Version 0.1.0 secondary；
- Tagline “The screen can rest. The Mac stays awake.”；
- 链接行：GitHub · MIT License；
- “Open source · No telemetry · No accounts”；
- 底部 Quit Stamina 按钮（bordered）。

## 8. 首次启动与默认值

- 无欢迎窗口/向导，安装打开即看到菜单栏图标；左键弹出面板。
- 默认值：允许屏幕休眠 ON；默认时长 1h；菜单栏显示剩余时间 ON；启动时自动开始 OFF；登录时启动 OFF；低电量停止 ON、阈值 20%。
- 你的使用配置（推荐，可在安装后一键设置）：
  - 登录时启动 ON
  - 启动时自动开始会话 ON
  - 默认时长 = ∞
  - 允许屏幕休眠 ON
  → 结果：登录后自动保持主机不休眠；屏幕照常按系统设置息屏/锁屏。

## 9. 视觉规范

| Token | 浅色 | 深色 | 用途 |
|---|---|---|---|
| Accent / caramel | #C06B32 | #C06B32 | 图标底、开关 tint |
| Accent strong | #9A4F27 | #9A4F27 | 选中 chip、Start 按钮 |
| Active gradient top | #B05A28 | #B05A28 | 活动卡 |
| Active gradient bottom | #63331B | #63331B | 活动卡 |
| Cream | #FAF0DE | #FAF0DE | logo 杯形、白字替代 |
| Espresso | #3B2417 | #3B2417 | 活动卡上的 Stop 文字 |
| Window surface | 系统 windowBackgroundColor | 同左 | 面板/窗口底 |
| Primary text | 系统 labelColor | 同左 | 主文字 |
| Secondary text | 系统 secondaryLabelColor | 同左 | 说明 |
| Fill 6% / 7% | labelColor @ 6–7% | 同左 | 卡片、chip、按钮底 |
| Border active | white @ 16% | 白 16% | 活动卡描边 |
| Section label | secondaryLabel, 10.5pt, tracking 1.2 | 同左 | KEEP AWAKE FOR |

- **字体**：SF Pro / 系统字体。标题 20 bold rounded；状态 16 semibold；正文 13；说明 11–12；chips 12 semibold rounded；无自定义字体。
- **间距**：8pt 栅格：面板 padding 18，section 14，组件间 8–12，内边距 10–14。
- **圆角**：logo 27%（40 → 11）；状态卡 18；display 行 13；chip 8；小按钮 8–9；大按钮 Capsule。
- **阴影**：只用 logo 的极轻阴影；状态卡不用阴影，用渐变+描边分层；窗口用系统阴影。
- **动效**：切换会话 120–180ms（渐变/状态文字淡入）；chip 选中 120ms；popover 用系统默认；无弹跳/无闪烁。
- **无障碍**：状态不只靠颜色；图按钮有 help/accessibilityLabel；开关有标签；色亮对比度活动卡白字 ≥4.5:1；深色模式所有 fill 用 labelColor 动态色。
- **不采用**：玻璃拟态/强发光/霓虹/渐变边框；保持 macOS 原生克制。

## 10. 待你确认（评审点）

- [ ] 名字用 **Stamina** 可以吗？（备选：Siesta / ScreenNap；App Store 目前没有同名 Mac 工具，GitHub 仓库名可用）
- [ ] 气质：**暖咖啡色 + 中性底**（本稿）还是偏冷色/更极简？
- [ ] 默认行为：允许屏幕休眠 ON、默认时长 1h、登录自启 OFF、启动自启 OFF、低电量 20% 停止——OK 吗？
- [ ] v0.1 范围是否认可？尤其：保留“允许屏幕休眠”开关（可切 Caffeine 模式）、锁屏/立即息屏按钮、低电量停止；不做通知/热键/日程/触发器/合盖。
- [ ] 最低系统：macOS 13 Ventura 起步是否 OK？（采用 Swift + SwiftUI/AppKit，工具链是现成 Swift 6.2）
- [ ] 默认区“你的配置”是否按推荐方式（登录自启 + 启动时会话 + ∞ + 允许息屏）帮你设好？
- [ ] UI 稿（docs/ui-mockup.html + 截图）逐项有没有想改的布局/文案/颜色？

## 11. 验收标准（定稿后实现时逐条核对）

1. 打开会话且允许屏幕休眠 ON：pmset -g assertions 出现 Stamina 的 PreventUserIdleSystemSleep；**没有** PreventUserIdleDisplaySleep。
2. 关闭“允许屏幕休眠”：出现 PreventUserIdleDisplaySleep；关闭会话两者都消失。
3. 定时会话到期自动停止并释放断言；无限会话不自动停。
4. 菜单栏图标、倒计时、tooltip 三态正确；关闭倒计时后只留图标。
5. 设置重启后保留；登录自启 / 启动时会话按开关生效。
6. 低电量停止：仅电池供电、未充电、低于阈值时停止。
7. 点击任一时长 chip 会开始/重置计时；右键菜单和按钮与面板一致。
8. 浅色/深色都清晰可读； VoiceOver 能读出图标和开关。
9. 无 Dock 图标（LSUIElement）；无特权 helper；退出后断言消失。
10. 所有界面尺寸/间距/文案与本设计稿对应。
