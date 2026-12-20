// 本文件不 import Foundation / SwiftUI：值类型只用标准库的 Int / Bool / String。
// 这是「不用 Date 作身份」的机械证据（09 §6-8）：没有 Foundation 就没有 Date / Calendar / TimeZone。

// MARK: - 值类型（WDCalendarMonth · 39）

/// 月份（受控显示月）。
///
/// 身份是 **年 + 月** 两个整数，**不含时区、不持有 `Date`**（09 §6-8 / 设计 39 §2）。
/// `advanced(by:)` 是纯 Int 进位（不碰 `Calendar`），可跨年、可为负。
public struct WDMonth: Hashable, Comparable, Sendable {
  /// 年（公历）。
  public let year: Int
  /// 月（`1...12`）。
  public let month: Int

  /// 构造：年月。越界在 **Debug 断言**、在 **Release 归一**（月夹到 `1...12`，年不夹）。
  public init(year: Int, month: Int) {
    let normalized = Self.normalized(year: year, month: month)
    assert(
      normalized == WDMonthNormalized(year: year, month: month),
      "WDMonth invalid month 1-12")
    self.year = normalized.year
    self.month = normalized.month
  }

  /// 纯 Int 进位：返回「本月的第 ±n 个月」。
  ///
  /// 不读时钟、不做时区换算 ⇒ 2024-12 `advanced(by: 1)` 恒为 2025-01。
  public func advanced(by months: Int) -> WDMonth {
    let index = year * 12 + (month - 1) + months  // wd-structure-check:disable R7 — 公历一年 12 个月
    let newYear = Self.floorDiv(index, 12)  // wd-structure-check:disable R7 — 公历一年 12 个月
    let newMonth = index - newYear * 12 + 1  // wd-structure-check:disable R7 — 公历一年 12 个月
    return WDMonth(year: newYear, month: newMonth)
  }

  /// 同一年的先后比较（先年、后月）。
  public static func < (lhs: WDMonth, rhs: WDMonth) -> Bool {
    (lhs.year, lhs.month) < (rhs.year, rhs.month)
  }

  /// 归一（Release 口径）：月夹到 `1...12`；年是身份的一部分，不做夹取。
  static func normalized(year: Int, month: Int) -> WDMonthNormalized {
    let clampedMonth = min(max(month, 1), 12)  // wd-structure-check:disable R7 — 12 个月
    return WDMonthNormalized(year: year, month: clampedMonth)
  }

  /// 向负无穷取整的整数除法（`-1 / 12` 必须落到 -1，而不是 0）。
  static func floorDiv(_ value: Int, _ divisor: Int) -> Int {
    let quotient = value / divisor
    let remainder = value % divisor
    return (remainder != 0 && ((remainder < 0) != (divisor < 0))) ? quotient - 1 : quotient
  }
}

/// `WDMonth.normalized` 的返回形状（内部；便于 `assert` 与单测逐字段比对）。
struct WDMonthNormalized: Equatable, Sendable {
  let year: Int
  let month: Int
}

/// 一月中的某一天（稳定身份）。
///
/// 身份是 **年 + 月 + 日** 三个整数：跨时区、跨夏令时旅行不改变「是哪一天」（09 §6-8）。
/// **不持有 `Date`、不含时区**。
public struct WDCalendarDay: Hashable, Comparable, Sendable {
  /// 年（公历）。
  public let year: Int
  /// 月（`1...12`）。
  public let month: Int
  /// 日（`1...当月天数`）。
  public let day: Int

  /// 构造：年月日。越界在 **Debug 断言**、在 **Release 归一**（月夹 `1...12`、日夹 `1...当月天数`）。
  public init(year: Int, month: Int, day: Int) {
    let normalized = Self.normalized(year: year, month: month, day: day)
    assert(
      normalized == WDCalendarDayNormalized(year: year, month: month, day: day),
      "WDCalendarDay invalid year month day")
    self.year = normalized.year
    self.month = normalized.month
    self.day = normalized.day
  }

  /// 同一天的先后比较（年 → 月 → 日）。
  public static func < (lhs: WDCalendarDay, rhs: WDCalendarDay) -> Bool {
    (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
  }

  /// 当月天数（公历；`31 / 30 / 28 / 29`）。
  public static func daysInMonth(year: Int, month: Int) -> Int {
    let clamped = min(max(month, 1), 12)  // wd-structure-check:disable R7 — 公历一年 12 个月
    if clamped == 2 {  // wd-structure-check:disable R7 — 公历二月
      return isLeapYear(year) ? 29 : 28  // wd-structure-check:disable R7 — 闰年 29 / 平年 28
    }
    // 公历月长（1...12）：大月 31、小月 30。
    let lengths = [  // wd-structure-check:disable R7 — 公历年月长表
      31, 28, 31, 30, 31, 30,  // wd-structure-check:disable R7 — 月长
      31, 31, 30, 31, 30, 31,  // wd-structure-check:disable R7 — 月长
    ]
    return lengths[clamped - 1]
  }

  /// 是否闰年（公历规则：4 年一闰、100 年不闰、400 年再闰）。
  public static func isLeapYear(_ year: Int) -> Bool {
    (year % 4 == 0 && year % 100 != 0) || year % 400 == 0  // wd-structure-check:disable R7 — 公历闰年规则
  }

  /// 归一（Release 口径）：月夹 `1...12`；日夹 `1...当月天数`。
  static func normalized(year: Int, month: Int, day: Int) -> WDCalendarDayNormalized {
    let clampedMonth = min(max(month, 1), 12)  // wd-structure-check:disable R7 — 公历一年 12 个月
    let limit = daysInMonth(year: year, month: clampedMonth)
    return WDCalendarDayNormalized(
      year: year, month: clampedMonth, day: min(max(day, 1), limit))
  }
}

/// `WDCalendarDay.normalized` 的返回形状（内部）。
struct WDCalendarDayNormalized: Equatable, Sendable {
  let year: Int
  let month: Int
  let day: Int
}

/// 一天的日程标记（值类型）。
///
/// `count = 0` 与「`marks` 里缺这条键」等价（都是「没有日程」）；`count` 只决定画几个点，
/// 真实数量进无障碍标签。`isOverdue` 是**日级布尔**（不表达「逾期几条」）。
public struct WDCalendarMark: Hashable, Sendable {
  /// 当天日程条数（`>= 0`；负数在 Release 归一为 0）。
  public let count: Int
  /// 当天是否有逾期日程（日级布尔）。
  public let isOverdue: Bool
  /// 标记行中前若干个「个人来源」强调色点数（品牌蓝；`0...count`，默认 0 = 旧中性色渲染不变）。
  /// 渲染只取前 `min(accentCount, 可见点数上限 3)` 个；完整值经 `WDCalendarDayState.accentCount`
  /// 交给调用方的读屏 / 列表模板，不随可见点数截断。强调色优先于逾期：前 N 个总画品牌蓝圆点，
  /// 其余才按 `isOverdue` 画 danger 方块 / 中性圆点（详见 `WDCalendarMonthGrid.dotStyles`）。
  public let accentCount: Int

  /// 构造：条数 + 是否逾期 + 强调色点数（默认 0，旧调用与视觉不变）。
  public init(count: Int, isOverdue: Bool = false, accentCount: Int = 0) {
    let normalized = Self.normalized(count: count)
    let normalizedAccent = Self.normalized(accentCount: accentCount, count: normalized)
    assert(
      normalized == count,
      "WDCalendarMark count must not be negative")
    assert(
      normalizedAccent == accentCount,
      "WDCalendarMark accentCount must be between 0 and count")
    self.count = normalized
    self.isOverdue = isOverdue
    self.accentCount = normalizedAccent
  }

  /// 归一（Release 口径）：负数夹到 0。
  static func normalized(count: Int) -> Int {
    max(count, 0)
  }

  /// 归一（Release 口径）：强调色点数夹到 `0...count`。
  static func normalized(accentCount: Int, count: Int) -> Int {
    min(max(accentCount, 0), max(count, 0))
  }
}

/// 42 天可见窗口的日程标记（值类型包装）。
///
/// 不暴露裸字典：Android 侧裸 `Map` 会新增不稳定参数（G6 基线已用满）。
/// 缺键 = 无日程；窗口内**跨 1–3 个月**的日期都可以有键（设计 39 §2 / 架构 F5）。
public struct WDCalendarMarks: Sendable {
  /// 日 → 标记。私有存储：外部只能经由 `subscript` 读。
  private let storage: [WDCalendarDay: WDCalendarMark]

  /// 空集合（= 整月无日程）。
  public static let empty = WDCalendarMarks()

  /// 构造：从「日 → 标记」的映射建（调用方持有数据源）。
  public init(_ storage: [WDCalendarDay: WDCalendarMark] = [:]) {
    self.storage = storage
  }

  /// 读某天的标记；缺键返回 `nil`（= 无日程）。
  public subscript(day: WDCalendarDay) -> WDCalendarMark? {
    storage[day]
  }

  /// 是否一条标记都没有。
  public var isEmpty: Bool {
    storage.isEmpty
  }
}

/// 某一格在「这次渲染」里的状态（`dayAccessibilityLabel` 的第二参数）。
///
/// 五个既有字段的**顺序是契约**：`count / isOverdue / isToday / isSelected / isOutsideMonth`；
/// 增量只追加在末尾：先 `spans`（v0.4 跨日条），再 `accentCount`（0.2.8 个人来源强调色条数），
/// 只增不改旧字段的顺序与语义。
/// 只作回调入参，不进组件参数（架构 F4-amendment-1：否则调用方拿不到条数/逾期，只能由库拼文案）。
public struct WDCalendarDayState: Sendable {
  /// 当天日程条数（`0` = 无日程；真实数量，不是点的个数）。
  public let count: Int
  /// 当天是否有逾期日程。
  public let isOverdue: Bool
  /// 是否「今天」（由调用方的 `today` 决定，库不读时钟）。
  public let isToday: Bool
  /// 是否当前选中日。
  public let isSelected: Bool
  /// 是否本月之外（上下月补位格）。
  public let isOutsideMonth: Bool
  /// 覆盖当日的跨日事件（按调用方优先级顺序；**含超出可见泳道容量的全部渲染有效事件**）。
  ///
  /// `count` / `isOverdue` 仍只描述既有的 `marks`；跨日事件计数 = `spans.count`。
  public let spans: [WDCalendarSpanState]
  /// 当天 `marks` 中「个人来源」强调色条数（`0...count`；完整值，不按可见点数上限 3 截断）。
  /// 只描述单日 `marks`，`spans` 不计入；缺键 / 未传时默认 0。供调用方读屏或列表模板识别个人来源。
  public let accentCount: Int

  /// 构造：五个既有字段按契约顺序；末尾依次追加跨日状态（默认空）与强调色条数（默认 0）。
  /// 两个增量都有默认值 ⇒ 旧调用保持源码兼容。
  public init(
    count: Int,
    isOverdue: Bool,
    isToday: Bool,
    isSelected: Bool,
    isOutsideMonth: Bool,
    spans: [WDCalendarSpanState] = [],
    accentCount: Int = 0
  ) {
    self.count = count
    self.isOverdue = isOverdue
    self.isToday = isToday
    self.isSelected = isSelected
    self.isOutsideMonth = isOutsideMonth
    self.spans = spans
    self.accentCount = accentCount
  }
}

/// 一个真实跨日事件（v0.4 跨日条；`WDCalendarMonth.spans` 的元素）。
///
/// 含首尾，要求 `end > start`（跨度至少 2 天）。`id` 仅作稳定身份，不展示；
/// `tone` 是正常态分类色（默认 `.tone1`），`isOverdue` 为真时渲染让位给 `status.danger` 方头条。
/// 不满足 `end > start` / `id` 为空 / 不覆盖可见窗口的输入不会崩溃：
/// 渲染与状态派生（`WDCalendarMonthGrid`）按渲染无效丢弃，不静默改画成圆点或胶囊。
public struct WDCalendarSpan: Hashable, Sendable {
  /// 稳定身份（不展示；空 id 视为渲染无效）。
  public let id: String
  /// 事件真实首日（含）。
  public let start: WDCalendarDay
  /// 事件真实末日（含；必须晚于 `start`）。
  public let end: WDCalendarDay
  /// 事件是否已逾期（由调用方给；库不读时钟）。
  public let isOverdue: Bool
  /// 正常态分类色槽位；逾期渲染时让位给 `status.danger`，数据本身不改。
  public let tone: WDCalendarSpanTone

  /// 构造：真实起止 + 可选逾期 / 分类色（默认未逾期、`tone-1`）。
  public init(
    id: String,
    start: WDCalendarDay,
    end: WDCalendarDay,
    isOverdue: Bool = false,
    tone: WDCalendarSpanTone = .tone1
  ) {
    self.id = id
    self.start = start
    self.end = end
    self.isOverdue = isOverdue
    self.tone = tone
  }
}

/// 跨日事件的有序值包装（与 `WDCalendarMarks` 同风格：私有存储，不暴露裸数组）。
///
/// **保留调用方数组顺序 = 优先级**：泳道分配按此顺序贪心，越靠前越先占低位泳道。
public struct WDCalendarSpans: Sendable {
  /// 调用方原始数组（顺序即优先级）。
  private let storage: [WDCalendarSpan]

  /// 空集合（= 无跨日事件）。
  public static let empty = WDCalendarSpans()

  /// 构造：按调用方数组顺序建（顺序即优先级，原样保留）。
  public init(_ spans: [WDCalendarSpan] = []) {
    self.storage = spans
  }

  /// 元素个数（调用方传入的原始数量）。
  public var count: Int {
    storage.count
  }

  /// 是否一个元素都没有。
  public var isEmpty: Bool {
    storage.isEmpty
  }

  /// 按下标读取（越界按 Swift 数组语义触发前置条件）。
  public subscript(index: Int) -> WDCalendarSpan {
    storage[index]
  }

  /// 内部读取原始数组（网格逻辑自行过滤渲染无效项）。
  internal var all: [WDCalendarSpan] {
    storage
  }
}

/// 某一格上「一个覆盖它的跨日事件」的状态（`WDCalendarDayState.spans` 的元素）。
///
/// 只作为每格读屏 / 选中日列表的输入：库不拼词序、不读时钟、不按颜色推断类别。
public struct WDCalendarSpanState: Equatable, Sendable {
  /// 事件是否已逾期。
  public let isOverdue: Bool
  /// 事件分类色槽位（不是状态色）。
  public let tone: WDCalendarSpanTone
  /// 本日是该事件第几天（1-based）。
  public let dayIndex: Int
  /// 该事件含首尾共几天（>= 2）。
  public let dayCount: Int

  /// 构造：逾期 / 分类色 / 第几天 / 共几天。
  public init(isOverdue: Bool, tone: WDCalendarSpanTone, dayIndex: Int, dayCount: Int) {
    self.isOverdue = isOverdue
    self.tone = tone
    self.dayIndex = dayIndex
    self.dayCount = dayCount
  }
}

/// 星期（`weekStart` 与 `weekdaySymbol` 的入参）。
///
/// 7 个 case，`String` raw（契约 §5 枚举：`sunday...saturday`）；**不加 `@frozen`**（F-20）。
/// 序数（周日 = 0 … 周六 = 6）只在库内部使用，不暴露给两端。
public enum WDWeekday: String, CaseIterable, Sendable {
  /// 周日。
  case sunday
  /// 周一。
  case monday
  /// 周二。
  case tuesday
  /// 周三。
  case wednesday
  /// 周四。
  case thursday
  /// 周五。
  case friday
  /// 周六。
  case saturday

  /// 公历序数（周日 = 0 … 周六 = 6；**内部**，不进公开面）。
  ///
  /// 用 `allCases` 的顺序派生，而不是写 7 个 return 字面量：顺序由声明顺序单点决定，
  /// 单测 `allCases == [.sunday, ..., .saturday]` 钉住这个前提。
  var ordinal: Int {
    Self.allCases.firstIndex(of: self) ?? 0
  }
}
