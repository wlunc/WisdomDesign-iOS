import SwiftUI
/// 一段可绘制的跨日条（某条可见事件在某一周行内的物理几何；纯算术，Canvas 与单测共用）。
struct WDCalendarSpanBar: Equatable, Sendable {
  /// 事件稳定身份（`WDCalendarSpan.id`）。
  let id: String
  /// 周行（0...5）。
  let row: Int
  /// 0-based 泳道号（同事件跨周不变）。
  let lane: Int
  /// 物理矩形（网格坐标；已按 RTL 镜像）。高度恒为 `WDCalendarCellMetrics.barHeight`。
  let rect: CGRect
  /// **物理左端**上下角半径（0 = 平切方角）。
  let leadingRadius: CGFloat
  /// **物理右端**上下角半径（0 = 平切方角）。
  let trailingRadius: CGFloat
  /// 事件是否逾期（方头 + `status.danger` 填充，覆盖 tone）。
  let isOverdue: Bool
  /// 事件分类色槽位（仅正常态使用；逾期不改数据、渲染让位）。
  let tone: WDCalendarSpanTone

  /// 单条连续路径：按四角半径构造圆角矩形（圆形帽，非连续曲线；半径 0 的角为方角）。
  var path: Path {
    Path(
      roundedRect: rect,
      cornerRadii: RectangleCornerRadii(
        topLeading: leadingRadius,
        bottomLeading: leadingRadius,
        bottomTrailing: trailingRadius,
        topTrailing: trailingRadius
      ),
      style: .circular
    )
  }
}

extension WDCalendarSpanBar {
  /// 由泳道分配结果 + 网格几何派生所有可见条段（每条可见事件每个相交周行一段）。
  ///
  /// 水平口径（逻辑轴 = 时间推进方向，列 0 在 LTR 为最左、镜像后为 RTL 最右）：
  /// - 列集合 = 本行 7 个槽中日期落在 `span.start...span.end`（含首尾）的连续列 `c0...c1`；
  /// - 真实起点（`span.start == rowSlots[c0]`）：`x0 = c0·cw + space.2`，正常态左圆头；
  ///   否则（上周接续 / 窗口裁剪）：`x0 = c0·cw` 贴列边界平切；
  /// - 真实终点（`span.end == rowSlots[c1]`）：`x1 = (c1+1)·cw − space.2`，正常态右圆头；
  ///   否则（下周继续 / 窗口裁剪）：`x1 = (c1+1)·cw` 贴列边界平切；
  /// - `y = laneTop + lane·(barH + space.1)`（行内坐标 + `row·rowHeight`）；
  /// - 圆角半径 = `min(barH/2, 条宽/2)`，仅 `!isOverdue` 的真实端点使用；逾期全部方角（仍保留真实端点内缩）。
  /// - RTL：`x' = gridWidth − x`，物理右端承载逻辑起点（起始圆头在右），物理左端承载逻辑终点；
  ///   跨周平切出现在物理左缘，下一行从物理右缘续接。
  static func bars(
    slots: [WDCalendarDay],
    assignments: [WDCalendarMonthGrid.WDCalendarSpanAssignment],
    metrics: WDCalendarCellMetrics,
    maxSpanLanes: Int,
    isRTL: Bool
  ) -> [WDCalendarSpanBar] {
    let columns = WDCalendarCellMetrics.columns
    let rows = WDCalendarCellMetrics.rows
    let lanes = WDCalendarCellMetrics.clampedSpanLanes(maxSpanLanes)
    guard lanes > 0, metrics.width > 0, metrics.height > 0, slots.count >= rows * columns else {
      return []
    }
    let cellWidth = metrics.width
    let rowHeight = metrics.height
    let barHeight = metrics.barHeight
    let gridWidth = metrics.gridWidth
    let laneTop = metrics.laneTopY
    let lanePitch = barHeight + WDSpacing.s1
    var bars: [WDCalendarSpanBar] = []
    for assignment in assignments where assignment.visible {
      guard assignment.lane >= 0, assignment.lane < lanes else { continue }
      let span = assignment.span
      guard WDCalendarMonthGrid.isRenderableSpan(span) else { continue }
      for row in 0..<rows {
        let rowStart = row * columns
        var firstColumn: Int?
        var lastColumn: Int?
        for column in 0..<columns {
          let slot = slots[rowStart + column]
          if span.start <= slot && slot <= span.end {
            if firstColumn == nil { firstColumn = column }
            lastColumn = column
          }
        }
        guard let c0 = firstColumn, let c1 = lastColumn else { continue }
        let startsHere = span.start == slots[rowStart + c0]
        let endsHere = span.end == slots[rowStart + c1]
        let logicalX0 = CGFloat(c0) * cellWidth + (startsHere ? WDSpacing.s2 : 0)
        let logicalX1 = CGFloat(c1 + 1) * cellWidth - (endsHere ? WDSpacing.s2 : 0)
        let barWidth = logicalX1 - logicalX0
        guard barWidth > 0 else { continue }
        let y = CGFloat(row) * rowHeight + laneTop + CGFloat(assignment.lane) * lanePitch
        let capRadius = min(barHeight / 2, barWidth / 2)
        let startRadius = (startsHere && !span.isOverdue) ? capRadius : 0
        let endRadius = (endsHere && !span.isOverdue) ? capRadius : 0
        let physicalX0: CGFloat
        let physicalX1: CGFloat
        let leadingRadius: CGFloat
        let trailingRadius: CGFloat
        if isRTL {
          physicalX0 = gridWidth - logicalX1
          physicalX1 = gridWidth - logicalX0
          leadingRadius = endRadius
          trailingRadius = startRadius
        } else {
          physicalX0 = logicalX0
          physicalX1 = logicalX1
          leadingRadius = startRadius
          trailingRadius = endRadius
        }
        bars.append(
          WDCalendarSpanBar(
            id: span.id,
            row: row,
            lane: assignment.lane,
            rect: CGRect(
              x: physicalX0, y: y, width: physicalX1 - physicalX0, height: barHeight),
            leadingRadius: leadingRadius,
            trailingRadius: trailingRadius,
            isOverdue: span.isOverdue,
            tone: span.tone
          ))
      }
    }
    return bars
  }
}
