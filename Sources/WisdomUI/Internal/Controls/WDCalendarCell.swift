import SwiftUI

/// 月历单元（一格）：选中底 / 今天环 / 日期数字 / 标记行。
///
/// 视觉口径（设计 39 §5）：
/// - 选中：实心圆（`min(宽, 高) − 2 × space.1`）+ 配对前景；**不画标记点**；
/// - 今天：描边环（环宽 `size.avatar.ring`、环径 `≥ size.icon.lg`，随行盒长）；**选中态不绘制环**（O-1，49 号裁定）；
/// - 日期数字：`typography.subheadline` + 等宽数字；本月外 `text.tertiary`；
/// - 标记行：贴底（底距 `space.1`）1–3 个点（`text.tertiary`）；逾期整行改方块（`status.danger`）。
///
/// 按下：缩放 0.97 / instant（`WDCalendarCellPressStyle`，与 WDButton 同口径）；Reduce Motion 取消缩放。
/// 无障碍：整格是**一个**可聚焦元素（`Button` + 调用方给的 label + `selected` trait）；
/// 装饰层（圆/环/点/方块）全部 `.accessibilityHidden(true)`，数量与逾期只进 label（设计 39 §10）。
struct WDCalendarCell: View {
  /// 该格的日期（决定数字）。
  let day: WDCalendarDay
  /// 该格这次渲染的状态（含 count / isOverdue / isToday / isSelected / isOutsideMonth）。
  let state: WDCalendarDayState
  /// 标记点个数（0…3；已按上限裁剪）。
  let visibleDotCount: Int
  /// 今天环直径（由单元几何给）。
  let ringDiameter: CGFloat
  /// 调用方给的整格朗读标签。
  let label: Text
  /// 点按。
  let onTap: () -> Void

  @Environment(\.wdColors) private var colors

  /// 选中态前景（唯一 helper：按对比度择优，不做 colorScheme 分支）。
  private var selectedInk: Color {
    WDCalendarSelectionInk.color(colors: colors)
  }

  /// 今天环颜色：固定品牌环 —— 选中态已经不画环（O-1），这里不再需要按选中态换色。
  private var ringColor: Color {
    colors.textBrand
  }

  /// 数字颜色：未选中的本月外格弱化；选中格用配对前景。
  private var numberColor: Color {
    if state.isSelected { return selectedInk }
    if state.isOutsideMonth { return colors.textTertiary }
    return colors.textPrimary
  }

  var body: some View {
    Button(action: onTap) {
      ZStack {
        if state.isSelected {
          // 选中底与日期数字共用环槽中心：圆径 = min(单元宽, 单元高) − 2 × space.1。
          // 不能按整格居中 —— 宽度主导时环槽由上内距下压，高度主导时环槽又贴近顶部，
          // 整格中心只在 cellH == ring + 4 × space.1 + 2 × markRowHeight 时才与环槽中心重合。
          WDCalendarSelectionDisc(ringDiameter: ringDiameter)
            .fill(colors.textBrand)
            .accessibilityHidden(true)
        }
        // R-1 B-refined 的竖直栈：上内距（宽度主导时吸收余量）· 环槽 · 间隙 space.1 · 标记行 · 下内距 space.1。
        // 环槽与标记行**恒预留**（无今天/无日程时也占位）⇒ 同一行所有格子的数字与点行对齐。
        VStack(spacing: 0) {
          Spacer(minLength: WDSpacing.s1)
          numberSlot
            .frame(width: ringDiameter, height: ringDiameter)
          Color.clear
            .frame(height: WDSpacing.s1)
          markSlot
            .frame(height: WDCalendarCellMetrics.markRowHeight)
          Color.clear
            .frame(height: WDSpacing.s1)
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .contentShape(Rectangle())
    }
    .buttonStyle(WDCalendarCellPressStyle())
    .accessibilityLabel(label)
    .accessibilityAddTraits(state.isSelected ? .isSelected : [])
  }

  /// 是否绘制今天环（O-1 裁定 a）：**选中态不绘制** —— 选中圆与今天环同为大圆，
  /// 装不下（iOS AX3 环内径 41.57 < 数字对宽 43.88）；今天身份改由选中态 + 读屏 label「今天」承担。
  nonisolated static func drawsTodayRing(for state: WDCalendarDayState) -> Bool {
    state.isToday && !state.isSelected
  }

  /// 环槽 = 今天环（可选）+ 数字；数字始终居中于环槽，保证「环在数字外」且跨格子对齐。
  private var numberSlot: some View {
    ZStack {
      if Self.drawsTodayRing(for: state) {
        Circle()
          .strokeBorder(ringColor, lineWidth: WDSize.avatarRing)
          .accessibilityHidden(true)
      }
      number
    }
  }

  /// 标记行：恒占一个点径高；选中格不画点，但行位保留（对齐用）。
  private var markSlot: some View {
    ZStack {
      if !state.isSelected, visibleDotCount > 0 {
        marks
          .accessibilityHidden(true)
      }
    }
  }

  /// 日期数字（等宽数字；库内零文案 —— 只有数字，没有本地化单位）。
  private var number: some View {
    Text(verbatim: "\(day.day)")
      .monospacedDigit()
      .wdFont(WDType.subheadline)
      .wdLineBox(WDType.subheadline)
      .foregroundStyle(numberColor)
  }

  /// 标记行：逾期整行改方块；点/方块都是 7pt，点距与底距 space.1。
  private var marks: some View {
    HStack(spacing: WDSpacing.s1) {
      ForEach(0..<visibleDotCount, id: \.self) { _ in
        if state.isOverdue {
          Rectangle()
            .fill(colors.statusDanger)
            .frame(width: WDCalendarCellMetrics.dotSize, height: WDCalendarCellMetrics.dotSize)
        } else {
          Circle()
            .fill(colors.textTertiary)
            .frame(width: WDCalendarCellMetrics.dotSize, height: WDCalendarCellMetrics.dotSize)
        }
      }
    }
  }
}

/// 选中底：在整格坐标里按环槽中心画实心圆（直径 `min(宽, 高) − 2 × space.1`）。
///
/// 用 Shape 直接依据单元 proposal 的 rect 求几何，不让 ZStack 把圆按整格居中；
/// 也不引入 GeometryReader / onGeometryChange。圆径保持视觉口径不变、不做裁剪：
/// 宽度主导的默认字号下圆心在格心之下，圆底可略越出单元底，落在下一行顶部的留白区。
private struct WDCalendarSelectionDisc: Shape {
  /// 今天环直径（与数字环槽共用）。
  let ringDiameter: CGFloat

  func path(in rect: CGRect) -> Path {
    let metrics = WDCalendarCellMetrics(
      width: rect.width, height: rect.height, ringDiameter: ringDiameter)
    let diameter = metrics.selectedCircleDiameter
    return Path(
      ellipseIn: CGRect(
        x: rect.midX - diameter / 2,
        y: rect.minY + metrics.ringSlotCenterY - diameter / 2,
        width: diameter,
        height: diameter
      ))
  }
}
