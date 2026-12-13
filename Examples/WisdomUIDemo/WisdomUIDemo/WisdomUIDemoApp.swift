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
  private static let symbols: [WDWeekday: String] = [
    .sunday: "日", .monday: "一", .tuesday: "二", .wednesday: "三",
    .thursday: "四", .friday: "五", .saturday: "六",
  ]
  private static let marks = WDCalendarMarks([
    WDCalendarDay(year: 2024, month: 9, day: 2): WDCalendarMark(count: 2),
    WDCalendarDay(year: 2024, month: 9, day: 5): WDCalendarMark(count: 5),
    WDCalendarDay(year: 2024, month: 9, day: 12): WDCalendarMark(count: 2),
    WDCalendarDay(year: 2024, month: 9, day: 18): WDCalendarMark(count: 2, isOverdue: true),
    WDCalendarDay(year: 2024, month: 9, day: 23): WDCalendarMark(count: 1, isOverdue: true),
    WDCalendarDay(year: 2024, month: 9, day: 30): WDCalendarMark(count: 3),
  ])

  var body: some View {
    WDCalendarMonth(
      month: $month,
      selection: $selection,
      marks: Self.marks,
      today: Self.today,
      weekStart: .sunday,
      weekdaySymbol: { weekday in Text(verbatim: Self.symbols[weekday] ?? "") },
      title: Text(verbatim: "2024 年 9 月"),
      previousMonthAccessibilityLabel: Text(verbatim: "上一个月"),
      nextMonthAccessibilityLabel: Text(verbatim: "下一个月"),
      todayButtonAccessibilityLabel: Text(verbatim: "今天"),
      dayAccessibilityLabel: { day, state in
        var parts = ["\(day.month) 月 \(day.day) 日"]
        if state.isToday { parts.append("今天") }
        if state.isOutsideMonth { parts.append("本月外") }
        if state.count > 0 { parts.append("\(state.count) 个日程") }
        if state.isOverdue { parts.append("已逾期") }
        if state.isSelected { parts.append("已选中") }
        return Text(verbatim: parts.joined(separator: " "))
      },
      maxCellSize: 96
    )
    .padding(WDSpacing.s4)
    .accessibilityIdentifier("audit-calendar")
  }
}
