import Foundation
import Testing

@testable import WisdomUI

/// 跨日条水平几何（纯算术）：连续路径的列范围、真实端点圆头 / 内缩、逾期方头、裁剪 / 跨周平切与 RTL 镜像。
struct WDCalendarSpanLayerTests {
  private let month = WDMonth(year: 2024, month: 9)
  private let epsilon: CGFloat = 0.0001

  private func slots(weekStart: WDWeekday = .sunday) -> [WDCalendarDay] {
    WDCalendarMonthGrid.slots(month: month, weekStart: weekStart)
  }

  private func metrics(lanes: Int = 2, lineBox: CGFloat = 20) -> WDCalendarCellMetrics {
    WDCalendarCellMetrics.resolve(
      containerWidth: 375, maxCellSize: 96, lineBox: lineBox, maxSpanLanes: lanes)
  }

  private func bars(
    _ spans: [WDCalendarSpan],
    capacity: Int = 2,
    lineBox: CGFloat = 20,
    isRTL: Bool = false,
    weekStart: WDWeekday = .sunday
  ) -> [WDCalendarSpanBar] {
    let cell = metrics(lanes: capacity, lineBox: lineBox)
    let assignments = WDCalendarMonthGrid.assignLanes(
      spans: WDCalendarSpans(spans), capacity: capacity)
    return WDCalendarSpanBar.bars(
      slots: slots(weekStart: weekStart), assignments: assignments, metrics: cell,
      maxSpanLanes: capacity, isRTL: isRTL)
  }

  @Test("2024-09 的槽 0 = 9/1（周日），每周 7 槽按日期递增")
  func fixtureSlotsAreChronological() {
    let dates = slots()
    #expect(dates.count == 42)
    #expect(dates[0] == WDCalendarDay(year: 2024, month: 9, day: 1))
    #expect(dates[6] == WDCalendarDay(year: 2024, month: 9, day: 7))
    #expect(dates[7] == WDCalendarDay(year: 2024, month: 9, day: 8))
  }

  @Test("LTR 单行内事件：一条连续条，真实首尾各内缩 space.2、两端全圆头（r = min(barH/2, 宽/2)）")
  func ltrSingleRowRealEndpoints() {
    let dates = slots()
    let m = metrics()
    let span = WDCalendarSpan(id: "event", start: dates[2], end: dates[4], tone: .tone3)
    let result = bars([span])
    #expect(result.count == 1)
    let bar = result[0]
    #expect(bar.id == "event")
    #expect(bar.row == 0)
    #expect(bar.lane == 0)
    #expect(bar.tone == .tone3)
    #expect(!bar.isOverdue)
    let cw = m.width
    #expect(abs(bar.rect.minX - (2 * cw + WDSpacing.s2)) < epsilon)
    #expect(abs(bar.rect.maxX - (5 * cw - WDSpacing.s2)) < epsilon)
    #expect(abs(bar.rect.width - (3 * cw - 2 * WDSpacing.s2)) < epsilon)
    #expect(abs(bar.rect.minY - m.laneTopY) < epsilon)
    #expect(bar.rect.height == m.barHeight)
    #expect(bar.rect.height == 7)
    #expect(abs(bar.leadingRadius - m.barHeight / 2) < epsilon)
    #expect(abs(bar.trailingRadius - m.barHeight / 2) < epsilon)
    #expect(!bar.path.isEmpty)
  }

  @Test("LTR 跨周：同一事件同行两段、同泳道；真实起点圆头→周尾贴边平切→下周一从网格左缘平切→真实终点圆头")
  func ltrCrossWeekCapsAndFlushContinuation() {
    let dates = slots()
    let m = metrics()
    // 9/4（周三，槽 3）→ 9/10（周二，槽 9）：第 0 行周三..周六，第 1 行周日..周二。
    let span = WDCalendarSpan(id: "trip", start: dates[3], end: dates[9])
    let result = bars([span])
    #expect(result.count == 2)
    let first = result[0]
    #expect(first.row == 0)
    #expect(first.lane == 0)
    #expect(abs(first.rect.minX - (3 * m.width + WDSpacing.s2)) < epsilon)
    #expect(abs(first.rect.maxX - m.gridWidth) < epsilon)
    #expect(abs(first.rect.minY - m.laneTopY) < epsilon)
    #expect(abs(first.leadingRadius - m.barHeight / 2) < epsilon)  // 真实起点：圆头
    #expect(first.trailingRadius == 0)  // 跨周继续：贴右缘平切
    #expect(first.path.isEmpty == false)

    let second = result[1]
    #expect(second.row == 1)
    #expect(second.lane == 0)  // 同一事件跨行不换道
    #expect(second.rect.minX == 0)  // 下一行从网格左缘起，不内缩
    #expect(abs(second.rect.maxX - (3 * m.width - WDSpacing.s2)) < epsilon)
    #expect(abs(second.rect.minY - (m.height + m.laneTopY)) < epsilon)
    #expect(second.leadingRadius == 0)  // 承接上一行：平切
    #expect(abs(second.trailingRadius - m.barHeight / 2) < epsilon)  // 真实终点：圆头
  }

  @Test("RTL：Canvas 不自镜像 ⇒ 逻辑列翻到物理 x' = gridWidth − x；起始圆头在右、结束圆头在左、左侧平切、右缘续接")
  func rtlMirrorsChronologicalDirection() {
    let dates = slots()
    let m = metrics()
    let span = WDCalendarSpan(id: "trip", start: dates[3], end: dates[9])
    let ltr = bars([span], isRTL: false)
    let rtl = bars([span], isRTL: true)
    #expect(ltr.count == 2)
    #expect(rtl.count == 2)
    for index in 0..<2 {
      #expect(rtl[index].id == "trip")
      #expect(rtl[index].row == ltr[index].row)
      #expect(rtl[index].lane == ltr[index].lane)
      #expect(rtl[index].rect.height == ltr[index].rect.height)
      #expect(abs(rtl[index].rect.minY - ltr[index].rect.minY) < epsilon)
      // 物理矩形 = 逻辑矩形沿网格宽镜像。
      #expect(abs(rtl[index].rect.minX - (m.gridWidth - ltr[index].rect.maxX)) < epsilon)
      #expect(abs(rtl[index].rect.maxX - (m.gridWidth - ltr[index].rect.minX)) < epsilon)
      #expect(abs(rtl[index].rect.width - ltr[index].rect.width) < epsilon)
      // 物理左端承载逻辑终点，物理右端承载逻辑起点（圆头 / 平切对调）。
      #expect(rtl[index].leadingRadius == ltr[index].trailingRadius)
      #expect(rtl[index].trailingRadius == ltr[index].leadingRadius)
    }

    // 第 0 行：真实起点（9/4）在物理右端圆头；周尾继续端贴物理左缘（x = 0）平切。
    let first = rtl[0]
    #expect(first.rect.minX == 0)
    #expect(abs(first.rect.maxX - (m.gridWidth - 3 * m.width - WDSpacing.s2)) < epsilon)
    #expect(first.leadingRadius == 0)
    #expect(first.trailingRadius == m.barHeight / 2)

    // 第 1 行：从物理右缘（gridWidth）续接平切；真实终点（9/10）在物理左端圆头。
    let second = rtl[1]
    #expect(abs(second.rect.maxX - m.gridWidth) < epsilon)
    #expect(abs(second.rect.minX - (m.gridWidth - 3 * m.width + WDSpacing.s2)) < epsilon)
    #expect(second.trailingRadius == 0)
    #expect(second.leadingRadius == m.barHeight / 2)

    // 列位置也验证：9/4 属于逻辑第 3 列，RTL 下该列占物理 [3·cw, 4·cw]。
    #expect(first.rect.maxX < 4 * m.width)
    #expect(first.rect.maxX > 3 * m.width)
  }

  @Test("逾期跨日：整条方角（半径 0）覆盖真实端点圆头；真实首尾仍内缩 space.2、tone 数据不改")
  func overdueUsesSquareCapsButKeepsInsets() {
    let dates = slots()
    let m = metrics()
    let normal = WDCalendarSpan(id: "normal", start: dates[2], end: dates[4], tone: .tone5)
    let overdue = WDCalendarSpan(
      id: "overdue", start: dates[2], end: dates[4], isOverdue: true, tone: .tone5)
    let normalBar = bars([normal])[0]
    let overdueBar = bars([overdue])[0]
    #expect(overdueBar.isOverdue)
    #expect(overdueBar.tone == .tone5)
    #expect(overdueBar.leadingRadius == 0)
    #expect(overdueBar.trailingRadius == 0)
    #expect(normalBar.leadingRadius > 0)
    #expect(normalBar.trailingRadius > 0)
    // 形状只从圆角变方角：位置 / 内缩 / 高度不变。
    #expect(abs(overdueBar.rect.minX - normalBar.rect.minX) < epsilon)
    #expect(abs(overdueBar.rect.maxX - normalBar.rect.maxX) < epsilon)
    #expect(abs(overdueBar.rect.minY - normalBar.rect.minY) < epsilon)
    #expect(overdueBar.rect.height == m.barHeight)

    // RTL 逾期同样全方角且真实端点内缩不变（物理矩形 = 正常态的镜像）。
    let rtlNormal = bars([normal], isRTL: true)[0]
    let rtlOverdue = bars([overdue], isRTL: true)[0]
    #expect(rtlOverdue.leadingRadius == 0)
    #expect(rtlOverdue.trailingRadius == 0)
    #expect(abs(rtlOverdue.rect.minX - rtlNormal.rect.minX) < epsilon)
    #expect(abs(rtlOverdue.rect.maxX - rtlNormal.rect.maxX) < epsilon)

    // 跨周逾期：继续 / 承接端本来即平切，仍全方角。
    let crossOverdue = bars([
      WDCalendarSpan(id: "cross", start: dates[3], end: dates[9], isOverdue: true)
    ])
    #expect(crossOverdue.count == 2)
    #expect(crossOverdue.map(\.leadingRadius) == [0, 0])
    #expect(crossOverdue.map(\.trailingRadius) == [0, 0])
  }

  @Test("可见窗口裁剪：事件早于槽 0 / 晚于槽 41 ⇒ 六行全宽只画泳道区、两端平切无假圆头；真实边界恰在窗口首尾仍按真实端点处理")
  func windowCroppingAndRealBoundaryAtWindowEdges() {
    let dates = slots()
    let m = metrics()
    let before = WDCalendarMonthGrid.previousDay(dates[0])
    let after = WDCalendarMonthGrid.nextDay(dates[41])
    let spanningWholeWindow = WDCalendarSpan(id: "long", start: before, end: after)
    let cropped = bars([spanningWholeWindow])
    #expect(cropped.count == 6)
    for (row, bar) in cropped.enumerated() {
      #expect(bar.row == row)
      #expect(bar.rect.minX == 0)
      #expect(abs(bar.rect.maxX - m.gridWidth) < epsilon)
      #expect(bar.leadingRadius == 0)
      #expect(bar.trailingRadius == 0)
      #expect(abs(bar.rect.minY - (CGFloat(row) * m.height + m.laneTopY)) < epsilon)
    }

    // 真实首日恰是可见窗口首格、真实末日恰是最后一格 ⇒ 仍是真实边界（内缩 + 正常态圆头）。
    let exactWindow = WDCalendarSpan(id: "exact", start: dates[0], end: dates[41])
    let exact = bars([exactWindow])
    #expect(exact.count == 6)
    #expect(abs(exact[0].rect.minX - WDSpacing.s2) < epsilon)
    #expect(abs(exact[0].leadingRadius - m.barHeight / 2) < epsilon)
    for row in 1..<5 {
      #expect(exact[row].rect.minX == 0)
      #expect(exact[row].leadingRadius == 0)
      #expect(abs(exact[row].rect.maxX - m.gridWidth) < epsilon)
      #expect(exact[row].trailingRadius == 0)
    }
    #expect(abs(exact[5].rect.maxX - (m.gridWidth - WDSpacing.s2)) < epsilon)
    #expect(abs(exact[5].trailingRadius - m.barHeight / 2) < epsilon)
    #expect(exact[5].leadingRadius == 0)
  }

  @Test("多泳道与隐藏溢出：visible 仅画 lane < capacity；第 k 道 y = laneTop + k·(barH + space.1)；同色不影响")
  func laneVerticalPlacementAndHiddenOverflow() {
    let dates = slots()
    let m = metrics(lanes: 2)
    let first = WDCalendarSpan(id: "first", start: dates[1], end: dates[5], tone: .tone1)
    let second = WDCalendarSpan(
      id: "second", start: dates[2], end: dates[4], isOverdue: true, tone: .tone1)
    let third = WDCalendarSpan(id: "third", start: dates[3], end: dates[8], tone: .tone6)
    let result = bars([first, second, third], capacity: 2)
    // third 分到 lane2 ≥ capacity2 ⇒ 不画任何段（即使跨两行也全部不可见）。
    #expect(result.map(\.id) == ["first", "second"])
    #expect(result.map(\.lane) == [0, 1])
    let lane0 = result[0]
    let lane1 = result[1]
    #expect(abs(lane1.rect.minY - (lane0.rect.minY + m.barHeight + WDSpacing.s1)) < epsilon)
    #expect(abs((lane1.rect.minY - lane0.rect.minY) - 9) < epsilon)
    #expect(abs(lane0.rect.minY - m.laneTopY) < epsilon)
    #expect(lane1.isOverdue)
    #expect(lane1.tone == .tone1)

    // 容量 1：只剩第一条可见；容量 0：空。
    #expect(bars([first, second, third], capacity: 1).map(\.id) == ["first"])
    #expect(bars([first, second, third], capacity: 0).isEmpty)
  }

  @Test("单日槽内起止的跨周边界：事件仅覆盖一行的一天也保持真实起点圆头 / 继续端平切；AX3 几何同用重算后的 metrics")
  func singleColumnCrossWeekAndAX3Geometry() {
    let dates = slots()
    let m = metrics(lanes: 2, lineBox: 48)
    // 9/7（周六，槽 6，第 0 行末列）→ 9/8（周日，槽 7，第 1 行首列）。
    let span = WDCalendarSpan(id: "overnight", start: dates[6], end: dates[7])
    let result = bars([span], lineBox: 48)
    #expect(result.count == 2)
    #expect(m.ringSlotCenterY == 28)
    #expect(m.laneTopY == 65)
    #expect(m.height == 83)
    let first = result[0]
    #expect(abs(first.rect.minX - (6 * m.width + WDSpacing.s2)) < epsilon)
    #expect(abs(first.rect.maxX - m.gridWidth) < epsilon)
    #expect(abs(first.rect.width - (m.width - WDSpacing.s2)) < epsilon)
    #expect(first.leadingRadius == m.barHeight / 2)
    #expect(first.trailingRadius == 0)
    #expect(abs(first.rect.minY - m.laneTopY) < epsilon)
    let second = result[1]
    #expect(second.rect.minX == 0)
    #expect(abs(second.rect.maxX - (m.width - WDSpacing.s2)) < epsilon)
    #expect(second.leadingRadius == 0)
    #expect(second.trailingRadius == m.barHeight / 2)
    #expect(abs(second.rect.minY - (m.height + m.laneTopY)) < epsilon)
  }
}
