import Foundation
import Testing

@testable import WisdomUI

/// v0.4 跨日条：值类型、渲染有效性过滤、逐日状态、泳道分配与契约/默认值/签名回归（纯逻辑，无 UI）。
struct WDCalendarMonthSpanTests {
  private func makeDay(_ year: Int, _ month: Int, _ day: Int) -> WDCalendarDay {
    WDCalendarDay(year: year, month: month, day: day)
  }

  /// base 之后第 offset 天（offset >= 0）。
  private func shifted(_ base: WDCalendarDay, by offset: Int) -> WDCalendarDay {
    var cursor = base
    for _ in 0..<offset {
      cursor = WDCalendarMonthGrid.nextDay(cursor)
    }
    return cursor
  }

  // MARK: - 值类型：WDCalendarSpan / 默认 tone / allCases

  @Test("WDCalendarSpan：默认 isOverdue=false、tone=.tone1；显式字段原样保留；Hashable")
  func spanDefaultsAndValueSemantics() {
    let start = makeDay(2026, 12, 18)
    let end = makeDay(2026, 12, 20)
    let span = WDCalendarSpan(id: "trip", start: start, end: end)
    #expect(span.id == "trip")
    #expect(span.start == start)
    #expect(span.end == end)
    #expect(span.isOverdue == false)
    #expect(span.tone == .tone1)

    let overdue = WDCalendarSpan(
      id: "overdue", start: start, end: end, isOverdue: true, tone: .tone4)
    #expect(overdue.isOverdue)
    #expect(overdue.tone == .tone4)
    #expect(span != overdue)

    let equalCopy = WDCalendarSpan(id: "trip", start: start, end: end)
    #expect(span == equalCopy)
    #expect(Set([span, equalCopy]).count == 1)
    #expect(span.hashValue == equalCopy.hashValue)
  }

  @Test("WDCalendarSpanTone：rawValue 恰为契约 tone-1…tone-6（顺序固定、默认 tone1）")
  func spanToneCasesMatchContract() {
    #expect(WDCalendarSpanTone.allCases == [.tone1, .tone2, .tone3, .tone4, .tone5, .tone6])
    #expect(
      WDCalendarSpanTone.allCases.map(\.rawValue) == [
        "tone-1", "tone-2", "tone-3", "tone-4", "tone-5", "tone-6",
      ])
    #expect(WDCalendarSpanTone.allCases.first == .tone1)
    #expect(
      WDCalendarSpan(id: "d", start: makeDay(2026, 1, 1), end: makeDay(2026, 1, 2)).tone
        == .tone1)
  }

  @Test("WDCalendarSpans：私有存储有序包装保留调用方顺序、count / isEmpty / 下标 / all")
  func spansWrapperPreservesCallerOrder() {
    let a = WDCalendarSpan(id: "a", start: makeDay(2026, 12, 1), end: makeDay(2026, 12, 3))
    let b = WDCalendarSpan(
      id: "b", start: makeDay(2026, 12, 1), end: makeDay(2026, 12, 2), tone: .tone2)
    let c = WDCalendarSpan(
      id: "c", start: makeDay(2026, 12, 4), end: makeDay(2026, 12, 8), isOverdue: true,
      tone: .tone6)
    let spans = WDCalendarSpans([c, a, b])
    #expect(spans.count == 3)
    #expect(!spans.isEmpty)
    #expect(spans[0].id == "c")
    #expect(spans[1].id == "a")
    #expect(spans[2].id == "b")
    #expect(spans.all.map(\.id) == ["c", "a", "b"])

    #expect(WDCalendarSpans.empty.isEmpty)
    #expect(WDCalendarSpans.empty.count == 0)
    #expect(WDCalendarSpans().isEmpty)
    #expect(WDCalendarSpans([]).isEmpty)
    #expect(WDCalendarSpans([b]).all == [b])
  }

  @Test("WDCalendarSpanState：Equatable/Sendable 值语义 + 字段顺序 isOverdue/tone/dayIndex/dayCount")
  func spanStateFields() {
    let state = WDCalendarSpanState(isOverdue: true, tone: .tone3, dayIndex: 2, dayCount: 5)
    #expect(state.isOverdue)
    #expect(state.tone == .tone3)
    #expect(state.dayIndex == 2)
    #expect(state.dayCount == 5)
    #expect(state == WDCalendarSpanState(isOverdue: true, tone: .tone3, dayIndex: 2, dayCount: 5))
    #expect(state != WDCalendarSpanState(isOverdue: false, tone: .tone3, dayIndex: 2, dayCount: 5))
    let children = Array(Mirror(reflecting: state).children)
    #expect(children.map { $0.label ?? "" } == ["isOverdue", "tone", "dayIndex", "dayCount"])
  }

  @Test("WDCalendarDayState：spans 默认 []、accentCount 默认 0，依次追加在五个既有字段之后")
  func dayStateAppendsSpansWithEmptyDefault() {
    let legacy = WDCalendarDayState(
      count: 2, isOverdue: true, isToday: false, isSelected: true, isOutsideMonth: false)
    #expect(legacy.spans.isEmpty)
    #expect(legacy.accentCount == 0)
    let spanState = WDCalendarSpanState(
      isOverdue: false, tone: .tone6, dayIndex: 1, dayCount: 2)
    let withSpans = WDCalendarDayState(
      count: 0, isOverdue: false, isToday: true, isSelected: false, isOutsideMonth: true,
      spans: [spanState])
    #expect(withSpans.spans == [spanState])
    #expect(withSpans.accentCount == 0)
    let children = Array(Mirror(reflecting: withSpans).children)
    #expect(children.count == 7)
    #expect(
      children.map { $0.label ?? "" } == [
        "count", "isOverdue", "isToday", "isSelected", "isOutsideMonth", "spans", "accentCount",
      ])
  }

  // MARK: - 渲染有效过滤 + 覆盖状态

  @Test("无效 span（单日 end==start / 倒挂 end<start / 空 id）在渲染与状态逻辑全部丢弃、不崩溃")
  func invalidSpansAreDroppedEverywhere() {
    let d10 = makeDay(2026, 12, 10)
    let d12 = makeDay(2026, 12, 12)
    let d15 = makeDay(2026, 12, 15)
    let valid = WDCalendarSpan(id: "valid", start: d10, end: d12)
    let singleDay = WDCalendarSpan(id: "single", start: d12, end: d12)
    let reversed = WDCalendarSpan(id: "reversed", start: d15, end: d10)
    let emptyID = WDCalendarSpan(id: "", start: d10, end: d15)
    let raw = [singleDay, valid, reversed, emptyID]
    let spans = WDCalendarSpans(raw)

    #expect(WDCalendarMonthGrid.isRenderableSpan(valid))
    #expect(!WDCalendarMonthGrid.isRenderableSpan(singleDay))
    #expect(!WDCalendarMonthGrid.isRenderableSpan(reversed))
    #expect(!WDCalendarMonthGrid.isRenderableSpan(emptyID))
    #expect(WDCalendarMonthGrid.renderableSpans(spans).map(\.id) == ["valid"])
    #expect(WDCalendarMonthGrid.renderableSpans(raw).map(\.id) == ["valid"])

    // 覆盖查询：只有 valid 生效（d12 是它第 3 天 / 共 3 天）；倒挂的 reversed 不覆盖 d15。
    for day in [d10, d12] {
      let states = WDCalendarMonthGrid.coveringSpanStates(spans: spans, day: day)
      #expect(states.count == 1)
      #expect(
        states.first
          == WDCalendarSpanState(
            isOverdue: false, tone: .tone1, dayIndex: day == d12 ? 3 : 1, dayCount: 3))
      #expect(WDCalendarMonthGrid.coveringSpanStates(spans: raw, day: day).count == 1)
    }
    #expect(WDCalendarMonthGrid.coveringSpanStates(spans: spans, day: d15).isEmpty)

    // 泳道分配：无效项不占泳道、不返回、不必可见。
    let assignments = WDCalendarMonthGrid.assignLanes(spans: spans, capacity: 3)
    #expect(assignments.map(\.span.id) == ["valid"])
    #expect(assignments.map(\.lane) == [0])
    #expect(assignments.map(\.visible) == [true])
    #expect(WDCalendarMonthGrid.assignLanes(spans: raw, capacity: 3).map(\.span.id) == ["valid"])

    // 每格状态：无效项不进 spans（也不影响 marks 语义）。
    let state = WDCalendarMonthGrid.dayState(
      day: d12, month: WDMonth(year: 2026, month: 12), marks: .empty, today: d15,
      selection: nil, spans: spans)
    #expect(state.spans.count == 1)
    #expect(state.spans.first?.dayIndex == 3)
    #expect(state.spans.first?.dayCount == 3)
    let d15State = WDCalendarMonthGrid.dayState(
      day: d15, month: WDMonth(year: 2026, month: 12), marks: .empty, today: d15,
      selection: nil, spans: spans)
    #expect(d15State.spans.isEmpty)
  }

  @Test("覆盖含首尾：跨年 12/28→1/2 的 dayIndex 1...6 / dayCount 6；重叠事件按调用方顺序")
  func coveringStatesAreInclusiveAndOrdered() {
    let start = makeDay(2026, 12, 28)
    let end = makeDay(2027, 1, 2)
    let long = WDCalendarSpan(id: "long", start: start, end: end, tone: .tone2)
    let short = WDCalendarSpan(
      id: "short", start: makeDay(2026, 12, 30), end: makeDay(2026, 12, 31),
      isOverdue: true, tone: .tone5)
    let longFirst = WDCalendarSpans([long, short])
    let shortFirst = WDCalendarSpans([short, long])

    let expected: [(WDCalendarDay, Int, Int?)] = [
      (makeDay(2026, 12, 27), 0, nil),
      (makeDay(2026, 12, 28), 1, 1),
      (makeDay(2026, 12, 29), 1, 2),
      (makeDay(2026, 12, 30), 2, 3),
      (makeDay(2026, 12, 31), 2, 4),
      (makeDay(2027, 1, 1), 1, 5),
      (makeDay(2027, 1, 2), 1, 6),
      (makeDay(2027, 1, 3), 0, nil),
    ]
    for (day, stateCount, longDayIndex) in expected {
      let states = WDCalendarMonthGrid.coveringSpanStates(spans: longFirst, day: day)
      #expect(states.count == stateCount, "day \(day)")
      if let longDayIndex {
        let longState = states.first { $0.tone == .tone2 }
        #expect(
          longState
            == WDCalendarSpanState(
              isOverdue: false, tone: .tone2, dayIndex: longDayIndex, dayCount: 6))
        #expect(longState?.isOverdue == false)
      }
    }

    // 重叠日 12/30：long 第 3/6 天，short 第 1/2 天（逾期保持、tone 保持）。
    let onDec30 = WDCalendarMonthGrid.coveringSpanStates(
      spans: longFirst, day: makeDay(2026, 12, 30))
    #expect(
      onDec30 == [
        WDCalendarSpanState(isOverdue: false, tone: .tone2, dayIndex: 3, dayCount: 6),
        WDCalendarSpanState(isOverdue: true, tone: .tone5, dayIndex: 1, dayCount: 2),
      ])
    let reversedOrder = WDCalendarMonthGrid.coveringSpanStates(
      spans: shortFirst, day: makeDay(2026, 12, 30))
    #expect(reversedOrder.map(\.tone) == [.tone5, .tone2])
    let onDec31Short = WDCalendarMonthGrid.coveringSpanStates(
      spans: longFirst, day: makeDay(2026, 12, 31)
    ).first { $0.tone == .tone5 }
    #expect(
      onDec31Short
        == WDCalendarSpanState(
          isOverdue: true, tone: .tone5, dayIndex: 2, dayCount: 2))
  }

  @Test("dayState：count/isOverdue 仍只描述 marks；spans 独立追加（含本月外补位日、逾期互不覆盖）")
  func dayStateKeepsMarksSemanticsAndAddsSpans() {
    let day = makeDay(2026, 12, 19)
    let month = WDMonth(year: 2026, month: 12)
    let marks = WDCalendarMarks([day: WDCalendarMark(count: 3, isOverdue: true)])
    let span = WDCalendarSpan(
      id: "family", start: makeDay(2026, 12, 18), end: makeDay(2026, 12, 20), tone: .tone3)
    let state = WDCalendarMonthGrid.dayState(
      day: day, month: month, marks: marks, today: day, selection: day,
      spans: WDCalendarSpans([span]))
    #expect(state.count == 3)
    #expect(state.isOverdue)
    #expect(state.isToday)
    #expect(state.isSelected)
    #expect(!state.isOutsideMonth)
    #expect(
      state.spans == [
        WDCalendarSpanState(
          isOverdue: false, tone: .tone3, dayIndex: 2, dayCount: 3)
      ])

    // 只有跨日事件：marks 语义保持空（不把跨日事件折进 count / isOverdue）。
    let spanOnly = WDCalendarSpan(
      id: "overdue", start: makeDay(2026, 12, 18), end: makeDay(2026, 12, 20),
      isOverdue: true, tone: .tone4)
    let outside = WDCalendarMonthGrid.dayState(
      day: makeDay(2026, 12, 19), month: month, marks: .empty, today: makeDay(2027, 1, 1),
      selection: nil, spans: WDCalendarSpans([spanOnly]))
    #expect(outside.count == 0)
    #expect(!outside.isOverdue)
    #expect(
      outside.spans == [
        WDCalendarSpanState(
          isOverdue: true, tone: .tone4, dayIndex: 2, dayCount: 3)
      ])
    #expect(outside.spans[0].tone == .tone4)

    // 既有调用（不传 spans）仍工作：spans 默认空。
    let legacyCall = WDCalendarMonthGrid.dayState(
      day: day, month: month, marks: marks, today: day, selection: nil)
    #expect(legacyCall.count == 3)
    #expect(legacyCall.isOverdue)
    #expect(legacyCall.spans.isEmpty)

    // 本月外补位日仍拿到完整覆盖状态（跨月不断）。
    let leading = WDCalendarMonthGrid.dayState(
      day: makeDay(2026, 11, 30), month: month, marks: .empty, today: day, selection: nil,
      spans: WDCalendarSpans([
        WDCalendarSpan(id: "cross-month", start: makeDay(2026, 11, 29), end: makeDay(2026, 12, 1))
      ]))
    #expect(leading.isOutsideMonth)
    #expect(
      leading.spans == [
        WDCalendarSpanState(
          isOverdue: false, tone: .tone1, dayIndex: 2, dayCount: 3)
      ])
  }

  // MARK: - 泳道分配

  @Test("乱序输入优先级：每道保存全部已占区间（不能只看最后一条 end），同色不同色都不影响分道")
  func unsortedPriorityUsesAllPriorIntervals() {
    let base = makeDay(2026, 3, 1)
    let a = WDCalendarSpan(id: "A", start: shifted(base, by: 10), end: shifted(base, by: 20))
    let b = WDCalendarSpan(id: "B", start: shifted(base, by: 1), end: shifted(base, by: 5))
    let c = WDCalendarSpan(id: "C", start: shifted(base, by: 7), end: shifted(base, by: 12))
    let d = WDCalendarSpan(id: "D", start: shifted(base, by: 13), end: shifted(base, by: 14))
    let e = WDCalendarSpan(id: "E", start: shifted(base, by: 21), end: shifted(base, by: 22))
    let assignments = WDCalendarMonthGrid.assignLanes(
      spans: [a, b, c, d, e], capacity: 3)
    #expect(assignments.map(\.span.id) == ["A", "B", "C", "D", "E"])
    // A 先占 lane0 [10,20]；B 乱序但早于 A，仍可与 A 共 lane0（区间不相交）。
    // C [7,12] 与 A 在 10...12 相交 → 只看最后一条 B.end=5 会错判 lane0，必须 lane1。
    // D [13,14] 与 A 相交 → lane0 不可；与 C [7,12] 不相交 → lane1。
    // E [21,22] 仅与 A 相邻（20 结束、21 开始不算重叠）→ 回到最小可用 lane0。
    #expect(assignments.map(\.lane) == [0, 0, 1, 1, 0])
    #expect(assignments.map(\.visible) == [true, true, true, true, true])

    // 更高优先级在前：把晚开始的事件放前面不会重排已给出的分道。
    let reordered = WDCalendarMonthGrid.assignLanes(spans: [b, a, c], capacity: 1)
    #expect(reordered.map(\.span.id) == ["B", "A", "C"])
    #expect(reordered.map(\.lane) == [0, 0, 1])
    #expect(reordered.map(\.visible) == [true, true, false])
  }

  @Test("闭区间重叠必须分道（结束日 = 开始日也算重叠）；相邻日可共道；tone 不参与分道")
  func inclusiveOverlapAndToneAreIgnoredForLanes() {
    let base = makeDay(2026, 6, 1)
    let first = WDCalendarSpan(
      id: "first", start: shifted(base, by: 10), end: shifted(base, by: 12), tone: .tone1)
    let touchesSameDay = WDCalendarSpan(
      id: "touches", start: shifted(base, by: 12), end: shifted(base, by: 14), tone: .tone1)
    let adjacent = WDCalendarSpan(
      id: "adjacent", start: shifted(base, by: 15), end: shifted(base, by: 16), tone: .tone6)
    let assignments = WDCalendarMonthGrid.assignLanes(
      spans: [first, touchesSameDay, adjacent], capacity: 3)
    #expect(assignments.map(\.lane) == [0, 1, 0])
    #expect(assignments.map(\.visible) == [true, true, true])

    // 同 tone 不合并、不同 tone 也不强制换道：分配只看日期与输入顺序。
    let sameTone = WDCalendarSpan(
      id: "same-tone", start: shifted(base, by: 1), end: shifted(base, by: 2), tone: .tone6)
    let laterSameTone = WDCalendarMonthGrid.assignLanes(
      spans: [first, touchesSameDay, sameTone], capacity: 2)
    #expect(laterSameTone.map(\.lane) == [0, 1, 0])
    #expect(laterSameTone.map(\.span.tone) == [.tone1, .tone1, .tone6])
  }

  @Test("容量只决定 visible：溢出事件不画但仍保留 lane / 状态；容量 0 或负数全不可见")
  func overflowSpansRemainInState() {
    let base = makeDay(2026, 7, 10)
    let spans = (0..<4).map { index in
      WDCalendarSpan(
        id: "s\(index)",
        start: shifted(base, by: index),
        end: shifted(base, by: index + 3),
        isOverdue: index == 3,
        tone: WDCalendarSpanTone.allCases[index]
      )
    }
    let assignments = WDCalendarMonthGrid.assignLanes(spans: spans, capacity: 2)
    #expect(assignments.map(\.span.id) == ["s0", "s1", "s2", "s3"])
    #expect(assignments.map(\.lane) == [0, 1, 2, 3])
    #expect(assignments.map(\.visible) == [true, true, false, false])

    // 隐藏的 s2 / s3 仍进入覆盖状态（按调用方顺序，全部 4 条）。
    let shared = shifted(base, by: 3)  // 四条都覆盖这一天
    let states = WDCalendarMonthGrid.coveringSpanStates(spans: WDCalendarSpans(spans), day: shared)
    #expect(states.count == 4)
    #expect(states.map(\.tone) == [.tone1, .tone2, .tone3, .tone4])
    #expect(states.map(\.dayIndex) == [4, 3, 2, 1])
    #expect(states.map(\.dayCount) == [4, 4, 4, 4])
    #expect(states.map(\.isOverdue) == [false, false, false, true])
    let dayState = WDCalendarMonthGrid.dayState(
      day: shared, month: WDMonth(year: 2026, month: 7), marks: .empty, today: shared,
      selection: nil, spans: WDCalendarSpans(spans))
    #expect(dayState.spans == states)
    #expect(dayState.count == 0)

    for capacity in [0, -1, -100] {
      let hidden = WDCalendarMonthGrid.assignLanes(spans: spans, capacity: capacity)
      #expect(hidden.map(\.lane) == [0, 1, 2, 3])
      #expect(hidden.map(\.visible) == [false, false, false, false])
    }
    let oneLane = WDCalendarMonthGrid.assignLanes(spans: spans, capacity: 1)
    #expect(oneLane.map(\.visible) == [true, false, false, false])
    let uncapped = WDCalendarMonthGrid.assignLanes(spans: spans, capacity: 8)
    #expect(uncapped.map(\.visible) == [true, true, true, true])
  }

  // MARK: - 契约 / 默认值 / 签名

  @Test("契约真源：params 顺序含 marks→spans→maxSpanLanes、默认 .empty/0、tone 枚举与生成物一致")
  func contractParamsDefaultsAndTonesMatchImplementation() throws {
    let url = try WDContracts.locate().appendingPathComponent("WDCalendarMonth.yaml")
    let text = try String(contentsOf: url, encoding: .utf8)
    let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)

    let paramsStart = try #require(
      lines.firstIndex { $0.trimmingCharacters(in: .whitespaces) == "params:" })
    let slotsStart = try #require(
      lines.firstIndex { $0.trimmingCharacters(in: .whitespaces).hasPrefix("slots:") })
    let params = lines[(paramsStart + 1)..<slotsStart].compactMap { line -> String? in
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      guard trimmed.hasPrefix("- name:") else { return nil }
      return trimmed.dropFirst("- name:".count).split(separator: " ").first.map(String.init)
    }
    #expect(
      params == [
        "month", "selection", "marks", "spans", "maxSpanLanes", "today", "weekStart",
        "weekdaySymbol", "title", "previousMonthAccessibilityLabel",
        "nextMonthAccessibilityLabel", "todayButtonAccessibilityLabel",
        "dayAccessibilityLabel", "maxCellSize", "todayButtonTitle",
      ])
    #expect(lines.contains { $0.trimmingCharacters(in: .whitespaces) == "spans: .empty" })
    #expect(lines.contains { $0.trimmingCharacters(in: .whitespaces) == "maxSpanLanes: 0" })
    #expect(lines.contains { $0.trimmingCharacters(in: .whitespaces) == "marks: .empty" })

    let toneLine = try #require(
      lines.first { $0.trimmingCharacters(in: .whitespaces).hasPrefix("WDCalendarSpanTone:") })
    let listed =
      toneLine.split(separator: "[", maxSplits: 1).last?.split(separator: "]").first?
      .split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } ?? []
    #expect(listed == WDCalendarSpanTone.allCases.map(\.rawValue))
    #expect(
      WDCalendarDayState(
        count: 0, isOverdue: false, isToday: false, isSelected: false, isOutsideMonth: false
      ).spans == [])
  }
}
