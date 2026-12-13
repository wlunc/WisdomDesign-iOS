import SwiftUI
import Testing

@testable import WisdomUI

/// t74：选中日的前景必须取 `text.on-brand`（实心 `text.brand` 圆底）。
///
/// 旧实现是 `text.on-dark`：深色端白字对 #7EC4CF 只有 1.97:1 —— 这是本次修复的回归护栏。
struct WDDatePickerSelectionInkTests {
  @Test("浅色端选中日墨色 = text.on-brand（#FFFFFF），对品牌底 4.86:1")
  func lightSelectedInk() {
    let ink = WDDatePicker.selectedDayInk(colors: .light)
    #expect(ink == WDColorValues.light.textOnBrand)
    let ratio = WDContrast.ratio(ink, WDColorValues.light.textBrand)
    #expect(WDContrast.meetsBodyText(ratio))
    print("DATEINK light ratio=", ratio)
  }

  @Test("深色端选中日墨色 = text.on-brand（#0A1B24），对品牌底 8.94:1；旧的 on-dark 只有 1.97:1")
  func darkSelectedInk() {
    let ink = WDDatePicker.selectedDayInk(colors: .dark)
    #expect(ink == WDColorValues.dark.textOnBrand)
    let ratio = WDContrast.ratio(ink, WDColorValues.dark.textBrand)
    #expect(WDContrast.meetsBodyText(ratio))
    #expect(ratio > 4.5)
    let oldRatio = WDContrast.ratio(WDColorValues.dark.textOnDark, WDColorValues.dark.textBrand)
    #expect(!WDContrast.meetsBodyText(oldRatio))  // 旧值确实不达标（1.97）
    print("DATEINK dark ratio=", ratio, " old=", oldRatio)
  }
}
