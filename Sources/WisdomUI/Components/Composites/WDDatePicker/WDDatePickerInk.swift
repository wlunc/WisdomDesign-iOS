import SwiftUI

extension WDDatePicker {
  /// 选中日的前景色：实心 `text.brand` 圆底上的单槽位 `text.on-brand`（t74）。
  ///
  /// 旧实现用 `text.on-dark`：深色端白字画在 #7EC4CF 上只有 **1.97:1**（正文门槛 4.5:1），是真实缺陷；
  /// 换成 `text.on-brand` 后深色端 #0A1B24 = **8.94:1**、浅色端 #FFFFFF = **4.86:1**，且不再按外观择一。
  static func selectedDayInk(colors: WDColorValues) -> Color {
    colors.textOnBrand
  }
}
