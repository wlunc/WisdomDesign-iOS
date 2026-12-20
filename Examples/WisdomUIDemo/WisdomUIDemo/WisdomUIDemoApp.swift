import SwiftUI
import WisdomUI

@main
struct WisdomUIDemoApp: App {
  /// 本进程的启动序号：进程每次启动 +1 并落 UserDefaults。
  ///
  /// 用途 = UI 测试里验证「换 scheme **不重启进程**」的**真实证据**：
  /// `XCUIApplication` 没有公开的 `processID`，但重启必然让这个计数变大。
  init() {
    let key = "wd.demo.launchCount"
    let next = UserDefaults.standard.integer(forKey: key) + 1
    UserDefaults.standard.set(next, forKey: key)
  }

  var body: some Scene {
    WindowGroup {
      // `-audit-calendar` 只给 XCUITest 用：把日历屏直接拉到前台，让 performAccessibilityAudit 能审它。
      if ProcessInfo.processInfo.arguments.contains("-audit-calendar") {
        AuditCalendarView()
      } else {
        DemoRootView()
      }
    }
  }
}

/// a11y 审计专用屏（仅 `-audit-calendar` 启动参数时出现）。
///
/// 为什么放在 demo 工程而不是库里：`performAccessibilityAudit` 只能在 XCUITest 里跑（SPEC §1.5.5），
/// 而 XCUITest 审计的是**进程里正在显示的内容** ⇒ 需要一个能被启动参数直接拉起的日历屏。
/// 数据全部固定（不读时钟），因此审计结果可复现。
struct AuditCalendarView: View {
  @State private var month = WDMonth(year: 2024, month: 9)
  @State private var selection: WDCalendarDay? = WDCalendarDay(year: 2024, month: 9, day: 23)

  private static let today = WDCalendarDay(year: 2024, month: 9, day: 12)
  /// 星期几的读屏名（#39 §10 样例含星期几）。
  private static let weekdayNames = [
    "星期日", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六",
  ]

  /// 由年月日算星期几（固定 Asia/Shanghai，避免依赖运行环境的时区，快照/证据可复现）。
  private static func weekdayName(_ day: WDCalendarDay) -> String {
    var components = DateComponents()
    components.year = day.year
    components.month = day.month
    components.day = day.day
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? calendar.timeZone
    guard let date = calendar.date(from: components) else { return "" }
    let index = calendar.component(.weekday, from: date) - 1
    return weekdayNames[index]
  }

  private static let symbols: [WDWeekday: String] = [
    .sunday: "日", .monday: "一", .tuesday: "二", .wednesday: "三",
    .thursday: "四", .friday: "五", .saturday: "六",
  ]
  private static let marks = WDCalendarMarks([
    WDCalendarDay(year: 2024, month: 9, day: 2): WDCalendarMark(count: 2, accentCount: 1),
    WDCalendarDay(year: 2024, month: 9, day: 5): WDCalendarMark(count: 5, accentCount: 2),
    WDCalendarDay(year: 2024, month: 9, day: 12): WDCalendarMark(count: 2, accentCount: 1),
    WDCalendarDay(year: 2024, month: 9, day: 18): WDCalendarMark(
      count: 2, isOverdue: true, accentCount: 1),
    WDCalendarDay(year: 2024, month: 9, day: 23): WDCalendarMark(count: 1, isOverdue: true),
    WDCalendarDay(year: 2024, month: 9, day: 30): WDCalendarMark(count: 3, accentCount: 3),
  ])

  /// 无障碍审计也覆盖 v0.4 跨日条：六色（四常用 + 两扩展）、跨周续接与选中 / 逾期组合。
  private static let spans = WDCalendarSpans([
    WDCalendarSpan(
      id: "reading", start: WDCalendarDay(year: 2024, month: 9, day: 2),
      end: WDCalendarDay(year: 2024, month: 9, day: 5), tone: .tone5),
    WDCalendarSpan(
      id: "trip", start: WDCalendarDay(year: 2024, month: 9, day: 8),
      end: WDCalendarDay(year: 2024, month: 9, day: 12), tone: .tone2),
    WDCalendarSpan(
      id: "volunteer", start: WDCalendarDay(year: 2024, month: 9, day: 15),
      end: WDCalendarDay(year: 2024, month: 9, day: 17), tone: .tone6),
    WDCalendarSpan(
      id: "grandma", start: WDCalendarDay(year: 2024, month: 9, day: 18),
      end: WDCalendarDay(year: 2024, month: 9, day: 21), tone: .tone3),
    WDCalendarSpan(
      id: "project", start: WDCalendarDay(year: 2024, month: 9, day: 23),
      end: WDCalendarDay(year: 2024, month: 9, day: 27), tone: .tone4),
    WDCalendarSpan(
      id: "trip-next-month", start: WDCalendarDay(year: 2024, month: 9, day: 26),
      end: WDCalendarDay(year: 2024, month: 10, day: 2), tone: .tone1),
  ])

  var body: some View {
    WDCalendarMonth(
      month: $month,
      selection: $selection,
      marks: Self.marks,
      spans: Self.spans,
      maxSpanLanes: 2,
      today: Self.today,
      weekStart: .sunday,
      weekdaySymbol: { weekday in Text(verbatim: Self.symbols[weekday] ?? "") },
      title: Text(verbatim: "2024 年 9 月"),
      previousMonthAccessibilityLabel: Text(verbatim: "上一个月"),
      nextMonthAccessibilityLabel: Text(verbatim: "下一个月"),
      todayButtonAccessibilityLabel: Text(verbatim: "今天，\(Self.today.month) 月 \(Self.today.day) 日"),

      dayAccessibilityLabel: { day, state in
        // 串的**形状**按 #39 §10 样例：日期，星期几，[今天]，[本月外]，[n 个日程 | 无日程]，
        // [含 N 个跨日日程]，[含 N 条个人来源日程]，[已逾期]，[已选中]。
        var parts = ["\(day.month)月\(day.day)日", Self.weekdayName(day)]
        if state.isToday { parts.append("今天") }
        if state.isOutsideMonth { parts.append("本月外") }
        let total = state.count + state.spans.count
        parts.append(total > 0 ? "\(total) 个日程" : "无日程")
        if !state.spans.isEmpty { parts.append("含 \(state.spans.count) 个跨日日程") }
        if state.accentCount > 0 { parts.append("含 \(state.accentCount) 条个人来源日程") }
        if state.isOverdue || state.spans.contains(where: \.isOverdue) { parts.append("已逾期") }
        if state.isSelected { parts.append("已选中") }
        return Text(verbatim: parts.joined(separator: "，"))
      },
      maxCellSize: 96,
      todayButtonTitle: Text(verbatim: "今天")
    )
    .padding(WDSpacing.s4)
    .accessibilityIdentifier("audit-calendar")
  }
}
