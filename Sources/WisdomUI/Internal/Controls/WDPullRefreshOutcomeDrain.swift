import Foundation

/// 下拉刷新收尾时"取结局"的唯一入口（内部；零 `public`）。
///
/// **顺序就是语义**：必须**先** `takeOutcome()`（读走即清，并把自己从在途表移除），
/// **再**判断代际是否仍是最新。反过来（先判代际、过期就早退）会让令牌连同结局永久
/// 留在静态在途表里 —— 这正是 review 0.2.0 §2.3 的泄漏路径。
@MainActor
enum WDPullRefreshOutcomeDrain {
  /// 取走本次结局。
  ///
  /// - Parameters:
  ///   - relay: 本次刷新的令牌。
  ///   - isCurrentGeneration: 该次刷新是否仍是最新一代。
  /// - Returns: 代际最新时返回结局；代际已过期时返回 `nil`（结局丢弃，但**令牌已出栈**）。
  static func drain(
    relay: WDPullRefreshPhaseRelay,
    isCurrentGeneration: Bool
  ) -> WDPullRefreshOutcome? {
    let recorded = relay.takeOutcome()
    guard isCurrentGeneration else { return nil }
    return recorded
  }
}
