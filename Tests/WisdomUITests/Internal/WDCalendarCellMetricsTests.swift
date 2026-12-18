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
}
