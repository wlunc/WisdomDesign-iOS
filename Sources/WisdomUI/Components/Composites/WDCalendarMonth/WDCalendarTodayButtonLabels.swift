import SwiftUI

/// 「今天」按钮的两份文案：可见文案 vs 读屏名（**内部**；单测锚点）。
///
/// 契约 D-2（`contracts/WDCalendarMonth.yaml` 第 13 个参数 `todayButtonTitle: Text? = nil`）：
/// - 可见文案：`todayButtonTitle` 有值就用它（短显，避免撑宽挤压月份标题）；`nil` 时**回落**到读屏名；
/// - 读屏名：**恒为** `todayButtonAccessibilityLabel`，不随可见文案变化（两者同族但不互相替代）。
///
/// 文案参数不占 C-15 受控值行（C-15 仍 39 行，第 39 行仍是 `selection`）。
struct WDCalendarTodayButtonLabels {
  /// 文案来源（单测用；不参与渲染）。
  enum Source: Equatable, Sendable {
    /// 调用方显式给的可见文案。
    case explicitTitle
    /// 未给可见文案，回落到读屏名。
    case accessibilityLabel
  }

  /// 按钮可见文案。
  let visible: Text
  /// 读屏名（恒为调用方的 `todayButtonAccessibilityLabel`）。
  let accessibility: Text
  /// 可见文案的来源。
  let visibleSource: Source
  /// 读屏名的来源（恒为 `.accessibilityLabel`）。
  let accessibilitySource: Source

  /// 解析：`nil` → 可见文案回落读屏名；读屏名永远是入参。
  static func resolve(todayButtonTitle: Text?, accessibilityLabel: Text)
    -> WDCalendarTodayButtonLabels
  {
    WDCalendarTodayButtonLabels(
      visible: todayButtonTitle ?? accessibilityLabel,
      accessibility: accessibilityLabel,
      visibleSource: todayButtonTitle == nil ? .accessibilityLabel : .explicitTitle,
      accessibilitySource: .accessibilityLabel
    )
  }
}
