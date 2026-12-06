import Foundation
import Testing

@testable import WisdomUI

@Suite("日期网格锚点（逐格派生上提）")
struct WDDatePickerGridAnchorsTests {
  private static var calendar: Calendar {
    var value = Calendar(identifier: .gregorian)
    value.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
    value.firstWeekday = 2
    return value
  }

  private static func day(_ year: Int, _ month: Int, _ dayOfMonth: Int) -> Date {
    var components = DateComponents()
    components.year = year
    components.month = month
    components.day = dayOfMonth
    return calendar.date(from: components) ?? Date(timeIntervalSince1970: 0)
  }

  /// 旧实现（逐格重算）作为等价性基准：改造后必须与它逐格一致。
  private static func legacyFlags(
    day dayValue: Date,
    range: ClosedRange<Date>?,
    bounds: ClosedRange<Date>?,
    selection: Date?,
    focusedDay: Date?,
    isRangeMode: Bool,
    today: Date
  ) -> WDDatePickerGridAnchors.Flags {
    let calendar = Self.calendar
    let target = calendar.startOfDay(for: dayValue)
    var endpoint = false
    if isRangeMode, let range {
      endpoint =
        target == calendar.startOfDay(for: range.lowerBound)
        || target == calendar.startOfDay(for: range.upperBound)
    }
    let selected: Bool
    if isRangeMode {
      selected = endpoint
    } else if let selection {
      selected = calendar.isDate(selection, inSameDayAs: dayValue)
    } else {
      selected = false
    }
    var inRange = false
    if isRangeMode, let range {
      let lower = calendar.startOfDay(for: range.lowerBound)
      let upper = calendar.startOfDay(for: range.upperBound)
      inRange = target >= lower && target <= upper
    }
    var isAllowed = true
    if let bounds {
      let lower = calendar.startOfDay(for: bounds.lowerBound)
      let upper = calendar.startOfDay(for: bounds.upperBound)
      isAllowed = target >= lower && target <= upper
    }
    return WDDatePickerGridAnchors.Flags(
      isSelected: selected,
      isRangeEndpoint: endpoint,
      isInRange: inRange,
      isToday: target == calendar.startOfDay(for: today),
      isKeyboardFocused: focusedDay.map { calendar.isDate($0, inSameDayAs: dayValue) } ?? false,
      isAllowed: isAllowed
    )
  }

  @Test("派生标记与旧的逐格重算逐格一致（含跨月、范围端点、禁用边界）")
  func flagsMatchLegacyPerCellComputation() {
    let calendar = Self.calendar
    let base = Self.day(2026, 12, 1)
    let days = (0..<42).compactMap { calendar.date(byAdding: .day, value: $0, to: base) }
    let today = Self.day(2026, 12, 5)
    let selection = Self.day(2026, 12, 9)
    let focusedDay = Self.day(2026, 12, 11)
    let range: ClosedRange<Date>? = Self.day(2026, 12, 8)...Self.day(2026, 12, 20)
    let bounds: ClosedRange<Date>? = Self.day(2026, 11, 15)...Self.day(2026, 12, 25)

    for isRangeMode in [false, true] {
      for caseRange in [nil, range] as [ClosedRange<Date>?] {
        for caseBounds in [nil, bounds] as [ClosedRange<Date>?] {
          let anchors = WDDatePickerGridAnchors.derive(
            range: caseRange,
            bounds: caseBounds,
            selection: selection,
            focusedDay: focusedDay,
            today: today,
            normalize: { calendar.startOfDay(for: $0) }
          )
          for dayValue in days {
            let actual = anchors.flags(
              forDayStart: calendar.startOfDay(for: dayValue), isRangeMode: isRangeMode)
            let expected = Self.legacyFlags(
              day: dayValue,
              range: caseRange,
              bounds: caseBounds,
              selection: selection,
              focusedDay: focusedDay,
              isRangeMode: isRangeMode,
              today: today
            )
            #expect(actual == expected, "逐格不一致：\(dayValue) isRangeMode=\(isRangeMode)")
          }
        }
      }
    }
  }

  @Test("一次派生只归一化常数次，逐格判定不再触碰日历")
  func derivationNormalizesConstantTimes() {
    let calendar = Self.calendar
    var calls = 0
    let anchors = WDDatePickerGridAnchors.derive(
      range: Self.day(2026, 12, 8)...Self.day(2026, 12, 20),
      bounds: Self.day(2026, 11, 15)...Self.day(2026, 12, 25),
      selection: Self.day(2026, 12, 9),
      focusedDay: Self.day(2026, 12, 11),
      today: Self.day(2026, 12, 5)
    ) { date in
      calls += 1
      return calendar.startOfDay(for: date)
    }
    // 范围 2 + 边界 2 + 选中 1 + 焦点 1 + 今日 1 = 7（与格数无关）
    let derivedCalls = calls
    #expect(derivedCalls == 7, "派生归一化次数应为常数 7，实测 \(derivedCalls)")

    let base = Self.day(2026, 12, 1)
    for offset in 0..<42 {
      let dayValue = calendar.date(byAdding: .day, value: offset, to: base) ?? base
      _ = anchors.flags(forDayStart: calendar.startOfDay(for: dayValue), isRangeMode: true)
    }
    #expect(calls == derivedCalls, "42 格判定不得再触发归一化（实测增加 \(calls - derivedCalls) 次）")
  }

  @Test("改焦点日只影响受影响的那两格")
  func focusChangeTouchesOnlyAffectedCells() {
    let calendar = Self.calendar
    let base = Self.day(2026, 12, 1)
    let days = (0..<42).compactMap { calendar.date(byAdding: .day, value: $0, to: base) }
    let today = Self.day(2026, 12, 5)

    func flags(focus: Date?) -> [WDDatePickerGridAnchors.Flags] {
      let anchors = WDDatePickerGridAnchors.derive(
        range: nil, bounds: nil, selection: nil, focusedDay: focus, today: today,
        normalize: { calendar.startOfDay(for: $0) })
      return days.map {
        anchors.flags(forDayStart: calendar.startOfDay(for: $0), isRangeMode: false)
      }
    }

    let first = Self.day(2026, 12, 11)
    let second = Self.day(2026, 12, 12)
    let before = flags(focus: first)
    let after = flags(focus: second)
    let changed = zip(days, zip(before, after))
      .filter { $0.1.0 != $0.1.1 }
      .map { calendar.startOfDay(for: $0.0) }
    #expect(
      Set(changed) == Set([calendar.startOfDay(for: first), calendar.startOfDay(for: second)]),
      "只有原焦点格与新焦点格应发生变化，实测 \(changed.count) 格"
    )
  }
}
