import Foundation
import Testing

@testable import WisdomUI

/// 42 槽纯逻辑（T2.2）：周起始、闰年、跨年、补位、标记上限、点击写入顺序。
///
/// 全部输入输出都是值类型（无视图、无时钟、无 `Calendar`），因此可以逐格断言。
struct WDCalendarGridSlotsTests {
  private static let sunday = WDWeekday.sunday
  private static let monday = WDWeekday.monday
  private static let saturday = WDWeekday.saturday

  private static func day(_ year: Int, _ month: Int, _ day: Int) -> WDCalendarDay {
    WDCalendarDay(year: year, month: month, day: day)
  }

  // MARK: - 星期序数（纯 Int）

  @Test("weekdayOrdinal：1970-01-01 = 周四（纪元锚点），2000-01-01 = 周六")
  func weekdayOrdinalMatchesKnownDates() {
    #expect(WDCalendarMonthGrid.weekdayOrdinal(of: Self.day(1970, 1, 1)) == 4)
    #expect(WDCalendarMonthGrid.weekdayOrdinal(of: Self.day(1969, 12, 31)) == 3)
    #expect(WDCalendarMonthGrid.weekdayOrdinal(of: Self.day(2000, 1, 1)) == 6)
    #expect(WDCalendarMonthGrid.weekdayOrdinal(of: Self.day(2024, 1, 1)) == 1)
    #expect(WDCalendarMonthGrid.weekdayOrdinal(of: Self.day(2024, 2, 29)) == 4)
    #expect(WDCalendarMonthGrid.weekdayOrdinal(of: Self.day(2024, 12, 31)) == 2)
  }

  @Test("daysSinceEpoch：纪元为 0、前后各一天连续、闰年 2/29 与 12/31 跨年都连续")
  func daysSinceEpochIsContinuous() {
    #expect(WDCalendarMonthGrid.daysSinceEpoch(Self.day(1970, 1, 1)) == 0)
    #expect(WDCalendarMonthGrid.daysSinceEpoch(Self.day(1970, 1, 2)) == 1)
    #expect(WDCalendarMonthGrid.daysSinceEpoch(Self.day(1969, 12, 31)) == -1)
    #expect(
      WDCalendarMonthGrid.daysSinceEpoch(Self.day(2024, 2, 29))
        - WDCalendarMonthGrid.daysSinceEpoch(Self.day(2024, 2, 28)) == 1)
    #expect(
      WDCalendarMonthGrid.daysSinceEpoch(Self.day(2025, 1, 1))
        - WDCalendarMonthGrid.daysSinceEpoch(Self.day(2024, 12, 31)) == 1)
  }

  // MARK: - 月长与闰年

  @Test("daysInMonth：31/30/28/29 与闰年规则（2024、2000 闰；2023、1900 平）")
  func daysInMonthCoversLeapRules() {
    #expect(WDCalendarDay.daysInMonth(year: 2023, month: 2) == 28)
    #expect(WDCalendarDay.daysInMonth(year: 2024, month: 2) == 29)
    #expect(WDCalendarDay.daysInMonth(year: 1900, month: 2) == 28)
    #expect(WDCalendarDay.daysInMonth(year: 2000, month: 2) == 29)
    #expect(WDCalendarDay.daysInMonth(year: 2024, month: 4) == 30)
    #expect(WDCalendarDay.daysInMonth(year: 2024, month: 12) == 31)
    #expect(WDCalendarDay.isLeapYear(2024))
    #expect(!WDCalendarDay.isLeapYear(2023))
    #expect(!WDCalendarDay.isLeapYear(1900))
    #expect(WDCalendarDay.isLeapYear(2000))
  }

  // MARK: - 42 槽与 weekStart

  @Test("42 槽：恒为 42 格、逐格 +1 天、无空行")
  func slotsAreAlwaysFortyTwoConsecutiveDays() {
    for month in [
      WDMonth(year: 2024, month: 2), WDMonth(year: 2023, month: 2),
      WDMonth(year: 2024, month: 12), WDMonth(year: 2025, month: 1),
      WDMonth(year: 2024, month: 9),
    ] {
      let slots = WDCalendarMonthGrid.slots(month: month, weekStart: Self.sunday)
      #expect(slots.count == WDCalendarMonthGrid.slotCount)
      #expect(slots.count == 42)
      for index in 1..<slots.count {
        #expect(WDCalendarMonthGrid.nextDay(slots[index - 1]) == slots[index])
      }
      #expect(Set(slots).count == slots.count)
    }
  }

  @Test("weekStart：第 0 槽的星期恒等于 weekStart（周日/周一/周六）")
  func slotZeroHonoursWeekStart() {
    let month = WDMonth(year: 2024, month: 9)
    for weekStart in [Self.sunday, Self.monday, Self.saturday] {
      let slots = WDCalendarMonthGrid.slots(month: month, weekStart: weekStart)
      #expect(WDCalendarMonthGrid.weekdayOrdinal(of: slots[0]) == weekStart.ordinal)
      #expect(slots.count == 42)
    }
  }

  @Test("weekStart 三种：2024-09（1 号是周日）的前导补位分别为 0 / 6 / 1，首格 9/1、8/26、8/31")
  func leadingBlanksForThreeWeekStarts() {
    let month = WDMonth(year: 2024, month: 9)
    #expect(WDCalendarMonthGrid.leadingBlankCount(month: month, weekStart: Self.sunday) == 0)
    #expect(WDCalendarMonthGrid.leadingBlankCount(month: month, weekStart: Self.monday) == 6)
    #expect(WDCalendarMonthGrid.leadingBlankCount(month: month, weekStart: Self.saturday) == 1)
    #expect(
      WDCalendarMonthGrid.slots(month: month, weekStart: Self.sunday)[0] == Self.day(2024, 9, 1))
    #expect(
      WDCalendarMonthGrid.slots(month: month, weekStart: Self.monday)[0] == Self.day(2024, 8, 26))
    #expect(
      WDCalendarMonthGrid.slots(month: month, weekStart: Self.saturday)[0] == Self.day(2024, 8, 31))
  }

  // MARK: - 闰年 / 跨年 / 补位

  @Test("闰年 2/29：2024-02 窗口含 2/29 且本月恰 29 天；2023-02 恰 28 天")
  func leapDayAppearsOnlyInLeapFebruary() {
    let leapMonth = WDMonth(year: 2024, month: 2)
    let leapSlots = WDCalendarMonthGrid.slots(month: leapMonth, weekStart: Self.sunday)
    #expect(leapSlots.contains(Self.day(2024, 2, 29)))
    #expect(leapSlots.filter { $0.year == 2024 && $0.month == 2 }.count == 29)

    let plainMonth = WDMonth(year: 2023, month: 2)
    let plainSlots = WDCalendarMonthGrid.slots(month: plainMonth, weekStart: Self.sunday)
    // 不直接构造 2023-02-29：那本身就是非法日，Debug 断言会炸（这正是 public init 的守卫在起作用）。
    #expect(!plainSlots.contains { $0.year == 2023 && $0.month == 2 && $0.day == 29 })
    #expect(plainSlots.filter { $0.year == 2023 && $0.month == 2 }.count == 28)
  }

  @Test("12 → 1 跨年：2024-12 的窗口尾是 2025-01-11；2025-01 的窗口头是 2024-12-29")
  func decemberWindowCrossesIntoNextYear() {
    let december = WDCalendarMonthGrid.slots(
      month: WDMonth(year: 2024, month: 12), weekStart: Self.sunday)
    #expect(december.first == Self.day(2024, 12, 1))
    #expect(december.last == Self.day(2025, 1, 11))

    let january = WDCalendarMonthGrid.slots(
      month: WDMonth(year: 2025, month: 1), weekStart: Self.sunday)
    #expect(january.first == Self.day(2024, 12, 29))
    #expect(january.last == Self.day(2025, 2, 8))
  }

  @Test("上下月补位：首尾各若干格 isOutsideMonth = true，本月格恰好等于当月天数")
  func adjacentMonthFillIsMarkedOutside() {
    let month = WDMonth(year: 2024, month: 9)
    let slots = WDCalendarMonthGrid.slots(month: month, weekStart: Self.monday)
    let outside = slots.filter { WDCalendarMonthGrid.isOutside($0, month: month) }
    let inside = slots.filter { !WDCalendarMonthGrid.isOutside($0, month: month) }
    #expect(outside.count == 42 - 30)
    #expect(inside.count == 30)
    #expect(inside.first == Self.day(2024, 9, 1))
    #expect(inside.last == Self.day(2024, 9, 30))
    // 前 6 格是 8 月末（补位），后 6 格是 10 月初（补位）。
    #expect(slots.prefix(6).allSatisfy { $0.month == 8 })
    #expect(slots.suffix(6).allSatisfy { $0.month == 10 })
  }

  @Test("跨月导航：nextDay / previousDay 在月末月初、年末年初互逆")
  func dayNavigationIsInvertibleAtBoundaries() {
    let pairs: [(WDCalendarDay, WDCalendarDay)] = [
      (Self.day(2024, 2, 28), Self.day(2024, 2, 29)),
      (Self.day(2024, 2, 29), Self.day(2024, 3, 1)),
      (Self.day(2023, 2, 28), Self.day(2023, 3, 1)),
      (Self.day(2024, 12, 31), Self.day(2025, 1, 1)),
      (Self.day(2024, 9, 30), Self.day(2024, 10, 1)),
    ]
    for (current, next) in pairs {
      #expect(WDCalendarMonthGrid.nextDay(current) == next)
      #expect(WDCalendarMonthGrid.previousDay(next) == current)
    }
    #expect(WDCalendarMonthGrid.previousDay(Self.day(2025, 1, 1)) == Self.day(2024, 12, 31))
  }

  @Test("确定性：同一 (month, weekStart) 连续两次输出逐格相同")
  func slotsAreDeterministic() {
    let month = WDMonth(year: 2024, month: 2)
    let first = WDCalendarMonthGrid.slots(month: month, weekStart: Self.monday)
    let second = WDCalendarMonthGrid.slots(month: month, weekStart: Self.monday)
    #expect(first == second)
  }

  // MARK: - 标记上限与状态

  @Test("marks 缺键 = 无日程；count > 3 只画 3 点，真实数量仍进状态")
  func marksCapDotsButKeepTrueCount() {
    let day = Self.day(2024, 9, 15)
    #expect(WDCalendarMonthGrid.visibleDotCount(for: nil) == 0)
    #expect(WDCalendarMonthGrid.visibleDotCount(for: WDCalendarMark(count: 0)) == 0)
    #expect(WDCalendarMonthGrid.visibleDotCount(for: WDCalendarMark(count: 1)) == 1)
    #expect(WDCalendarMonthGrid.visibleDotCount(for: WDCalendarMark(count: 3)) == 3)
    #expect(WDCalendarMonthGrid.visibleDotCount(for: WDCalendarMark(count: 4)) == 3)
    #expect(WDCalendarMonthGrid.visibleDotCount(for: WDCalendarMark(count: 9)) == 3)

    let state = WDCalendarMonthGrid.dayState(
      day: day,
      month: WDMonth(year: 2024, month: 9),
      marks: WDCalendarMarks([day: WDCalendarMark(count: 9, isOverdue: true)]),
      today: day,
      selection: day)
    #expect(state.count == 9)
    #expect(state.isOverdue)
    #expect(WDCalendarMonthGrid.visibleDotCount(for: WDCalendarMark(count: state.count)) == 3)
  }

  @Test("accent 点样式：前 N 个强调色，默认 0 与旧渲染一致")
  func accentDotStylesPreserveLegacyDefaults() {
    #expect(WDCalendarMonthGrid.visibleAccentCount(for: nil) == 0)
    #expect(WDCalendarMonthGrid.dotStyles(for: nil) == [])
    // 旧调用不传 accentCount：中性圆点 / 逾期方块序列与 0.2.6 完全一致。
    #expect(WDCalendarMonthGrid.dotStyles(for: WDCalendarMark(count: 2)) == [.neutral, .neutral])
    #expect(
      WDCalendarMonthGrid.dotStyles(for: WDCalendarMark(count: 2, isOverdue: true))
        == [.overdue, .overdue])
    // accent > 0：个人来源点在最前，其余仍按原中性/逾期规则。
    #expect(
      WDCalendarMonthGrid.dotStyles(for: WDCalendarMark(count: 2, accentCount: 1))
        == [.accent, .neutral])
    #expect(
      WDCalendarMonthGrid.dotStyles(for: WDCalendarMark(count: 2, isOverdue: true, accentCount: 1))
        == [.accent, .overdue])
    #expect(
      WDCalendarMonthGrid.dotStyles(for: WDCalendarMark(count: 3, accentCount: 3))
        == [.accent, .accent, .accent])
    #expect(
      WDCalendarMonthGrid.dotStyles(for: WDCalendarMark(count: 5, accentCount: 4))
        == [.accent, .accent, .accent])
    let capped = WDCalendarMark(count: 5, accentCount: 2)
    #expect(WDCalendarMonthGrid.visibleAccentCount(for: capped) == 2)
    #expect(WDCalendarMark(count: 2, accentCount: 0) == WDCalendarMark(count: 2))
  }

  @Test("dayState.accentCount：完整语义值不随可见 3 点截断，缺键默认 0，供读屏模板识别个人来源")
  func dayStateKeepsFullAccentCountForAccessibility() {
    let day = Self.day(2024, 9, 15)
    let month = WDMonth(year: 2024, month: 9)
    let mark = WDCalendarMark(count: 5, isOverdue: true, accentCount: 4)
    let marks = WDCalendarMarks([day: mark])
    let state = WDCalendarMonthGrid.dayState(
      day: day, month: month, marks: marks, today: day, selection: nil)
    #expect(WDCalendarMonthGrid.visibleDotCount(for: mark) == 3)
    #expect(WDCalendarMonthGrid.visibleAccentCount(for: mark) == 3)
    #expect(state.count == 5)
    #expect(state.isOverdue)
    #expect(state.accentCount == 4)
    #expect(state.spans.isEmpty)
    let missing = WDCalendarMonthGrid.dayState(
      day: Self.day(2024, 9, 16), month: month, marks: marks, today: day, selection: nil)
    #expect(missing.count == 0)
    #expect(missing.accentCount == 0)
  }

  @Test("dayState：today / selection / 本月外 三个布尔由输入决定（库内不读时钟）")
  func dayStateDerivesFlagsFromInputs() {
    let month = WDMonth(year: 2024, month: 9)
    let today = Self.day(2024, 9, 12)
    let selection = Self.day(2024, 9, 15)
    let marks = WDCalendarMarks([today: WDCalendarMark(count: 2)])

    let todayState = WDCalendarMonthGrid.dayState(
      day: today, month: month, marks: marks, today: today, selection: selection)
    #expect(todayState.isToday)
    #expect(!todayState.isSelected)
    #expect(todayState.count == 2)

    let selectedState = WDCalendarMonthGrid.dayState(
      day: selection, month: month, marks: marks, today: today, selection: selection)
    #expect(selectedState.isSelected)
    #expect(!selectedState.isToday)
    #expect(selectedState.count == 0)
    #expect(!selectedState.isOverdue)

    let outsideState = WDCalendarMonthGrid.dayState(
      day: Self.day(2024, 10, 1), month: month, marks: marks, today: today, selection: selection)
    #expect(outsideState.isOutsideMonth)
    #expect(!outsideState.isToday)
    #expect(!outsideState.isSelected)
  }

  // MARK: - 点击写入顺序（先 month 后 selection）

  @Test("点补位日：写入顺序恰为 [month, selection]，且 month = 该格所在月")
  func tapOutsideDayWritesMonthThenSelection() {
    var writes: [String] = []
    var writtenMonth: WDMonth?
    var writtenSelection: WDCalendarDay?

    WDCalendarMonthGrid.handleTap(
      Self.day(2024, 10, 1),
      in: WDMonth(year: 2024, month: 9),
      writeMonth: { month in
        writes.append("month")
        writtenMonth = month
      },
      writeSelection: { day in
        writes.append("selection")
        writtenSelection = day
      })

    #expect(writes == ["month", "selection"])
    #expect(writtenMonth == WDMonth(year: 2024, month: 10))
    #expect(writtenSelection == Self.day(2024, 10, 1))
  }

  @Test("点本月日：只写 selection（不写 month）")
  func tapInsideDayWritesSelectionOnly() {
    var writes: [String] = []
    var writtenMonth: WDMonth?
    var writtenSelection: WDCalendarDay?

    WDCalendarMonthGrid.handleTap(
      Self.day(2024, 9, 15),
      in: WDMonth(year: 2024, month: 9),
      writeMonth: { month in
        writes.append("month")
        writtenMonth = month
      },
      writeSelection: { day in
        writes.append("selection")
        writtenSelection = day
      })

    #expect(writes == ["selection"])
    #expect(writtenMonth == nil)
    #expect(writtenSelection == Self.day(2024, 9, 15))
  }

  @Test("点已选中的日：仍然只写一次 selection（点已选不取消、无清除）")
  func tapOnSelectedDayKeepsSelection() {
    let selected = Self.day(2024, 9, 15)
    var writes: [String] = []
    var writtenSelection: WDCalendarDay?

    WDCalendarMonthGrid.handleTap(
      selected,
      in: WDMonth(year: 2024, month: 9),
      writeMonth: { _ in writes.append("month") },
      writeSelection: { day in
        writes.append("selection")
        writtenSelection = day
      })

    #expect(writes == ["selection"])
    #expect(writtenSelection == selected)
  }

  // MARK: - 星期列顺序与翻月焦点

  @Test("星期表头列顺序：从 weekStart 起 7 个，只由 weekStart 决定")
  func weekdayColumnOrderStartsAtWeekStart() {
    let sundayFirst = WDCalendarMonthGrid.weekdayColumnOrder(weekStart: Self.sunday)
    #expect(sundayFirst == [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday])
    let mondayFirst = WDCalendarMonthGrid.weekdayColumnOrder(weekStart: Self.monday)
    #expect(mondayFirst == [.monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday])
    let saturdayFirst = WDCalendarMonthGrid.weekdayColumnOrder(weekStart: Self.saturday)
    #expect(
      saturdayFirst == [.saturday, .sunday, .monday, .tuesday, .wednesday, .thursday, .friday])
    #expect(Set(saturdayFirst).count == 7)
  }

  @Test("翻月焦点：保留同一天号；目标月没有这一天则落到 1 号")
  func focusDayKeepsDayNumberOrFallsBackToOne() {
    #expect(
      WDCalendarMonthGrid.dayKeepingDayNumber(
        Self.day(2024, 9, 15), in: WDMonth(year: 2024, month: 10))
        == Self.day(2024, 10, 15))
    #expect(
      WDCalendarMonthGrid.dayKeepingDayNumber(
        Self.day(2024, 1, 31), in: WDMonth(year: 2024, month: 2))
        == Self.day(2024, 2, 1))
    #expect(
      WDCalendarMonthGrid.dayKeepingDayNumber(
        Self.day(2024, 2, 29), in: WDMonth(year: 2025, month: 2))
        == Self.day(2025, 2, 1))
    #expect(
      WDCalendarMonthGrid.dayKeepingDayNumber(
        Self.day(2024, 12, 31), in: WDMonth(year: 2025, month: 1))
        == Self.day(2025, 1, 31))
  }

  @Test("翻月：只写 month（签名里没有 selection ⇒ 选中不可能被翻月清掉）")
  func flipWritesMonthOnly() {
    var writes: [String] = []
    var writtenMonth: WDMonth?

    WDCalendarMonthGrid.handleFlip(
      month: WDMonth(year: 2024, month: 12),
      by: 1,
      writeMonth: { month in
        writes.append("month")
        writtenMonth = month
      })

    #expect(writes == ["month"])
    #expect(writtenMonth == WDMonth(year: 2025, month: 1))
  }
}
