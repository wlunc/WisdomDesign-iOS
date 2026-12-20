import Foundation
import Testing

@testable import WisdomUI

/// 单元几何：宽 = min(容器宽 / 7, maxCellSize)、
/// 高 = max(宽, **环径 + 3 × space.1 + 标记行高**)（R-1 B-refined，2026-12-13）。
///
/// 四组口径来自设计 39 §5.4：375 竖屏 / 360dp 竖屏 / 667×375 横屏（maxCellSize = 50.5）/ AX3 行盒 48。
/// 环与点行的间隙恒为 space.1（2pt），全档不重叠。
struct WDCalendarCellMetricsTests {
  private static let bigCap: CGFloat = 96

  @Test("375pt 竖屏：单元宽 53.57、6 行网格宽 375（全宽、不吃页面内距）")
  func widthAt375() {
    let metrics = WDCalendarCellMetrics.resolve(
      containerWidth: 375, maxCellSize: Self.bigCap, lineBox: 20)
    #expect(abs(metrics.width - 375.0 / 7.0) < 0.0001)
    #expect(abs(metrics.width - 53.5714) < 0.001)
    #expect(abs(metrics.gridWidth - 375) < 0.001)
    #expect(abs(metrics.height - metrics.width) < 0.0001)
  }

  @Test("360dp 竖屏：单元宽 51.43")
  func widthAt360() {
    let metrics = WDCalendarCellMetrics.resolve(
      containerWidth: 360, maxCellSize: Self.bigCap, lineBox: 20)
    #expect(abs(metrics.width - 360.0 / 7.0) < 0.0001)
    #expect(abs(metrics.width - 51.4286) < 0.001)
  }

  @Test("667×375 横屏：maxCellSize = 50.5 生效（宽被夹住，网格宽 353.5）")
  func widthIsCappedInLandscape() {
    let metrics = WDCalendarCellMetrics.resolve(
      containerWidth: 667, maxCellSize: 50.5, lineBox: 20)
    #expect(metrics.width == 50.5)
    #expect(abs(metrics.gridWidth - 353.5) < 0.0001)
    // 高度仍按「正方形下限」= 宽（20 + 2 + 7 = 29 < 50.5）。
    #expect(metrics.height == 50.5)
  }

  @Test("AX3：环 52 ⇒ 高 65（52 + 3×2 + 7），网格总高 390；宽仍是 53.57")
  func heightGrowsAtAX3() {
    let metrics = WDCalendarCellMetrics.resolve(
      containerWidth: 375, maxCellSize: Self.bigCap, lineBox: 48)
    #expect(abs(metrics.width - 53.5714) < 0.001)
    #expect(metrics.height == 65)
    #expect(metrics.ringDiameter == 52)
    #expect(abs(metrics.gridHeight - 390) < 0.0001)
  }

  @Test("AX2：环 44 ⇒ 高 57（44 + 3×2 + 7）；AX5：环 69.3 ⇒ 高 82.3")
  func heightAtAX2AndAX5() {
    let ax2 = WDCalendarCellMetrics.resolve(
      containerWidth: 375, maxCellSize: Self.bigCap, lineBox: 40)
    #expect(ax2.ringDiameter == 44)
    #expect(ax2.height == 57)
    let ax5 = WDCalendarCellMetrics.resolve(
      containerWidth: 375, maxCellSize: Self.bigCap, lineBox: 65.3)
    #expect(abs(ax5.ringDiameter - 69.3) < 0.001)
    #expect(abs(ax5.height - 82.3) < 0.001)
  }

  @Test("默认 / xxxLarge / AX1 高不变（仍是 53.57，宽主导）")
  func heightStaysAtWidthForSmallTypeSizes() {
    for lineBox in [CGFloat(20), 28, 33.33] {
      let metrics = WDCalendarCellMetrics.resolve(
        containerWidth: 375, maxCellSize: Self.bigCap, lineBox: lineBox)
      #expect(abs(metrics.height - 53.5714) < 0.001)
    }
  }

  @Test("环与标记行间隙：全档恒为 space.1（2pt），不重叠")
  func ringToMarksGapIsAlwaysSpace1() {
    for lineBox in [CGFloat(20), 28, 33.33, 40, 48, 65.3] {
      let metrics = WDCalendarCellMetrics.resolve(
        containerWidth: 375, maxCellSize: Self.bigCap, lineBox: lineBox)
      let marksTop = metrics.height - WDSpacing.s1 - WDCalendarCellMetrics.markRowHeight
      let ringBottom = marksTop - WDSpacing.s1
      let stack = metrics.ringDiameter + 3 * WDSpacing.s1 + WDCalendarCellMetrics.markRowHeight
      // 间隙恒为 space.1；竖直栈必须装得下（宽度主导时由顶部留白吸收余量）；环不越出单元。
      #expect(abs((marksTop - ringBottom) - WDSpacing.s1) < 0.0001)
      #expect(stack <= metrics.height + 0.0001)
      #expect(ringBottom - metrics.ringDiameter >= -0.0001)
    }
  }

  @Test("高度随行盒单调增长：AX2 起长高（57 / 65 / 82.3）")
  func heightGrowsMonotonicallyWithLineBox() {
    let heights = [CGFloat(20), 40, 48, 65.3].map {
      WDCalendarCellMetrics.resolve(containerWidth: 375, maxCellSize: Self.bigCap, lineBox: $0)
        .height
    }
    let expected: [CGFloat] = [53.571428, 57, 65, 82.3]
    for (actual, want) in zip(heights, expected) {
      #expect(abs(actual - want) < 0.001)
    }
    // 单调不降。
    for index in 1..<heights.count {
      #expect(heights[index] >= heights[index - 1])
    }
  }

  @Test("宽屏：容器 1024 时由 maxCellSize 夹住（53.6），网格宽 7 × 53.6")
  func widthIsCappedOnIPad() {
    let metrics = WDCalendarCellMetrics.resolve(
      containerWidth: 1024, maxCellSize: 53.6, lineBox: 20)
    #expect(metrics.width == 53.6)
    #expect(abs(metrics.gridWidth - 375.2) < 0.0001)
  }

  @Test("退化输入：容器宽 0 / 负值 / 非有限值退回 7 × maxCellSize，不除零")
  func degenerateContainerWidthFallsBack() {
    for width in [CGFloat(0), -10, .infinity] {
      let metrics = WDCalendarCellMetrics.resolve(
        containerWidth: width, maxCellSize: 50.5, lineBox: 20)
      #expect(metrics.width == 50.5)
      #expect(metrics.height == 50.5)
    }
  }

  @Test("今天环径：默认 24（size.icon.lg 下限）、AX3 52（行盒 48 + 2 × space.1）")
  func ringDiameterFollowsLineBox() {
    #expect(
      WDCalendarCellMetrics.resolve(containerWidth: 375, maxCellSize: 96, lineBox: 20).ringDiameter
        == 24)
    #expect(
      WDCalendarCellMetrics.resolve(containerWidth: 375, maxCellSize: 96, lineBox: 48).ringDiameter
        == 52)
    #expect(WDCalendarCellMetrics.ringDiameter(lineBox: 40) == 44)
  }

  @Test("maxCellSize 为负时夹到 0（不产生负宽）")
  func negativeCapClampsToZero() {
    let metrics = WDCalendarCellMetrics.resolve(
      containerWidth: 375, maxCellSize: -5, lineBox: 20)
    #expect(metrics.width == 0)
    // 宽度被夹到 0 时高度仍由竖直栈撑住：24 + 3×2 + 7 = 37。
    #expect(metrics.height == 37)
    // 退化宽度下圆径夹到 0，不产生负尺寸。
    #expect(metrics.selectedCircleDiameter == 0)
  }

  // MARK: - 选中圆 / 数字环槽同心几何

  /// 402pt 竖屏（截图口径）：宽主导时上内距吸收余量，环槽被下压，不能把选中圆按整格居中。
  /// 旧实现：圆心 = 57.4286 / 2 = 28.7143；数字环槽中心 = 57.4286 − 23 = 34.4286，差 5.7143pt。
  @Test("402pt 竖屏默认字号：选中圆心 = 环槽中心 34.43，不再按整格中心 28.71")
  func selectionFollowsRingSlotOn402Screen() {
    let metrics = WDCalendarCellMetrics.resolve(
      containerWidth: 402, maxCellSize: 96, lineBox: 20)
    #expect(metrics.ringDiameter == 24)
    #expect(abs(metrics.width - 402.0 / 7.0) < 0.0001)
    #expect(abs(metrics.height - 402.0 / 7.0) < 0.0001)
    #expect(abs(metrics.ringSlotCenterY - 34.428571) < 0.001)
    #expect(abs(metrics.height / 2 - 28.714286) < 0.001)
    #expect(abs(metrics.ringSlotCenterY - metrics.height / 2 - 5.714286) < 0.001)
    // 圆心下移只是对齐，不改变选中圆径：min(57.4286, 57.4286) − 2 × 2 = 53.4286。
    #expect(abs(metrics.selectedCircleDiameter - 53.428571) < 0.001)
  }

  /// 375pt 默认 / AX2 / AX3 / AX5：环槽中心由「底距 space.1 + 标记行 + space.1 + 环半径」反推。
  /// 高度主导后环槽反而在整格中心之上（AX3：28 < 32.5），所以不能只对默认档加固定偏移。
  @Test("全字号档：圆心跟随环槽中心；默认在格心之下、AX 在格心之上")
  func selectionFollowsRingSlotAcrossTypeSizes() {
    let cases: [(lineBox: CGFloat, height: CGFloat, ring: CGFloat, centerY: CGFloat)] = [
      (20, 375.0 / 7.0, 24, 375.0 / 7.0 - 23),
      (40, 57, 44, 24),
      (48, 65, 52, 28),
      (65.3, 82.3, 69.3, 36.65),
    ]
    for item in cases {
      let metrics = WDCalendarCellMetrics.resolve(
        containerWidth: 375, maxCellSize: Self.bigCap, lineBox: item.lineBox)
      #expect(abs(metrics.height - item.height) < 0.001)
      #expect(abs(metrics.ringSlotCenterY - item.centerY) < 0.001)
      #expect(abs(metrics.selectedCircleDiameter - (375.0 / 7.0 - 4)) < 0.001)
    }
    let ax3 = WDCalendarCellMetrics.resolve(
      containerWidth: 375, maxCellSize: Self.bigCap, lineBox: 48)
    // 修前 AX3：圆按整格中心 65 / 2 = 32.5，数字在 28 —— 圆在数字下方 4.5pt；修后同心。
    #expect(abs(ax3.ringSlotCenterY - ax3.height / 2 + 4.5) < 0.001)
  }

  /// 选中圆径口径保持 `min(宽, 高) − 2 × space.1`，不因对齐而缩小或改公式。
  @Test("选中圆径不变：min(宽, 高) − 4；高度主导时仍取宽")
  func selectionDiameterKeepsSpecFormula() {
    for lineBox in [CGFloat(20), 40, 48, 65.3] {
      let metrics = WDCalendarCellMetrics.resolve(
        containerWidth: 375, maxCellSize: Self.bigCap, lineBox: lineBox)
      #expect(abs(metrics.selectedCircleDiameter - (metrics.width - 4)) < 0.0001)
      #expect(metrics.selectedCircleDiameter <= metrics.width)
    }
  }

  // MARK: - v0.4 跨日模式（maxSpanLanes = n > 0；设计 §3.6 / §3.6.3 实算表）

  @Test(
    "跨日默认档（375，lineBox 20）：环形心 26.79、laneTop 53.57、H(1/2/3)=62.57/71.57/80.57、网格高 375.43/429.43/483.43"
  )
  func spanModeDefaultGeometryMatchesDesignTable() {
    let expectedHeights: [CGFloat] = [62.571428, 71.571428, 80.571428]
    let expectedGrid: [CGFloat] = [375.428571, 429.428571, 483.428571]
    for lanes in 1...3 {
      let metrics = WDCalendarCellMetrics.resolve(
        containerWidth: 375, maxCellSize: Self.bigCap, lineBox: 20, maxSpanLanes: lanes)
      #expect(metrics.maxSpanLanes == lanes)
      #expect(abs(metrics.width - 375.0 / 7.0) < 0.0001)
      #expect(metrics.ringDiameter == 24)
      #expect(abs(metrics.ringSlotCenterY - 26.785714) < 0.001)
      #expect(abs(metrics.selectedCircleDiameter - 49.571428) < 0.001)
      #expect(abs(metrics.laneTopY - 53.571428) < 0.001)
      #expect(metrics.barHeight == WDCalendarCellMetrics.dotSize)
      #expect(metrics.barHeight == 7)
      #expect(abs(metrics.dotsTopY - 40.785714) < 0.001)
      #expect(abs(metrics.dotsBottomY - 47.785714) < 0.001)
      #expect(abs(metrics.height - expectedHeights[lanes - 1]) < 0.001)
      #expect(abs(metrics.gridHeight - expectedGrid[lanes - 1]) < 0.001)
    }
    // 现行（n = 0）行高 / 环槽中心不变：53.57 / 30.57（C 顶锚只发生在跨日模式）。
    let legacy = WDCalendarCellMetrics.resolve(
      containerWidth: 375, maxCellSize: Self.bigCap, lineBox: 20)
    #expect(abs(legacy.height - 53.571428) < 0.001)
    #expect(abs(legacy.ringSlotCenterY - 30.571428) < 0.001)
    #expect(abs(legacy.gridHeight - 321.428571) < 0.001)
  }

  @Test("跨日 AX3（375，lineBox 48）：环形心仍 28、laneTop 65、H(1/2/3)=74/83/92、网格高 444/498/552")
  func spanModeAX3GeometryMatchesDesignTable() {
    let expectedHeights: [CGFloat] = [74, 83, 92]
    let expectedGrid: [CGFloat] = [444, 498, 552]
    for lanes in 1...3 {
      let metrics = WDCalendarCellMetrics.resolve(
        containerWidth: 375, maxCellSize: Self.bigCap, lineBox: 48, maxSpanLanes: lanes)
      #expect(metrics.maxSpanLanes == lanes)
      #expect(abs(metrics.width - 375.0 / 7.0) < 0.0001)
      #expect(metrics.ringDiameter == 52)
      #expect(metrics.ringSlotCenterY == 28)
      #expect(abs(metrics.selectedCircleDiameter - 49.571428) < 0.001)
      #expect(metrics.laneTopY == 65)
      #expect(metrics.barHeight == 7)
      #expect(metrics.height == expectedHeights[lanes - 1])
      #expect(metrics.gridHeight == expectedGrid[lanes - 1])
    }
    let legacy = WDCalendarCellMetrics.resolve(
      containerWidth: 375, maxCellSize: Self.bigCap, lineBox: 48)
    #expect(legacy.height == 65)
    #expect(legacy.ringSlotCenterY == 28)
    #expect(legacy.gridHeight == 390)
  }

  @Test("跨日几何：全档全宽满足 2pt 间距约束（环顶/圆顶、环与点行、圆底与首泳道、行底与下一行）")
  func spanModeMaintainsTwoPointClearances() {
    let epsilon: CGFloat = 0.0001
    let configs: [(container: CGFloat, cap: CGFloat)] = [
      (375, 96), (360, 96), (667, 50.5), (320, 96), (375, 30),
    ]
    for lineBox in [CGFloat(20), 28, 33.33, 40, 48, 65.3] {
      for config in configs {
        var heights: [CGFloat] = []
        for lanes in 1...3 {
          let m = WDCalendarCellMetrics.resolve(
            containerWidth: config.container, maxCellSize: config.cap, lineBox: lineBox,
            maxSpanLanes: lanes)
          heights.append(m.height)
          let ringRadius = m.ringDiameter / 2
          let discRadius = m.selectedCircleDiameter / 2
          let ringTop = m.ringSlotCenterY - ringRadius
          let ringBottom = m.ringSlotCenterY + ringRadius
          let discTop = m.ringSlotCenterY - discRadius
          let discBottom = m.ringSlotCenterY + discRadius
          // 选中圆安全顶锚：圆顶 / 环顶距行顶 ≥ space.1（2pt）。
          #expect(discTop >= WDSpacing.s1 - epsilon)
          #expect(ringTop >= WDSpacing.s1 - epsilon)
          // 环底 → space.1 → 圆点行 → 圆点行高 7。
          #expect(abs((m.dotsTopY - ringBottom) - WDSpacing.s1) < epsilon)
          #expect(abs(m.dotsBottomY - m.dotsTopY - WDCalendarCellMetrics.markRowHeight) < epsilon)
          #expect(m.dotsBottomY > m.dotsTopY)
          // 首条泳道顶在圆点行底与选中圆底之下至少 space.1。
          #expect(m.laneTopY >= m.dotsBottomY + WDSpacing.s1 - epsilon)
          #expect(m.laneTopY >= discBottom + WDSpacing.s1 - epsilon)
          #expect(
            abs(m.laneTopY - max(m.dotsBottomY + WDSpacing.s1, discBottom + WDSpacing.s1)) < epsilon
          )
          // 泳道 7pt 高、间隔 space.1、最下方留 space.1；H(n) = laneTop + n·barH + (n−1)·s1 + s1。
          #expect(m.barHeight == WDCalendarCellMetrics.dotSize)
          #expect(m.barHeight == 7)
          let expectedHeight =
            m.laneTopY + CGFloat(lanes) * m.barHeight
            + CGFloat(lanes - 1) * WDSpacing.s1 + WDSpacing.s1
          #expect(abs(m.height - expectedHeight) < epsilon)
          let lastLaneBottom =
            m.laneTopY + CGFloat(lanes - 1) * (m.barHeight + WDSpacing.s1) + m.barHeight
          #expect(abs((m.height - lastLaneBottom) - WDSpacing.s1) < epsilon)
          // 相邻泳道之间间隔恰 space.1。
          if lanes > 1 {
            let lanePitch = m.laneTopY + m.barHeight + WDSpacing.s1
            #expect(abs((lanePitch - (m.laneTopY + m.barHeight)) - WDSpacing.s1) < epsilon)
          }
          // 上一行最后一条底（行底 − 2）到下一行选中圆顶 / 今天环顶至少 4pt（≥ 2 × space.1）。
          let gapToNextDisc = (m.height + discTop) - lastLaneBottom
          let gapToNextRing = (m.height + ringTop) - lastLaneBottom
          #expect(gapToNextDisc >= WDSpacing.s1 + WDSpacing.s1 - epsilon)
          #expect(gapToNextRing >= WDSpacing.s1 + WDSpacing.s1 - epsilon)
        }
        // 每加一条泳道，行高恰 + (barH + space.1) = +9pt；默认档每行只长 9pt，与宽度 / 内容无关。
        #expect(
          abs((heights[1] - heights[0]) - (WDCalendarCellMetrics.dotSize + WDSpacing.s1)) < epsilon)
        #expect(
          abs((heights[2] - heights[1]) - (WDCalendarCellMetrics.dotSize + WDSpacing.s1)) < epsilon)
      }
    }
  }

  @Test("跨日容量：resolve / 直接 init 夹到 0...3；n=0 路径与旧公式逐值相等；直接 init 与 spanMetrics 可用")
  func spanModeClampsCapacityAndKeepsLegacyPathExact() {
    let epsilon: CGFloat = 0.0001
    for lineBox in [CGFloat(20), 28, 33.33, 40, 48, 65.3] {
      let legacy = WDCalendarCellMetrics.resolve(
        containerWidth: 375, maxCellSize: Self.bigCap, lineBox: lineBox)
      let explicitZero = WDCalendarCellMetrics.resolve(
        containerWidth: 375, maxCellSize: Self.bigCap, lineBox: lineBox, maxSpanLanes: 0)
      let negative = WDCalendarCellMetrics.resolve(
        containerWidth: 375, maxCellSize: Self.bigCap, lineBox: lineBox, maxSpanLanes: -9)
      #expect(legacy == explicitZero)
      #expect(legacy == negative)
      #expect(legacy.maxSpanLanes == 0)
      let ring = WDCalendarCellMetrics.ringDiameter(lineBox: lineBox)
      #expect(legacy.ringDiameter == ring)
      let expectedHeight = max(
        375.0 / 7.0, ring + 3 * WDSpacing.s1 + WDCalendarCellMetrics.markRowHeight)
      // 旧路径公式与直接展开式仅差浮点结合顺序（ULP 级），按同文件其它断言的 epsilon 比较。
      #expect(abs(legacy.height - expectedHeight) < epsilon)
      #expect(
        legacy.ringSlotCenterY == legacy.height - ring / 2 - 2 * WDSpacing.s1
          - WDCalendarCellMetrics.markRowHeight)

      // 越界上限夹到 3。
      let capped = WDCalendarCellMetrics.resolve(
        containerWidth: 375, maxCellSize: Self.bigCap, lineBox: lineBox, maxSpanLanes: 99)
      let three = WDCalendarCellMetrics.resolve(
        containerWidth: 375, maxCellSize: Self.bigCap, lineBox: lineBox, maxSpanLanes: 3)
      #expect(capped == three)
      #expect(capped.maxSpanLanes == 3)
      #expect(WDCalendarCellMetrics.clampedSpanLanes(-1) == 0)
      #expect(WDCalendarCellMetrics.clampedSpanLanes(0) == 0)
      #expect(WDCalendarCellMetrics.clampedSpanLanes(1) == 1)
      #expect(WDCalendarCellMetrics.clampedSpanLanes(3) == 3)
      #expect(WDCalendarCellMetrics.clampedSpanLanes(4) == 3)

      // 旧直接构造仍编译且 = 旧 resolve；带 maxSpanLanes 的直接构造复现跨日几何（选中圆 Shape 路径用）。
      let directLegacy = WDCalendarCellMetrics(
        width: legacy.width, height: legacy.height, ringDiameter: legacy.ringDiameter)
      #expect(directLegacy == legacy)
      #expect(directLegacy.ringSlotCenterY == legacy.ringSlotCenterY)
      #expect(directLegacy.selectedCircleDiameter == legacy.selectedCircleDiameter)
      #expect(
        WDCalendarCellMetrics(width: 40, height: 60, ringDiameter: 24, maxSpanLanes: -2)
          .maxSpanLanes
          == 0)
      #expect(
        WDCalendarCellMetrics(width: 40, height: 60, ringDiameter: 24, maxSpanLanes: 7).maxSpanLanes
          == 3)
      for lanes in 1...3 {
        let resolved = WDCalendarCellMetrics.resolve(
          containerWidth: 375, maxCellSize: Self.bigCap, lineBox: lineBox, maxSpanLanes: lanes)
        let direct = WDCalendarCellMetrics(
          width: resolved.width, height: resolved.height, ringDiameter: resolved.ringDiameter,
          maxSpanLanes: lanes)
        let helper = WDCalendarCellMetrics.spanMetrics(
          width: resolved.width, ringDiameter: resolved.ringDiameter, maxSpanLanes: lanes)
        #expect(helper == resolved)
        #expect(direct.laneTopY == resolved.laneTopY)
        #expect(direct.dotsTopY == resolved.dotsTopY)
        #expect(direct.selectedCircleDiameter == resolved.selectedCircleDiameter)
      }
      let directThree = WDCalendarCellMetrics(
        width: three.width, height: three.height, ringDiameter: three.ringDiameter,
        maxSpanLanes: three.maxSpanLanes)
      #expect(directThree == three)
      #expect(directThree.ringSlotCenterY == three.ringSlotCenterY)
      #expect(
        WDCalendarCellMetrics.spanMetrics(
          width: legacy.width, ringDiameter: legacy.ringDiameter, maxSpanLanes: 0) == legacy)
    }
  }

  @Test("跨日模式数字光学微调：默认 1/3pt、AX3 0.8pt，向左且随行盒缩放")
  func digitOpticalOffsetFollowsLineBox() {
    let defaultRing = WDCalendarCellMetrics.resolve(
      containerWidth: 375, maxCellSize: Self.bigCap, lineBox: 20
    ).ringDiameter
    #expect(
      abs(WDCalendarCellMetrics.digitOpticalOffsetX(ringDiameter: defaultRing) + 1.0 / 3.0) < 0.0001
    )
    let ax3Ring = WDCalendarCellMetrics.resolve(
      containerWidth: 375, maxCellSize: Self.bigCap, lineBox: 48
    ).ringDiameter
    #expect(abs(WDCalendarCellMetrics.digitOpticalOffsetX(ringDiameter: ax3Ring) + 0.8) < 0.0001)
    // 退化环径不反向右移。
    #expect(WDCalendarCellMetrics.digitOpticalOffsetX(ringDiameter: 0) == 0)
  }
}
