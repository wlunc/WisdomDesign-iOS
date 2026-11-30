import SwiftUI

/// 卡片列数（P3 横版；design iOS 矩阵 WDCard 行）。
///
/// 规则：**列宽由容器宽计算，不硬编码列数**——Regular+（widthClass ≥ regular）且每列
/// ≥ 300 时才两列；否则一列。阈值 = 2 × 300 + 栅格间距（`space.4`）。
///
/// 宿主按 `count(containerWidth:)` 建 `LazyVGrid`；本类型只是**内部**几何判定，
/// 不进 38 组件的公开 API（WDCard 自身仍只读 `contentMaxWidth` 限宽）。
enum WDCardColumns {
  /// 每列最小宽 300（design iOS 矩阵：Regular+ 且每列 ≥ 300 才两列）。
  static let minColumnWidth: CGFloat = 300
  /// 栅格间距 = `space.4`（12）。
  static let spacing: CGFloat = WDSpacing.s4

  /// 容器宽 → 列数（1 或 2）。
  static func count(containerWidth: CGFloat) -> Int {
    guard WDSizeClass.resolve(containerWidth: containerWidth) != .compact else { return 1 }
    let required = minColumnWidth * 2 + spacing
    return containerWidth >= required ? 2 : 1
  }
}
