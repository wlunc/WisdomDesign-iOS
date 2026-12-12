import SwiftUI
import Testing
import UIKit

@testable import WisdomUI

/// 契约 D-2：「今天」按钮的**可见文案**（`todayButtonTitle`）与**读屏名**（`todayButtonAccessibilityLabel`）两条路径。
///
/// 断言手段：① 来源枚举（不依赖 `Text` 可比性）；② 渲染等价（同文本渲成同一张 PNG），
/// 用来证明「`nil` 时可见文案真的回落到读屏名」「两者都不影响读屏名」。
@MainActor
struct WDCalendarMonthTodayButtonTests {
  private func render(_ text: Text) -> Data? {
    let renderer = ImageRenderer(content: text.frame(width: 240, alignment: .leading))
    renderer.scale = 1
    return renderer.uiImage?.pngData()
  }

  @Test("显式给 todayButtonTitle：可见文案用它，读屏名仍是 todayButtonAccessibilityLabel")
  func explicitTitleWinsForVisibleText() {
    let visible = Text(verbatim: "今天")
    let accessibility = Text(verbatim: "回到本月")
    let labels = WDCalendarTodayButtonLabels.resolve(
      todayButtonTitle: visible, accessibilityLabel: accessibility)

    #expect(labels.visibleSource == .explicitTitle)
    #expect(labels.accessibilitySource == .accessibilityLabel)
    #expect(render(labels.visible) == render(visible))
    #expect(render(labels.visible) != render(accessibility))
    #expect(render(labels.accessibility) == render(accessibility))
  }

  @Test("不传 todayButtonTitle：可见文案回落到读屏名")
  func fallbackUsesAccessibilityLabel() {
    let accessibility = Text(verbatim: "回到本月")
    let labels = WDCalendarTodayButtonLabels.resolve(
      todayButtonTitle: nil, accessibilityLabel: accessibility)

    #expect(labels.visibleSource == .accessibilityLabel)
    #expect(labels.accessibilitySource == .accessibilityLabel)
    #expect(render(labels.visible) == render(accessibility))
  }

  @Test("上下文菜单读屏名：两路径下 labels.accessibility 恒等于入参（不受可见文案影响）")
  func accessibilityNeverDependsOnVisibleTitle() {
    let accessibility = Text(verbatim: "回到本月")
    for title in [nil, Text(verbatim: "今天")] as [Text?] {
      let labels = WDCalendarTodayButtonLabels.resolve(
        todayButtonTitle: title, accessibilityLabel: accessibility)
      #expect(render(labels.accessibility) == render(accessibility))
      #expect(labels.accessibilitySource == .accessibilityLabel)
    }
  }

  @Test("组件可带/不带第 13 个参数实例化（默认值 nil = 源码兼容）")
  func componentInstantiatesWithAndWithoutThirteenthParameter() {
    let month = Binding.constant(WDMonth(year: 2024, month: 9))
    let selection = Binding<WDCalendarDay?>.constant(nil)
    let base = WDCalendarMonth(
      month: month,
      selection: selection,
      today: WDCalendarDay(year: 2024, month: 9, day: 12),
      weekStart: .sunday,
      weekdaySymbol: { _ in Text(verbatim: "日") },
      title: Text(verbatim: "2024 年 9 月"),
      previousMonthAccessibilityLabel: Text(verbatim: "上一个月"),
      nextMonthAccessibilityLabel: Text(verbatim: "下一个月"),
      todayButtonAccessibilityLabel: Text(verbatim: "回到本月"),
      dayAccessibilityLabel: { _, _ in Text(verbatim: "日") },
      maxCellSize: 96
    )
    let withTitle = WDCalendarMonth(
      month: month,
      selection: selection,
      today: WDCalendarDay(year: 2024, month: 9, day: 12),
      weekStart: .sunday,
      weekdaySymbol: { _ in Text(verbatim: "日") },
      title: Text(verbatim: "2024 年 9 月"),
      previousMonthAccessibilityLabel: Text(verbatim: "上一个月"),
      nextMonthAccessibilityLabel: Text(verbatim: "下一个月"),
      todayButtonAccessibilityLabel: Text(verbatim: "回到本月"),
      dayAccessibilityLabel: { _, _ in Text(verbatim: "日") },
      maxCellSize: 96,
      todayButtonTitle: Text(verbatim: "今天")
    )
    _ = base
    _ = withTitle
  }
}
