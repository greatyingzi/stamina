# Stamina · R3 充电上限（Charge Limit）设计规划

> 状态：**R3 草稿，待确认**。只做调研 + 设计，尚未改代码。
> 日期：2026-12-27
> **更新（按用户确认）**：默认 stop **85%** / resume **80%**；每个模块只做核心功能；并入统一应用框架（见 [design-r4-unified-app.md](design-r4-unified-app.md)）；设置 UI 位置由独立 tab 改为统一应用的 Settings 侧栏。
>
> **实现补充（2026-12-27，Tahoe 固件）**：下文关于 CH0B/CH0C 的调研假设在这台机器上不成立：枚举 SMC 键后没有 CH0B、CH0C、CHTE（keyInfo result=132），但有 **bfF0 / bfD0 / bfE0**（固件托管充电上限，macOS 26/27-era 固件）。实现改为按 SMC 键存在性自动选择：bfF0/bfD0/bfE0 → firmware-managed（upper=85 / lower=80，激活 0x02，写入顺序 00 → upper → lower → 02）；否则 CHTE（Tahoe）；否则 CH0B/CH0C（经典）。详见 architecture-v0.2.md 与 README。

## 0. 目的

Stamina v0.1 解决“长期后台跑 Agent 时电脑不睡”。下一步是让这台长期插电的 MacBook 不吃满 100% 一整天：

- 插电时，充到 **85%** 左右就停充，掉到 **80%** 以下再恢复充电；在 80–85% 之间保持当前状态（滞回，避免反复开关）。
- 不追求“放电到 X”“电池校准”“健康报告”——v0.2 只做充电上限。

## 1. 本机可行性预调研（只读）

本机 MacBookPro18,3（M1 Pro，macOS 26.7.5）现状：

- AC 供电，电池 100%，AppleSmartBattery 的 IsCharging = No。
- **AlDente 已安装并在运行**：/Applications/AlDente.app；root helper /Library/PrivilegedHelperTools/com.apphousekitchen.aldente-pro.helper + 对应 LaunchDaemon；登录项包含 AlDente。
- AlDente 偏好：chargeVal = 80、launchAtLogin = 1、sailingMode = 0、automaticDischarge = 0 等。电池当前 100%，所以 **AlDente 的 80 限制此刻看起来并未生效**（可能是开关未开/未激活/仅显示默认值）。
- 开源项目 actuallymentor/battery（Apple Silicon）用 AppleSMC 的 **CH0B / CH0C**：停充写 **02**，恢复写 **00**；CHTE 为旧机型 fallback；CH0I 是“断开适配器/强制放电”，v0.2 不用。
- 我们现有的 rsmc 工具在这台机器上读 CH0B / CH0C 返回 no data（key info data_size = 0），而读 ACLC、CH0D、CH0E、CH0R 正常。AlDente 的 helper 能读写它们，所以更像是 rsmc 对这类键的读取实现问题，而不是键不存在；仍需 spike 验证。

### 1.1 AlDente 调研（比黑盒逆向更直接：它是开源的）

仓库：AppHouseKitchen/AlDente-Battery_Care_and_Monitoring（latest commit b6160f2, 2026-12-01）。本机装的是 AlDente Pro（bundle id com.apphousekitchen.aldente-pro，Team 3WVC84GB99），helper 名为 com.apphousekitchen.aldente-pro.helper；源码版本与其算法对照可信，但 Pro 二进制可能略有差异。

关键代码（AlDente/Helper.swift）：

~~~swift
func enableCharging() {
    if(appleSilicon!) { SMCWriteByte(key: "CH0B", value: 00) }
    SMCWriteByte(key: "CH0B", value: 00)
}

func disableCharging() {
    if(appleSilicon!) { SMCWriteByte(key: "CH0B", value: 02) }
    SMCWriteByte(key: "CH0B", value: 02)
}

func checkCharging() {
    Helper.instance.SMCReadUInt32(key: "CH0B") { value in
        self.chargeInhibited = !(value == 00)
    }
}
~~~

结论：

- **Apple Silicon（包括这台 M1 Pro）只看 CH0B 就够**：写 00 = 允许充电，写 02 = 停充；读回 00 表示未抑制。AlDente 并未写 CH0C。battery.sh 同时写 CH0B/CH0C 是为了可靠性，不是必需。
- helper 侧的 SMC 写法：SMCKit.getKey(key, type: UInt8) → 取 DataTypes.UInt8 的 key；SMCKit.writeData(key, data: 1 字节 value)（其余 31 字节补 0）→ dataSize=1。也就是说 CH0B 在这个机型上是 1 字节 ui8 键。
- helper 的 XPC 协议（开源版本）：getVersion、setSMCByte(key,value)、readSMCByte、readSMCUInt32、createAssertion、releaseAssertion、setResetVal。客户端校验用代码签名 requirement（identifier com.apphousekitchen.aldente-pro + Team OU 3WVC84GB99）。我们不必去调用它的 helper；知道机制后在自己的 StaminaHelper 里实现更干净。
- AlDente 还有 sleep 相关开关（sleepInhibitCharge、completelyDisableSleep 等）；如果迁移充电上限，建议同时退出/禁用 AlDente，以免它继续写 CH0B 或加睡眠断言。
- **冲突是真实的**：两个进程都写 CH0B，最后写的赢。Stamina 做充电上限时，需保证只有一个控制者（见第 5 节待确认）。

## 2. 功能与交互设计

### 2.1 设置窗口增加第 4 个 tab：Charging

Tabs：General · Behavior · Charging · About（新增 Charging，图标用 battery.75 / bolt.battery）。

Charging 页（目标 580 × 580 窗口内，grouped Form 风格）：

~~~text
┌ Charging ────────────────────────────────┐
│                                          │
│  ┌─────────── Charge limit ───────────┐  │
│  │ Limit charging                  (ON)│  │
│  │ Keep the battery in a healthy band  │  │
│  │ while plugged in.                   │  │
│  └─────────────────────────────────────┘  │
│  ┌─────────── Battery band ───────────┐  │
│  │ Stop charging at             85% ▾  │  │
│  │ Resume charging below        80% ▾  │  │
│  │ Range: stop 50–95, resume 40–(stop−5) │
│  └─────────────────────────────────────┘  │
│  ┌─────────── Status ─────────────────┐  │
│  │ [bolt] Battery 82% · Holding (85%) │  │
│  │ Charging paused; resumes below 80%. │  │
│  └─────────────────────────────────────┘  │
│  ⓘ Only applies on AC power. Limit applies  │
│    while Stamina is running; quitting Stamina   │
│    restores normal charging.                │
│  ⚠ AlDente is running — turn off its charge  │
│    limit or quit it (two apps write the     │
│    same SMC keys).                          │
│  Lid helper v2: running / needs update       │
└────────────────────────────────────────────┘
~~~

- **Limit charging** 开关；默认（建议）**ON**。
- **Stop charging at**：50–95%，步进 5，默认 **85%**。
- **Resume charging below**：40% 到 stop−5%，步进 5，默认 **80%**（stop 85 − 5）。
  - UI 强制 resume < stop；当 stop 调低时 resume 自动夹紧。
- **Status** 区实时显示：
  - Limit off → “Limit off · charging normally”
  - On battery → “Limit inactive on battery”
  - On AC, allowed, % < stop → “Charging to 85%”
  - On AC, inhibited → “Holding · charging paused at 85%” / “Resumes below 80%”
  - On AC, % >= stop & inhibited but battery already above stop → “Holding above limit”
  - helper missing/needs update/SMC unsupported → warning row + action button.
- **AlDente 冲突提示**：检测到 AlDente 进程/helper 时显示橙色警告；可以让用户“退出 AlDente”或“关闭 AlDente 的充电限制”。v0.2 不尝试自动改 AlDente 设置。
- **Helper 升级提示**：v0.1 的 lid helper 不认识充电命令。新版 app 调 version；旧 helper 返回失败/0 → 显示 “Helper needs update — Reinstall helper…”（一次管理员批准，可能触发一次密码框）。
- 只出现在 Settings，不往 popover 塞；popover 继续只管休眠/屏幕/合盖。后续若需要，可在设置状态里显示，不动主面板。

### 2.2 默认值（建议，待确认）

| 设置 | 默认 |
|---|---|
| Limit charging | ON（仅对带电池的 MacBook；无电池 Mac 自动不适用） |
| Stop charging at | 85% |
| Resume charging below | 80% |

理由：既然目标是“长期插电跑 Agent”，默认就按个人用途开 80/75；用户关掉开关即恢复普通充电。

### 2.3 状态机与滞回

仅在 **AC 供电 + Limit ON + Stamina 运行中** 时生效；离电/退出/关闭开关/helper 不可用 → 允许充电（恢复 00）。

~~~text
state = allowed | inhibited

AC 接入 / App 启动:
    state = allowed                 # 先充，到上限再停
每 15–30s 读一次电池百分比 p:
    if p >= stop and state == allowed:      -> inhibit (write CH0B = 02)
    if p <= resume and state == inhibited:  -> allow   (write CH0B = 00)
    否则保持 state 不变
若 p 在 (resume, stop) 区间：不动作（滞回）
On battery:
    -> allow（写入 00）；limit 状态显示“inactive on battery”
开关 OFF / 退出 App / helper 连接断开:
    -> allow，并在 helper 侧清掉 pending journal
~~~

- 默认启动/插电策略：先允许充电到 stop，再停；不会在 78% 插电时立刻停（避免刚插上就不充）。
- 不依赖系统 IsCharging 标志做逻辑判断，只用电池百分比 + 我们自己的 state；IsCharging 仅用于显示辅助。
- 低电量 20% 停止仍是“电池供电时停会话”，与充电上限互不冲突。

## 3. 架构（在现有 helper 上扩展，不新增特权进程）

现有 StaminaHelper（root LaunchDaemon）已负责 pmset disablesleep；v0.2 扩成 **v2 helper**：

- XPC 协议新增（示例名）：
  - version → Int（当前 2）
  - acquireChargeLease / releaseChargeLease
  - setChargingAllowed(_ allowed: Bool) → (ok, detail)
  - ping/stat 保持
  - lid lease 与 charge lease 独立；同一连接可同时持有两者。
- helper 持有 charge lease 时，由 app 根据电池百分比调用 setChargingAllowed：
  - false → SMC 写 CH0B=02（1 字节 ui8）；可选再写 CH0C=02；readback 校验；
  - true → 写 CH0B=00；校验；
  - 校验失败 → 回滚为 00，返回错误，app 在 UI 显示。
- **Fail-safe**：与 lid 相同的思路，用 pending journal /Library/Application Support/Stamina/charge-limit.pending：
  - 停充前写 pending；最后 lease 释放、连接断开、helper 重启、退出/崩溃 → 恢复 00 并删 pending。
  - helper 启动若见 pending → 先恢复 00。
  - 退出/崩溃后 App 不在 → 普通充电（本来就是这个语义）；下次启动 app 再按当前电池重新判断。
- **SMC 实现**：helper 作为 root 打开 AppleSMC（IOKit），一个最小读写层：
  - 取 CH0B 的 key info（应为 ui8，1 字节），写 0x02／0x00；验证读回；
  - fallback：若 CH0B 不存在/不可写，可试 CH0C 或 legacy CHTE；若仍不行 → UI “充电上限在此 Mac 上不可用”，保持充电 allowed；
  - 只写固定键、固定值（00/02），不带任意键值接口；写失败回滚；
  - v0.2 先在 MacBookPro18,3（M1 Pro）验证；Intel 用 BCLM 的路径可后置。
- install-helper.sh 不变，只需重装新版 StaminaHelper；app 需能检测旧 helper 并提示重装。
- Helper 需要保持 root；**AlDente helper 可能仍写同一个 SMC 键 → 必须只留一个控制者**（见确认点）。
- 建议电池轮询：app 内置 ChargingController，独立于会话 timer；15s 读一次电池并更新，事件切换时即时调用 helper。

## 4. 功能验收

1. 关闭 AlDente 充电限制（或退出 AlDente），在 battery < 100 的情况下：Limit ON，% > stop → SMC 键读回 02 且 IsCharging 由 Yes 变 No；到 % <= resume → 键回 00 且恢复充电。
2. App Quit / kill -9 / helper 重启 → CH0B 回 00（恢复普通充电）；helper 启动见 pending 也先恢复。
3. Limit OFF → 始终 00。
4. On battery → 回 00，状态 inactive；接回 AC 后按停充/复充状态机重新判断。
5. 电池百分比、状态文案、Settings UI 与 URL 命令在测试中一致。
6. 不破坏 v0.1：idle 断言、lid helper lease、display 断言矩阵、登录项、单实例回归全过。
7. 不会在 stop/resume 边界附近来回抖动（滞回 5% 有效）。

## 5. 待你确认（决定实现前）

1. **默认**：Limit charging 默认 **ON**，stop **85%**、resume **80%**（用户已确认 85% 左右）。
2. **AlDente**：本机 AlDente 正运行且 chargeVal=80。是 (a) 把充电限制迁到 Stamina 后退出/停用 AlDente 的充电限制（AlDente 可留作备用或卸载）还是 (b) 只做功能默认 OFF 避免冲突？建议 (a)：停掉 AlDente 的充电控制，让 Stamina 独占 CH0B。
3. **范围**：只做核心“85% 上限充电”，不做放电/校准/健康报告/定时日程（用户已确认核心-only）。
4. **退出的语义**：Stamina 退出/崩溃时恢复普通充电（建议，安全），还是希望充电上限在退出后继续保留？
5. **helper 升级**：接受为充电上限**重装一次 helper**（再弹一次管理员密码框）吗？
6. UI：新增独立 **Charging** tab（建议）还是塞进 Behavior 的 Battery 区？

## 6. 下一步（确认后）

1. 先做 SMC spike（不改产品代码）：停 AlDente 充电控制，用正确 ui8 1 字节方式读 CH0B（rsmc 目前读不到，需要换实现/修 CLI），在 battery 100% 状态下写 02 → readback → 观察 IsCharging/pmset；再写 00 恢复。验证失败则停止并回退设计。
2. 给 helper 加 v2 协议与 SMC 写层，测试版先行验证；再改 app（ChargingController + Charging tab + URL/CLI）。
3. UI mock（Charging tab）→ 实现 → selftest（状态机、边界、fail-safe）→ 本机实充测试 → 更新 README/架构 → v0.2.0 release + tap 更新。
