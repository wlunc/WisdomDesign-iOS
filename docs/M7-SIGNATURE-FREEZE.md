# M7 批前签名冻结（1 件）—— WDCalendarMonth（39）

> 用途：满足 **I-2**（批前签名冻结）。本批 = **M2（iOS）**：冻结 `WDCalendarMonth` 的 **13** 参数签名（12 → 13 为契约变更单 **D-2**），并落地值类型、42 槽纯逻辑与组件本体。
> 日期：**2026-12-12 冻结 / 2026-12-13 D-2 增补**｜状态：**已冻结（ios-lead 冻结，architect 会签）**
> 依据：`../wisdomdesign/contracts/WDCalendarMonth.yaml`（params / slots / default / enums 的唯一真源）、`redesign/wdcalendar/01-design-final.md` §2 值类型 / §3.3 参数终版 / §5.4 maxCellSize、`redesign/wdcalendar/02-arch-review.md` §0.2（B2/B3/B4/B8）与 §0.3、`redesign/wdcalendar/05-dev-plan.md` T2.1/T2.2。
> 关联：`docs/SPEC.md` §2.10-#39（T1.6 已回写）、`docs/DEV-PLAN.md` §5.3 第 39 行（T1.6）。

## 1. 入口判据（I-1…I-5）

| # | 判据 | 现状 |
| --- | --- | --- |
| I-1 | 上一里程碑出口已判定 | ✅ G0 已完成（契约 yaml 落库、值类型在 `contracts/README.md` §4 登记、`ruby tools/contracts-check.rb` = 文件数 40 / 组件数 40 / 枚举数 42 / 枚举定义处数 43） |
| I-2 | 1 件签名 + 契约入库 | ✅ 本文件 + `contracts/WDCalendarMonth.yaml`（见 §3 逐字对照） |
| I-3 | 令牌 / 契约已冻结 | ✅ 32 色槽位、`schemes` 维度、弹簧 μ=1.0、行高单值键、U3 21 名槽位词表、C-15 第 39 行（selection）均已生效 |
| I-4 | 门禁可跑且为绿 | ✅ `Scripts/check-structure.sh --strict` → `errors=0 warnings=0`（2026-12-12 实测，见 `redesign/wdcalendar/logs/t2.1-01-check-structure.log`） |
| I-5 | 未闭合前置项都有默认执行项 | ✅ maxCellSize 的「iPad 上限」与「AX 横屏降级」按定稿口径**本期不做**（§6 两条限定）；week 形态不在 v1（§4） |

## 2. 冻结签名（Swift）

```swift
@MainActor
public struct WDCalendarMonth: View {          // T2.4 实现；本批只冻结签名
  public init(
    month: Binding<WDMonth>,                        // 受控显示月；翻月只写它
    selection: Binding<WDCalendarDay?>,             // 受控选中；nil = 未选；点已选不取消、无清除
    marks: WDCalendarMarks = .empty,                // 42 天可见窗口的权威数据；缺键 = 无日程
    today: WDCalendarDay,                           // 必填：库不读时钟
    weekStart: WDWeekday,                           // 必填：调用方按区域给
    weekdaySymbol: @escaping (WDWeekday) -> Text,   // 每星期一个符号；顺序只由 weekStart 决定
    title: Text,                                    // 月份标题（槽位 title）
    previousMonthAccessibilityLabel: Text,
    nextMonthAccessibilityLabel: Text,
    todayButtonAccessibilityLabel: Text,
    dayAccessibilityLabel: @escaping (WDCalendarDay, WDCalendarDayState) -> Text,
    maxCellSize: CGFloat,                           // 必填：单元边长上限（页面给，组件不测量）
    todayButtonTitle: Text? = nil                   // 契约 D-2：可见文案；nil 回落到读屏名
  )
}
```

**不变量**：① 受控值用 `Binding`，写入即信号 —— **无** `onSelect` / `onMonthChange` / `onDismiss`（架构 F4）；② **无** `variant`（v1 只有 month 形态；新增 case 属源级 breaking，F-20）；③ `today` / `weekStart` / `maxCellSize` **必填**（无默认值）；默认值只有 `marks = .empty` 与 `todayButtonTitle = nil`；④ `todayButtonTitle` 是**文案参数**（可见文案），**不占 C-15 受控值行**（C-15 仍 39 行，第 39 行仍是 `selection`）。

## 3. 参数冻结表（13 行；`params[].ios` 与 yaml 逐字相等）

| # | 参数（yaml `name` = Swift label） | 类型 | 默认 | 语义 / 边界 |
| --- | --- | --- | --- | --- |
| 1 | `month` | `Binding<WDMonth>` | 必填 | 受控显示月；**翻月只写它**，不写 selection（D7） |
| 2 | `selection` | `Binding<WDCalendarDay?>` | 必填 | 受控选中；`nil` = 未选；点已选不取消、无清除 |
| 3 | `marks` | `WDCalendarMarks` | `.empty` | 42 天可见窗口的权威数据；缺键 = 无日程 |
| 4 | `today` | `WDCalendarDay` | **必填** | 库不读时钟、不自建定时器；跨午夜由页面刷新 |
| 5 | `weekStart` | `WDWeekday` | **必填** | 库不按 locale 自算；符号顺序**只**由它决定 |
| 6 | `weekdaySymbol` | `@escaping (WDWeekday) -> Text` | 必填 | 每星期一个符号；**禁止**「有序数组 + 另传 weekStart」的双真源 |
| 7 | `title` | `Text` | 必填 | 月份标题；走槽位 `title`（21 名冻结词表，不新增） |
| 8 | `previousMonthAccessibilityLabel` | `Text` | 必填 | 上一月按钮的读屏名 |
| 9 | `nextMonthAccessibilityLabel` | `Text` | 必填 | 下一月按钮的读屏名 |
| 10 | `todayButtonAccessibilityLabel` | `Text` | 必填 | 「今天」按钮的读屏名（四个朗读互不相同） |
| 11 | `dayAccessibilityLabel` | `@escaping (WDCalendarDay, WDCalendarDayState) -> Text` | 必填 | 每格模板 + 库填值；库只补 `selected` trait |
| 12 | `maxCellSize` | `CGFloat` | **必填** | 单元边长上限；**F4-amendment-2**；公式见 §6 |
| 13 | `todayButtonTitle` | `Text?` | `nil` | **契约 D-2（2026-12-13）**：「今天」按钮的**可见文案**；`nil` 时回落到 `todayButtonAccessibilityLabel`；**不占 C-15 受控值行** |

- `slots`: `[title]`（不新增槽位名，U3 不动）。
- `enums.WDWeekday`: `sunday, monday, tuesday, wednesday, thursday, friday, saturday`（7 case，`String` raw，`CaseIterable`，**不加 `@frozen`**）。
- `default`: `marks: .empty`（yaml 唯一默认项）。

## 4. 七个公开类型（T2.1 冻结；本批实现 6 个值类型，第 7 个是组件本体）

| # | 类型 | 种类 | 字段 / case | 一致性 | 本批 |
| --- | --- | --- | --- | --- | --- |
| 1 | `WDMonth` | 值类型 | `year: Int`、`month: Int`（1…12）；`advanced(by:)` 纯 Int | `Hashable, Comparable, Sendable` | ✅ 实现 |
| 2 | `WDCalendarDay` | 值类型 | `year`、`month`、`day: Int` | `Hashable, Comparable, Sendable` | ✅ 实现 |
| 3 | `WDCalendarMark` | 值类型 | `count: Int`（`>= 0`；0 = 无日程）、`isOverdue: Bool`、`accentCount: Int = 0`（0.2.7；前 N 个可见点为 `text.brand` 强调圆点、优先于逾期，默认 0 旧渲染不变；归一 `0...count`） | `Hashable, Sendable` | ✅ 实现 |
| 4 | `WDCalendarMarks` | 值类型（容器） | 私有「日 → 标记」存储；`.empty`、`subscript(day) -> WDCalendarMark?`、`isEmpty` | `Sendable`（**不**暴露裸字典） | ✅ 实现 |
| 5 | `WDCalendarDayState` | 值类型（回调入参） | **七字段按此序**：既有五字段 `count`、`isOverdue`、`isToday`、`isSelected`、`isOutsideMonth`；末尾先追加 `spans`（0.2.6）、再追加 `accentCount: Int`（0.2.8，默认 0；取 `marks[day]` 的完整归一值，不随可见点数截断，`spans` 不计入） | `Sendable` | ✅ 实现 |
| 6 | `WDWeekday` | 枚举 | `sunday…saturday` | `String, CaseIterable, Sendable`（无 `@frozen`） | ✅ 实现 |
| 7 | `WDCalendarMonth` | 组件（`View`） | 13 参数 init（§3；第 13 个 = `todayButtonTitle`） | `@MainActor` | ✅ T2.4 已实现，D-2 跟随完成 |

**「不用 `Date` 作身份」的机械保证**：`WDCalendarValue.swift` / `WDCalendarMonthGrid.swift` **不 import Foundation / SwiftUI**（值类型只用 `Int` / `Bool` / `String`）；单测用 `Mirror` 断言 `WDCalendarDay` 恰 3 个 `Int` 字段、`WDCalendarDayState` 恰 7 个字段且 label 顺序为契约序（五字段 → `spans` → `accentCount`）。

## 5. 两个 amendment（架构 F4 的增补，已定案）

| 编号 | 增补 | 理由 | 若被拒的后果 |
| --- | --- | --- | --- |
| **F4-amendment-1** | `dayAccessibilityLabel` 的第二参数 = `WDCalendarDayState`（原始五字段；后续只在末尾追加 `spans` 与 `accentCount`，见 §4 表） | 模板只给日期时，调用方拿不到 `count` / `isOverdue`，只能由库拼「2 个日程」「已逾期」⇒ 违反 09 §6-1 零文案 | 零文案硬约束被迫破一条（不接受） |
| **F4-amendment-2** | `maxCellSize` 进参数且**必填** | 无它 667×375 横屏 = 544pt 高、物理溢出（03-ios-review B2 推导）；`content.maxWidth` 只管宽，救不了横屏 | 横屏必坏，或组件内私设常量（违反 09 §6-7 令牌） |

## 6. `maxCellSize` 取值规则（v2.1 修正）与两条限定

```
maxCellSize = min(容器宽 / 7, (可用内容高 − size.control.md − space.3 − typography.overline 行盒 − space.2) / 6)
```

- **算例（默认字号，667×375 横屏）**：(375 − 44 − 8 − 16 − 4) / 6 = **50.5**；6 × 50.5 + 72 = 375 恰满（72 = 标题行 44 + `space.3` 8 + 表头行盒 16 + `space.2` 4）。
- **旧公式 `(可用内容高 − 44 − 16) / 6` 已废弃**：少减 12pt 间距，667×375 会算成 52.5 ⇒ 387 > 375，溢出 12pt。
- **限定 1**：`maxCellSize` 是**页面给的必填参数**，组件内**不测量**（禁 `GeometryReader` / `onGeometryChange`，不读屏幕尺寸与安全区）。
- **限定 2**：`maxCellSize` **只夹宽，救不了 AX 横屏**：AX3 单元高 57 ⇒ 6 × 57 + 72 = 414 > 375，物理不可能 ⇒ 页面降级（列表 / 周条 / 允许滚动）。**本期横屏不验收**，不得写「给了 maxCellSize 横屏就可用」。

## 7. 库内零文案（L-B）与门禁

- 13 参数里所有人类可读文本都是调用方传入的 `Text`（`title` / 四个按钮标签 / `todayButtonTitle`（可选可见文案） / `weekdaySymbol` / `dayAccessibilityLabel`）；库**不拼**日期、星期、数量、逾期、"今天"等任何词。
- `todayButtonTitle` 与 `todayButtonAccessibilityLabel` **同族但不互相替代**：可见文案可短（避免撑宽挤压月份标题），读屏名保持完整；`nil` 时才回落。
- 逻辑层（本批 2 个文件）**没有格式化器、没有本地化字符串**：不 import Foundation（无 `Date.FormatStyle` / `DateFormatter`），唯一的字符串字面量是 `WDWeekday` 的 7 个 rawValue（契约名，标识符形态）。
- 机械门禁：`check-structure --strict` 的 **R15**（L-B 标点 / 词序模板）与 **R11**（字体入口）对本目录生效；本批实测 `errors=0 warnings=0`。

## 8. 本批交付范围（T2.1 + T2.2）

| 交付物 | 状态 |
| --- | --- |
| `iOS/docs/M7-SIGNATURE-FREEZE.md`（本文件） | ✅ |
| `Sources/WisdomUI/Components/Composites/WDCalendarMonth/WDCalendarValue.swift` | ✅ 6 个值类型（§4 第 1–6 项） |
| `Sources/WisdomUI/Components/Composites/WDCalendarMonth/WDCalendarMonthGrid.swift` | ✅ 42 槽 / weekStart / 跨月导航 / 标记与状态派生 / 点击与翻月的唯一写入入口 |
| `Tests/WisdomUITests/Components/WDCalendarMonthTests.swift` | ✅ 值类型与归一 |
| `Tests/WisdomUITests/Internal/WDCalendarGridSlotsTests.swift` | ✅ 42 槽与写入顺序 |
| 组件本体（`WDCalendarMonth.swift`） | ✅ T2.4（含 D-2 的第 13 参数与「今天」按钮文案解析 `WDCalendarTodayButtonLabels`） |
| internal 单元 / 几何常量 | ✅ T2.3（`WDCalendarCell` / `WDCalendarCellMetrics` / `WDCalendarGridLayout` / `WDCalendarSelectionInk`） |
| API 卡 / api 快照 / provider | ⏳ T2.6 / T2.7（本批**不建卡、不改 api 快照**） |

## 9. 与契约 yaml 的交叉核验

```bash
# 逐字对照：yaml 的 params[].ios 与 Swift label 必须 13/13 相等且顺序一致
# （t25 会签指出旧脚本两处缺陷，此处已修：yaml 列表缩进两格 ⇒ 正则要 \s*；且应比对 params[].ios 而不是 name）
python3 - <<'PY'
import re
yaml = open('../wisdomdesign/contracts/WDCalendarMonth.yaml').read()
params = yaml.split('params:', 1)[1].split('slots:', 1)[0]
labels = re.findall(r'^\s*ios:\s*(\S+)', params, re.M)
print(len(labels), labels)
PY
```

**实测（2026-12-13，D-2 后）**：`13 ['month', 'selection', 'marks', 'today', 'weekStart', 'weekdaySymbol', 'title', 'previousMonthAccessibilityLabel', 'nextMonthAccessibilityLabel', 'todayButtonAccessibilityLabel', 'dayAccessibilityLabel', 'maxCellSize', 'todayButtonTitle']` —— 与 §3 表的第一列、与 §2 签名的 label 顺序逐字一致（见 `redesign/wdcalendar/logs/t2.4b-02-crosscheck.log`）。

## 10. 未验证（本批不声称）

- **UI 未实现**：组件本体、布局、状态视觉、动效、无障碍焦点顺序全部未做（T2.4/T2.5）。
- **未跑真机**：单测只在模拟器上跑；AX 实排、横屏、VoiceOver、真机命中率全未验证。
- **未改 api 快照 / 未建卡**：本批新增 6 个公开值类型 ⇒ `api/WisdomUI.api.json` 与 provider 的 sha/符号数**必然漂移**，按计划由 T2.7 统一重钉（本批不碰）。
- **未做 iPad 上限与 AX 横屏降级**：§6 的两条限定是「本期不验收」的口径，不是已实现能力。
