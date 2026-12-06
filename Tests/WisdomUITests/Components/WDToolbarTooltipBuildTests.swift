import SwiftUI
import Testing

@testable import WisdomUI

/// 「不可见时**不构建**气泡子树」的可断言证据（review 0.2.0 §2.4）。
///
/// 两条用例必须成对看：
///   · `hiddenBuildsNothing` 证明关闭时不构建；
///   · `visibleBuildsBubble` 证明观测点本身有效 —— 否则第一条只是"探针没接线"的假绿。
@MainActor
@Suite("气泡子树：不可见时不构建")
struct WDToolbarTooltipBuildTests {
  /// 捕获气泡构建次数。
  final class Recorder: WDToolbarTooltipBuildSink {
    private(set) var builds = 0
    func bubbleBuilt() { builds += 1 }
  }

  /// 真正驱动一次视图求值 + 渲染；不渲染的话 modifier 的 body 根本不会执行。
  private func render(_ view: some View) {
    let renderer = ImageRenderer(content: view.frame(width: 200, height: 60))
    renderer.scale = 1
    _ = renderer.uiImage
  }

  @Test("isVisible = false：一次都不构建")
  func hiddenBuildsNothing() {
    let recorder = Recorder()
    WDToolbarTooltipBuildProbe.shared.sink = recorder
    defer { WDToolbarTooltipBuildProbe.shared.sink = nil }

    render(Text(verbatim: "按钮").wdToolbarTooltip(text: Text(verbatim: "提示"), isVisible: false))
    #expect(recorder.builds == 0, "不可见时不应构建气泡子树（实测 \(recorder.builds) 次）")
  }

  @Test("isVisible = true：构建（证明观测点有效，上一条不是假绿）")
  func visibleBuildsBubble() {
    let recorder = Recorder()
    WDToolbarTooltipBuildProbe.shared.sink = recorder
    defer { WDToolbarTooltipBuildProbe.shared.sink = nil }

    render(Text(verbatim: "按钮").wdToolbarTooltip(text: Text(verbatim: "提示"), isVisible: true))
    #expect(recorder.builds > 0, "可见时必须构建气泡子树（否则观测点失效）")
  }
}
