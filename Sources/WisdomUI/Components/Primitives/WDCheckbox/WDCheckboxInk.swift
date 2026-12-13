import SwiftUI

extension WDCheckbox {
  /// 已选底：**实心** `text.brand`（M-7 按面积分层：小面积选中件用实心，大面用渐变）。
  static func checkedFill(colors: WDColorValues) -> Color {
    colors.textBrand
  }

  /// 已选勾/半选横杠的前景：与实心底成对的 `text.on-brand`（浅 #FFFFFF 4.86 / 深 #0A1B24 8.94）。
  static func checkedInk(colors: WDColorValues) -> Color {
    colors.textOnBrand
  }
}
