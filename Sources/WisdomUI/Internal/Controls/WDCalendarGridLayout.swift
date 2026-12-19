import SwiftUI

/// 6 × 7 网格布局：把 42 个子视图按「单元宽 = min(容器宽/7, maxCellSize)、单元高 = max(宽, 行盒 + space.1 + 标记行)」摆放。
///
/// 为什么不用 `LazyVGrid` + 固定尺寸：高度要由**行盒**驱动（AX2 起长高），而且 `maxCellSize` 是页面给的硬上限。
/// 为什么不用 `GeometryReader`：M7 §6 限定 1 禁止组件内测量；这里读的是 `Layout` 协议给的
/// **proposal**（布局系统的建议尺寸），不是 GeometryReader 的实测值，也不读屏幕尺寸/安全区。
struct WDCalendarGridLayout: Layout {
  /// 单元宽上限（页面给，必填）。
  let maxCellSize: CGFloat
  /// 当前动态字体档下的数字行盒（由 `WDFontMetrics` 给）。
  let lineBox: CGFloat
  /// 跨日模式固定泳道容量（0 = 现行版；1...3 = 顶锚 + 固定泳道高度）。
  let maxSpanLanes: Int

  /// 子视图数必须等于 42（6 × 7）；不足时按 0 处理，多余的不摆放（组件侧已保证 42）。
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
    let metrics = metrics(for: proposal)
    return CGSize(width: metrics.gridWidth, height: metrics.gridHeight)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void
  ) {
    let metrics = metrics(for: ProposedViewSize(width: bounds.width, height: bounds.height))
    let cellSize = ProposedViewSize(width: metrics.width, height: metrics.height)
    for (index, subview) in subviews.enumerated() {
      guard index < WDCalendarCellMetrics.columns * WDCalendarCellMetrics.rows else { break }
      let row = index / WDCalendarCellMetrics.columns
      let column = index % WDCalendarCellMetrics.columns
      let origin = CGPoint(
        x: bounds.minX + CGFloat(column) * metrics.width,
        y: bounds.minY + CGFloat(row) * metrics.height
      )
      subview.place(at: origin, anchor: .topLeading, proposal: cellSize)
    }
  }

  /// proposal → 几何（宽度缺失时退回「7 × 上限」，让网格至少能被量出来一次）。
  private func metrics(for proposal: ProposedViewSize) -> WDCalendarCellMetrics {
    let width = proposal.width ?? (maxCellSize * CGFloat(WDCalendarCellMetrics.columns))
    return WDCalendarCellMetrics.resolve(
      containerWidth: width,
      maxCellSize: maxCellSize,
      lineBox: lineBox,
      maxSpanLanes: maxSpanLanes
    )
  }
}
