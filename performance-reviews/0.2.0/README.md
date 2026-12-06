# WisdomUI iOS 代码 Review：状态写入缺陷 + 性能（tag 0.2.0）

日期：2026-12-05
范围：WisdomUI iOS 源码（`Sources/WisdomUI/**`，130 个 Swift 文件；4 个并行审查 agent 分模块逐文件只读审查 + lead 独立复核）
基准：tag `0.2.0`（annotated tag 指向 `f09c82f`；HEAD = `f09c82f`，工作树另有本次 WDToolbar 修复未提交）
审查触发：WDToolbar A-18 缺陷修复后，全面排查是否有同类问题及性能问题

---

## 0. 结论摘要

- **同类状态写入缺陷：未发现第二例。** 全库 259 处 `@State` 赋值点逐一核对，写入全部位于合法时机（Button/gesture 闭包、`.onChange`、`.onAppear`、`.task`、`.onReceive`、系统事件驱动的 Binding.set）。WDToolbar 修复本身复核通过、无残留。
- **性能问题：发现 7 项**（1 medium、2 medium-low、4 low），无 blocker/high。最值得处理的是字体度量重复计算与 DatePicker 月历派生数据重复计算。
- **本次审查未修改任何源码**；仅新增本报告目录。

---

## 1. 状态写入缺陷（A-18 同类）

### 1.1 结论：未发现

四组审查覆盖 Foundation/Internal、20 个 primitives、18 个 composites，均未发现「在 body 求值栈里写 @State/@Binding」的缺陷。

### 1.2 关键高风险形态的逐项排除（lead 独立复核）

| 形态 | 位置 | 判定 |
| --- | --- | --- |
| `@State` 写入在 helper 中 | `WDSearchField.swift:95,178–189` `handleResultCount` | 合法：由 `.onChange(of:resultCount, initial:true)` 调用，不在 body 栈 |
| `@State` 写入在测量回调中 | `WDPickerMenu.swift:309–315` `measure` | 合法：由 `GeometryReader` 的 `.onAppear/.onChange` 调用 |
| Binding.set 回写宿主 | `WDFocusRing.swift:67–73` `focused = target` | 合法：在 `.onChange(of: isFocused)` 内 |
| 门闩表写入 | `WDToolbar.swift:107–109,144–156` `reconcileLatches()` | 合法：仅由 `.onAppear/.onChange` 调用；body 只读（修复后） |
| 静态状态 | `WDPullRefreshPhaseRelay.swift:15–38` | 非同类缺陷（属性能/资源问题，见 §2.3） |

---

## 2. 性能发现

### 2.1 [medium] 字体度量每次 body 重复创建 UIFont 4 次

- **位置**：`Sources/WisdomUI/Foundation/Typography/WDFontMetrics.swift:19–73`；`Sources/WisdomUI/Foundation/Typography/WDFont.swift:50–54`
- **机制**：`WDLineBoxModifier.body` 每次求值调用 `WDFontMetrics.lineBoxHeight` 与 `lineSpacing`：
  - `lineBoxHeight` → `scaleRatio` → `scaledSize` → `uiFont`（1 次 `preferredFont` + `systemFont`）
  - `lineBoxHeight` → `naturalLineHeight` → `uiFont`（第 2 次）
  - `lineSpacing` → `lineBoxHeight`（再 2 次）+ `naturalLineHeight`（第 5 次）
  - 合计每次 body 求值约 4–5 次系统字体创建/度量
- **后果**：长列表逐行挂 `.wdLineBox` 时开销集中；父视图重算或动态字体档变化时重复承担
- **建议**：给 `WDFontMetrics` 加 `(WDTextStyle, DynamicTypeSize)` → `uiFont` / `lineBoxHeight` / `lineSpacing` 的小容量缓存；`lineSpacing` 复用 `lineBoxHeight` 已算出的 natural，避免二次 `uiFont`

### 2.2 [medium-low] DatePicker 月历 42 格重复派生计算

- **位置**：`Sources/WisdomUI/Components/Composites/WDDatePicker/WDDatePicker.swift:494–524,587–628,695–755`
- **机制**：`dayGrid` 的 `ForEach(monthDays)` 每次 body 重建整个月日期数组；每个 `dayCell` 依次调用 `isSelected/isInRange/isAllowed/isKeyboardFocusedDay/calendar.isDateInToday/component(.day)` 与 `dayAccessibilityLabel(formatted)`，各自重复 `calendar.startOfDay(for:)` / `isDate(_:inSameDayAs:)` / `Date.formatted()`；`weekdaySymbols` 每次重排；42 格 × 多次系统本地化
- **后果**：低端机首帧、翻月、任何 @State 变化引发整树重算时掉帧
- **建议**：缓存 `monthDays` 与 `weekdaySymbols`；把每格 selected/inRange/allowed/today/isFocused/dayNumber/accessibilityLabel 预计算成 Equatable `DayCellModel` 数组一次生成，`dayCell` 只消费模型；复用 `DateFormatter`

### 2.3 [low] WDPullRefreshPhaseRelay 静态表泄漏

- **位置**：`Sources/WisdomUI/Internal/WDPullRefreshPhaseRelay.swift:15–38`；消费方 `WDPullRefresh.swift:525–549`
- **机制**：`private static var inFlight: [WDPullRefreshPhaseRelay] = []` 进程级静态数组；`push()` 追加，只有 `takeOutcome()` 移除自身。消费方存在多条早退路径：`WDPullRefresh.swift:546` 的 `guard refreshGeneration == generation else { return }` 在新一轮刷新覆盖时会提前 return 而不 take，令牌永久留在 inFlight，强持有 outcome
- **备注**：R13a 检查器对 `Internal/**` 白名单放行，因此该静态状态未被门禁拦截；仍属资源泄漏
- **建议**：去掉全局静态表，改为组件持有的单一 relay；或改弱引用集合/有上限队列，并在视图销毁/配置变更时清理

### 2.4 [low] WDToolbar 隐藏 tooltip 视图树无条件构建

- **位置**：`WDToolbar.swift:199–202` + `WDToolbarTooltip.swift:204–245`
- **机制**：`.wdToolbarTooltip(...)` 挂在每个可见按钮上；`showsTooltips == false`（默认）时，`WDToolbarTooltipAnchor.body` 仍每次构建 `GeometryReader` + `Color.clear.overlay` + 完整 `WDToolbarTooltip`（Text + wdFont/wdLineBox + 两层 RoundedRectangle + 阴影 + animation），只最终 opacity 为 0；最多 6 份/次 body
- **建议**：关闭时完全不挂 `wdToolbarTooltip`，或 `WDToolbarTooltipAnchor.body` 在 `!isVisible` 时直接 `return content`

### 2.5 [low] WDToolbarTooltip 在 body 内读 UIScreen.main

- **位置**：`WDToolbarTooltip.swift:225`
- **机制**：`let screenWidth = UIScreen.main.bounds.width` 位于 `GeometryReader` 闭包（body 求值栈）内；多场景/iPad 分屏下 `UIScreen.main` 不指向宿主实际窗口，横向夹紧算错，气泡可能偏离安全区
- **建议**：由容器传入可用宽度，或用 `proxy.frame(in: .global)` / foreground active scene 的 window 尺寸

### 2.6 [low] WDProgressRing 每次 body 新建 Animation / ShapeStyle

- **位置**：`WDProgressRing.swift:127–132`
- **机制**：ring 计算属性每次 body 新建 `Animation.linear/.easeOut` 与 `AnyShapeStyle/StrokeStyle`；`.animation(value:)` 不会重启动画，但仍有对象分配
- **建议**：两个 Animation 提为 `static let`（仿 `WDSwitchMotion`）；style 缓存仅在 profiling 确认热点后做

### 2.7 [low] 列表 ForEach 每次 body 分配 enumerated 数组

- **位置**：`WDListSection.swift:121`、`WDAvatarStack.swift:92`
- **机制**：`ForEach(Array(items.enumerated()), id: \.element.id)` 每次 body 分配新数组；设计约束下列表规模小，影响有限
- **建议**：用 indices 或预计算 Identifiable wrapper

### 2.8 其他轻微重复计算（不单独计为发现项）

- `WDAssigneePicker.swift:173–194`：`memberView` 对每项做 `items.firstIndex(where:)`，`visibleMembers` 多次求值
- `WDActionSheet.swift:182–203` / `WDAlert.swift:167–171`：`filter+sorted` 计算属性在一次 body 中跑两遍
- 量级小（items ≤ 6–8），优先级低于上表；建议在 `items` 变化时预计算派生快照

---

## 3. 未发现的问题（逐项排除）

| 检查项 | 结论 |
| --- | --- |
| body 内新建 Task/Timer/CADisplayLink/DispatchQueue | 未发现；现有 Task 均在事件/生命周期回调中且可取消 |
| GeometryReader 包裹宿主内容导致布局抖动 | 未发现；均为纯测量或在 overlay 内定位 |
| 无 value 的 `.animation` / `withAnimation` 包整 body | 未发现；全部 `.animation` 带 value，`withAnimation` 仅包单条状态赋值 |
| `@StateObject` 误用为 `@ObservedObject` | 未发现 |
| 通知监听未释放 | 未发现；`.onReceive` 由 SwiftUI 自动管理，UIKit probe 实现 dismantleUIView 清理 |
| 闭包捕获大对象 / 列表逐行高开销 | 除 §2.1/2.2 外未发现实质问题 |

---

## 4. 建议处理顺序

1. **优先**：§2.1 字体度量缓存（影响面最广，长列表逐行）
2. **其次**：§2.2 DatePicker 月历派生快照（翻月/首帧）
3. **再次**：§2.3 relay 静态表泄漏（正确性 + 资源）
4. **顺带**：§2.4 tooltip 隐藏树 + §2.5 UIScreen（同一处改动可一并处理）
5. **可选**：§2.6/2.7/2.8 微优化（需 profiling 支撑）

---

## 5. 证据与范围声明

- 审查方式：4 个并行 agent 分模块逐文件只读审查（Foundation/Internal、20 primitives、9+9 composites）+ lead 独立复核所有发现与高风险形态
- 未修改任何源码文件；本报告是唯一新增产物
- 所有行号基于 tag `0.2.0`（HEAD `f09c82f`）；工作树的 WDToolbar 修复未提交但已在审查范围内复核
- 【未验证】性能项均基于静态代码分析，未做 Instruments 实测；实际收益需在目标设备 profiling 后确认
