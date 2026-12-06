import Foundation

/// 月网格在**单次视图求值内不随格变化**的派生量（内部；零 `public`）。
///
/// **为什么需要它**：逐格调用 `calendar.startOfDay` 与 `isDateInToday`，会让 42 格在一次
/// body 求值里做约 300 次日历运算（review 0.2.0 §2.2）。这些量只与「这次求值」有关、与
/// 「哪一格」无关，因此在求值开始时算一次即可。
///
/// **为什么把归一化做成闭包参数**：`Calendar` 是 struct，无法用 spy 子类计数。把归一化动作
/// 注入进来，测试就能用计数闭包断言「求值一次只归一化常数次」，而不必依赖计时。
struct WDDatePickerGridAnchors: Equatable {
  /// 范围起止（已归一到当日零点；无范围时为 `nil`）。
  let rangeLower: Date?
  let rangeUpper: Date?
  /// 可选边界的起止（已归一；无边界时为 `nil`）。
  let boundsLower: Date?
  let boundsUpper: Date?
  /// 单日期选中值（已归一；仅非范围形态使用）。
  let selectionStart: Date?
  /// 键盘焦点日（已归一；无焦点时为 `nil`）。
  let focusStart: Date?
  /// 今天的零点。
  let todayStart: Date

  /// 单格的全部视觉标记。
  ///
  /// 纯值比较，**不触碰日历** —— 这是"逐格派生"降为 O(1) 的关键。
  struct Flags: Equatable {
    /// 实心圆：范围形态 = 端点；单日期形态 = 选中日。
    let isSelected: Bool
    /// 范围端点（仅范围形态有意义）。
    let isRangeEndpoint: Bool
    /// 落在范围内部（含端点）。
    let isInRange: Bool
    /// 今日（小圆点）。
    let isToday: Bool
    /// 键盘焦点是否落在本格（方向键网格）。
    let isKeyboardFocused: Bool
    /// 未被边界禁用。
    let isAllowed: Bool
  }

  /// 从原始输入派生锚点。
  ///
  /// - Parameter normalize: 归一化到当日零点的函数；默认 `calendar.startOfDay(for:)`，
  ///   测试注入计数闭包以断言归一化次数。
  static func derive(
    range: ClosedRange<Date>?,
    bounds: ClosedRange<Date>?,
    selection: Date?,
    focusedDay: Date?,
    today: Date,
    normalize: (Date) -> Date
  ) -> WDDatePickerGridAnchors {
    WDDatePickerGridAnchors(
      rangeLower: range.map { normalize($0.lowerBound) },
      rangeUpper: range.map { normalize($0.upperBound) },
      boundsLower: bounds.map { normalize($0.lowerBound) },
      boundsUpper: bounds.map { normalize($0.upperBound) },
      selectionStart: selection.map(normalize),
      focusStart: focusedDay.map(normalize),
      todayStart: normalize(today)
    )
  }

  /// 计算单格标记。
  ///
  /// - Parameters:
  ///   - dayStart: 该格已归一化的日期（由调用方每格算一次并复用）。
  ///   - isRangeMode: 当前是否为范围形态。
  func flags(forDayStart dayStart: Date, isRangeMode: Bool) -> Flags {
    let isEndpoint =
      isRangeMode
      && (dayStart == rangeLower || dayStart == rangeUpper)
    let isSelected = isRangeMode ? isEndpoint : (selectionStart == dayStart)
    var isInRange = false
    if isRangeMode, let lower = rangeLower, let upper = rangeUpper {
      isInRange = dayStart >= lower && dayStart <= upper
    }
    var isAllowed = true
    if let lower = boundsLower, let upper = boundsUpper {
      isAllowed = dayStart >= lower && dayStart <= upper
    }
    return Flags(
      isSelected: isSelected,
      isRangeEndpoint: isEndpoint,
      isInRange: isInRange,
      isToday: dayStart == todayStart,
      isKeyboardFocused: focusStart == dayStart,
      isAllowed: isAllowed
    )
  }
}
