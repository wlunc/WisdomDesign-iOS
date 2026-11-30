import SwiftUI
import Testing

@testable import WisdomUI

/// 尺寸类别（WDSizeClass）：容器宽是唯一断点真源（设计 09-layout §5.5.5 / design D2）。
@Suite("尺寸类别（WDSizeClass）")
struct WDSizeClassTests {
  @Test(
    "断点边界：<428 compact / 428–743 regular / ≥744 expanded",
    arguments: [
      (CGFloat(0), WDSizeClass.compact),
      (CGFloat(390), .compact),
      (CGFloat(427), .compact),
      (CGFloat(428), .regular),
      (CGFloat(600), .regular),
      (CGFloat(743), .regular),
      (CGFloat(744), .expanded),
      (CGFloat(1024), .expanded),
    ]
  )
  func resolveBoundaries(width: CGFloat, expected: WDSizeClass) {
    #expect(WDSizeClass.resolve(containerWidth: width) == expected)
  }

  @Test("阈值镜像与设计仓 U 令牌一致（breakpoint.*）")
  func thresholdsMirrorTokens() {
    #expect(WDResponsiveTokens.Breakpoint.compactMax == 427)
    #expect(WDResponsiveTokens.Breakpoint.regularMin == 428)
    #expect(WDResponsiveTokens.Breakpoint.expandedMin == 744)
    // resolve 用 regular.min / expanded.min 判定，compact.max 只是上界别名。
    #expect(
      WDResponsiveTokens.Breakpoint.compactMax + 1 == WDResponsiveTokens.Breakpoint.regularMin)
  }

  @Test("三档枚举齐全（String 原始值 + CaseIterable，F20）")
  func enumShape() {
    #expect(WDSizeClass.allCases == [.compact, .regular, .expanded])
    #expect(WDSizeClass.compact.rawValue == "compact")
    #expect(WDSizeClass.regular.rawValue == "regular")
    #expect(WDSizeClass.expanded.rawValue == "expanded")
  }
}
