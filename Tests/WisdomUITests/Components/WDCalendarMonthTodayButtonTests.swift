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

  /// v0.4：`spans` / `maxSpanLanes` 插在 `marks` 之后且带默认值 ⇒ 旧 13 参数调用（见上一用例）继续编译；
  /// 新签名可按契约顺序显式传 `marks:spans:maxSpanLanes:today:…`；容量在 init 内夹到 0...3。
  @Test("组件可带 spans / maxSpanLanes 实例化（契约顺序 marks→spans→maxSpanLanes；默认 .empty / 0；容量夹 0...3）")
  func componentInstantiatesWithSpanParametersAndClampsCapacity() {
    let month = Binding.constant(WDMonth(year: 2026, month: 12))
    let selection = Binding<WDCalendarDay?>.constant(nil)
    let today = WDCalendarDay(year: 2026, month: 12, day: 18)
    let spans = WDCalendarSpans([
      WDCalendarSpan(
        id: "trip", start: WDCalendarDay(year: 2026, month: 12, day: 18),
        end: WDCalendarDay(year: 2026, month: 12, day: 20), tone: .tone3)
    ])
    func make(spans: WDCalendarSpans = .empty, lanes: Int = 0) -> WDCalendarMonth {
      WDCalendarMonth(
        month: month,
        selection: selection,
        marks: .empty,
        spans: spans,
        maxSpanLanes: lanes,
        today: today,
        weekStart: .sunday,
        weekdaySymbol: { _ in Text(verbatim: "日") },
        title: Text(verbatim: "2026 年 12 月"),
        previousMonthAccessibilityLabel: Text(verbatim: "上一个月"),
        nextMonthAccessibilityLabel: Text(verbatim: "下一个月"),
        todayButtonAccessibilityLabel: Text(verbatim: "今天"),
        dayAccessibilityLabel: { _, _ in Text(verbatim: "日") },
        maxCellSize: 96
      )
    }

    func stored(_ label: String, in view: WDCalendarMonth) -> Any? {
      Mirror(reflecting: view).children.first { $0.label == label }?.value
    }

    let legacy = make()
    #expect(stored("maxSpanLanes", in: legacy) as? Int == 0)
    #expect((stored("spans", in: legacy) as? WDCalendarSpans)?.isEmpty == true)

    let explicit = make(spans: spans, lanes: 2)
    #expect(stored("maxSpanLanes", in: explicit) as? Int == 2)
    #expect((stored("spans", in: explicit) as? WDCalendarSpans)?.count == 1)
    #expect((stored("spans", in: explicit) as? WDCalendarSpans)?[0].tone == .tone3)

    // 越界容量夹到 0...3（与单元几何 / 覆盖层同一取值）。
    #expect(stored("maxSpanLanes", in: make(lanes: -4)) as? Int == 0)
    #expect(stored("maxSpanLanes", in: make(lanes: 99)) as? Int == 3)
    #expect(stored("maxSpanLanes", in: make(lanes: 3)) as? Int == 3)
    // 容量 0 时 spans 仍被保存（状态仍可读；只是不画条）。
    let hidden = make(spans: spans, lanes: 0)
    #expect(stored("maxSpanLanes", in: hidden) as? Int == 0)
    #expect((stored("spans", in: hidden) as? WDCalendarSpans)?.count == 1)

    // 旧调用完全不带 marks/spans/maxSpanLanes 也编译并取默认（见上一用例 base / withTitle）。
    _ = legacy
  }
}
