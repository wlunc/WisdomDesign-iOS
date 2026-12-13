import SwiftUI

extension WDFAB {
  /// 图标前景：底仍是 `gradient.fill`（大面渐变），前景取与之成对的 `text.on-fill`。
  ///
  /// 旧写法 `text.on-dark`（白）在渐变浅端只有 1.73:1；`text.on-fill` 为 5.40–6.92 / 4.07–5.48。
  static func iconInk(colors: WDColorValues) -> Color {
    colors.textOnFill
  }
}
