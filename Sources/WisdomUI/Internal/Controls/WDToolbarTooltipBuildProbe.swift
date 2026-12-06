import Foundation

/// 提示气泡子树"被构建"的观测点（内部；零 `public`）。
///
/// **为什么需要它**：`WDToolbarTooltipAnchor` 在 `isVisible == false` 时应当**完全不构建**
/// 气泡子树（review 0.2.0 §2.4）。这件事在公开 API 下不可观测 —— 只能从"子树是否被求值"
/// 侧面证明，所以照 `WDHaptics` 的 sink 注入先例加一个可替换的观测点。
///
/// **成本**：未注入 sink 时走空实现（一次指针调用），且只在气泡可见（长按）时才触发。
@MainActor
protocol WDToolbarTooltipBuildSink: AnyObject {
  /// 气泡子树被构建了一次。
  func bubbleBuilt()
}

/// 默认空实现：没有注入时不记任何东西。
@MainActor
final class WDNullTooltipBuildSink: WDToolbarTooltipBuildSink {
  func bubbleBuilt() {}
}

/// 观测点网关。
@MainActor
final class WDToolbarTooltipBuildProbe {
  /// 进程内单例（`static let`，不是可变静态状态 ⇒ 不触 R13a）。
  static let shared = WDToolbarTooltipBuildProbe()

  /// 可注入 sink；`nil` = 空实现。
  var sink: (any WDToolbarTooltipBuildSink)?

  private let nullSink = WDNullTooltipBuildSink()

  private init() {}

  /// 记一次气泡构建。
  func recordBubbleBuild() {
    (sink ?? nullSink).bubbleBuilt()
  }
}
