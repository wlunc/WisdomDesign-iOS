import SwiftUI
import Testing

@testable import WisdomUI

/// 选中态前景（T2.3 终态）：只读 `text.on-brand` 单槽位，不再按品牌底亮度二选一。
struct WDCalendarSelectionInkTests {
  @Test("两套方案都直接取 text.on-brand 槽位（与画布/品牌底亮度无关）")
  func returnsTheTextOnBrandSlot() {
    for colors in [WDColorValues.light, WDColorValues.dark] {
      #expect(WDCalendarSelectionInk.color(colors: colors) == colors.textOnBrand)
    }
  }

  @Test("浅色 text.on-brand 对品牌底达到正文 4.5:1（实测 4.86）")
  func lightInkMeetsBodyText() {
    let ink = WDCalendarSelectionInk.color(colors: .light)
    let ratio = WDContrast.ratio(ink, WDColorValues.light.textBrand)
    #expect(WDContrast.meetsBodyText(ratio))
    #expect(ratio > 4.5)
    print("INK light ratio=", ratio)
  }

  @Test("深色 text.on-brand 对品牌底达到正文 4.5:1（实测 8.94）")
  func darkInkMeetsBodyText() {
    let ink = WDCalendarSelectionInk.color(colors: .dark)
    let ratio = WDContrast.ratio(ink, WDColorValues.dark.textBrand)
    #expect(WDContrast.meetsBodyText(ratio))
    #expect(ratio > 4.5)
    print("INK dark ratio=", ratio)
  }
}
