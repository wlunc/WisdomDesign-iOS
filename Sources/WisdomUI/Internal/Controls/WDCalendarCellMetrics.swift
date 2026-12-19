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
///
/// v0.4 跨日模式（`maxSpanLanes = n > 0`）按 `redesign/wdcalendar-multiday/README.md` §3.6
/// 改为「选中圆安全顶锚」：既有 `baseWidth / baseH / discD` 公式不变，行高在下方追加固定泳道区。
/// `maxSpanLanes <= 0`（默认 0）保持旧公式一字不改。
struct WDCalendarCellMetrics: Equatable, Sendable {
  /// 列数（7）。
  static let columns = 7
  /// 行数（固定 6；切月不改变行数）。
  static let rows = 6
  /// 标记点直径（与 `WDBadge` 圆点几何同值；令牌化债务，见设计 39 §12）。
  static let dotSize: CGFloat = 7
  /// 标记行高（= 一个点的直径）。
  static var markRowHeight: CGFloat { dotSize }
  /// 跨日模式固定泳道容量上限（v0.4 设计 §6.2：`maxSpanLanes` 夹到 `0...3`）。
  static let maxSpanLanesLimit = 3  // wd-structure-check:disable R7 — v0.4 跨日泳道容量上限 3

  /// 单元宽（pt）。
  let width: CGFloat
  /// 单元高（pt）= max(单元宽, 环径 + 3 × space.1 + 标记行高)（R-1 B-refined）。
  /// 跨日模式 `maxSpanLanes = n > 0` 时为顶锚公式 `laneTop + n × barH + (n − 1) × space.1 + space.1`。
  let height: CGFloat
  /// 今天环直径（pt）= max(size.icon.lg, 数字行盒 + 2 × space.1)。
  let ringDiameter: CGFloat
  /// 跨日模式固定泳道数（已夹到 `0...3`；0 = 现行默认布局，行高只由宽度 / 行盒决定）。
  let maxSpanLanes: Int

  /// 直接构造（旧调用 `(width:height:ringDiameter:)` 仍编译；`maxSpanLanes` 默认 0）。
  init(width: CGFloat, height: CGFloat, ringDiameter: CGFloat, maxSpanLanes: Int = 0) {
    self.width = width
    self.height = height
    self.ringDiameter = ringDiameter
    self.maxSpanLanes = Self.clampedSpanLanes(maxSpanLanes)
  }

  /// 夹取跨日泳道容量到 `0...3`（负数 / 0 → 0；>3 → 3）。
  static func clampedSpanLanes(_ value: Int) -> Int {
    min(max(value, 0), maxSpanLanesLimit)
  }

  /// 网格总宽 = 7 × 单元宽。
  var gridWidth: CGFloat { width * CGFloat(Self.columns) }
  /// 网格总高 = 6 × 单元高。
  var gridHeight: CGFloat { height * CGFloat(Self.rows) }

  /// 数字环槽（今天环 / 日期数字共用的槽）中心距单元顶部的距离。
  ///
  /// 竖直栈：上内距（吸收余量）· 环槽 · 间隙 space.1 · 标记行 · 下内距 space.1。
  /// 环槽下沿到单元底恒为 `2 × space.1 + 标记行高`，因此环槽中心从底部反推，
  /// 不随宽度主导 / 高度主导切换而漂移；选中圆也必须跟随这个中心，不能按整格居中。
  ///
  /// 跨日模式（`maxSpanLanes > 0`）改用顶锚显式中心 `space.1 + max(R / 2, D / 2)`：
  /// 行高增加泳道后若仍从底部反推，数字与圆点会随泳道数向下漂移。
  var ringSlotCenterY: CGFloat {
    if maxSpanLanes > 0 {
      return WDSpacing.s1 + max(ringDiameter / 2, selectedCircleDiameter / 2)
    }
    return height - ringDiameter / 2 - WDSpacing.s1 - WDSpacing.s1 - Self.markRowHeight
  }

  /// 选中实心圆直径 = `min(单元宽, 单元高) − 2 × space.1`（视觉口径，不随状态改变）。
  /// 退化输入（宽 / 高小于 2 × space.1）夹到 0，不产生负直径。
  var selectedCircleDiameter: CGFloat {
    max(0, min(width, height) - WDSpacing.s1 - WDSpacing.s1)
  }

  /// 单条跨日泳道高度（pt）= 既有圆点直径 `7`（设计 v0.4 §3.1 / §3.6.2：`barH = dot`）。
  var barHeight: CGFloat {
    Self.markRowHeight
  }

  /// 跨日模式日期数字的水平光学微调（pt，向左为负）：tabular 数字按 advance box 居中后，
  /// 3x 光栅实测墨迹中心偏右约 1px（默认行盒 20 ⇒ 1/3pt）；按行盒比例 1/60 随字号缩放。
  /// 仅跨日模式调用；默认 `maxSpanLanes == 0` 不应用，保持旧版静态基线逐字节不变。
  static func digitOpticalOffsetX(ringDiameter: CGFloat) -> CGFloat {
    let lineBox = max(0, ringDiameter - WDSpacing.s1 - WDSpacing.s1)
    return -lineBox / 60  // wd-structure-check:disable R7 — 3x 光栅实测的光学比例（非视觉尺寸令牌）
  }

  /// 圆点行顶距单元顶部的距离：环槽中心 + R / 2 + space.1（紧贴环底之下，间隙恒 space.1）。
  var dotsTopY: CGFloat {
    ringSlotCenterY + ringDiameter / 2 + WDSpacing.s1
  }

  /// 圆点行底 = `dotsTopY + markRowHeight`。
  var dotsBottomY: CGFloat {
    dotsTopY + Self.markRowHeight
  }

  /// 首条泳道顶距单元顶部：`max(圆点行底 + space.1, 选中圆底 + space.1)`（设计 v0.4 §3.6.2）。
  ///
  /// 仅跨日模式（`maxSpanLanes > 0`）用于绘制条；默认模式不画泳道。
  var laneTopY: CGFloat {
    max(
      dotsBottomY + WDSpacing.s1,
      ringSlotCenterY + selectedCircleDiameter / 2 + WDSpacing.s1
    )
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
  ///   - maxSpanLanes: 跨日模式固定泳道容量；默认 0 = 现行版完全不变；夹到 `0...3`。
  static func resolve(
    containerWidth: CGFloat,
    maxCellSize: CGFloat,
    lineBox: CGFloat,
    maxSpanLanes: Int = 0
  ) -> WDCalendarCellMetrics {
    let cap = max(0, maxCellSize)
    let usableWidth =
      (containerWidth.isFinite && containerWidth > 0)
      ? containerWidth
      : cap * CGFloat(columns)
    let width = min(usableWidth / CGFloat(columns), cap)
    let ring = ringDiameter(lineBox: lineBox)
    let lanes = clampedSpanLanes(maxSpanLanes)
    if lanes > 0 {
      return spanMetrics(width: width, ringDiameter: ring, clampedLanes: lanes)
    }
    // 竖直栈：上内距 space.1 · 环 · 间隙 space.1 · 标记行 · 下内距 space.1（宽度主导时上内距吸收余量）。
    let stackHeight = ring + WDSpacing.s1 + WDSpacing.s1 + WDSpacing.s1 + markRowHeight
    let height = max(width, stackHeight)
    return WDCalendarCellMetrics(width: width, height: height, ringDiameter: ring)
  }

  /// 由**已解析的单元宽 + 环径 + 泳道数**求跨日模式几何（供单元内顶锚布局使用；不重复读行盒）。
  static func spanMetrics(
    width: CGFloat, ringDiameter: CGFloat, maxSpanLanes: Int
  ) -> WDCalendarCellMetrics {
    let lanes = clampedSpanLanes(maxSpanLanes)
    guard lanes > 0 else {
      let legacyHeight = max(
        width, ringDiameter + WDSpacing.s1 + WDSpacing.s1 + WDSpacing.s1 + markRowHeight)
      return WDCalendarCellMetrics(
        width: width, height: legacyHeight, ringDiameter: ringDiameter)
    }
    return spanMetrics(width: width, ringDiameter: ringDiameter, clampedLanes: lanes)
  }

  /// 跨日模式实算（设计 v0.4 §3.6.2；`lanes` 已夹到 `1...3`）：
  /// `baseWidth = w`；`baseH = max(w, R + 3·s1 + mark)`；`D = max(0, min(w, baseH) − 2·s1)`；
  /// `C = s1 + max(R/2, D/2)`；`laneTop = max(dotsBottom + s1, discBottom + s1)`；
  /// `H(n) = laneTop + n·barH + (n − 1)·s1 + s1`。
  private static func spanMetrics(
    width: CGFloat, ringDiameter: CGFloat, clampedLanes lanes: Int
  ) -> WDCalendarCellMetrics {
    let baseHeight = max(
      width, ringDiameter + WDSpacing.s1 + WDSpacing.s1 + WDSpacing.s1 + markRowHeight)
    let diameter = max(0, min(width, baseHeight) - WDSpacing.s1 - WDSpacing.s1)
    let radius = diameter / 2
    let center = WDSpacing.s1 + max(ringDiameter / 2, radius)
    let dotsTop = center + ringDiameter / 2 + WDSpacing.s1
    let dotsBottom = dotsTop + markRowHeight
    let discBottom = center + radius
    let laneTop = max(dotsBottom + WDSpacing.s1, discBottom + WDSpacing.s1)
    let height =
      laneTop + CGFloat(lanes) * markRowHeight + CGFloat(lanes - 1) * WDSpacing.s1 + WDSpacing.s1
    return WDCalendarCellMetrics(
      width: width, height: height, ringDiameter: ringDiameter, maxSpanLanes: lanes)
  }
}
