import Testing

@testable import WisdomUI

@MainActor
@Suite("下拉刷新收尾中继（在途不残留）")
struct WDPullRefreshOutcomeDrainTests {
  @Test("代际过期：令牌出栈、结局不交付")
  func staleGenerationDrainsWithoutDelivery() {
    let relay = WDPullRefreshPhaseRelay.push()
    relay.record(.failed)
    let delivered = WDPullRefreshOutcomeDrain.drain(relay: relay, isCurrentGeneration: false)
    #expect(delivered == nil, "过期代际不得交付结局")
    #expect(relay.outcome == nil, "读走即清：同一令牌不得留结局")
    #expect(WDPullRefreshPhaseRelay.inFlightCount == 0, "过期代际也必须出栈（review §2.3 的泄漏路径）")
  }

  @Test("代际最新：交付一次并出栈")
  func currentGenerationDeliversOnce() {
    let relay = WDPullRefreshPhaseRelay.push()
    relay.record(.succeeded)
    #expect(
      WDPullRefreshOutcomeDrain.drain(relay: relay, isCurrentGeneration: true) == .succeeded)
    #expect(relay.takeOutcome() == nil, "同一令牌只交付一次")
    #expect(WDPullRefreshPhaseRelay.inFlightCount == 0)
  }

  @Test("连续多次刷新（含代际被覆盖）后归零")
  func repeatedRefreshesReturnToZero() {
    for _ in 0..<5 {
      let first = WDPullRefreshPhaseRelay.push()
      first.record(.failed)
      let second = WDPullRefreshPhaseRelay.push()
      second.record(.succeeded)
      // 第一轮被第二轮覆盖 ⇒ 过期收尾；随后第二轮正常收尾。
      _ = WDPullRefreshOutcomeDrain.drain(relay: first, isCurrentGeneration: false)
      _ = WDPullRefreshOutcomeDrain.drain(relay: second, isCurrentGeneration: true)
    }
    #expect(WDPullRefreshPhaseRelay.inFlightCount == 0, "在途记录不得随刷新次数累积")
  }

  @Test("仅 push 不取走时在途表增长，取走后归零（计数器本身可信）")
  func counterReflectsLeak() {
    let leaking = WDPullRefreshPhaseRelay.push()
    #expect(WDPullRefreshPhaseRelay.inFlightCount == 1)
    _ = leaking.takeOutcome()
    #expect(WDPullRefreshPhaseRelay.inFlightCount == 0)
  }
}
