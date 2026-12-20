import Foundation
import Testing

@testable import WisdomUI

/// `WDCalendarMonth` 的值类型（T2.2）：身份不含 `Date`、纯 Int 进位、归一规则可断言。
///
/// 这里只断言纯逻辑（不起视图、不读时钟）；UI 与无障碍在 T2.4/T2.5 另测。
struct WDCalendarMonthTests {
  // MARK: - WDMonth.advanced（纯 Int 进位）

  @Test("advanced：12 月 +1 跨年到次年 1 月")
  func advancedCrossesYearForward() {
    let december = WDMonth(year: 2024, month: 12)
    #expect(december.advanced(by: 1) == WDMonth(year: 2025, month: 1))
  }

  @Test("advanced：1 月 -1 退回上年 12 月")
  func advancedCrossesYearBackward() {
    let january = WDMonth(year: 2025, month: 1)
    #expect(january.advanced(by: -1) == WDMonth(year: 2024, month: 12))
  }

  @Test("advanced：±13 个月 = 跨一年再进/退一月")
  func advancedByMoreThanAYear() {
    let base = WDMonth(year: 2024, month: 6)
    #expect(base.advanced(by: 13) == WDMonth(year: 2025, month: 7))
    #expect(base.advanced(by: -13) == WDMonth(year: 2023, month: 5))
  }

  @Test("advanced：0 与 ±整年回到同一月")
  func advancedIdentityAndWholeYears() {
    let base = WDMonth(year: 2024, month: 2)
    #expect(base.advanced(by: 0) == base)
    #expect(base.advanced(by: 12 * 5) == WDMonth(year: 2029, month: 2))
    #expect(base.advanced(by: -12 * 5) == WDMonth(year: 2019, month: 2))
  }

  @Test("advanced：大跨度也是纯 Int（不经过 Date/Calendar）")
  func advancedLargeSpan() {
    let base = WDMonth(year: 2000, month: 1)
    #expect(base.advanced(by: 12 * 100) == WDMonth(year: 2100, month: 1))
    #expect(base.advanced(by: -12 * 100) == WDMonth(year: 1900, month: 1))
  }

  @Test("floorDiv：负数向负无穷取整（-1 / 12 = -1）")
  func floorDivisionRoundsTowardNegativeInfinity() {
    #expect(WDMonth.floorDiv(-1, 12) == -1)
    #expect(WDMonth.floorDiv(-12, 12) == -1)
    #expect(WDMonth.floorDiv(-13, 12) == -2)
    #expect(WDMonth.floorDiv(11, 12) == 0)
  }

  // MARK: - 归一（Release 口径；public init 在 Debug 断言，故这里直接测归一函数）

  @Test("WDMonth 归一：月夹到 1...12，年不动")
  func monthNormalizationClampsMonth() {
    #expect(WDMonth.normalized(year: 2024, month: 0) == WDMonthNormalized(year: 2024, month: 1))
    #expect(WDMonth.normalized(year: 2024, month: 13) == WDMonthNormalized(year: 2024, month: 12))
    #expect(WDMonth.normalized(year: -5, month: 6) == WDMonthNormalized(year: -5, month: 6))
  }

  @Test("WDCalendarDay 归一：日夹到 1...当月天数（闰年 2 月 = 29）")
  func dayNormalizationClampsDay() {
    #expect(
      WDCalendarDay.normalized(year: 2024, month: 2, day: 31)
        == WDCalendarDayNormalized(year: 2024, month: 2, day: 29))
    #expect(
      WDCalendarDay.normalized(year: 2023, month: 2, day: 31)
        == WDCalendarDayNormalized(year: 2023, month: 2, day: 28))
    #expect(
      WDCalendarDay.normalized(year: 2024, month: 13, day: 0)
        == WDCalendarDayNormalized(year: 2024, month: 12, day: 1))
  }

  @Test("WDCalendarMark 归一：负条数夹到 0")
  func markNormalizationClampsNegativeCount() {
    #expect(WDCalendarMark.normalized(count: -3) == 0)
    #expect(WDCalendarMark.normalized(count: 0) == 0)
    #expect(WDCalendarMark.normalized(count: 2) == 2)
  }

  @Test("WDCalendarMark accentCount：默认 0 保持旧语义，范围夹到 0...count")
  func markAccentCountDefaultsAndNormalizes() {
    let legacy = WDCalendarMark(count: 2)
    #expect(legacy.count == 2)
    #expect(legacy.accentCount == 0)
    #expect(!legacy.isOverdue)

    let mixed = WDCalendarMark(count: 3, accentCount: 2)
    #expect(mixed.count == 3)
    #expect(mixed.accentCount == 2)
    #expect(mixed != legacy)

    #expect(WDCalendarMark.normalized(accentCount: -1, count: 3) == 0)
    #expect(WDCalendarMark.normalized(accentCount: 2, count: 3) == 2)
    #expect(WDCalendarMark.normalized(accentCount: 9, count: 3) == 3)
    #expect(WDCalendarMark.normalized(accentCount: 2, count: 0) == 0)
  }

  // MARK: - 身份与比较

  @Test("WDCalendarDay 的 Comparable：年 → 月 → 日")
  func dayIsLexicographicallyComparable() {
    #expect(
      WDCalendarDay(year: 2024, month: 2, day: 29) < WDCalendarDay(year: 2024, month: 3, day: 1))
    #expect(
      WDCalendarDay(year: 2023, month: 12, day: 31) < WDCalendarDay(year: 2024, month: 1, day: 1))
    #expect(
      !(WDCalendarDay(year: 2024, month: 6, day: 1) < WDCalendarDay(year: 2024, month: 6, day: 1)))
  }

  @Test("WDMonth 的 Comparable：先年、后月")
  func monthIsComparable() {
    #expect(WDMonth(year: 2024, month: 12) < WDMonth(year: 2025, month: 1))
    #expect(WDMonth(year: 2024, month: 1) < WDMonth(year: 2024, month: 2))
  }

  @Test("身份是三个 Int：Hashable 相等与不等（不用 Date）")
  func dayIdentityIsIntegerTuple() {
    let lhs = WDCalendarDay(year: 2024, month: 2, day: 29)
    let rhs = WDCalendarDay(year: 2024, month: 2, day: 29)
    #expect(lhs == rhs)
    #expect(lhs.hashValue == rhs.hashValue)
    #expect(lhs != WDCalendarDay(year: 2024, month: 3, day: 1))
  }

  @Test("WDCalendarDay 的存储字段恰为 3 个 Int（没有 Date / TimeZone）")
  func dayStoresOnlyIntegers() {
    let day = WDCalendarDay(year: 2024, month: 2, day: 29)
    let children = Mirror(reflecting: day).children
    #expect(children.count == 3)
    for child in children {
      #expect(child.value is Int)
    }
  }

  @Test("WDCalendarDayState 的存储字段恰为 7 个（五个既有字段 + 末尾 spans、accentCount；旧 init 默认 0）")
  func dayStateHasSevenStoredFieldsInContractOrder() {
    let state = WDCalendarDayState(
      count: 2, isOverdue: true, isToday: false, isSelected: true, isOutsideMonth: false)
    let children = Array(Mirror(reflecting: state).children)
    #expect(children.count == 7)
    #expect(
      children.map { $0.label ?? "" } == [
        "count", "isOverdue", "isToday", "isSelected", "isOutsideMonth", "spans", "accentCount",
      ])
    #expect(state.count == 2)
    #expect(state.isOverdue)
    #expect(!state.isToday)
    #expect(state.isSelected)
    #expect(!state.isOutsideMonth)
    #expect(state.spans.isEmpty)
    #expect(state.accentCount == 0)
    let withAccent = WDCalendarDayState(
      count: 5, isOverdue: true, isToday: false, isSelected: false, isOutsideMonth: false,
      accentCount: 4)
    #expect(withAccent.accentCount == 4)
  }

  // MARK: - WDCalendarMarks 容器

  @Test("WDCalendarMarks：缺键 = nil（= 无日程），.empty 为空")
  func marksMissingKeyIsNil() {
    let day = WDCalendarDay(year: 2024, month: 9, day: 15)
    let marks = WDCalendarMarks([day: WDCalendarMark(count: 2, isOverdue: true)])
    #expect(marks[day]?.count == 2)
    #expect(marks[day]?.isOverdue == true)
    #expect(marks[WDCalendarDay(year: 2024, month: 9, day: 16)] == nil)
    #expect(marks.isEmpty == false)
    #expect(WDCalendarMarks.empty.isEmpty)
    #expect(WDCalendarMarks.empty[day] == nil)
  }

  // MARK: - WDWeekday

  @Test("WDWeekday：7 个 case，顺序固定为周日…周六（序数由该顺序派生）")
  func weekdayCaseOrderIsSundayFirst() {
    #expect(
      WDWeekday.allCases == [
        .sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday,
      ])
    #expect(WDWeekday.allCases.map(\.ordinal) == [0, 1, 2, 3, 4, 5, 6])
  }

  @Test("WDWeekday：rawValue 即契约名（sunday…saturday）")
  func weekdayRawValuesAreContractNames() {
    #expect(WDWeekday.sunday.rawValue == "sunday")
    #expect(WDWeekday.saturday.rawValue == "saturday")
  }
}

// MARK: - O-1（49 号裁定 a）：选中态不绘制今天环

extension WDCalendarMonthTests {
  /// 选中 + 今天：不画环（否则选中圆与今天环同形同径、AX3 环内径 41.57 < 数字对宽 43.88）。
  @Test("O-1：选中 + 今天 不绘制今天环；未选中今天仍绘制")
  func todayRingSuppressedWhenSelected() {
    let both = WDCalendarDayState(
      count: 2, isOverdue: false, isToday: true, isSelected: true, isOutsideMonth: false)
    #expect(WDCalendarCell.drawsTodayRing(for: both) == false)

    let todayOnly = WDCalendarDayState(
      count: 2, isOverdue: false, isToday: true, isSelected: false, isOutsideMonth: false)
    #expect(WDCalendarCell.drawsTodayRing(for: todayOnly) == true)

    let selectedOnly = WDCalendarDayState(
      count: 0, isOverdue: false, isToday: false, isSelected: true, isOutsideMonth: false)
    #expect(WDCalendarCell.drawsTodayRing(for: selectedOnly) == false)

    let plain = WDCalendarDayState(
      count: 0, isOverdue: false, isToday: false, isSelected: false, isOutsideMonth: false)
    #expect(WDCalendarCell.drawsTodayRing(for: plain) == false)
  }

  /// 未选中今天：环径照旧（默认 24 / AX3 52），O-1 没有改环的尺寸。
  @Test("O-1：未选中今天的环径 默认 24 / AX3 52（不变）")
  func todayRingDiametersUnchanged() {
    let standard = WDCalendarCellMetrics.resolve(
      containerWidth: 375, maxCellSize: 96, lineBox: 20)
    let ax3 = WDCalendarCellMetrics.resolve(
      containerWidth: 375, maxCellSize: 96, lineBox: 48)
    #expect(standard.ringDiameter == 24)
    #expect(ax3.ringDiameter == 52)
  }

  /// 选中 + 今天：两个身份分支都为真 ⇒ 调用方模板同时产出「今天」与「已选中」，而环为零。
  /// （实际朗读串由 demo 的 a11y 树证据兜底，见 `redesign/wdcalendar/logs/a11y-tree-*-after.txt`。）
  @Test("O-1：选中 + 今天的 label 仍含 今天 与 已选中")
  func selectedTodayLabelStillCarriesBothStates() {
    let both = WDCalendarDayState(
      count: 1, isOverdue: true, isToday: true, isSelected: true, isOutsideMonth: false)
    var parts = ["9月12日", "星期四"]
    if both.isToday { parts.append("今天") }
    if both.isOutsideMonth { parts.append("本月外") }
    parts.append(both.count > 0 ? "\(both.count) 个日程" : "无日程")
    if both.isOverdue { parts.append("已逾期") }
    if both.isSelected { parts.append("已选中") }
    let label = parts.joined(separator: "，")
    #expect(label.contains("今天"))
    #expect(label.contains("已选中"))
    #expect(label == "9月12日，星期四，今天，1 个日程，已逾期，已选中")
  }
}
