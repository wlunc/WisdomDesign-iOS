import SwiftUI

/// 月历（第 39 个 canonical 组件；设计 39 / 契约 `contracts/WDCalendarMonth.yaml`）。
///
/// **用途**：一个月一屏浏览 + 受控选中某一天 + 每天最少的日程标记。
/// **不要用**：表单里选日期（用 `WDDatePicker`）；只需要「今天/明天」（用 `WDChip`）；按日期分组的列表（用 `WDListSection`）。
///
/// 契约不变量（`docs/M7-SIGNATURE-FREEZE.md`）：
/// - 两个受控值 `month` / `selection` 都按 `Binding` 写入即信号：**没有** `onSelect` / `onMonthChange` / 清除；
/// - 翻月**只写 month**（`WDCalendarMonthGrid.handleFlip` 的签名里没有 selection）；
/// - 点本月外补位格：**先写 month 再写 selection**（`handleTap` 是唯一入口）；
/// - `today` / `weekStart` / `maxCellSize` 必填：库不读时钟、不按 locale 自算、不测量容器；
/// - **库内零文案**：月份标题 / 星期符号 / 三个按钮标签 / 每格朗读模板全部由调用方给。
///
/// **动效：本期 not-implemented**（设计 39 §9 的相邻月位移 / 非相邻交叉淡化 / 选中缩放 / 按下缩放 / Reduce Motion 均未实现，
/// 组件当前零动画）。按规格 §9 的约定，实现批次不做动效时必须在文档标注并删掉对应验收；对应验收项见 T2.5 快照批次的口径。
public struct WDCalendarMonth: View {
  @Binding private var month: WDMonth
  @Binding private var selection: WDCalendarDay?
  private let marks: WDCalendarMarks
  private let today: WDCalendarDay
  private let weekStart: WDWeekday
  private let weekdaySymbol: (WDWeekday) -> Text
  private let title: Text
  private let previousMonthAccessibilityLabel: Text
  private let nextMonthAccessibilityLabel: Text
  private let todayButtonAccessibilityLabel: Text
  private let dayAccessibilityLabel: (WDCalendarDay, WDCalendarDayState) -> Text
  private let maxCellSize: CGFloat
  /// 「今天」按钮的**可见文案**（契约 D-2；`nil` 时回落到 `todayButtonAccessibilityLabel`）。
  private let todayButtonTitle: Text?

  @Environment(\.wdColors) private var colors
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  /// 播报通道（L-B 注入点：播报文本由调用方给，这里只播 `title`）。
  @Environment(\.wdAnnouncerText) private var announcer
  /// 读屏焦点（切月后交接给「同一天号 / 1 号」的格子；只在读屏运行时挂，见 `WDA11yRuntime`）。
  @AccessibilityFocusState private var focusedDay: WDCalendarDay?

  /// 构造：冻结签名见 `docs/M7-SIGNATURE-FREEZE.md` §2（12 参数，顺序与契约 yaml 一致）。
  public init(
    month: Binding<WDMonth>,
    selection: Binding<WDCalendarDay?>,
    marks: WDCalendarMarks = .empty,
    today: WDCalendarDay,
    weekStart: WDWeekday,
    weekdaySymbol: @escaping (WDWeekday) -> Text,
    title: Text,
    previousMonthAccessibilityLabel: Text,
    nextMonthAccessibilityLabel: Text,
    todayButtonAccessibilityLabel: Text,
    dayAccessibilityLabel: @escaping (WDCalendarDay, WDCalendarDayState) -> Text,
    maxCellSize: CGFloat,
    todayButtonTitle: Text? = nil
  ) {
    self._month = month
    self._selection = selection
    self.marks = marks
    self.today = today
    self.weekStart = weekStart
    self.weekdaySymbol = weekdaySymbol
    self.title = title
    self.previousMonthAccessibilityLabel = previousMonthAccessibilityLabel
    self.nextMonthAccessibilityLabel = nextMonthAccessibilityLabel
    self.todayButtonAccessibilityLabel = todayButtonAccessibilityLabel
    self.dayAccessibilityLabel = dayAccessibilityLabel
    self.maxCellSize = maxCellSize
    self.todayButtonTitle = todayButtonTitle
  }

  /// 月历主体：标题行 · 星期表头 · 6 × 7 网格。
  public var body: some View {
    VStack(alignment: .leading, spacing: WDSpacing.s3) {
      header
      VStack(alignment: .leading, spacing: WDSpacing.s2) {
        weekdayHeader
        grid
      }
    }
    .accessibilityElement(children: .contain)
    .onChange(of: month) { _, _ in
      // 切月播报：文本是调用方给的 `title`（库内零文案）。
      announcer?(title, .polite)
    }
  }

  // MARK: - 标题行

  private var header: some View {
    HStack(spacing: WDSpacing.s3) {
      title
        .wdFont(WDType.headline)
        .wdLineBox(WDType.headline)
        .foregroundStyle(colors.textPrimary)
      Spacer(minLength: WDSpacing.s3)
      monthButton(.previous, label: previousMonthAccessibilityLabel, by: -1)
      todayButton
        .accessibilityLabel(todayButtonAccessibilityLabel)
      monthButton(.next, label: nextMonthAccessibilityLabel, by: 1)
    }
    .frame(minHeight: WDSize.controlMd)
  }

  /// 标题行的切月按钮：**单个可聚焦元素**（I-a11y-1）。
  ///
  /// 问题：`WDIconButton` 内部的 `WDIcon` 会把自己的 SF Symbol 名（`Back` / `Forward`）带进树的子 `Image`，
  /// VoiceOver 有把它一起读出来的风险。`WDIcon` 自己已经 `accessibilityHidden(true)`，但 XCUITest 树里**仍然**
  /// 出现该 `Image` 节点（`children: .ignore` 也不管用，实测会多包一层 Button）。
  /// 解法 = `accessibilityRepresentation`：用「只有一个 Text 的 Button」替换整棵子树的 AX 表示。
  /// 注意：库内 `accessibilityRepresentation` **只允许**用于这种「单元素」场景；网格禁用（会把 42 格塌成一个）。
  private func monthButton(_ icon: WDIconName, label: Text, by delta: Int) -> some View {
    WDIconButton(icon: icon, accessibilityLabel: label, variant: .plain) {
      flip(by: delta)
    }
    .accessibilityRepresentation {
      Button {
        flip(by: delta)
      } label: {
        label
      }
    }
  }

  /// 「今天」按钮：可见文案按契约 D-2 解析（`nil` 回落读屏名），读屏名恒为入参。
  private var todayButton: some View {
    let labels = WDCalendarTodayButtonLabels.resolve(
      todayButtonTitle: todayButtonTitle, accessibilityLabel: todayButtonAccessibilityLabel)
    return WDButton(variant: .plain, size: .sm, action: selectToday) {
      labels.visible
    }
  }

  // MARK: - 星期表头

  private var weekdayHeader: some View {
    HStack(spacing: 0) {
      ForEach(WDCalendarMonthGrid.weekdayColumnOrder(weekStart: weekStart), id: \.self) { weekday in
        weekdaySymbol(weekday)
          .wdFont(WDType.overline)
          .wdLineBox(WDType.overline)
          .foregroundStyle(colors.textSecondary)
          .frame(maxWidth: .infinity)
      }
    }
  }

  // MARK: - 网格

  private var slots: [WDCalendarDay] {
    WDCalendarMonthGrid.slots(month: month, weekStart: weekStart)
  }

  /// 数字行盒（随动态字体长）：单元高与今天环径都由它驱动。
  private var lineBox: CGFloat {
    WDFontMetrics.lineBoxHeight(for: WDType.subheadline, dynamicTypeSize: dynamicTypeSize)
  }

  private var ringDiameter: CGFloat {
    WDCalendarCellMetrics.ringDiameter(lineBox: lineBox)
  }

  private var grid: some View {
    WDCalendarGridLayout(maxCellSize: maxCellSize, lineBox: lineBox) {
      ForEach(slots, id: \.self) { day in
        cell(day)
      }
    }
  }

  private func cell(_ day: WDCalendarDay) -> some View {
    let state = WDCalendarMonthGrid.dayState(
      day: day, month: month, marks: marks, today: today, selection: selection)
    return WDCalendarCell(
      day: day,
      state: state,
      visibleDotCount: WDCalendarMonthGrid.visibleDotCount(for: marks[day]),
      ringDiameter: ringDiameter,
      label: dayAccessibilityLabel(day, state),
      onTap: { tap(day) }
    )
    .wdAccessibilityFocused($focusedDay, equals: day)
  }

  // MARK: - 交互（写入顺序由 WDCalendarMonthGrid 单点决定）

  private func tap(_ day: WDCalendarDay) {
    WDCalendarMonthGrid.handleTap(
      day,
      in: month,
      writeMonth: { newMonth in
        month = newMonth
        focusedDay = WDCalendarMonthGrid.dayKeepingDayNumber(day, in: newMonth)
      },
      writeSelection: { selected in
        selection = selected
        focusedDay = selected
      }
    )
  }

  private func flip(by delta: Int) {
    WDCalendarMonthGrid.handleFlip(month: month, by: delta) { newMonth in
      let anchor = focusedDay ?? selection ?? today
      month = newMonth
      focusedDay = WDCalendarMonthGrid.dayKeepingDayNumber(anchor, in: newMonth)
    }
  }

  private func selectToday() {
    tap(today)
  }
}
