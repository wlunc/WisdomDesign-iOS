import SwiftUI

/// 月历动效的口径（设计 39 §9 / `redesign/wdcalendar/56-motion-restore-spec.md`）：**纯逻辑**，便于单测；渲染在视图层。
///
/// 令牌全部取自 `WDMotion`（不新造数值）：
/// - 切月：`motion.duration.fast`（160ms）；Reduce Motion → `motion.duration.reduced`（150ms）
/// - 选中：`motion.spring.snappy`（response 0.28 / damping 0.82）
/// - 按下：`motion.duration.instant`（100ms）+ `motion.component.press-scale`（0.97）
enum WDCalendarMonthMotion {
  /// 切月分支（由 **month 的变化方向** 决定，不看点了哪个箭头）。
  enum MonthBranch: Equatable, Sendable {
    /// 相邻月（月差绝对值 = 1）：位移；`forward` = 下一月（新内容自右侧进入、旧内容向左退出）。
    case slide(forward: Bool)
    /// 非相邻（月差绝对值 > 1）：只交叉淡化，不位移（含「今天」跳远月、跨年）。
    case fade
    /// 同月（月差 0）：不产生过渡。
    case none
  }

  /// 月差（新 − 旧），跨年按实际月数算。
  static func monthDelta(from old: WDMonth, to new: WDMonth) -> Int {
    let monthsPerYear = 12  // wd-structure-check:disable R7 — 公历一年 12 个月
    return (new.year - old.year) * monthsPerYear + (new.month - old.month)
  }

  /// 切月分支：口径 ① 相邻位移 / ② 非相邻淡化 / 同月不动。
  static func branch(from old: WDMonth, to new: WDMonth) -> MonthBranch {
    switch monthDelta(from: old, to: new) {
    case 1: return .slide(forward: true)
    case -1: return .slide(forward: false)
    case 0: return .none
    default: return .fade
    }
  }

  /// 切月时长：Reduce Motion → reduced；否则 fast。
  static func monthDuration(reduceMotion: Bool) -> Double {
    reduceMotion ? WDMotion.Duration.reduced : WDMotion.Duration.fast
  }

  /// 切月动画（Reduce Motion 只交叉淡化、无位移）。
  static func monthAnimation(reduceMotion: Bool) -> Animation {
    .easeOut(duration: monthDuration(reduceMotion: reduceMotion))
  }

  /// 切月的**实际生效**效果（含 Reduce Motion 衰减）：可判等，供单测（`AnyTransition` 不可判等）。
  enum Effect: Equatable, Sendable {
    /// 不产生过渡。
    case none
    /// 只交叉淡化。
    case fade
    /// 相邻月位移。
    case slide(forward: Bool)
  }

  /// Reduce Motion 衰减：位移 → 淡化；同月仍为不动。
  static func effect(for branch: MonthBranch, reduceMotion: Bool) -> Effect {
    if reduceMotion {
      switch branch {
      case .none: return .none
      case .slide, .fade: return .fade
      }
    }
    switch branch {
    case .slide(let forward): return .slide(forward: forward)
    case .fade: return .fade
    case .none: return .none
    }
  }

  /// 切月过渡：相邻位移（不对称：插入/移除各取方向）；非相邻与 Reduce Motion → 交叉淡化；同月 → 恒等。
  static func transition(for branch: MonthBranch, reduceMotion: Bool) -> AnyTransition {
    switch effect(for: branch, reduceMotion: reduceMotion) {
    case .slide(let forward):
      return forward
        ? .asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading))
        : .asymmetric(insertion: .move(edge: .leading), removal: .move(edge: .trailing))
    case .fade:
      return .opacity
    case .none:
      return .identity
    }
  }

  /// 选中入场触发条件：**只在某格「从非选中变为选中」时**触发（58 号 R-1：入場弹入，不再是脉冲）。
  ///
  /// 旧格（变为未选中）不缩放；同格重复点不触发；切月后 selection 保留但未换格也不触发。
  static func selectionEntry(from old: WDCalendarDay?, to new: WDCalendarDay?) -> WDCalendarDay? {
    guard let new, new != old else { return nil }
    return new
  }

  /// 选中入场的起点缩放（R-1 统一口径：**0.9 → 1.0** 入场弹入，与 Android 一致）。
  ///
  /// 为什么不是 1.05 的脉冲：1.05 会超出静态选中圆（AX3 49.57 → 52.05，距单元边仅 0.76pt；
  /// Android 2.0 44 → 46.2 距 48 仅 0.9pt），且 0.5s 回落会造出「非静态」时段；语义是入场不是脉冲。
  static let selectionEntryStartScale: CGFloat = 0.9  // wd-structure-check:disable R7 — R-1 入场起点
  /// 入场动画结束后清掉变换的等待（spring response 0.28，取 `motion.duration.slower` 兜底）。
  static let selectionEntrySettle: Double = WDMotion.Duration.slower

  /// 按下缩放（`motion.component.press-scale` = 0.97，与 `WDButton` / `WDTabBar` 同口径）；Reduce Motion → 不缩放。
  static let pressScale: CGFloat = 0.97  // wd-structure-check:disable R7 — 设计 39 §9 按下缩放
  /// Reduce Motion 下取消按下缩放。
  static func pressScale(reduceMotion: Bool) -> CGFloat {
    reduceMotion ? 1 : pressScale
  }
  /// 按下动画（`motion.duration.instant`）。
  static var pressAnimation: Animation {
    .easeOut(duration: WDMotion.Duration.instant)
  }
}

/// 月历单元的按下反馈：缩放 0.97 / instant；Reduce Motion 取消缩放（不位移）。
struct WDCalendarCellPressStyle: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  /// 注意：静态渲染**不能**挂 `scaleEffect(1)` —— 它会给每格加一层变换，抗锯齿变化会让既有基线漂
  /// （实测 0.2%，正卡在容忍线上）。所以只在真按下时才施加缩放。
  @ViewBuilder func makeBody(configuration: Configuration) -> some View {
    if configuration.isPressed, !reduceMotion {
      configuration.label
        .scaleEffect(WDCalendarMonthMotion.pressScale)
        .animation(WDCalendarMonthMotion.pressAnimation, value: configuration.isPressed)
    } else {
      configuration.label
    }
  }
}
