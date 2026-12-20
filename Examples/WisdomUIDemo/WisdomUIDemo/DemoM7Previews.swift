import SwiftUI
import WisdomUI

/// M7 场景组件的 demo 实时预览（可交互）。
///
/// 两个组件都是 M7 新件：`WDCalendarMonth`（月视图浏览 + 选中日 + 标记）与 `WDStatusSelector`（分段式状态选择）。
/// 预览按「真交互」做：绑定真实 `month` / `selection`，因此切月位移、选中入场弹入都会真的播出来。
struct DemoM7Preview: View {
  let component: DemoComponentEntry
  @Binding var settings: DemoComponentSettings

  var body: some View {
    switch component.id {
    case .calendarMonth:
      DemoCalendarMonthLivePreview()
    case .statusSelector:
      DemoStatusSelectorLivePreview()
    default:
      EmptyView()
    }
  }
}

// MARK: - WDCalendarMonth

/// 日历预览：2026 年 12 月，今天 18 日、初始选中 19 日；单日圆点 + 六色跨日条（v0.4）。
/// 六条跨日事件覆盖四常用（湖蓝 / 青瓷 / 茶金 / 烟紫）+ 两扩展（豆沙 / 苔绿），
/// `maxSpanLanes = 2`：选中 19 日时外婆（青瓷）与爸爸（茶金）两条仍连续可见；翻到 1 月可看跨月延续。
/// 单日 marks 另演示 accentCount（个人来源）：品牌蓝圆点在前，其余按中性圆点 / 逾期方块绘制；
/// 16 日是纯逾期，17 日是「1 个个人来源 + 1 个逾期」混合，30 日保留纯中性。
private struct DemoCalendarMonthLivePreview: View {
  @Environment(\.wdColors) private var colors
  @State private var month = WDMonth(year: 2026, month: 12)
  @State private var selection: WDCalendarDay? = WDCalendarDay(year: 2026, month: 12, day: 19)

  private static let today = WDCalendarDay(year: 2026, month: 12, day: 18)
  private static let weekdayNames = [
    "星期日", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六",
  ]
  private static let symbols: [WDWeekday: String] = [
    .sunday: "日", .monday: "一", .tuesday: "二", .wednesday: "三",
    .thursday: "四", .friday: "五", .saturday: "六",
  ]
  private let marks = WDCalendarMarks([
    WDCalendarDay(year: 2026, month: 12, day: 2): WDCalendarMark(count: 1, accentCount: 1),
    WDCalendarDay(year: 2026, month: 12, day: 5): WDCalendarMark(count: 2, accentCount: 1),
    WDCalendarDay(year: 2026, month: 12, day: 8): WDCalendarMark(count: 3, accentCount: 2),
    WDCalendarDay(year: 2026, month: 12, day: 9): WDCalendarMark(count: 1),
    WDCalendarDay(year: 2026, month: 12, day: 13): WDCalendarMark(count: 3, accentCount: 3),
    WDCalendarDay(year: 2026, month: 12, day: 16): WDCalendarMark(count: 1, isOverdue: true),
    WDCalendarDay(year: 2026, month: 12, day: 17): WDCalendarMark(
      count: 2, isOverdue: true, accentCount: 1),
    WDCalendarDay(year: 2026, month: 12, day: 18): WDCalendarMark(count: 1),
    WDCalendarDay(year: 2026, month: 12, day: 19): WDCalendarMark(count: 1),
    WDCalendarDay(year: 2026, month: 12, day: 22): WDCalendarMark(count: 1, accentCount: 1),
    WDCalendarDay(year: 2026, month: 12, day: 24): WDCalendarMark(count: 1),
    WDCalendarDay(year: 2026, month: 12, day: 26): WDCalendarMark(count: 2, accentCount: 2),
    WDCalendarDay(year: 2026, month: 12, day: 30): WDCalendarMark(count: 1),
    WDCalendarDay(year: 2027, month: 1, day: 5): WDCalendarMark(count: 1, accentCount: 1),
  ])

  /// 六条跨日事件（顺序 = 优先级）。起止含首尾；跨年 / 跨周的「元旦去三亚」最直观。
  private let spans = WDCalendarSpans([
    WDCalendarSpan(
      id: "reading", start: WDCalendarDay(year: 2026, month: 12, day: 1),
      end: WDCalendarDay(year: 2026, month: 12, day: 4), tone: .tone5),
    WDCalendarSpan(
      id: "volunteer", start: WDCalendarDay(year: 2026, month: 12, day: 9),
      end: WDCalendarDay(year: 2026, month: 12, day: 11), tone: .tone6),
    WDCalendarSpan(
      id: "grandma", start: WDCalendarDay(year: 2026, month: 12, day: 18),
      end: WDCalendarDay(year: 2026, month: 12, day: 20), tone: .tone2),
    WDCalendarSpan(
      id: "dad-trip", start: WDCalendarDay(year: 2026, month: 12, day: 19),
      end: WDCalendarDay(year: 2026, month: 12, day: 23), tone: .tone3),
    WDCalendarSpan(
      id: "mom-crunch", start: WDCalendarDay(year: 2026, month: 12, day: 21),
      end: WDCalendarDay(year: 2026, month: 12, day: 24), tone: .tone4),
    WDCalendarSpan(
      id: "sanya", start: WDCalendarDay(year: 2026, month: 12, day: 28),
      end: WDCalendarDay(year: 2027, month: 1, day: 2), tone: .tone1),
  ])

  private static func weekdayName(_ day: WDCalendarDay) -> String {
    var components = DateComponents()
    components.year = day.year
    components.month = day.month
    components.day = day.day
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? calendar.timeZone
    guard let date = calendar.date(from: components) else { return "" }
    return weekdayNames[calendar.component(.weekday, from: date) - 1]
  }

  private var titleText: String { "\(month.year) 年 \(month.month) 月" }

  var body: some View {
    VStack(alignment: .leading, spacing: WDSpacing.s4) {
      WDCalendarMonth(
        month: $month,
        selection: $selection,
        marks: marks,
        spans: spans,
        maxSpanLanes: 2,
        today: Self.today,
        weekStart: .sunday,
        weekdaySymbol: { weekday in Text(verbatim: Self.symbols[weekday] ?? "") },
        title: Text(verbatim: titleText),
        previousMonthAccessibilityLabel: Text(verbatim: "上一个月"),
        nextMonthAccessibilityLabel: Text(verbatim: "下一个月"),
        todayButtonAccessibilityLabel: Text(verbatim: "今天，12 月 18 日"),
        dayAccessibilityLabel: { day, state in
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

      // 交互旋钮：让评审能一站看到「相邻位移 / 非相邻淡化 / 选中入场」三种过渡。
      HStack(spacing: WDSpacing.s2) {
        WDButton(verbatim: "上个月", variant: .tonal, size: .sm) {
          month = month.advanced(by: -1)
        }
        WDButton(verbatim: "下个月", variant: .tonal, size: .sm) {
          month = month.advanced(by: 1)
        }
        WDButton(verbatim: "跳到 1 月", variant: .tonal, size: .sm) {
          month = WDMonth(year: 2027, month: 1)
        }
        WDButton(verbatim: "选中今天", variant: .tonal, size: .sm) {
          month = WDMonth(year: 2026, month: 12)
          selection = Self.today
        }
      }

      Text(verbatim: "当前：\(titleText) · 选中 \(selection.map { "\($0.month)月\($0.day)日" } ?? "无")")
        .wdFont(WDType.caption1)
        .foregroundStyle(colors.textTertiary)

      Text(verbatim: "跨日条：湖蓝 / 青瓷 / 茶金 / 烟紫（常用）+ 豆沙 / 苔绿（扩展）；圆头是真实起止，逾期整条让位 danger + 方头，选中日照常保留条。")
        .wdFont(WDType.caption1)
        .foregroundStyle(colors.textSecondary)
        .fixedSize(horizontal: false, vertical: true)

      Text(verbatim: "单日标记：品牌蓝圆点 = 个人来源（accentCount）；其余为中性圆点，逾期日为 danger 方块。蓝点优先保留，逾期仍由读屏模板播报。")
        .wdFont(WDType.caption1)
        .foregroundStyle(colors.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
    }
  }
}

// MARK: - WDStatusSelector

/// 状态选择器预览：2–4 段互斥单选（这里 3 段），带位置措辞。
private struct DemoStatusSelectorLivePreview: View {
  @Environment(\.wdColors) private var colors
  @State private var selection = "full"

  private let options: [WDStatusOption] = [
    WDStatusOption(
      id: "full", label: Text(verbatim: "充足"), icon: .statusAvailable, tone: .success),
    WDStatusOption(
      id: "low", label: Text(verbatim: "少量"), icon: .statusLimited, tone: .warning),
    WDStatusOption(
      id: "none", label: Text(verbatim: "没了"), icon: .statusUnavailable, tone: .danger),
  ]

  var body: some View {
    VStack(alignment: .leading, spacing: WDSpacing.s4) {
      WDStatusSelector(
        options: options,
        selection: $selection,
        label: Text(verbatim: "库存状态"),
        positionText: { index, total in Text(verbatim: "第 \(index) 段，共 \(total) 段") },
        positionSeparator: Text(verbatim: "，")
      )
      Text(verbatim: "当前选择：\(selection)")
        .wdFont(WDType.caption1)
        .foregroundStyle(colors.textSecondary)
    }
  }
}
