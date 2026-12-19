import SwiftUI

/// 跨日条绘制层（v0.4 跨日条；仅 `maxSpanLanes > 0` 时由 `WDCalendarMonth` 以 overlay 挂载）。
///
/// - 画在 42 格之上：几何上首条泳道顶 ≥ max(圆点行底, 选中圆底) + space.1，覆盖层不会压到
///   日期 / 今天环 / 选中圆 / 圆点；
/// - 同一行、同一可见泳道每条事件只画**一条连续路径**（横跨覆盖列的一个胶囊 / 方头矩形），
///   真正首尾才内缩 `space.2` 并按正常 / 逾期取圆头或方头，换行 / 裁剪 / 接续端贴列边界平切；
/// - `allowsHitTesting(false)` + `accessibilityHidden(true)`：条是装饰，点击穿透给下面的日期按钮，
///   信息通过 `WDCalendarDayState.spans` 进读屏；不新增动画；
/// - RTL：Canvas 的 Path 坐标**不会**被系统按 `layoutDirection` 自动镜像（而 `WDCalendarGridLayout`
///   的列摆放会被镜像）⇒ 这里按 `layoutDirection == .rightToLeft` 把逻辑列坐标翻到物理坐标
///   `x' = gridWidth − x`，起始圆头换到物理右侧、结束圆头换到左侧，跨周平切落在物理左缘、
///   下一行从物理右缘续接。泳道高度 / 间距 / 颜色不随方向变化。
struct WDCalendarSpanLayer: View {
  /// 42 槽（6 行 × 7 列，按时间顺序：槽 0 = 显示月 1 号所在周的 `weekStart`）。
  let slots: [WDCalendarDay]
  /// 调用方跨日事件（顺序 = 优先级）。
  let spans: WDCalendarSpans
  /// 单元宽上限（与网格同一入参，Canvas 内按实际 size 重算几何）。
  let maxCellSize: CGFloat
  /// 当前动态字体档的数字行盒（与网格同一入参）。
  let lineBox: CGFloat
  /// 跨日模式固定泳道容量（0...3；调用方已夹取）。
  let maxSpanLanes: Int

  @Environment(\.wdColors) private var colors
  @Environment(\.layoutDirection) private var layoutDirection

  var body: some View {
    let lanes = WDCalendarCellMetrics.clampedSpanLanes(maxSpanLanes)
    let assignments = WDCalendarMonthGrid.assignLanes(spans: spans, capacity: lanes)
    let dangerColor = colors.statusDanger
    let isRTL = layoutDirection == .rightToLeft
    Canvas { context, size in
      guard lanes > 0, !assignments.isEmpty else { return }
      let metrics = WDCalendarCellMetrics.resolve(
        containerWidth: size.width,
        maxCellSize: maxCellSize,
        lineBox: lineBox,
        maxSpanLanes: lanes
      )
      let bars = WDCalendarSpanBar.bars(
        slots: slots,
        assignments: assignments,
        metrics: metrics,
        maxSpanLanes: lanes,
        isRTL: isRTL
      )
      for bar in bars {
        let fill = bar.isOverdue ? dangerColor : bar.tone.fill
        context.fill(bar.path, with: .color(fill))
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}
