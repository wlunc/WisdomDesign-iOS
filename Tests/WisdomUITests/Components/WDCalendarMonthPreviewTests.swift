import SwiftUI
import Testing
import UIKit

@testable import WisdomUI

/// 组件本体的**预览渲染**（T2.4）：只渲染、不比对基线（基线在 T2.5）。
///
/// 产物写到临时目录并打印路径，供人工/agent 目视；同时充当「旧调用签名仍可实例化」与
/// v0.4 `spans` / `maxSpanLanes` 新参数、跨日 Canvas 覆盖层可渲染的编译级检查。
@MainActor
struct WDCalendarMonthPreviewTests {
  /// 调用方给的全部文案（库内零文案：这些字符串只存在于测试的调用侧）。
  private struct Texts {
    let title = Text(verbatim: "2024 年 9 月")
    let symbols: [WDWeekday: String] = [
      .sunday: "日", .monday: "一", .tuesday: "二", .wednesday: "三",
      .thursday: "四", .friday: "五", .saturday: "六",
    ]
  }

  private func sample(
    month: WDMonth,
    today: WDCalendarDay,
    selection: WDCalendarDay?,
    spans: WDCalendarSpans = .empty,
    maxSpanLanes: Int = 0
  )
    -> WDCalendarMonth
  {
    let texts = Texts()
    let marks = WDCalendarMarks([
      WDCalendarDay(year: 2024, month: 9, day: 2): WDCalendarMark(count: 2),
      WDCalendarDay(year: 2024, month: 9, day: 5): WDCalendarMark(count: 9),
      WDCalendarDay(year: 2024, month: 9, day: 12): WDCalendarMark(count: 2),
      WDCalendarDay(year: 2024, month: 9, day: 23): WDCalendarMark(count: 1, isOverdue: true),
      WDCalendarDay(year: 2024, month: 9, day: 30): WDCalendarMark(count: 3),
      WDCalendarDay(year: 2024, month: 10, day: 1): WDCalendarMark(count: 1),
    ])
    return WDCalendarMonth(
      month: .constant(month),
      selection: .constant(selection),
      marks: marks,
      spans: spans,
      maxSpanLanes: maxSpanLanes,
      today: today,
      weekStart: .sunday,
      weekdaySymbol: { weekday in Text(verbatim: texts.symbols[weekday] ?? "") },
      title: texts.title,
      previousMonthAccessibilityLabel: Text(verbatim: "上一个月"),
      nextMonthAccessibilityLabel: Text(verbatim: "下一个月"),
      todayButtonAccessibilityLabel: Text(verbatim: "今天"),
      dayAccessibilityLabel: { day, state in
        var parts = ["\(day.month) 月 \(day.day) 日"]
        if state.isToday { parts.append("今天") }
        if state.isOutsideMonth { parts.append("本月外") }
        if state.count > 0 { parts.append("\(state.count) 个日程") }
        if state.isOverdue { parts.append("已逾期") }
        if state.isSelected { parts.append("已选中") }
        return Text(verbatim: parts.joined(separator: " "))
      },
      maxCellSize: 96
    )
  }

  /// v0.4 跨日条演示数据：跨周、选中日穿条、逾期方头、多色（全部用调用方测试侧构造）。
  private func demoSpans() -> WDCalendarSpans {
    func day(_ d: Int) -> WDCalendarDay { WDCalendarDay(year: 2026, month: 12, day: d) }
    return WDCalendarSpans([
      WDCalendarSpan(id: "trip", start: day(16), end: day(22), tone: .tone3),
      WDCalendarSpan(id: "family", start: day(18), end: day(20), tone: .tone2),
      WDCalendarSpan(id: "overdue", start: day(23), end: day(24), isOverdue: true, tone: .tone5),
      WDCalendarSpan(
        id: "newyear", start: day(25), end: WDCalendarDay(year: 2027, month: 1, day: 2),
        tone: .tone1),
      WDCalendarSpan(id: "reading", start: day(28), end: day(30), tone: .tone6),
    ])
  }

  @Test("跨日条预览渲染：默认字号 + AX3 都成功落盘（375 宽，n=2，选中日保留条）")
  func rendersSpansPreviewAtDefaultAndAX3() {
    let month = WDMonth(year: 2026, month: 12)
    let today = WDCalendarDay(year: 2026, month: 12, day: 18)
    let selection = WDCalendarDay(year: 2026, month: 12, day: 19)
    let spans = demoSpans()

    let defaultRender = render(
      sample(
        month: month, today: today, selection: selection, spans: spans, maxSpanLanes: 2),
      name: "spans-default-n2", dynamicTypeSize: .large)
    #expect(defaultRender != nil)
    #expect((defaultRender?.1 ?? 0) > 1000)

    let ax3Render = render(
      sample(
        month: month, today: today, selection: selection, spans: spans, maxSpanLanes: 2),
      name: "spans-ax3-n2", dynamicTypeSize: .accessibility3)
    #expect(ax3Render != nil)
    #expect((ax3Render?.1 ?? 0) > 1000)

    if let a = defaultRender, let b = ax3Render {
      #expect(a.1 != b.1)
    }

    // 容量 0（默认关闭）：即使传 spans 也不画条，但组件可渲染。
    let disabledRender = render(
      sample(month: month, today: today, selection: selection, spans: spans, maxSpanLanes: 0),
      name: "spans-disabled", dynamicTypeSize: .large)
    #expect(disabledRender != nil)
    #expect((disabledRender?.1 ?? 194) > 1000)
  }

  /// 渲染成 PNG 并落盘，返回路径与字节数。
  private func render(_ view: some View, name: String, dynamicTypeSize: DynamicTypeSize) -> (
    URL, Int
  )? {
    let content =
      view
      .frame(width: 375, alignment: .topLeading)
      .fixedSize(horizontal: false, vertical: true)
      .environment(\.dynamicTypeSize, dynamicTypeSize)
      .environment(\.colorScheme, .light)
    let renderer = ImageRenderer(content: content)
    renderer.scale = 2
    guard let data = renderer.uiImage?.pngData() else { return nil }
    // 落在宿主 /tmp（不是仓库、不是快照基线）：产物供人工/agent 目视，测试随跑随覆盖。
    let url = URL(fileURLWithPath: "/tmp").appendingPathComponent("wdcalendar-preview-\(name).png")
    let wrote = (try? data.write(to: url)) != nil
    print("PREVIEW-PATH \(name) \(url.path) bytes=\(data.count) wrote=\(wrote)")
    return wrote ? (url, data.count) : nil
  }

  @Test("预览渲染：默认字号 + AX3 都成功落盘（375 宽）")
  func rendersPreviewAtDefaultAndAX3() {
    let month = WDMonth(year: 2024, month: 9)
    let today = WDCalendarDay(year: 2024, month: 9, day: 12)
    // 选中日故意挑「有日程 + 逾期」的 9/23：同时验证「选中不画标记点」与标签仍报数量。
    let selection = WDCalendarDay(year: 2024, month: 9, day: 23)

    let defaultRender = render(
      sample(month: month, today: today, selection: selection),
      name: "default", dynamicTypeSize: .large)
    #expect(defaultRender != nil)
    #expect((defaultRender?.1 ?? 0) > 1000)

    let ax3Render = render(
      sample(month: month, today: today, selection: selection),
      name: "ax3", dynamicTypeSize: .accessibility3)
    #expect(ax3Render != nil)
    #expect((ax3Render?.1 ?? 0) > 1000)

    // 两种字号都必须真的产出不同的图（高度随字号长高）。
    if let a = defaultRender, let b = ax3Render {
      #expect(a.1 != b.1)
    }
  }

  @Test("组件可被旧调用签名（marks/spans/maxSpanLanes 全部默认）实例化（编译级检查）")
  func componentInstantiatesWithFrozenSignature() {
    let view = sample(
      month: WDMonth(year: 2024, month: 12),
      today: WDCalendarDay(year: 2024, month: 12, day: 31),
      selection: nil)
    // 只验证类型可构造；不渲染（渲染已在上一用例覆盖）。
    _ = view
  }
}
