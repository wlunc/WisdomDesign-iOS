import SwiftUI

/// 尺寸类别（横版 MVP）：**容器宽是唯一断点真源**（设计 `09-layout.md` §5.5.5 / D2）。
///
/// 阈值取 U 令牌 `breakpoint.*`：Compact < 428、Regular 428–743、Expanded ≥ 744，全部按
/// 容器实测宽解析。组件**不得**用屏幕宽、设备型号、`horizontalSizeClass` 或第二次
/// `WindowSizeClass` 判断覆盖该结果（design D2「禁止二次判断」）。
public enum WDSizeClass: String, CaseIterable, Sendable, Equatable {
  /// 紧凑：容器宽 < 428。
  case compact
  /// 常规：428 ≤ 容器宽 < 744。
  case regular
  /// 扩展：容器宽 ≥ 744。
  case expanded

  /// 由容器实测宽（pt）解析尺寸类别。
  ///
  /// - Parameter containerWidth: 容器实测宽；调用方给的是**实测值**，不是屏幕宽或设备宽。
  public static func resolve(containerWidth: CGFloat) -> WDSizeClass {
    if containerWidth < WDResponsiveTokens.Breakpoint.regularMin { return .compact }
    if containerWidth < WDResponsiveTokens.Breakpoint.expandedMin { return .regular }
    return .expanded
  }
}
