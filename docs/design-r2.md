# Stamina · v0.1 设计变更 R2（合盖不休眠 + 不动屏幕/锁屏 + 个人配置为默认）

> 状态：**已确认、落地中**。本文件是 R1 设计稿（[design-v0.1.md](design-v0.1.md)）的增量变更；未提到的部分沿用 R1。
> 2026-12-27

## 1. 已确认的决定

- 名字 **Stamina**，暖咖啡色 + 中性系统底。
- v0.1 范围确认：会话开关、7 档时长、允许屏幕休眠（可切 Caffeine 模式）、右键菜单、倒计时、登录自启、启动时会话、低电量停止、合盖不休眠。
- 最低系统 **macOS 13 Ventura**；Swift + SwiftUI/AppKit，适配 26 的浅/深色。
- **个人配置成为默认**：登录自启 ON、启动时自动开始会话 ON、默认时长 ∞、允许屏幕休眠 ON；另外低电量 20% 停止 ON、菜单栏倒计时 ON、合盖不休眠 ON。
- 新增：**MacBook 合上盖子不休眠**；合盖时屏幕可以息屏/按 macOS 规则锁屏，程序不强制锁屏或息屏。
- 程序**不主动调整屏幕状态或锁屏状态**：删除 Lock Screen / Display Off 按钮；默认不加 PreventUserIdleDisplaySleep 断言。

## 2. 规则（R1 状态矩阵的 R2 版）

| 会话 | Let display sleep | Lid awake | 断言 / 机制 |
|---|---|---|---|
| 关 | 任意 | 任意 | 无；lid helper 无 lease；disablesleep=0 |
| 开 | ON（默认） | ON（默认） | PreventUserIdleSystemSleep + PreventSystemSleep + lid helper lease（pmset disablesleep=1） |
| 开 | OFF（Caffeine 模式） | ON | 上一行 + PreventUserIdleDisplaySleep |
| 开 | ON | OFF | 仅 PreventUserIdleSystemSleep（合盖按 macOS 规则睡） |
| 开 | OFF | OFF | PreventUserIdleSystemSleep + PreventUserIdleDisplaySleep |

- PreventUserIdleSystemSleep：只防“空闲”系统睡，**不防合盖**（IOKit 文档明说：lid close 仍可睡）。
- PreventSystemSleep：用户态兜底，仅交流电有效。
- **Lid helper**：根特权小 daemon 持 lease 时执行 /usr/bin/pmset -a disablesleep 1；最后一个 lease 释放/连接断开/helper 启动时发现有 pending journal → 执行 disablesleep 0。这是交流电和电池都有效的合盖防睡手段。
- helper 只在“会话中 + Lid awake 开关 ON”时持 lease；不碰显示器断言、不调用锁屏/息屏 API。

## 3. 菜单栏 & 左键面板（R2 尺寸）

- 菜单栏图标、倒计时逻辑沿用 R1。
- 面板尺寸：**336 × 444 pt**（增加一行 lid 开关）。

~~~text
┌──────────────────────────────────────────┐
│  ▣  Stamina                           ⚙   │
│     Screen off is fine. Sleep is not.    │
│                                          │
│  ┌────────────────────────────────────┐  │
│  │ ◉  Mac is awake               Stop │  │
│  │    1h left                          │  │
│  └────────────────────────────────────┘  │
│                                          │
│  KEEP AWAKE FOR          ends 14:38 · tap to restart │
│  [10m] [30m] [1h●] [2h] [4h] [8h] [∞]    │
│                                          │
│  ┌────────────────────────────────────┐  │
│  │ ☾  Let the display sleep      (ON) │  │
│  │    Screen may dim, lock and sleep. │  │
│  └────────────────────────────────────┘  │
│  ┌────────────────────────────────────┐  │
│  │ 💻 Keep awake with lid closed (ON) │  │
│  │    Lid closed: Mac stays awake.    │  │
│  └────────────────────────────────────┘  │
│                                          │
│  Screen & lock follow macOS.      Quit   │
└──────────────────────────────────────────┘
~~~

- 状态卡副标题改为短句：空闲 “Display can sleep.”；定时 “1h left”；无限 “Until you stop it”。到期时间挪到时长区右侧的 “ends 14:38 · tap to restart”。这样 336 宽度下不会截断。
- Display 行 ON 文案：“Screen may dim, lock and sleep.”；OFF：“Screen stays on — Caffeine mode.”
- Lid 行：标题 “Keep awake with lid closed”；ON 文案 “Lid closed: Mac stays awake.”；OFF “Lid close sleeps the Mac.”；helper 未运行时显示橙字 “Lid helper is not running.”（或安装错误）。
- 底部不再有 Lock Screen / Display Off；改为提示 “Screen & lock follow macOS.” + 右侧 Quit。
- 右键菜单增加可勾选的 “Keep Awake With Lid Closed”（在 “Let the Display Sleep” 下方）；其余不变。

## 4. 设置窗口（R2 尺寸 580 × 580）

- General 的 Default duration 默认 **Indefinite**。
- General 的 Launch at login 默认 ON（实现为 ~/Library/LaunchAgents 登录项，详见 architecture-v0.1.md）。
- Behavior 的 “Display & lid” 区：
  - Let the display sleep during a session — 开关 ON。
  - Keep awake with the lid closed — 开关 ON。
  - 说明：合盖时屏幕可息屏/锁屏，Mac 保持清醒；Stamina 从不强制息屏、点亮屏幕或锁屏。
  - Lid helper 状态行：checkmark “Lid helper: running” 或 warning “Lid helper: not running” + “Install lid helper…” 按钮（一次管理员批准）。
  - 安装说明：“One-time administrator approval. The helper is a small root daemon that only toggles the system sleep flag (pmset disablesleep). It never changes display or lock state.”
  - helper 错误显示橙色小字。
- Battery 区不变（默认停止阈值 20%，只在电池供电且未充电时生效）。
- 其余文案见实际 SettingsView。

## 5. 默认值（R2 最终）

| 设置 | 默认 |
|---|---|
| Launch Stamina at login | ON |
| Start a session when Stamina launches | ON |
| Default duration | ∞ (Indefinite) |
| Show remaining time in the menu bar | ON |
| Let the display sleep | ON |
| Keep awake with the lid closed | ON |
| Stop when the battery is low | ON, 20% |

## 6. 验收补充

- 会话 ON + 两开关 ON：pmset -g assertions 有 Stamina 的 PreventUserIdleSystemSleep 和 PreventSystemSleep；无 PreventUserIdleDisplaySleep。
- 会话 ON + Let display sleep OFF：出现 Stamina 的 PreventUserIdleDisplaySleep。
- 会话 ON + Lid awake OFF：没有 PreventSystemSleep；lid helper 不持 lease。
- helper 运行：会话 + lid ON 时 pmset -g 的 SleepDisabled=1（helper 持 lease）；Stop 后 SleepDisabled=0；helper 重启时 pending journal 会先恢复 0；应用崩溃/连接断开时 invalidation 释放。
- 程序没有任何锁屏/强制息屏调用。
- 合盖实际行为（物理测试）：合盖后 pmset -g log 无 Clamshell Sleep；打开盖后会话仍在（如未到期）。
