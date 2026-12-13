import SwiftUI

/// 选中态前景色的**唯一取值点**（33 槽位后的终态，设计 39 §5 / §11）。
///
/// `text.on-brand` 是随方案翻转的**单槽位**：浅色 `#FFFFFF`（对品牌底 4.86:1）、深色 `#0A1B24`（8.94:1）。
/// 因此这里不再按品牌底亮度二选一（旧的 `WDCalendarSelectionInk.choice` 已删除），也没有 `colorScheme` 分支 —— 组件只读这一个槽位。
enum WDCalendarSelectionInk {
  /// 取选中态前景色（`text.on-brand`）。
  static func color(colors: WDColorValues) -> Color {
    colors.textOnBrand
  }
}
