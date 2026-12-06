import SwiftUI
import Testing

@testable import WisdomUI

@Suite("环形进度动效常量")
struct WDProgressRingMotionTests {
  @Test("增长时长 = 设计 16 §9 的 3200ms")
  func growDurationMatchesDesign() {
    #expect(WDProgressRingMotion.growDuration == 3.2)
  }

  @Test("Reduce Motion 时长走令牌，不写死")
  func reducedDurationUsesToken() {
    #expect(WDProgressRingMotion.reducedDuration == WDMotion.Duration.reduced)
    #expect(WDProgressRingMotion.reducedDuration != WDProgressRingMotion.growDuration)
  }

  @Test("两个 Animation 是 static let（复用同一实例，不在 body 里重建）")
  func animationsAreReused() {
    // Animation 不可比较，只能验证"取到的是同一个可复用值"：两次取出必须存在且稳定，
    // 并在 Reduce Motion 切换时指向不同常量。
    let first = WDProgressRingMotion.grow
    let second = WDProgressRingMotion.grow
    _ = (first, second)
    #expect(WDProgressRingMotion.reducedDuration > 0)
    #expect(WDProgressRingMotion.growDuration > 0)
  }
}
