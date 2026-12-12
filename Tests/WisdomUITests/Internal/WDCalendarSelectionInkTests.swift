import SwiftUI
import Testing

@testable import WisdomUI

/// 选中态前景的**唯一 helper**（T2.3）：按「哪个候选与品牌底对比度更高」机械选择，不做 colorScheme 分支。
struct WDCalendarSelectionInkTests {
  @Test("浅色品牌底 → onDark（白字，4.86:1）")
  func lightBrandUsesOnDark() {
    let choice = WDCalendarSelectionInk.choice(
      brand: WDColorValues.light.textBrand,
      onDark: WDColorValues.light.textOnDark,
      onLightPrimary: WDColorValues.light.textOnLightPrimary)
    #expect(choice == .onDark)
  }

  @Test("深色品牌底 → onLightPrimary（近黑字，8.94:1）")
  func darkBrandUsesOnLightPrimary() {
    let choice = WDCalendarSelectionInk.choice(
      brand: WDColorValues.dark.textBrand,
      onDark: WDColorValues.dark.textOnDark,
      onLightPrimary: WDColorValues.dark.textOnLightPrimary)
    #expect(choice == .onLightPrimary)
  }

  @Test("两套方案的选中前景都达到正文 4.5:1")
  func bothSchemesMeetBodyTextThreshold() {
    let lightInk = WDCalendarSelectionInk.color(
      brand: WDColorValues.light.textBrand, colors: .light)
    let darkInk = WDCalendarSelectionInk.color(
      brand: WDColorValues.dark.textBrand, colors: .dark)
    #expect(WDContrast.meetsBodyText(WDContrast.ratio(lightInk, WDColorValues.light.textBrand)))
    #expect(WDContrast.meetsBodyText(WDContrast.ratio(darkInk, WDColorValues.dark.textBrand)))
    #expect(WDContrast.ratio(lightInk, WDColorValues.light.textBrand) > 4.5)
    #expect(WDContrast.ratio(darkInk, WDColorValues.dark.textBrand) > 4.5)
  }

  @Test("helper 取的是「对比度更高」的那个，而不是固定字色")
  func helperPicksHigherContrast() {
    for colors in [WDColorValues.light, WDColorValues.dark] {
      let brand = colors.textBrand
      let chosen = WDCalendarSelectionInk.color(brand: brand, colors: colors)
      let other =
        WDCalendarSelectionInk.choice(
          brand: brand, onDark: colors.textOnDark, onLightPrimary: colors.textOnLightPrimary)
          == .onDark
        ? colors.textOnLightPrimary
        : colors.textOnDark
      #expect(WDContrast.ratio(chosen, brand) >= WDContrast.ratio(other, brand))
    }
  }
}
