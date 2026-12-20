#if WD_PREVIEWS
  import SwiftUI

  /// 月历预览宿主（**仅预览**；不是组件 API，不参与发布面）。
  ///
  /// 覆盖四种必须看的形态：content / empty（整月无日程）/ loading（页面态骨架）/
  /// AX3（动态字体上界）。文案全部写在这里 = 调用方一侧，组件内零文案。
  private struct WDCalendarMonthPreviewHost: View {
    enum Mode {
      case content
      case empty
      case loading
    }

    let mode: Mode
    /// 契约 D-2：可见文案（nil = 回落到读屏名）。默认演示回落路径。
    var todayButtonTitle: Text? = nil

    @State private var month = WDMonth(year: 2024, month: 9)
    @State private var selection: WDCalendarDay? = WDCalendarDay(year: 2024, month: 9, day: 23)

    private static let today = WDCalendarDay(year: 2024, month: 9, day: 12)

    private static let symbols: [WDWeekday: String] = [
      .sunday: "日", .monday: "一", .tuesday: "二", .wednesday: "三",
      .thursday: "四", .friday: "五", .saturday: "六",
    ]

    private static var contentMarks: WDCalendarMarks {
      WDCalendarMarks([
        // accentCount（个人来源品牌蓝圆点）：混合中性 / 混合逾期 / 全强调 / 可见上限截断。
        WDCalendarDay(year: 2024, month: 9, day: 2): WDCalendarMark(count: 2, accentCount: 1),
        WDCalendarDay(year: 2024, month: 9, day: 5): WDCalendarMark(count: 5, accentCount: 2),
        WDCalendarDay(year: 2024, month: 9, day: 12): WDCalendarMark(count: 2, accentCount: 1),
        WDCalendarDay(year: 2024, month: 9, day: 18): WDCalendarMark(
          count: 2, isOverdue: true, accentCount: 1),
        WDCalendarDay(year: 2024, month: 9, day: 23): WDCalendarMark(count: 1, isOverdue: true),
        WDCalendarDay(year: 2024, month: 9, day: 30): WDCalendarMark(count: 3, accentCount: 3),
        WDCalendarDay(year: 2024, month: 10, day: 1): WDCalendarMark(count: 1),
      ])
    }

    var body: some View {
      VStack(alignment: .leading, spacing: WDSpacing.s3) {
        switch mode {
        case .content, .empty:
          calendar(marks: mode == .empty ? .empty : Self.contentMarks)
        case .loading:
          loadingSkeleton
        }
      }
      .padding(WDSpacing.s5)
    }

    private func calendar(marks: WDCalendarMarks) -> some View {
      WDCalendarMonth(
        month: $month,
        selection: $selection,
        marks: marks,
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
          if state.accentCount > 0 { parts.append("含 \(state.accentCount) 条个人来源日程") }
          if state.isOverdue { parts.append("已逾期") }
          if state.isSelected { parts.append("已选中") }
          return Text(verbatim: parts.joined(separator: " "))
        },
        maxCellSize: 96,
        todayButtonTitle: todayButtonTitle
      )
    }

    /// 页面态 loading：整块骨架，高度 = 标题行 + 表头 + 6 × 单元高（这里用默认字号口径）。
    private var loadingSkeleton: some View {
      VStack(alignment: .leading, spacing: WDSpacing.s3) {
        WDSkeleton(variant: .text, lineCount: 1, accessibilityLabel: Text(verbatim: "正在加载日历"))
        WDSkeleton(variant: .text, lineCount: 1)
        WDSkeleton(variant: .list, lineCount: 6, accessibilityLabel: Text(verbatim: "正在加载日历"))
          .frame(minHeight: 321)
      }
    }
  }

  #Preview("WDCalendarMonth 内容（浅色）") {
    WDCalendarMonthPreviewHost(mode: .content)
  }

  #Preview("WDCalendarMonth 内容（深色）") {
    WDCalendarMonthPreviewHost(mode: .content)
      .preferredColorScheme(.dark)
  }

  #Preview("WDCalendarMonth 空（整月无日程）") {
    WDCalendarMonthPreviewHost(mode: .empty)
  }

  #Preview("WDCalendarMonth 加载（页面态骨架）") {
    WDCalendarMonthPreviewHost(mode: .loading)
  }

  /// 契约 D-2：可见文案短（"今天"）、读屏名长（"回到本月并选中今天"）——两者互不影响。
  #Preview("WDCalendarMonth 今天按钮：短可见文案 + 长读屏名") {
    WDCalendarMonthPreviewHost(
      mode: .content, todayButtonTitle: Text(verbatim: "今天"))
  }

  #Preview("WDCalendarMonth AX3") {
    WDCalendarMonthPreviewHost(mode: .content)
      .environment(\.dynamicTypeSize, .accessibility3)
  }
#endif
