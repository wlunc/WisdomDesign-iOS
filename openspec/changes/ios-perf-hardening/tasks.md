# Tasks

## 1. 度量管线（指标输出与采集）

- [x] 1.1 在测试侧新增共享输出助手，统一按 `WDPERF <组> <样本> median=<ms> min=<ms> n=<int>` 打印；`M4PerfTests`/`M5PerfTests` 改为调用它（保留原有 `M4PERF/M5PERF` 行以不破坏既有出口报告引用）。验证：`xcodebuild test -scheme WisdomDesign-iOS-Package -destination <UDID> -only-testing:WisdomUITests` 的日志中，每个样本都有一行 `WDPERF`，且三个字段均为可解析数值。
- [x] 1.2 新增 `Scripts/collect-perf.sh`：从 stdin/日志文件解析 `WDPERF` 行，产出 `.build/perf/<YYYY-MM-DD>.json`（每样本含 name、metrics{median,min}、samples，根含 generatedAt、sampleCount）。验证：对 1.1 产出的日志运行脚本，JSON 可被 `python3 -m json.tool` 解析，且样本数与日志中不同样本数相等。
- [x] 1.3 `collect-perf.sh` 的失败语义：日志无任何 `WDPERF` 行、字段非数值、样本重名三种情况均以非零退出并给出可读原因，且不写出半成品 JSON。验证：`Scripts/collect-perf.sh --self-test` 用三个反例 fixture 各返回非零，一个正例 fixture 返回零。

## 2. 基线与 nightly 接线

- [x] 2.1 新增 `Scripts/check-perf.sh`：读取本次 JSON 与入库基线，按中位数比值与容差判定；缺基线样本只报不拦并提示回填；玻璃类样本恒只报。验证：用两条 fixture（未超阈 / 超阈与缺基线各一条样本）运行，前者退出 0、后者退出非零且输出含样本名、基线值、本次值、偏差比例。
- [x] 2.2 建立基线文件 `perf/baselines.json`（与 `api/WisdomUI.api.json` 同级惯例），初始只含结构不含数值；在采集到 ≥3 次实跑之前不得写入估算值。验证：`python3 -m json.tool perf/baselines.json` 通过，且文件中不存在 `estimated` 或明显占位数值。
- [ ] 2.3 `Scripts/ci.sh` 新增 `nightly-3` 阶段：跑性能套件 → `collect-perf.sh` → `check-perf.sh`；该阶段非零退出必须使 nightly 失败。验证：`Scripts/ci.sh nightly` 输出中出现 `nightly-3` 阶段行；人为把 `perf/baselines.json` 的一条基线改小 90% 后重跑该阶段，退出非零。
- [x] 2.4 `.github/workflows/ci.yml` 打开 `schedule:`（当前注释着，M1 后一直未启用）。验证：`grep -qxE '  schedule:' .github/workflows/ci.yml && grep -qxE '    - cron: "0 18 \* \* \*"' .github/workflows/ci.yml` 两条都命中（PyYAML 不在本机环境，改用结构判据）。
- [ ] 2.5 采集 ≥3 次目标模拟器的实跑结果，回填 `perf/baselines.json` 的数值与容差，并在 `README.md` 记一行「perf 基线来源 = 哪三次运行、哪个模拟器、哪个日期」。验证：`perf/baselines.json` 中每个受控样本都有至少 3 次样本支撑的记录，README 中的命令与描述一致。

## 3. 字体度量批量派生

- [x] 3.1 在 `WDFontMetrics` 增加内部批量派生入口（一次 `uiFont` 同时给出行盒高与行距），公开函数的签名与语义保持不变。验证：`Scripts/check-structure.sh --strict` 绿，且 `git diff -- Sources/WisdomUI/Foundation/Typography/WDFontMetrics.swift` 中不出现 `static var`。
- [x] 3.2 `WDLineBoxModifier.body` 改为调用批量入口，消除对 `lineSpacing` 的第二次求值。验证：新增一条断言「批量入口结果 == `lineBoxHeight`/`lineSpacing` 逐函数结果（容差 0）」，并与 `WDFontMetricsTests`、`WDLineBoxTest` 一起全绿。
- [x] 3.3 `WDDatePickerSheetHeight` 改用批量入口，避免同一路径重复解析。验证：该文件里 `WDFontMetrics.lineBoxHeight`/`lineSpacing` 的调用点为 0（`grep -c` 为 0），相关高度断言仍绿。
- [ ] 3.4 用 `collect-perf.sh` 对改动前后各采一次，把 DatePicker / WDTextField / WDListRow 的 median 差值记入本 change 的验收备注。验证：两次 JSON 均存在且样本名相同，差值可复述。

## 4. DatePicker 网格派生

- [x] 4.1 在单次 body 内把范围端点归一化与今日判定算一次，传给全部日期格；`dayCell` 不再逐格调用 `startOfDay`。验证：新增计数断言——网格求值一次时端点归一化调用次数为常数（不随 42 格线性增长）。
- [x] 4.2 逐格视觉标记等价：选中、范围端点、范围内、今日、禁用五类标记与改动前逐格一致。验证：新增断言对同一组输入（含跨月、范围两端、禁用边界）逐格比对，全部相等。
- [x] 4.3 键盘焦点变化仍驱动重算。验证：改动焦点日后，仅受影响格的焦点标记变化，其余格标记不变。
- [ ] 4.4 用 `check-perf.sh` 复核 DatePicker 样本；仅当仍超容差时才实施整格模型快照（design D3 第二步），否则在验收备注中记录「指标达标，不做快照」。验证：`check-perf.sh` 对 DatePicker 样本的判定结果与备注一致。

## 5. Tooltip 子树与宽度来源

- [x] 5.1 `WDToolbarTooltipAnchor.body` 在 `!isVisible` 时早退返回 `content`（`@ViewBuilder`），不再构建几何测量容器与气泡树。验证：新增观测点 `WDToolbarTooltipBuildProbe`（照 `WDHaptics` 的 sink 注入先例，内部、默认空实现）+ 两条配对断言：`hiddenBuildsNothing`（不可见时构建 0 次）与 `visibleBuildsBubble`（可见时 >0 次，防止前者假绿）。**已做真红验证**：临时把早退改回"总是构建"，`hiddenBuildsNothing` 失败；恢复后绿。
- [x] 5.2 `WDToolbar` 用不包裹内容的 `background + PreferenceKey` 量自身宽度并传入锚点；锚点在未传入时退回自身 `proxy.size.width`。验证：`grep -rn 'UIScreen' Sources/WisdomUI/Components` 为 0 命中。
- [x] 5.3 夹紧行为按宿主宽度生效。验证：新增断言——宿主宽度小于屏幕宽度时气泡不越出宿主边界；两档不同宽度下各自夹紧互不影响。
- [ ] 5.4 用 `collect-perf.sh` 采 WDToolbar 样本前后对照。验证：两次 JSON 均存在，median 差值可复述。

## 6. 下拉刷新中继收尾

- [x] 6.1 `beginRefresh` 收尾把 `relay.takeOutcome()` 提到代际判定之前，过期则丢弃结局但仍完成移除。验证：`git diff` 中该处顺序为先读走后判定；B12 既有断言（再读为 nil）仍绿。
- [x] 6.2 新增「代际被覆盖」路径的单测：模拟第二轮刷新开始后再收尾第一轮，断言在途记录数量回到 0 且宿主状态未被旧结局覆盖。验证：该用例在修复前红、修复后绿（提交时附修复前失败输出）。
- [x] 6.3 新增异常路径单测：超时与失败结束时在途记录同样归零。验证：两个用例均绿。

## 7. R14 符号级收紧

- [x] 7.1 在检查器中新增规则：对 `componentsScope` 生效，按符号名匹配 UIKit 类型（至少含 `UIScreen`/`UIApplication`/`UIDevice`/`UIFont`/`UIColor`/`UIControl`/`UISlider`），复用既有注释与字符串剥离。验证：`Scripts/check-structure.sh --strict` 对当前 `Sources/` 绿（即 5.2 已移除唯一真实命中）。
- [x] 7.2 正反样本入 `Scripts/test-checker.sh`：一个「只 import SwiftUI 但用 UIScreen」的反例必须报错，一个「符号只在注释里」的正例必须不报。验证：`Scripts/test-checker.sh` 绿。
- [x] 7.3 证明收紧未放松既有判定：对改动前的 HEAD 与改动后分别以严格模式运行检查器，比对 findings 集合。验证：改动前 `files=204 errors=0`、改动后 `files=211 errors=0`，既有 finding 不减少（0 不可能再少）；新增只有 R14b 一条规则，属单向收严。

## 8. 动画常量复用

- [x] 8.1 `WDProgressRing` 把每次 body 新建的两个 `Animation` 提为本文件私有 `enum` 的 `static let`（结构对齐 `WDSwitch.swift` 的 `WDSwitchMotion`），保留原有的 `R7` 豁免注释。验证：`grep -n 'static let' Sources/WisdomUI/Components/Primitives/WDProgressRing/WDProgressRing.swift` 命中两条；`Scripts/check-structure.sh --strict` 仍绿。
- [x] 8.2 确认行为与改动前等价且未悄悄改变动效语义。验证：Reduce Motion 开/关两档下，进度环的时长分别等于 `WDMotion.Duration.reduced` 与 3.2s（断言 `Animation` 取值或通过既有快照断言），且 `api/WisdomUI.api.json` 无 diff。

## 9. 集成验收与台账登记

- [x] 9.1 `Scripts/ci.sh pr` 全绿（结构 + 格式 + 编译 + 单测 + 覆盖率 + API 快照）。验证：命令退出 0。
  实测（2026-12-05）：PR-0 ✓（`errors=0` / 229 文件格式过 / `tokens-trace failures=0`）、PR-1a ✓、PR-1b ✓（`passed=430 failed=0`）、PR-2 ✓ **仅当** `api/WisdomUI.api.json` 已提交（暂存后实测 exit 0；未提交时 `git diff` 必然报漂移 —— 这是脚本的固有语义，不是缺陷）。**剩余阻塞 = 基线文件提交（SPEC §1.5.3 要求基线变更单独 PR + CHANGELOG，CHANGELOG 条目已补）。**
- [x] 9.2 公开 API 零漂移。验证：`Scripts/dump-api.sh && git diff --exit-code -- api/WisdomUI.api.json` 退出 0。
- [x] 9.3 把 review §2.7 / §2.8 登记进 `docs/DEBT-LEDGER.md`，**理由写「缺安全改法 / n 有界」而不是「等指标」**，解除条件写「样本上界放开」或「出现可复现的掉帧」。验证：台账新增条目可按名称检索到，且每条都有该形态的解除条件，不出现「等 profiling」这类不可执行的措辞。
- [x] 9.4 把本 change 已闭合的三项（relay 泄漏、R14 绕过、§2.6 动画常量）在 `docs/DEBT-LEDGER.md` 标注闭合与证据。验证：条目上可检索到闭合标记与对应测试名/文件。
- [x] 9.5 在 `docs/DEBT-LEDGER.md` 顶部全景表补一类「性能」并更新计数。验证：表内计数与下文条目实际条数相等。

## Workflow follow-up

- 归档前跑一次完整的 `Scripts/ci.sh nightly`，确认 `nightly-3` 在真实链路上绿（本 change 引入该阶段，需真实跑通而非仅单测）。
- 归档后把 `openspec/specs/` 的四份能力纳入下一次能力盘点。
