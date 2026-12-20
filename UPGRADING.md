# 升级指南（UPGRADING）

> 面向**升级 WisdomUI 的产品**：每个 minor 一节，只写「升级到该版本要改什么」。
> 每条按 **症状 → 改法 → 验证** 三段写；设计语义与令牌值不在这里（以 skill 包与 `docs/SPEC.md` 为准）。
> 版本台账与逐版本变更见 [CHANGELOG.md](CHANGELOG.md)；兼容性判定规则见 `docs/SPEC.md` §2.9。

## 0.2.8（2026-12-20）

适用：从 `0.2.7` 升级（或从 `0.2.6` 直接跳到 `0.2.8`）。**无源级 breaking**，旧调用无需改代码；两项均为可选采用。

### 1. 单日「个人来源」强调点（0.2.7 引入，可选采用）

- **症状**：宿主需要在月历单日标记里区分个人来源事项，默认中性圆点 / 逾期方块不足。
- **改法**：构造 `WDCalendarMark(count: 2, isOverdue: false, accentCount: 1)`；`accentCount` 最后追加、默认 `0`（旧调用视觉不变），Release 夹到 `0...count`，Debug 对越界值断言。前 `min(accentCount, 可见点数上限 3)` 个可见点画 `text.brand` 圆点，其余点仍按原规则画 `text.tertiary` 圆点 / `status.danger` 方块。
- **规则**：强调色优先于逾期——`count: 1, isOverdue: true, accentCount: 1` 只画品牌蓝圆点，无 danger 方块，但状态的 `isOverdue` 仍为真；选中格照旧隐藏全部单日标记。不要用 accent 表达颜色分类 `tone`（六色分类仍只属于 `spans`）。
- **验证**：默认 `accentCount: 0` 的旧快照 / 旧标签不变；需要个人来源语义时继续第 2 条。

### 2. 读屏 / 列表模板读取 `WDCalendarDayState.accentCount`（可选采用）

- **症状**：只靠品牌蓝圆点传达「个人来源」对 VoiceOver 不可见，且旧模板只能拿到 `count` / `isOverdue`。
- **改法**：`WDCalendarDayState` 在既有 `spans` 之后追加 `accentCount: Int`（默认 `0`，归一完整值，可大于可见 3 点）。在 `dayAccessibilityLabel` 模板按需补充，例如 `if state.accentCount > 0 { parts.append("含 \(state.accentCount) 条个人来源日程") }`；库内仍零文案。`count` 已包含 accent 子集，不要再与 `accentCount` 相加；跨日 `spans` 不计入。既有 init 调用（省略新参数）保持源码兼容；若曾把旧的长 init 直接当函数值保存，需改为匹配新标签列表。
- **验证**：`WDCalendarDayState` 现在 7 个存储字段（前五个既有顺序 + `spans` + `accentCount`）；`accentCount: 0` 时旧状态字段值与朗读均无变化。

## 0.2.3（2026-12-16）

适用：从 `0.2.2` 升级到 `0.2.3`。**无源级 breaking**。

### 1. 新增 WDCalendarMonth（可选采用）

症状：需要月历浏览 + 受控选中 + 每日标记的页面。改法：`import WisdomUI` 后使用 `WDCalendarMonth` 与值类型（`WDMonth` / `WDCalendarDay` / `WDCalendarMarks` / `WDCalendarDayState` / `WDWeekday`）；13 参数签名见 `docs/M7-SIGNATURE-FREEZE.md`。验证：编译并渲染 6 行网格，读屏每格完整日期。

### 2. 品牌实底前景与选中态观感变化（无需改代码）

症状：WDDatePicker 选中日、WDIconButton.filled、WDTabBarAccessory、WDCalendarMonth 选中日、WDCheckbox 选中态、WDButton.filled / WDFAB 的观感与之前不同。改法：无（库内已统一：实心 brand 底 → `text.on-brand`；渐变底 → `text.on-fill`；Checkbox 选中底改实心 brand）。验证：深色端选中日前景对比度 8.94:1（旧 1.97）、浅色 4.86:1；快照基线见本仓。

### 3. 语义色槽位 32 → 33（自定义主题时）

症状：自建 `WDColorValues` / 覆盖 `WDColorOverrides` 时新增 `text.on-brand`。改法：无需改动（新字段默认值已就位）；若你穷举了 `WDColorSlot` 的 case，需要补 `textOnBrand`。验证：`WDColorSlot.allCases.count == 33`。

## 0.2.2（2026-12-12）

适用：从 `0.2.1` 升级到 `0.2.2`。**无源级 breaking**，无需改代码。

### 1. 断言改为 DEBUG 诊断日志（无需动作）

- **症状**：无。此前空集合、越界参数等契约违例在 debug 下 `assert` 崩溃；现在改为一条诊断日志，不再中断。
- **改法**：无需改代码。若 CI 依赖「debug 崩溃」拦截参数错误，改为查调试日志
  （`subsystem = io.github.wlunc.wisdom`、`category = diagnostics`）。
- **验证**：release 构建无日志输出；debug 下构造一个项目数越界的 `WDTabBar` 可见一条 warning。

## 0.2.1（2026-12-06）

适用：从 `0.2.0` 升级到 `0.2.1`。**无源级 breaking**，无需改代码。

### 1. 横版布局断点令牌（可选采用）

- **症状**：无。`0.2.0` 的 iOS 生成物漏了设计仓的横版布局 U 令牌（Android 侧当时已同步）。
- **改法**：可直接使用 `WDBreakpoint`（427 / 428 / 744）、`WDContentMaxWidth`（640 / 720）、
  `WDPaneListWidth`（320 / 320 / 360）；不采用则无需任何改动。
- **验证**：`Scripts/dump-api.sh` 显示 symbols=1474 且与基线零 diff。

### 2. 结构门禁更严（只影响自查脚本）

- **症状**：无运行时影响。若你的流水线复用本仓检查器，`--list-rules` 会多出 `R14b`。
- **改法**：`Components/**` 里「没有 import UIKit 却直接使用 UIKit 符号」的写法现在会报错；
  合法做法是把 UIKit 用法收进 `Internal/` 包一层（本仓 `WDSlider` 即如此）。
- **验证**：`Scripts/test-checker.sh` 输出 `rules=23 … result=ok`。

### 3. 性能与可观测（无需动作）

- 渲染热路径的派生计算量下降（字体度量一次解析、日期网格按次派生、隐藏提示气泡不建子树）；
  **公开签名与运行时语义不变**。
- 新增 `Scripts/collect-perf.sh` / `check-perf.sh` 与 `ci.sh` 的 `nightly-3` 阶段；
  `perf/baselines.json` 尚未回填数值，故该阶段当前「只报不拦」。

## 0.2.x（0.2.0，2026-11-29）

适用：从 `0.1.1` 升级到 `0.2.0`。**无源级 breaking**，两项按需采用。

### 1. Tab 动作位：新增重载（可选采用）

- **症状**：无。旧 `WDTabBar.init(items:selection:)` 与既有调用不受影响。
- **改法**：需要「栏内第 k 格动作按钮」时改用 `WDTabBar(items:selection:accessory:)`，传 `WDTabBarAccessory(icon:label:slotIndex:isEnabled:action:)`；`label` **必填**（读屏标签，2–6 字动词短语），`slotIndex` 缺省 `floor(n/2)`。动作位只执行 `action`，不改变 `selection`。
- **验证**：`xcodebuild build` 0 error；读屏应读「label，按钮」，不计入「第 n 项，共 m 项」。

### 2. 符号快照 additive（+8 / −0）

- **症状**：若仓内拷贝了 `api/WisdomUI.api.json` 基线，会看到 1463 vs 1455。
- **改法**：重新生成基线；不要用 `default` 吞掉新增符号。
- **验证**：`Scripts/dump-api.sh` 复跑零 diff。

## 0.1.x（0.1.0 / 0.1.1，2026-11-29）

适用：从 `0.0.1` 升级到 `0.1.1`。下面 5 条按「会不会编译失败」排序，前两条一定会。

### 1. `WDCardStyle` 新增 `.media` —— **源级 breaking**（0.0.1 起）

- **症状**：对 `WDCardStyle` 做穷尽 `switch` 的代码编译失败（`switch must be exhaustive`）。
- **改法**：补 `case .media:`；使用图片带时改为 `WDCard(style: .media, media: WDCardMedia(...))`，
  `media == nil` 会渲染 `surface.card-sunken` 灰底占位。不要用 `@unknown default` 静默吞掉。
- **验证**：`xcodebuild build -scheme <YourScheme> -destination 'generic/platform=iOS'` 为 0 error。

### 2. `WDIconName` 44 → 47 —— **源级 breaking**（0.1.0 起）

- **症状**：对 `WDIconName` 做穷尽 `switch` 的代码编译失败。
- **改法**：补 3 个 case —— `.statusAvailable` / `.statusLimited` / `.statusUnavailable`
  （SF Symbols `checkmark.circle.fill` / `exclamationmark.circle.fill` / `slash.circle.fill`）。
- **验证**：同 1；若产品有自定义图标名映射表，确认 47 个 case 全部有映射。

### 3. `WDAvatar.init` / `WDToolbar.init` **符号路径变化**（0.0.1 起，源码兼容）

- **症状**：既有调用照常编译；但按旧符号名做字符串 / 反射 / 符号快照匹配的代码会失配
  （`init(value:size:isOnline:isDisabled:)` → `…tone:hostColor:`；
  `init(items:accessibilityLabel:overflowAccessibilityLabel:)` → `…showsTooltips:`）。
- **改法**：新参数都有默认值，**不需要改调用点**；不要把旧符号名写进运行时查找或快照断言。
- **验证**：`Scripts/dump-api.sh`（消费方仓若拷贝了符号基线，重新生成一次）；编译通过即可。

### 4. 两个**纯新增**类型，可直接采用（0.1.0 起）

- `WDStatusSelector`（38）：行内 2–4 段状态写入；配套 `WDStatusOption` / `WDStatusTone`。
  选中即回调，**写入失败由调用方回滚**并走 `WDToastAction` 撤销；组件不做乐观更新以外的补偿。
- `WDListRowWithAccessory<Accessory>`（18-A，契约 family = `WDListRow`）：行尾挂一个可独立操作的 accessory；
  **不新增第 39 个语义组件编号**，只在既有 `WDListRow` 家族内使用。
- **验证**：`Examples/` 或 demo 编译通过；新增快照基线名为 `statusselector-*` / `listrow-with-accessory-*`。

### 5. 依赖声明 `upToNextMinorVersion` 的后果（0.1.x）

- **症状**：`upToNextMinorVersion from: "0.1.1"` 会在 0.1.x 内自动接受新补丁/新 minor，
  而 0.1.x 内**仍可能**出现源级 breaking（第 1、2 条就是）。
- **改法**：CI 增加一个「穷尽 `switch` 编译样例」——对 `WDCardStyle` 与 `WDIconName` 各写一个不写
  `default` 的 `switch`，任何新增 case 都会在该样例上编译失败；发布前用 `Package.resolved` 锁定 revision 做一次对照构建。
- **验证**：该样例在 CI 通过；升级后 `Package.resolved` 的 revision 与目标 tag 一致。

### 升级检查清单

```bash
# ① 穷尽 switch 样例（消费方仓内）
xcodebuild build -scheme <YourScheme> -destination 'generic/platform=iOS'   # 0 error
# ② 锁文件与目标 tag 一致
grep -A3 '"wisdomui"' Package.resolved 2>/dev/null || true
# ③ 若拷贝了 API 基线，重新生成并检查 diff
Scripts/dump-api.sh && git diff --exit-code -- api/WisdomUI.api.json
```

## 后续版本

新增 minor 时在本文件追加一节（同样 3–5 条、同样三段式），并在 `CHANGELOG.md` 对应版本的
`### Breaking（源级）` 段里指向本节。
