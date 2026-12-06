import CoreGraphics
import Testing

@testable import WisdomUI

/// 气泡水平夹紧的坐标换算（纯函数；不依赖视图或几何环境）。
///
/// 期望值一律写成**显式 CGFloat 常量**：Swift Testing 的 `#expect` 宏对
/// `localMidX == 200 - 400` 这种"右操作数是字面量算术"的形态会判失败，
/// 即使两侧数值相等（实测 -480.0 == 100 - 580 为 false）。写成常量既避开该问题，
/// 也让失败消息直接给出期望数值。
@Suite("气泡水平夹紧（宿主宽度，不读全局屏幕）")
struct WDToolbarTooltipLayoutTests {
  @Test("宿主比屏幕窄时夹紧到宿主右边界")
  func clampsToHostBounds() {
    let host = CGRect(x: 0, y: 0, width: 300, height: 44)
    // 按钮在宿主右缘外（分屏下常见）：中心 420 应被夹到 300 - 100 = 200
    let localMidX = WDToolbarTooltipLayout.clampedLocalMidX(
      buttonMidX: 420, buttonMinX: 400, hostFrame: host, halfMax: 100)
    let expected: CGFloat = -200  // 200 - 400
    #expect(localMidX == expected, "实际 \(localMidX)，期望 \(expected)")
  }

  @Test("宿主有左偏移时按全局坐标夹紧")
  func respectsHostOrigin() {
    let host = CGRect(x: 500, y: 0, width: 300, height: 44)
    let localMidX = WDToolbarTooltipLayout.clampedLocalMidX(
      buttonMidX: 300, buttonMinX: 280, hostFrame: host, halfMax: 100)
    // 下限 = 500 + 100 = 600 ⇒ 夹到 600 ⇒ 局部 = 600 - 280
    let expected: CGFloat = 320
    #expect(localMidX == expected, "实际 \(localMidX)，期望 \(expected)")
  }

  @Test("没有宿主信息时不夹紧，居中于按钮")
  func centersOnButtonWithoutHost() {
    let localMidX = WDToolbarTooltipLayout.clampedLocalMidX(
      buttonMidX: 500, buttonMinX: 478, hostFrame: nil, halfMax: 100)
    let expected: CGFloat = 22
    #expect(localMidX == expected, "实际 \(localMidX)，期望 \(expected)")
  }

  @Test("两个不同宽度的宿主各自夹紧，互不影响")
  func independentHostWidths() {
    let narrow = CGRect(x: 0, y: 0, width: 200, height: 44)
    let wide = CGRect(x: 0, y: 0, width: 900, height: 44)
    let inNarrow = WDToolbarTooltipLayout.clampedLocalMidX(
      buttonMidX: 600, buttonMinX: 580, hostFrame: narrow, halfMax: 100)
    let inWide = WDToolbarTooltipLayout.clampedLocalMidX(
      buttonMidX: 600, buttonMinX: 580, hostFrame: wide, halfMax: 100)
    let expectedNarrow: CGFloat = -480  // 上限 200 - 100 = 100 ⇒ 100 - 580
    let expectedWide: CGFloat = 20  // 宽宿主不触发夹紧 ⇒ 600 - 580
    #expect(inNarrow == expectedNarrow, "窄宿主实际 \(inNarrow)，期望 \(expectedNarrow)")
    #expect(inWide == expectedWide, "宽宿主实际 \(inWide)，期望 \(expectedWide)")
  }
}
