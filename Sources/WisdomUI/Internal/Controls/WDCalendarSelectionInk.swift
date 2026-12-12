import SwiftUI

/// 选中态前景色的**唯一 helper**（过渡期口径，设计 39 §5 / §11）。
///
/// 为什么需要它：令牌集里还没有 `text.on-brand`（32 槽位里没有「随方案翻转的品牌前景」，
/// `text.on-fill` 对 `text.brand` 只有 2.46 / 1.65，不能借位）。**禁止**组件内按 `colorScheme` 分支
/// （那就把两套方案写死进组件）；这里改成按「哪个候选前景与品牌底的对比度更高」机械选择：
/// 浅色品牌底（#1677B3）→ `text.on-dark`（4.86），深色品牌底（#7EC4CF）→ `text.on-light-primary`（8.94）。
///
/// 终态：`text.on-brand` 令牌落地后本类型改为一处取值，调用方不变。
enum WDCalendarSelectionInk {
  /// 选中的前景候选。
  enum Choice: Equatable, Sendable {
    /// 白字（浅色品牌底）。
    case onDark
    /// 近黑字（深色品牌底）。
    case onLightPrimary
  }

  /// 按对比度择优：平局取 `onDark`（与浅色端一致）。
  static func choice(brand: Color, onDark: Color, onLightPrimary: Color) -> Choice {
    WDContrast.ratio(onDark, brand) >= WDContrast.ratio(onLightPrimary, brand)
      ? .onDark : .onLightPrimary
  }

  /// 取实际颜色。
  static func color(brand: Color, colors: WDColorValues) -> Color {
    switch choice(
      brand: brand, onDark: colors.textOnDark, onLightPrimary: colors.textOnLightPrimary)
    {
    case .onDark: return colors.textOnDark
    case .onLightPrimary: return colors.textOnLightPrimary
    }
  }
}
