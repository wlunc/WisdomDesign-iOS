import SwiftUI
import Testing
import UIKit
@testable import WisdomUI

@MainActor
@Suite("WDStatusSelector（38）")
struct WDStatusSelectorTests {
  private static func png(_ text: Text) -> Data? {
    let renderer = ImageRenderer(
      content: text.frame(width: 260, alignment: .leading).fixedSize(
        horizontal: false, vertical: true))
    renderer.scale = 2
    return renderer.uiImage?.pngData()
  }

  private func options() -> [WDStatusOption] {
    [
      WDStatusOption(
        id: "full", label: Text(verbatim: "充足"), icon: .statusAvailable, tone: .success),
      WDStatusOption(id: "low", label: Text(verbatim: "少量"), icon: .statusLimited, tone: .warning),
      WDStatusOption(
        id: "none", label: Text(verbatim: "没了"), icon: .statusUnavailable, tone: .danger),
    ]
  }

  @Test("tone 全量 case")
  func tones() {
    #expect(WDStatusTone.allCases == [.success, .warning, .danger])
  }

  @Test("option 值语义")
  func optionValue() {
    let a = WDStatusOption(
      id: "full", label: Text(verbatim: "充足"), icon: .statusAvailable, tone: .success)
    let b = WDStatusOption(
      id: "full", label: Text(verbatim: "充足"), icon: .statusAvailable, tone: .success)
    #expect(a == b)
    #expect(a.id == "full")
    #expect(a.tone == .success)
    #expect(a.icon == .statusAvailable)
  }

  @Test("无位置措辞：只读段文字")
  func accessibilityLabelWithoutPosition() {
    let view = WDStatusSelector(
      options: options(),
      selection: .constant("low"),
      label: Text(verbatim: "库存状态")
    )
    #expect(
      Self.png(view.accessibilityLabel(for: options()[1], index: 1))
        == Self.png(Text(verbatim: "少量")))
  }

  @Test("有位置措辞：文字 + 调用方分隔符 + 位置")
  func accessibilityLabelWithPosition() {
    let view = WDStatusSelector(
      options: options(),
      selection: .constant("low"),
      label: Text(verbatim: "库存状态"),
      positionText: { index, count in Text(verbatim: "\(index)/\(count)") },
      positionSeparator: Text(verbatim: "|")
    )
    #expect(
      Self.png(view.accessibilityLabel(for: options()[1], index: 1))
        == Self.png(Text(verbatim: "少量|2/3")))
  }
}
