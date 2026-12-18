import CoreGraphics

/// 月历单元的几何：宽 = min(容器宽 / 7, maxCellSize)，
/// 高 = max(宽, **环径 + 3 × space.1 + 标记行高**)。
///
/// 2026-12-13 按 `redesign/wdcalendar/09-m2-visual-rulings.md` R-1（B-refined）改：
/// 旧式 `数字行盒 + space.1 + 标记行高` 只给「数字 + 1 间隙 + 点行」，而环（行盒 + 2×space.1）比行盒高 4，
/// 正好吃掉点道 ⇒ AX3 环与点重叠 6.5pt。新式按「上内距 · 环 · 间隙 · 标记行 · 下内距」量高，
/// 环与点行间隙恒为 space.1（2pt），全档不重叠。
///
/// **只做算术，不测量**：容器宽由布局系统在 `WDCalendarGridLayout.sizeThatFits` 的 proposal 里给出，
/// 本类型不碰 `GeometryReader` / `onGeometryChange` / 屏幕尺寸 / 安全区（M7 §6 限定 1）。
struct WDCalendarCellMetrics: Equatable, Sendable {
  /// 列数（7）。
  static let columns = 7
  /// 行数（固定 6；切月不改变行数）。
  static let rows = 6
  /// 标记点直径（与 `WDBadge` 圆点几何同值；令牌化债务，见设计 39 §12）。
  static let dotSize: CGFloat = 7
  /// 标记行高（= 一个点的直径）。
  static var markRowHeight: CGFloat { dotSize }

  /// 单元宽（pt）。
  let width: CGFloat
  /// 单元高（pt）= max(单元宽, 环径 + 3 × space.1 + 标记行高)（R-1 B-refined）。
  let height: CGFloat
  /// 今天环直径（pt）= max(size.icon.lg, 数字行盒 + 2 × space.1)。
  let ringDiameter: CGFloat

  /// 网格总宽 = 7 × 单元宽。
  var gridWidth: CGFloat { width * CGFloat(Self.columns) }
  /// 网格总高 = 6 × 单元高。
  var gridHeight: CGFloat { height * CGFloat(Self.rows) }

  /// 数字环槽（今天环 / 日期数字共用的槽）中心距单元顶部的距离。
  ///
  /// 竖直栈：上内距（吸收余量）· 环槽 · 间隙 space.1 · 标记行 · 下内距 space.1。
  /// 环槽下沿到单元底恒为 `2 × space.1 + 标记行高`，因此环槽中心从底部反推，
  /// 不随宽度主导 / 高度主导切换而漂移；选中圆也必须跟随这个中心，不能按整格居中。
  var ringSlotCenterY: CGFloat {
    height - ringDiameter / 2 - WDSpacing.s1 - WDSpacing.s1 - Self.markRowHeight
  }

  /// 选中实心圆直径 = `min(单元宽, 单元高) − 2 × space.1`（视觉口径，不随状态改变）。
  /// 退化输入（宽 / 高小于 2 × space.1）夹到 0，不产生负直径。
  var selectedCircleDiameter: CGFloat {
    max(0, min(width, height) - WDSpacing.s1 - WDSpacing.s1)
  }

  /// 今天环直径 = `max(size.icon.lg, 数字行盒 + 2 × space.1)`（环随行盒长，最小 24）。
  static func ringDiameter(lineBox: CGFloat) -> CGFloat {
    max(WDSize.iconLg, lineBox + WDSpacing.s1 + WDSpacing.s1)
  }

  /// 求值：容器宽（布局系统给的 proposal）→ 单元几何。
  ///
  /// - Parameters:
  ///   - containerWidth: 容器宽；`<= 0` / 非有限值时退回 `7 × maxCellSize`（避免除零）。
  ///   - maxCellSize: 页面给的单元宽上限（组件内不测量、不猜）。
  ///   - lineBox: 当前动态字体档下的数字行盒（由 `WDFontMetrics` 给）。
  static func resolve(
    containerWidth: CGFloat,
    maxCellSize: CGFloat,
    lineBox: CGFloat
  ) -> WDCalendarCellMetrics {
    let cap = max(0, maxCellSize)
    let usableWidth =
      (containerWidth.isFinite && containerWidth > 0)
      ? containerWidth
      : cap * CGFloat(columns)
    let width = min(usableWidth / CGFloat(columns), cap)
    let ring = ringDiameter(lineBox: lineBox)
    // 竖直栈：上内距 space.1 · 环 · 间隙 space.1 · 标记行 · 下内距 space.1（宽度主导时上内距吸收余量）。
    let stackHeight = ring + WDSpacing.s1 + WDSpacing.s1 + WDSpacing.s1 + markRowHeight
    let height = max(width, stackHeight)
    return WDCalendarCellMetrics(width: width, height: height, ringDiameter: ring)
  }
}
