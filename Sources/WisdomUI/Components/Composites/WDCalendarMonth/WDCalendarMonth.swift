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
/// - v0.4 跨日条：`spans`（真实起止、含首尾、长度 ≥ 2 天）+ `maxSpanLanes`（固定泳道容量 0...3）。
///   `maxSpanLanes == 0` 时视觉与旧版逐像素一致（即使传了 `spans` 也不画条；状态仍带覆盖信息）；
///   1...3 时按设计 §3.6 顶锚 + 固定泳道高度，条以不可命中 / 读屏隐藏的 Canvas 覆盖层绘制。
///
/// **动效**（设计 39 §9 / 56 号规格，全部取 `WDMotion` 令牌）：相邻月位移（fast，方向由 month 变化方向决定）、
/// 非相邻（|Δ|>1）只交叉淡化、选中入场（0.9 → 1.0，spring.snappy）、按下缩放（instant + press-scale 0.97）、
/// Reduce Motion → 交叉淡化 reduced、无位移无缩放。纯逻辑在 `WDCalendarMonthMotion`（可单测），这里只做挂载。
public struct WDCalendarMonth: View {
  @Binding private var month: WDMonth
  @Binding private var selection: WDCalendarDay?
  private let marks: WDCalendarMarks
  /// 跨日事件（顺序 = 优先级；与 `marks` 并存不互替）。
  private let spans: WDCalendarSpans
  /// 跨日模式固定泳道容量（已夹到 `0...3`；0 = 现行版）。
  private let maxSpanLanes: Int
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
  /// 减弱动态（口径 ⑤）：为真时切月只交叉淡化、无位移无缩放。
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  /// 上一次 month（算切月方向/分支用；nil = 尚未切过月）。
  @State private var previousMonth: WDMonth?
  /// 正在做「入场弹入」的格（nil = 无入场；静止时不挂任何变换）。
  @State private var enteringDay: WDCalendarDay?
  /// 入场起点缩放（0.9 → 1.0，spring.snappy）。
  @State private var entryScale: CGFloat = 1

  /// 构造：签名顺序与 `contracts/WDCalendarMonth.yaml` 的 `params` 一致（v0.4 在 `marks` 后追加
  /// `spans` / `maxSpanLanes`，带默认值 ⇒ 旧调用源码兼容；公开签名快照随基线更新）。
  public init(
    month: Binding<WDMonth>,
    selection: Binding<WDCalendarDay?>,
    marks: WDCalendarMarks = .empty,
    spans: WDCalendarSpans = .empty,
    maxSpanLanes: Int = 0,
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
    self.spans = spans
    self.maxSpanLanes = WDCalendarCellMetrics.clampedSpanLanes(maxSpanLanes)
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
        monthContent
      }
    }
    .accessibilityElement(children: .contain)
    .onChange(of: month) { old, _ in
      // 记录切月方向（下一个 body 里用 previousMonth → month 算分支）。
      previousMonth = old
      // 切月播报：文本是调用方给的 `title`（库内零文案）。
      announcer?(title, .polite)
    }
    .onChange(of: selection) { old, new in
      // 选中入场只在「变为选中」触发（口径 ③）；Reduce Motion 下跳过（口径 ⑤）。
      guard !reduceMotion,
        let day = WDCalendarMonthMotion.selectionEntry(from: old, to: new)
      else {
        enteringDay = nil
        entryScale = 1
        return
      }
      // 0.9 → 1.0：先无动画落到起点（同一事务里落在首帧），再 spring 弹到 1.0（R-1 口径）。
      enteringDay = day
      entryScale = WDCalendarMonthMotion.selectionEntryStartScale
      Task { await playSelectionEntry(day) }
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
      // label 里**不能**放 `Text`：审计的 text-clipped 规则会把 44×44 按钮里的 Text 判成
      // 「大字号下可能被截断」（t138 实测 `compact=Text clipped`，t105 的写法复现）。
      // 改用无文本的占位内容 + `.accessibilityLabel`：树里仍是「一个 Button、label = 调用方文本」。
      Button {
        flip(by: delta)
      } label: {
        Color.clear
      }
      .accessibilityLabel(label)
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

  /// 切月分支（口径 ①②）：由 previousMonth → month 的变化方向决定。
  private var monthBranch: WDCalendarMonthMotion.MonthBranch {
    guard let previousMonth else { return .none }
    return WDCalendarMonthMotion.branch(from: previousMonth, to: month)
  }

  /// 网格容器：以 month 为 key —— 切入/切出各取方向；初始挂载不带动画（口径 ⑧）。
  private var monthContent: some View {
    grid
      .id(month)
      .transition(WDCalendarMonthMotion.transition(for: monthBranch, reduceMotion: reduceMotion))
      .animation(WDCalendarMonthMotion.monthAnimation(reduceMotion: reduceMotion), value: month)
  }

  /// 选中入场：从 0.9 spring 弹到 1.0，动画结束后清掉变换（静止渲染不挂任何仿射变换）。
  private func playSelectionEntry(_ day: WDCalendarDay) async {
    await Task.yield()
    withAnimation(WDMotion.Spring.snappy) { entryScale = 1 }
    try? await Task.sleep(for: .seconds(WDCalendarMonthMotion.selectionEntrySettle))
    guard !Task.isCancelled, enteringDay == day else { return }
    enteringDay = nil
    entryScale = 1
  }

  private var grid: some View {
    WDCalendarGridLayout(
      maxCellSize: maxCellSize, lineBox: lineBox, maxSpanLanes: maxSpanLanes
    ) {
      ForEach(slots, id: \.self) { day in
        cell(day)
      }
    }
    .overlay {
      if maxSpanLanes > 0 {
        WDCalendarSpanLayer(
          slots: slots,
          spans: spans,
          maxCellSize: maxCellSize,
          lineBox: lineBox,
          maxSpanLanes: maxSpanLanes
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
      }
    }
  }

  private func cell(_ day: WDCalendarDay) -> some View {
    let state = WDCalendarMonthGrid.dayState(
      day: day, month: month, marks: marks, today: today, selection: selection, spans: spans)
    let cell = WDCalendarCell(
      day: day,
      state: state,
      visibleDotCount: WDCalendarMonthGrid.visibleDotCount(for: marks[day]),
      visibleAccentCount: WDCalendarMonthGrid.visibleAccentCount(for: marks[day]),
      ringDiameter: ringDiameter,
      maxSpanLanes: maxSpanLanes,
      label: dayAccessibilityLabel(day, state),
      onTap: { tap(day) }
    )
    .wdAccessibilityFocused($focusedDay, equals: day)
    // 选中脉冲：**只在脉冲期间**挂 scaleEffect —— 静止时不能挂 scaleEffect(1)（会改抗锯齿、漂基线）。
    return Group {
      if enteringDay == day {
        cell
          .scaleEffect(entryScale)
      } else {
        cell
      }
    }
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
