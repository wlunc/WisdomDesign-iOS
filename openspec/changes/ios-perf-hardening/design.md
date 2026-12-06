# Design

## Context

现状（本轮实测，tag 0.2.0 基线）：

- 性能样本已经存在两个套件：`Tests/WisdomUITests/Components/M4PerfTests.swift`、`M5PerfTests.swift`，都是 Swift Testing `@Test` + `ImageRenderer` 一次 PNG 的墙钟时间，15 次迭代丢弃前 3 次，只 `print` 一行 `M4PERF/M5PERF`。
- 没有任何采集器：`Scripts/` 与 `.github/` 对 `PERF` 行零引用；`docs/DEV-PLAN.md:928` 要求的 `-only-testing:WisdomUIPerfTests` target 不存在；`.build/perf/{date}.json` 从未产出。
- `Scripts/ci.sh` 的 nightly 只有 1a / 1b / 2；`ci.sh measure` 量的是构建耗时（`phasesSec`）。
- `docs/SPEC.md` §1.5.5 与 :444 写 `XCTClockMetric`/`XCTMemoryMetric`，与仓内实际口径不一致。
- 检查器已有 `componentsScope`（`Sources/wd-structure-check/main.swift:735`）与注释/字符串剥离能力；R14 目前是文本级 `import UIKit` 匹配。
- `WDTextStyle` 是 `Sendable, Equatable`（非 `Hashable`），`WDFontMetrics` 位于 `Foundation/Typography/`，**在 R13a 的作用域内**（白名单只含 `generated/ Tokens/ Tests/ Previews/ Internal/`）。

## Goals / Non-Goals

**Goals:**

- 性能判定可重复：同一份源码在同一设备上跑出的数值能直接和基线比较，且比较结果能自动变成红/绿。
- 度量口径只保留一套：不新造第二套 perf 采集框架。
- 三处热点修复都以「前后对照数据」为验收，且修复本身不引入静态可变状态、不改公开签名。

**Non-Goals:**

- 不追求绝对耗时数字的真机可移植性：模拟器数值只作相对量，真机 hitch/首帧仍属发布前层。
- 不为玻璃类样本建立阈值（渲染口径不成立，见 Risks）。
- 不重构 `WDPullRefreshPhaseRelay` 的栈式设计（只修泄漏），也不改 `WDDatePicker` 的交互与无障碍语义。
- 不为 §2.7/§2.8 引入派生快照状态，也不改动 `ForEach` 的 `id` 语义（理由见 D8）。

## Decisions

### D1：指标走「stdout 行 + 文本采集」，不迁移到 XCTest metric

保留现有 Swift Testing + `ImageRenderer` 套件，统一输出行为 `WDPERF <样本> <指标>=<值>`，由新脚本解析 xcodebuild 日志。

*为什么不是 `XCTClockMetric`*：它只能在 `XCTestCase.measure {}` 里用，无法放进 `@Test`；迁移等于把两个已有套件改写成 XCTest（或新建 target），且指标落在 xcresult 中，需要 `xcresulttool` 另写一条解析链，与 `ci.sh` 现有的 Python 解析体系割裂。收益（更权威的统计）不足以抵消重写成本。

*代价*：与 `docs/SPEC.md` §1.5.5 的措辞不一致。按回写纪律，本 change **不直改规格正文**，登记为 P 项交由 `@ios-lead` 走真源流程（见 Open Questions）。

### D2：字体度量用「一次求值批量派生」，不用缓存

新增内部入口，一次 `uiFont` 调用同时给出 `(行盒高, 行距)`；`WDLineBoxModifier.body` 改用它，5 次解析降为 1 次。

*为什么不是字典缓存*：`WDFontMetrics.swift` 在 R13a 作用域内，带初始化器的 `static var` 会直接红；即便挪到 `Internal/` 规避检查器，Swift 6 严格并发下可变全局状态仍需 `@MainActor` 或锁，而公开的 `uiFont/scaledSize/...` 必须保持非隔离，两者会打架；还要给 `WDTextStyle` 加 `Hashable`，那是公开 API 表面变更。

*为什么等价*：`scaleRatio` 的定义就是 `scaledSize / style.size`，也就是 `font.pointSize / style.size`；`lineBoxHeight = max(style.lineHeight × ratio, font.lineHeight)`，`lineSpacing = max(0, lineBoxHeight − font.lineHeight)`。同一字体派生出的值与逐函数重算逐位相同，属等价变形而非近似。

*保真手段*：公开函数保留原实现签名与语义，`WDFontMetricsTests` 与 `WDLineBoxTest` 的既有断言必须全绿（容差 0）；新增一条断言钉住「批量入口 == 逐函数入口」。

### D3：DatePicker 分两步，先上提不变量，模型快照按指标决定

第一步只做零失效风险的改动：把 `range.lowerBound/upperBound` 的 `startOfDay`、今日判定在单次 body 内算一次并传给全部格。

*为什么先不做整格模型快照*：`DayCellModel` 依赖 `visibleMonth`、`date`、`range`、`bounds`、`focusedDay`、`calendar`、`colors`，任何一项变化都要重建；漏一个就会表现为「翻月后标记不刷新」这类难查的视觉 bug，而它恰好是本 change 最不希望引入的风险。第一步已经能消掉每格 3 次端点归一化（42 格约 120 次）与重复的今日判定。

第二步（模型快照）只在`collect-perf` 显示 DatePicker 样本仍超容差时才做，且必须带「逐格标记等价」的断言。

### D4：tooltip 在修饰符内部早退，不在调用点条件挂载

`WDToolbarTooltipAnchor.body` 在 `!isVisible` 时直接返回 `content`（`@ViewBuilder`）。

*为什么不是调用点不挂修饰符*：`isVisible` 在长按手势过程中切换，调用点条件挂载会让子树随可见性插入/移除，改变视图身份并可能打断正在进行的手势与动画；修饰符内部早退则保留 `content` 身份，只省掉 overlay。

### D5：可用宽度由容器传入，不在组件层查屏幕

`WDToolbar` 用一层**不包裹内容**的 `background + PreferenceKey` 量自己的宽度（只在宽度变化时触发一次），把 `availableWidth` 传给各 tooltip 锚点；锚点用它夹紧。

*为什么不是 `UIScreen.main` / `UIScene`*：组件层不得依赖 UIKit（本 change 同时收紧 R14），且多窗口下全局屏幕宽度不代表宿主宽度。

*退化路径*：未传入宽度时锚点退回用自身 `GeometryReader` 的 `proxy.size.width` 夹紧——不引入 UIKit，也不会比现状更差。

### D6：R14 升级为符号级，复用既有扫描能力

新规则挂到既有 `componentsScope`（只对组件层生效，`Internal/` 天然豁免），复用检查器已有的注释/字符串剥离，按符号名匹配而非 `import` 文本。

*可行性已核*：`Components/**` 现存 `UISlider`/`UIControl`/`UIKit` 命中**全部位于注释**，真实代码只有 `UIScreen` 一处。剥离注释后规则可满足，不需要新增豁免。

### D7：relay 只改收尾顺序

`beginRefresh` 的收尾把 `relay.takeOutcome()` 提到代际判定之前：先读走（顺带从在途表移除），再判断是否过期，过期则丢弃。

*为什么不动栈式设计*：`WDPullRefreshPhaseRelay` 的栈式令牌是为「并发两次刷新各拿各的结局」设计的，且已有 B12 单测钉住「再读为 nil」；本 change 只消灭残留，不改变这个契约。

### D8：零散微优化按「有没有安全的改法」分类，不按「指标能不能看见」分类

review 的 §2.6 / §2.7 / §2.8 严重度相同（low），但可判性完全不同：

| 项 | 判据 | 处置 |
| --- | --- | --- |
| §2.6 `WDProgressRing` 每 body 重建两个 `Animation` | 有仓内先例（`WDSwitchMotion` 的 `static let`）、2 行、零行为变化 | **做**。该收益低于任何可用测量噪声，**不以指标为验收依据**，否则等于永远不做 |
| §2.7 `ForEach(Array(items.enumerated()), id: \.element.id)`（`WDListSection:121`、`WDAvatarStack:92`） | 换 `id: \.self` 会把视图身份从元素 id 改为索引（动画/过渡语义变化）；保身份则需派生状态 | **不做**。不是"等指标"，是缺安全改法 |
| §2.8 `firstIndex` / `filter+sorted` 重复 | n ≤ 6–8 由设计约束钉死，成本不随数据放大 | **不做**。复杂度不随数据增长，收益恒为噪声级 |

*这条判据本身要写清*：度量只对两类问题有效——「不确定值不值得」和「成本会随数据放大」。对一个 2 行的常量提取说"等指标"，等于用一把看不见它的尺子把它永久埋掉。反过来，对 n 有界的循环说"等指标"也是错的，因为它永远测不出来。

因此 §2.6 进任务且用代码约定验收（`static let` + 既有 `WDSwitchMotion` 同构），§2.7/§2.8 进台账并写明解除条件是「样本上界放开」或「出现可测到的掉帧」，而不是「将来测一下」。

## Risks / Trade-offs

- [`ImageRenderer` 不渲染 `Material`/`glassEffect`，玻璃类样本不代表真机] → 玻璃样本只报不拦，阈值只对非玻璃样本生效；真机仍需发布前层。
- [模拟器墙钟噪声大，阈值易误报] → 用中位数而非均值；阈值初值必须由 ≥3 次实测回填；基线缺失时自动退化为「只报不拦」，不阻塞他人。
- [批量派生与公开入口语义漂移] → 既有字体/行盒断言容差 0 必须全绿，另加一条「两入口相等」断言。
- [收紧 R14 误报注释里的符号] → 复用注释/字符串剥离；落地前先对当前 `Sources/` 跑一次严格模式确认只剩真实代码命中。
- [nightly 变慢] → 性能阶段只在 nightly，不进 PR；样本数维持现有 15 次迭代，不额外扩大。
- [`@ViewBuilder` 早退改变气泡出现时机] → 可见性切换的布局断言（间距、夹紧、对齐）必须与改动前逐点一致。

## Migration Plan

1. 先落地 D1 + 采集器，但阈值缺省（只报不拦）——此时 `nightly-3` 已经是绿的，不会阻塞任何人。
2. 采集 ≥3 次 nightly 结果回填基线，阈值就位，性能阶段才具备拦截能力。
3. 再落地 D2 / D3 / D4+D5 / D7，每项以第 2 步的指标做前后对照。
4. 最后落地 D6（检查器收紧），因为它会让 `Components/**` 里残留的 UIKit 符号立刻显形，必须等 D5 移除 `UIScreen` 之后再启用。

**回滚**：任一项独立可回滚；D1 的回滚 = 从 `ci.sh` 移除 `nightly-3` 阶段（采集脚本与基线文件可保留，不影响 PR 门禁）。

## Open Questions

- `docs/SPEC.md` §1.5.5 / :444 的 `XCTClockMetric` 措辞回写（登记为 P 项、`@ios-lead` 执行）。不改它也不阻塞本 change，但两条口径并存会让后来者重复踩坑。
- 基线容差的具体数值（例如 10% 还是 15%）：需在目标模拟器上采到 ≥3 次后定，属于实测回填，不影响任务拆分。
- DatePicker 是否值得做整格模型快照（D3 第二步）：取决于 `collect-perf` 的 DatePicker 样本读数。
