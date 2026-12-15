import SwiftUI
import Testing
import UIKit

import WisdomUI

/// `WDCalendarMonth` 的「选中 + 今天」8 态快照（浅/深 × 默认/AX3 × LTR/RTL）。
///
/// 为什么单开一组：主矩阵 `WDCalendarMonthSnapshotTests` 的 fixture 里 selected=9/23、today=9/12
/// **不同天**，所以 49 号裁定 O-1（选中态不绘制今天环）在像素层没有覆盖。
/// 本组把 selection 指向 today（9/12），其它输入沿用主矩阵，基线名 `calendar-selected-today-<state.id>`。
@MainActor
@Suite("WDCalendarMonth 选中+今天 快照", .serialized)
struct WDCalendarMonthSelectedTodaySnapshotTests {
  /// 与主矩阵同一画布（375 宽 = iPhone 竖屏下限）。
  static let canvas = CGSize(width: 375, height: 460)

  private struct Sample: View {
    let marks: WDCalendarMarks

    /// 与主矩阵同口径：AX 档用短标题（09 R-3 的页面约束）。
    private var titleText: String {
      dynamicTypeSize.isAccessibilitySize ? "9 月" : "2024 年 9 月"
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var month = WDMonth(year: 2024, month: 9)
    /// **选中 = 今天（9/12）**：这是本组唯一与主矩阵不同的输入。
    @State private var selection: WDCalendarDay? = WDCalendarDay(year: 2024, month: 9, day: 12)

    private static let today = WDCalendarDay(year: 2024, month: 9, day: 12)
    private static let symbols: [WDWeekday: String] = [
      .sunday: "日", .monday: "一", .tuesday: "二", .wednesday: "三",
      .thursday: "四", .friday: "五", .saturday: "六",
    ]

    var body: some View {
      WDCalendarMonth(
        month: $month,
        selection: $selection,
        marks: marks,
        today: Self.today,
        weekStart: .sunday,
        weekdaySymbol: { weekday in Text(verbatim: Self.symbols[weekday] ?? "") },
        title: Text(verbatim: titleText),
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
    }
  }

  /// 与主矩阵同一份 marks（今天(2 个)、5 个 → 裁到 3 点、逾期、本月外）。
  static let marks = WDCalendarMarks([
    WDCalendarDay(year: 2024, month: 9, day: 2): WDCalendarMark(count: 2),
    WDCalendarDay(year: 2024, month: 9, day: 5): WDCalendarMark(count: 5),
    WDCalendarDay(year: 2024, month: 9, day: 12): WDCalendarMark(count: 2),
    WDCalendarDay(year: 2024, month: 9, day: 18): WDCalendarMark(count: 2, isOverdue: true),
    WDCalendarDay(year: 2024, month: 9, day: 23): WDCalendarMark(count: 1, isOverdue: true),
    WDCalendarDay(year: 2024, month: 9, day: 30): WDCalendarMark(count: 3),
    WDCalendarDay(year: 2024, month: 10, day: 1): WDCalendarMark(count: 1),
  ])

  @Test("WDCalendarMonth：选中+今天 8 态基线一致（缺失 = fail）")
  func selectedTodaySnapshots() {
    for state in SnapshotSupport.matrix {
      let theme = WDTheme(colors: SnapshotSupport.values(for: state))
      SnapshotSupport.verify(
        name: "calendar-selected-today-\(state.id)",
        view: Sample(marks: Self.marks).wdTheme(theme),
        state: state,
        size: Self.canvas
      )
    }
  }
}
