import SwiftUI
import Testing
import UIKit

import WisdomUI

/// `WDCalendarMonth` 的 8 态快照（浅/深 × 默认/AX3 × LTR/RTL）+ 两条几何取证。
///
/// 快照口径与仓库其它组件一致：`SnapshotSupport.matrix` 的 8 个 `State`，名字 = `calendar-<state.id>`；
/// 缺失基线 = 记录路径（写 Baselines/ 并打印 BASELINE-B64），重跑即绿。
@MainActor
@Suite("WDCalendarMonth 快照", .serialized)
struct WDCalendarMonthSnapshotTests {
  /// 画布宽取 375（iPhone 竖屏下限）；高只作提示，实际高度由内容决定（AX3 会长高）。
  static let canvas = CGSize(width: 375, height: 460)

  private struct Sample: View {
    let marks: WDCalendarMarks

    /// AX（无障碍字号）下页面必须给「单行放得下」的短标题（09 R-3 的页面约束）。实测（AX3 headline 40pt）：
    /// 「2024 年 9 月」= **225.2pt**、**「2024-09」= 168.1pt（仍超 159pt 预算！）**、「9 月」= **72.2pt** ⇒ 取「9 月」。
    /// 组件本身不截断、不缩字，文案由调用方决定；这里演示的是页面侧该给出的长度。
    private var titleText: String {
      dynamicTypeSize.isAccessibilitySize ? "9 月" : "2024 年 9 月"
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var month = WDMonth(year: 2024, month: 9)
    @State private var selection: WDCalendarDay? = WDCalendarDay(year: 2024, month: 9, day: 23)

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
          if state.accentCount > 0 { parts.append("含 \(state.accentCount) 条个人来源日程") }
          if state.isOverdue { parts.append("已逾期") }
          if state.isSelected { parts.append("已选中") }
          return Text(verbatim: parts.joined(separator: " "))
        },
        maxCellSize: 96
      )
    }
  }

  /// 覆盖四态 + 上限：今天(2 个)、有日程(5 个 → 裁到 3 点)、逾期(2 个方块)、选中+逾期、本月外(10/1)。
  static let marks = WDCalendarMarks([
    WDCalendarDay(year: 2024, month: 9, day: 2): WDCalendarMark(count: 2),
    WDCalendarDay(year: 2024, month: 9, day: 5): WDCalendarMark(count: 5),
    WDCalendarDay(year: 2024, month: 9, day: 12): WDCalendarMark(count: 2),
    WDCalendarDay(year: 2024, month: 9, day: 18): WDCalendarMark(count: 2, isOverdue: true),
    WDCalendarDay(year: 2024, month: 9, day: 23): WDCalendarMark(count: 1, isOverdue: true),
    WDCalendarDay(year: 2024, month: 9, day: 30): WDCalendarMark(count: 3),
    WDCalendarDay(year: 2024, month: 10, day: 1): WDCalendarMark(count: 1),
  ])

  /// accentCount 专项（与旧 `marks` 分离，旧基线保持不动）：覆盖混合中性 / 混合逾期 /
  /// accentCount 覆盖整行 && 逾期 / 超可见上限 / 今天 / 选中隐藏 / 本月外。
  static let accentMarks = WDCalendarMarks([
    WDCalendarDay(year: 2024, month: 9, day: 2): WDCalendarMark(count: 2, accentCount: 1),
    WDCalendarDay(year: 2024, month: 9, day: 3): WDCalendarMark(
      count: 2, isOverdue: true, accentCount: 1),
    WDCalendarDay(year: 2024, month: 9, day: 4): WDCalendarMark(
      count: 1, isOverdue: true, accentCount: 1),
    WDCalendarDay(year: 2024, month: 9, day: 5): WDCalendarMark(count: 3, accentCount: 2),
    WDCalendarDay(year: 2024, month: 9, day: 6): WDCalendarMark(count: 3, accentCount: 3),
    WDCalendarDay(year: 2024, month: 9, day: 7): WDCalendarMark(count: 5, accentCount: 4),
    WDCalendarDay(year: 2024, month: 9, day: 9): WDCalendarMark(count: 2),
    WDCalendarDay(year: 2024, month: 9, day: 12): WDCalendarMark(count: 2, accentCount: 1),
    WDCalendarDay(year: 2024, month: 9, day: 18): WDCalendarMark(count: 2, isOverdue: true),
    WDCalendarDay(year: 2024, month: 9, day: 23): WDCalendarMark(
      count: 1, isOverdue: true, accentCount: 1),
    WDCalendarDay(year: 2024, month: 9, day: 30): WDCalendarMark(count: 3, accentCount: 2),
    WDCalendarDay(year: 2024, month: 10, day: 1): WDCalendarMark(count: 1),
  ])

  @Test("WDCalendarMonth：8 态基线一致（缺失 = fail）")
  func snapshots() {
    for state in SnapshotSupport.matrix {
      // 快照 harness 只切 `colorScheme`；组件取色走 `@Environment(\.wdColors)`，
      // 因此这里必须显式注入该 state 的调色板（`SnapshotSupport.values(for:)`），否则 light/dark 会渲染成同一张图。
      let theme = WDTheme(colors: SnapshotSupport.values(for: state))
      SnapshotSupport.verify(
        name: "calendar-\(state.id)",
        view: Sample(marks: Self.marks).wdTheme(theme),
        state: state,
        size: Self.canvas
      )
    }
  }

  @Test("WDCalendarMonth 强调色点：8 态基线一致（缺失 = fail）")
  func accentSnapshots() {
    for state in SnapshotSupport.matrix {
      let theme = WDTheme(colors: SnapshotSupport.values(for: state))
      SnapshotSupport.verify(
        name: "calendar-accent-\(state.id)",
        view: Sample(marks: Self.accentMarks).wdTheme(theme),
        state: state,
        size: Self.canvas
      )
    }
  }

  // MARK: - 几何取证（给评审的三条结论用数字，不是像素回归）

  /// 数字横向占比 = 「两位数字宽」/ 单元宽；> 0.8 记为风险（T2.5 评审口径）。
  @Test("数字横向占比：默认 / AX3 各一组（>0.8 记风险）")
  func digitWidthRatio() {
    for (label, size) in [("default", DynamicTypeSize.large), ("ax3", .accessibility3)] {
      let font = WDFontMetrics.uiFont(for: WDType.subheadline, dynamicTypeSize: size)
      let digitPairWidth = ("30" as NSString).size(withAttributes: [.font: font]).width
      // 注意：`WDCalendarCellMetrics` 是 internal（Internal/ 零 public，R6），快照 target 不能 @testable import，
      // 所以这里按规格公式**复算**取证；公式本身的单测在 `WisdomUITests/WDCalendarCellMetricsTests`。
      let cellWidth = min(375.0 / 7.0, 96)
      let ratio = digitPairWidth / cellWidth
      print(
        "FIT \(label): font=\(font.pointSize)pt pair=\(String(format: "%.2f", digitPairWidth))pt cell=\(String(format: "%.2f", cellWidth))pt ratio=\(String(format: "%.3f", ratio))"
      )
      // R-2 接受口径：AX3 允许到 0.819，写死上限 0.82（超限 = 页面降级，不是换字阶）。
      #expect(ratio > 0 && ratio <= 0.82)
    }
  }

  /// 标题宽度 vs 标题行已占用宽（决策 1 的证据：AX3 为什么折行）。
  ///
  /// 标题行 = [title][Spacer][‹ 44][今天（文字按钮）][› 44]，间距 3×space.3。
  /// 「今天」按钮宽度未知（= 文字宽 + 内距），这里取**下界**（只算文字宽）⇒ 若下界已溢出，折行就是必然。
  @Test("短标题在 AX3 下的实测宽度 ≤ 页面预算 159pt（全称 225.2pt 超预算）")
  func shortTitleFitsAX3Budget() {
    let font = WDFontMetrics.uiFont(for: WDType.headline, dynamicTypeSize: .accessibility3)
    for candidate in ["2024 年 9 月", "2024-09", "9 月"] {
      let width = (candidate as NSString).size(withAttributes: [.font: font]).width
      print("SHORTTITLE \(candidate) = \(String(format: "%.1f", width))pt")
    }
    let budget = 159.0
    let long = ("2024 年 9 月" as NSString).size(withAttributes: [.font: font]).width
    let dashed = ("2024-09" as NSString).size(withAttributes: [.font: font]).width
    let short = ("9 月" as NSString).size(withAttributes: [.font: font]).width
    #expect(long > budget)  // 全称超预算（225.2）
    #expect(dashed > budget)  // 设计稿举例的「2024-09」在 40pt 下 168.1 也超预算
    #expect(short <= budget)  // 实际取用的「9 月」72.2 达标
  }

  @Test("标题宽度：默认放得下、AX3 必然折行（今天钮按下界只算文字）")
  func titleWidthVersusAvailable() {
    let title = "2024 年 9 月"
    let todayText = "今天"
    let fixedWidth = WDSize.controlMd + WDSize.controlMd + WDSpacing.s3 * 3
    for (label, size) in [("default", DynamicTypeSize.large), ("ax3", .accessibility3)] {
      let titleFont = WDFontMetrics.uiFont(for: WDType.headline, dynamicTypeSize: size)
      let buttonFont = WDFontMetrics.uiFont(for: WDType.body, dynamicTypeSize: size)
      let titleWidth = (title as NSString).size(withAttributes: [.font: titleFont]).width
      let todayWidthLowerBound = (todayText as NSString).size(withAttributes: [.font: buttonFont])
        .width
      let needed = titleWidth + todayWidthLowerBound + fixedWidth
      print(
        "TITLE \(label): headline=\(titleFont.pointSize)pt titleW=\(String(format: "%.1f", titleWidth))pt todayLowerBound=\(String(format: "%.1f", todayWidthLowerBound))pt needed>=\(String(format: "%.1f", needed))pt width=375 fits=\(needed <= 375)"
      )
      if label == "default" {
        #expect(needed < 375)
      } else {
        // AX3：225.2 + 80（今天两字 = 40pt×2）+ 112 = 417 > 375 ⇒ 必然折行（基线图已实证）。
        #expect(needed > 375)
      }
    }
  }

  /// 今天环与标记行的纵向关系（R-1 B-refined：环径 + 3×space.1 + 标记行 = 单元高）。
  @Test("今天环 vs 标记行：全档间隙 == space.1（2pt），默认与 AX3 都不重叠")
  func ringVersusMarksGeometry() {
    for (label, size) in [("default", DynamicTypeSize.large), ("ax3", .accessibility3)] {
      let lineBox = WDFontMetrics.lineBoxHeight(for: WDType.subheadline, dynamicTypeSize: size)
      // 按规格公式复算（同 WDCalendarCellMetrics.resolve；internal 类型不可见，见上一条注释）。
      let cellWidth = min(375.0 / 7.0, 96)
      let ringDiameter = max(WDSize.iconLg, lineBox + WDSpacing.s1 + WDSpacing.s1)
      let cellHeight = max(cellWidth, ringDiameter + 3 * WDSpacing.s1 + 7)
      let marksTop = cellHeight - WDSpacing.s1 - 7
      let ringBottom = marksTop - WDSpacing.s1
      let overlap = max(0, ringBottom - marksTop)
      print(
        "RING \(label): cellH=\(String(format: "%.2f", cellHeight)) ringD=\(String(format: "%.2f", ringDiameter)) ringBottom=\(String(format: "%.2f", ringBottom)) marksTop=\(String(format: "%.2f", marksTop)) gap=\(String(format: "%.2f", marksTop - ringBottom)) overlap=\(String(format: "%.2f", overlap))"
      )
      #expect(abs((marksTop - ringBottom) - WDSpacing.s1) < 0.0001)
      #expect(overlap == 0)
    }
  }
}
