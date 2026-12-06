# Proposal

## Why

0.2.0 的性能 review（`performance-reviews/0.2.0/README.md`）报出 7 项问题（1 medium、2 medium-low、4 low）。独立复核这 7 项**全部成立**，但复核还发现一个更前置的问题：**仓库里没有任何东西能证明这些优化有效，也没有任何东西会在它们退化时报警。**

证据（本轮实测，均为 tag 0.2.0 基线）：

- `Tests/WisdomUITests/Components/M4PerfTests.swift:7` 与 `M5PerfTests.swift:7` 的注释就是「**只报不拦**」：只 `print` 一行 `M4PERF/M5PERF`，无基线、无阈值。
- `Scripts/ci.sh` 只有 nightly-1a / 1b / 2 三个阶段，**没有 nightly-3**；`ci.sh measure` 量的是 CI 构建耗时，不是组件渲染耗时。
- `docs/DEV-PLAN.md:928` 指定的 `-only-testing:WisdomUIPerfTests` **target 不存在**；它要求的 `.build/perf/{date}.json` **从未产出**。
- `docs/SPEC.md` §1.5.5 与 :444 写的是 `XCTClockMetric`/`XCTMemoryMetric`，而仓内实际口径是 Swift Testing + `ImageRenderer` 墙钟 —— 两者不一致，且 XCTest 的 metric API 无法在 Swift Testing 的 `@Test` 内使用。

所以本 change 的第一目标不是「让某个组件快 20%」，而是**先把性能变成可度量、可拦截的事实**，然后只修改那些已经被证明成立的热点。没有这一步，后续任何性能结论都只能停在【未验证】。

同时三项已复核的高置信问题一并处理：DatePicker 单次 body 求值约 **210 次 `UIFont` 解析**（42 格 × 5 次，见 `WDFont.swift:49-55`）、`WDPullRefresh` 中继在早退路径下**永久留在静态表**（`WDPullRefresh.swift:546`）、以及 `Components/**` 里用 `UIScreen` 却只 `import SwiftUI` **绕过 R14**（`WDToolbarTooltip.swift:225`）。

## What Changes

**性能可度量（新增能力）**

- 统一性能输出行格式为机器可解析的 `WDPERF <样本> <指标>=<值>`，沿用现有 `M4PERF/M5PERF` 的「墙钟 + 最小/中位数」口径。
- 新增 `Scripts/collect-perf.sh`：从 `xcodebuild` 日志解析上述行，产出 `.build/perf/{date}.json`（补齐 DEV-PLAN:928 承诺的产物）。
- 新增入库基线文件，带容差阈值；超出阈值即失败（由「只报不拦」升级为「报且拦」）。
- `ci.sh` 新增 `nightly-3` 阶段；`.github/workflows/ci.yml` 打开 `schedule`（M1 起一直注释着）。

**渲染热路径（新增能力）**

- 字体度量：新增**内部**批量派生入口，一次 `uiFont` 调用同时得出 `lineBoxHeight` 与 `lineSpacing`；`WDLineBoxModifier.body` 改为调用它（5 次 → 1 次）。**不引入静态可变状态**（R13a 禁止）、**不给 `WDTextStyle` 加 `Hashable`**（避免公开 API 表面变更）。
- DatePicker：把每-body 不变的量（范围端点 `startOfDay`、今天判定）上提；月网格的逐格派生改为单次模型生成，`dayCell` 只消费模型。
- WDToolbar：`!isVisible` 时不再构建 tooltip 子树；移除 `UIScreen.main`，可用宽度由容器传入。
- `WDProgressRing`：每次 body 重建的两个 `Animation` 提为 `static let`，与既有 `WDSwitchMotion` 同款。零行为变化，且**不以指标为验收依据**——该量级低于任何可用的测量噪声。
- 上述三处均须以 `collect-perf` 的前后对照数据作为验收依据，**不接受「看起来更快」**。

**下拉刷新中继（新增能力）**

- `beginRefresh` 的收尾路径无条件 `takeOutcome()`（先读走、再看 generation 是否过期），消除静态在途表的永久残留。

**层边界（新增能力）**

- R14 从「文本级 `import UIKit`」升级为「`Components/**` 的 UIKit 符号白名单」：`UIScreen`/`UIApplication`/`UIDevice`/`UIFont` 等符号出现即 error。补上这条绕过路径。
- 检查器新规则必须带一正一反样本（`Scripts/test-checker.sh`），既有 R14 行为不降级。

**明确不改**

- review 的 §2.7（`ForEach(Array(items.enumerated()), id: \.element.id)`）与 §2.8（`firstIndex` 重复、`filter + sorted` 跑两遍）**不做**。理由不是"等指标"，而是**没有安全且值得的改法**：换 `id: \.self` 会把视图身份从元素 id 改成索引（动画/过渡语义变化），保持身份又要引入派生状态；样本规模由设计约束钉在 ≤6–8 项，成本不随数据放大。逐条理由与解除条件登记在 `docs/DEBT-LEDGER.md`。
- 不改任何公开签名、不改令牌取值、不改 `api/WisdomUI.api.json`、不新增第三方依赖、不改 U/F 系列契约。
- 不修改 `performance-reviews/0.2.0/` 报告原文（它是证据，不是待改文件）。

## Capabilities

### New Capabilities

- `performance-gate`: 组件渲染性能的度量与回归拦截 —— 指标行格式、采集脚本与 JSON 产物、入库基线与容差、nightly 阶段接线、超阈失败语义。
- `render-budgets`: 渲染热路径的派生计算预算 —— 字体度量单次求值、日期网格每-body 派生上限、隐藏组件子树零构建，以及它们的可测验收方式。
- `pull-refresh`: 下拉刷新中继的生命周期 —— 在途令牌表必须随每次刷新收尾而清空，任何退出路径都不得残留。
- `layer-boundaries`: 组件层对 UIKit 的可用面 —— `Components/**` 不得引用白名单之外的 UIKit 符号，且该约束由检查器在 host 侧机器校验。

### Modified Capabilities

无。本仓此前没有 OpenSpec 能力（`openspec/specs/` 为空），四者均为新建；`docs/SPEC.md` 仍是实现细节真源，本 change 不回写它的正文。

## Impact

**代码**

- `Sources/WisdomUI/Foundation/Typography/WDFont.swift`、`WDFontMetrics.swift`（内部派生入口，公开签名不变）
- `Sources/WisdomUI/Components/Composites/WDDatePicker/WDDatePicker.swift`（网格派生）
- `Sources/WisdomUI/Components/Composites/WDPullRefresh/WDPullRefresh.swift`（收尾路径）
- `Sources/WisdomUI/Components/Composites/WDToolbar/WDToolbarTooltip.swift`、`WDToolbar.swift`（子树与宽度来源）
- `Sources/wd-structure-check/main.swift`（R14 符号白名单）
- `Scripts/`：新增 `collect-perf.sh`，改 `ci.sh`、`test-checker.sh`
- `Tests/WisdomUITests/`：性能采集点与新增断言
- `.github/workflows/ci.yml`（打开 schedule）

**不变量**

- 公开发布面不变：`api/WisdomUI.api.json` 必须零 diff。
- R1–R21 现有规则的判定结果不因本次改动而放宽（只收严 R14）。
- 零第三方依赖、零资源、零文案三条硬约束不变。

**风险**

- `ImageRenderer` 不渲染 `Material`/`glassEffect`（AGENTS §12.4），玻璃类样本的耗时口径不代表真机 —— 基线只对非玻璃样本设阈值，玻璃样本保持「只报」。
- 模拟器墙钟噪声大：阈值按中位数 + 相对控制样本（空视图）取值，且阈值初值必须由 ≥3 次测量回填，**未测不写预算**。
