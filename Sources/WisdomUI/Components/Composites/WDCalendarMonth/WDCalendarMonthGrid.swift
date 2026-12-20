// 42 槽纯逻辑（无 UI、无 Date、无格式化器）。
// 依赖方向：值类型（WDCalendarValue.swift）→ 本文件 → 组件（T2.4）。
// 本文件不 import Foundation / SwiftUI：日历算术全部是 Int 运算，时区只在调用方边界存在一次。

/// 月历网格的纯逻辑：42 槽生成、周起始、跨月导航、标记与状态派生。
///
/// 全部是不读时钟、不碰 `Calendar` 的函数：同一份输入永远同一份输出，
/// 因此可以直接断言（见 `WDCalendarGridSlotsTests` / `WDCalendarMonthTests`）。
enum WDCalendarMonthGrid {
  /// 一周 7 天。
  static let weekLength = 7  // wd-structure-check:disable R7 — 公历一周 7 天
  /// 固定 6 行（切月不改变行数）。
  static let rowCount = 6  // wd-structure-check:disable R7 — 固定 6 行（设计 39 §5）
  /// 42 槽 = 6 行 × 7 列。
  static let slotCount = rowCount * weekLength
  /// 公历一年 12 个月。
  static let monthsInYear = 12  // wd-structure-check:disable R7 — 公历一年 12 个月
  /// 单元里最多画 3 个标记点（真实数量只进无障碍标签）。
  static let maxVisibleDots = 3  // wd-structure-check:disable R7 — 设计 39 §4 最多 3 点
  /// 1970-01-01 的星期序数（周日 = 0 ⇒ 周四是 4）。
  static let epochWeekdayOrdinal = 4  // wd-structure-check:disable R7 — 1970-01-01 为周四

  // MARK: - 星期与 42 槽

  /// 星期序数（周日 = 0 … 周六 = 6）。
  ///
  /// 用 Howard Hinnant 的 `days_from_civil`（proleptic Gregorian）算「距 1970-01-01 的天数」，
  /// 再折算星期：对负数天取模要先加一周，避免 Swift 的 `%` 给负结果。
  static func weekdayOrdinal(of day: WDCalendarDay) -> Int {
    let shifted = daysSinceEpoch(day) + epochWeekdayOrdinal
    return ((shifted % weekLength) + weekLength) % weekLength
  }

  /// 距 1970-01-01 的天数（可为负；纯 Int，无 `Calendar`）。
  static func daysSinceEpoch(_ day: WDCalendarDay) -> Int {
    let isJanFeb = day.month <= 2  // wd-structure-check:disable R7 — 2 月
    let adjustedYear = day.year - (isJanFeb ? 1 : 0)  // wd-structure-check:disable R7 — 归年
    let eraBase =
      adjustedYear >= 0
      ? adjustedYear
      : adjustedYear - 399  // wd-structure-check:disable R7 — 399
    let era = eraBase / 400  // wd-structure-check:disable R7 — 400
    let yearOfEra = adjustedYear - era * 400  // wd-structure-check:disable R7 — 400 年一个 era
    let monthOffset = day.month + (day.month > 2 ? -3 : 9)  // wd-structure-check:disable R7 — 2 月
    let dayOfYear =
      (153 * monthOffset + 2) / 5 + day.day - 1  // wd-structure-check:disable R7 — 常数
    let dayOfEra =
      yearOfEra * 365 + yearOfEra / 4  // wd-structure-check:disable R7 — 365/4
      - yearOfEra / 100  // wd-structure-check:disable R7 — 100
      + dayOfYear
    return era * 146097 + dayOfEra - 719468  // wd-structure-check:disable R7 — 纪元
  }

  /// 星期表头的列顺序（7 个，从 `weekStart` 起）：只由 `weekStart` 决定（无「有序数组 + 另传 weekStart」双真源）。
  static func weekdayColumnOrder(weekStart: WDWeekday) -> [WDWeekday] {
    (0..<weekLength).map { offset in
      WDWeekday.allCases[(weekStart.ordinal + offset) % weekLength]
    }
  }

  /// 翻月后的焦点日：保留「同一天号」，目标月没有这一天则落到 1 号（设计 39 §10「同日，不存在则落到 1 日」）。
  static func dayKeepingDayNumber(_ day: WDCalendarDay, in month: WDMonth) -> WDCalendarDay {
    let limit = WDCalendarDay.daysInMonth(year: month.year, month: month.month)
    let number = day.day <= limit ? day.day : 1
    return WDCalendarDay(year: month.year, month: month.month, day: number)
  }

  /// 前导空位数（0…6）：本月 1 号在「以 `weekStart` 起始」的那一周里排第几。
  static func leadingBlankCount(month: WDMonth, weekStart: WDWeekday) -> Int {
    let first = WDCalendarDay(year: month.year, month: month.month, day: 1)
    let offset = weekdayOrdinal(of: first) - weekStart.ordinal
    return ((offset % weekLength) + weekLength) % weekLength
  }

  /// 42 槽（含上下月补位日）。
  ///
  /// 第 0 槽 = 显示月 1 号所在那一周的 `weekStart` 那天（可能是上个月），
  /// 之后逐日推进 42 天 ⇒ 落地窗口跨 1–3 个月，与 `marks` 的权威窗口同口径。
  static func slots(month: WDMonth, weekStart: WDWeekday) -> [WDCalendarDay] {
    var first = WDCalendarDay(year: month.year, month: month.month, day: 1)
    for _ in 0..<leadingBlankCount(month: month, weekStart: weekStart) {
      first = previousDay(first)
    }
    var result: [WDCalendarDay] = []
    result.reserveCapacity(slotCount)
    var cursor = first
    for _ in 0..<slotCount {
      result.append(cursor)
      cursor = nextDay(cursor)
    }
    return result
  }

  // MARK: - 跨月导航

  /// 次日（月末自动进位到下月 1 号；12/31 进位到次年 1/1）。
  static func nextDay(_ day: WDCalendarDay) -> WDCalendarDay {
    let limit = WDCalendarDay.daysInMonth(year: day.year, month: day.month)
    if day.day < limit {
      return WDCalendarDay(year: day.year, month: day.month, day: day.day + 1)
    }
    if day.month < monthsInYear {
      return WDCalendarDay(year: day.year, month: day.month + 1, day: 1)
    }
    return WDCalendarDay(year: day.year + 1, month: 1, day: 1)
  }

  /// 前一日（1 号自动退到上月最后一天；1/1 退到上年 12/31）。
  static func previousDay(_ day: WDCalendarDay) -> WDCalendarDay {
    if day.day > 1 {
      return WDCalendarDay(year: day.year, month: day.month, day: day.day - 1)
    }
    if day.month > 1 {
      let previousMonth = day.month - 1
      let limit = WDCalendarDay.daysInMonth(year: day.year, month: previousMonth)
      return WDCalendarDay(year: day.year, month: previousMonth, day: limit)
    }
    let limit = WDCalendarDay.daysInMonth(year: day.year - 1, month: monthsInYear)
    return WDCalendarDay(year: day.year - 1, month: monthsInYear, day: limit)
  }

  /// 某天所在的显示月。
  static func month(containing day: WDCalendarDay) -> WDMonth {
    WDMonth(year: day.year, month: day.month)
  }

  /// 是否本月之外（上下月补位格）。
  static func isOutside(_ day: WDCalendarDay, month: WDMonth) -> Bool {
    day.year != month.year || day.month != month.month
  }

  // MARK: - 标记与状态

  /// 画几个点（0…3）：`count = 0` / 缺键 = 0，超过 3 仍画 3（真实数量只进标签）。
  static func visibleDotCount(for mark: WDCalendarMark?) -> Int {
    guard let mark else { return 0 }
    return min(max(mark.count, 0), maxVisibleDots)
  }

  /// 点样式：前 `accentCount` 个是强调色（品牌蓝圆点，优先于逾期），其余按是否逾期取 danger 方块 / 中性圆点。
  /// `accentCount == count` 且 `isOverdue` 时整行都是强调色圆点（无 danger 方块）；逾期事实仍由状态 `isOverdue` 保留。
  enum DotStyle: Equatable, Sendable {
    case neutral
    case accent
    case overdue
  }

  /// 可见强调色点数（`0...visibleDotCount`）：`accentCount` 默认 0 ⇒ 恒 0，旧视觉不变。
  static func visibleAccentCount(for mark: WDCalendarMark?) -> Int {
    guard let mark else { return 0 }
    return min(max(mark.accentCount, 0), visibleDotCount(for: mark))
  }

  /// 标记行点样式（纯输入 count / isOverdue / accentCount；可见点数上限 3）。
  static func dotStyles(count: Int, isOverdue: Bool, accentCount: Int) -> [DotStyle] {
    let total = min(max(count, 0), maxVisibleDots)
    let accents = min(max(accentCount, 0), total)
    return (0..<total).map { index in
      if index < accents { return .accent }
      return isOverdue ? .overdue : .neutral
    }
  }

  /// 标记行里每个可见点的样式（顺序：前若干个 accent，其余 neutral / overdue）。
  static func dotStyles(for mark: WDCalendarMark?) -> [DotStyle] {
    guard let mark else { return [] }
    return dotStyles(count: mark.count, isOverdue: mark.isOverdue, accentCount: mark.accentCount)
  }

  // MARK: - 跨日事件（v0.4 跨日条纯逻辑）

  /// 渲染有效判定：稳定 id 非空、真实跨度至少 2 天（`end > start`，含首尾）。
  ///
  /// 误传的单日（`start == end`）/ 倒挂（`end < start`）/ 空 id 一律丢弃：
  /// 不崩溃、不改画成圆点或胶囊、不计入任何状态或泳道。
  static func isRenderableSpan(_ span: WDCalendarSpan) -> Bool {
    !span.id.isEmpty && span.end > span.start
  }

  /// 过滤出渲染有效的跨日事件（保持调用方顺序 = 优先级）。
  static func renderableSpans(_ spans: [WDCalendarSpan]) -> [WDCalendarSpan] {
    spans.filter(isRenderableSpan)
  }

  /// 过滤出渲染有效的跨日事件（保持调用方顺序 = 优先级）。
  static func renderableSpans(_ spans: WDCalendarSpans) -> [WDCalendarSpan] {
    renderableSpans(spans.all)
  }

  /// 某一天被哪些渲染有效的跨日事件覆盖（含首尾），按调用方顺序返回**全部**覆盖项。
  ///
  /// 不做泳道容量截断：超出可见泳道的覆盖事件仍进入 `WDCalendarDayState.spans`。
  /// `dayIndex` 1-based（本日是该事件第几天）；`dayCount` 含首尾总天数。
  static func coveringSpanStates(
    spans: [WDCalendarSpan], day: WDCalendarDay
  ) -> [WDCalendarSpanState] {
    let epochDay = daysSinceEpoch(day)
    var states: [WDCalendarSpanState] = []
    for span in renderableSpans(spans) where span.start <= day && day <= span.end {
      let startEpoch = daysSinceEpoch(span.start)
      let endEpoch = daysSinceEpoch(span.end)
      states.append(
        WDCalendarSpanState(
          isOverdue: span.isOverdue,
          tone: span.tone,
          dayIndex: epochDay - startEpoch + 1,
          dayCount: endEpoch - startEpoch + 1
        ))
    }
    return states
  }

  /// 某一天被哪些渲染有效的跨日事件覆盖（含首尾），按调用方顺序返回**全部**覆盖项。
  static func coveringSpanStates(
    spans: WDCalendarSpans, day: WDCalendarDay
  ) -> [WDCalendarSpanState] {
    coveringSpanStates(spans: spans.all, day: day)
  }

  /// 泳道分配结果：原始事件 + 0-based 泳道号 + 是否在容量内可见。
  struct WDCalendarSpanAssignment: Equatable, Sendable {
    /// 原始事件（保持渲染所需身份 / 色调 / 逾期）。
    let span: WDCalendarSpan
    /// 0-based 泳道号（从 0 起最小可用道；跨周 / 跨行不变）。
    let lane: Int
    /// 是否可见（`lane < capacity`）；不可见事件仍参与确定性分道，只是不画条。
    let visible: Bool
  }

  /// 确定性泳道贪心分配（仅渲染有效事件；输入顺序 = 优先级；tone / isOverdue 不参与分道）。
  ///
  /// 对每条事件按调用方顺序找**编号最小**且与该泳道**所有已放事件的日期闭区间都无交集**的泳道；
  /// 没有空闲道则新开一条。日期相邻（A 结束于 D、B 开始于 D+1）不算重叠；
  /// 任一天相交（含 A 结束日 = B 开始日）必须分道。输入无需按日期排序，
  /// 因此每条泳道保存全部已占区间，不能只看最后一条的 end。
  /// 容量只决定 `visible`（`lane < max(0, capacity)`），不改变已给出的分配。
  static func assignLanes(
    spans: [WDCalendarSpan], capacity: Int
  ) -> [WDCalendarSpanAssignment] {
    let visibleLaneLimit = max(0, capacity)
    var occupied: [[WDCalendarSpan]] = []
    var assignments: [WDCalendarSpanAssignment] = []
    for span in renderableSpans(spans) {
      var targetLane = occupied.count
      for lane in occupied.indices {
        let overlaps = occupied[lane].contains { existing in
          existing.start <= span.end && span.start <= existing.end
        }
        if !overlaps {
          targetLane = lane
          break
        }
      }
      if targetLane == occupied.count {
        occupied.append([])
      }
      occupied[targetLane].append(span)
      assignments.append(
        WDCalendarSpanAssignment(
          span: span, lane: targetLane, visible: targetLane < visibleLaneLimit))
    }
    return assignments
  }

  /// 确定性泳道贪心分配（值包装重载，语义同数组版本）。
  static func assignLanes(
    spans: WDCalendarSpans, capacity: Int
  ) -> [WDCalendarSpanAssignment] {
    assignLanes(spans: spans.all, capacity: capacity)
  }

  // MARK: - 标记与状态

  /// 派生某一格的状态（`dayAccessibilityLabel` 的第二参数）。
  ///
  /// 前五个字段仍只来自 `marks` 与日期身份；`spans` 追加全部覆盖当日的渲染有效跨日事件
  /// （按调用方优先级顺序，不受 `maxSpanLanes` 容量截断）。
  /// `accentCount` 来自 `marks[day]` 的归一完整值，不按可见点数上限截断，也不含 `spans`。
  static func dayState(
    day: WDCalendarDay,
    month: WDMonth,
    marks: WDCalendarMarks,
    today: WDCalendarDay,
    selection: WDCalendarDay?,
    spans: WDCalendarSpans = .empty
  ) -> WDCalendarDayState {
    let mark = marks[day]
    return WDCalendarDayState(
      count: mark?.count ?? 0,
      isOverdue: mark?.isOverdue ?? false,
      isToday: day == today,
      isSelected: selection == day,
      isOutsideMonth: isOutside(day, month: month),
      spans: coveringSpanStates(spans: spans, day: day),
      accentCount: mark?.accentCount ?? 0
    )
  }

  // MARK: - 写入顺序（「先 month 后 selection」的唯一入口）

  /// 点某一格：若该格不在显示月，**先**写 `month`，**再**写 `selection`；本月内只写 `selection`。
  ///
  /// 把顺序写进函数体（而不是靠调用方自觉）：同一次点击的两次写入共用这一个入口，
  /// 单测按回调记录顺序断言，避免出现「选中日属于旧月」的中间帧。
  static func handleTap(
    _ day: WDCalendarDay,
    in month: WDMonth,
    writeMonth: (WDMonth) -> Void,
    writeSelection: (WDCalendarDay) -> Void
  ) {
    let target = self.month(containing: day)
    if target != month {
      writeMonth(target)
    }
    writeSelection(day)
  }

  /// 翻月：只写 `month`。
  ///
  /// 签名里**没有** `selection` 参数 ⇒ 「翻月不清选中」不是约定，是类型层面做不到。
  static func handleFlip(month: WDMonth, by delta: Int, writeMonth: (WDMonth) -> Void) {
    writeMonth(month.advanced(by: delta))
  }
}
