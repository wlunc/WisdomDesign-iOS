import SwiftUI

/// 标签栏附属动作位（设计 34 §6/§10；N1 动作位；**值类型** —— 2026-11-29 裁决 D-2）。
///
/// 语义口径（`docs/15-tabbar-accessory.md` §11.1–§11.2）：
/// - 语义树里与 tab 组**同级**（胶囊容器 → 一个 tab 组容器 + 同级按钮），**不计入**「第 n 项，共 m 项」；
/// - **不是 tab**：不挂 `selected`、不改变 `selection`，读「<label>，按钮」；
/// - 禁用**不隐藏**：仍在无障碍树，读「<label>，不可用」，不可激活、无触觉。
///
/// 视觉口径（同文件 §5/§7/§8）：44 实心圆（`text.brand` 实底）+ 24 图标
/// （浅色 `text.on-dark` / 深色 `text.on-light-primary`）；无可见文字、无角标、无阴影、无 loading、永不选中。
///
/// 与既有 `init(items:selection:)` 的关系（D-2 = **新增重载**、旧 init 一字不改）：
/// 只在 `init(items:selection:accessory:)` 里传入；`nil` = 未配置，旧路径像素与行为逐帧不变。
///
/// 焦点归还（关闭面板后焦点回到动作位，`docs/15` §11.6）**不在库内实现**：面板由调用方拥有，
/// 归还时机也只有调用方知道（本类型不持有面板、不做 presenter）。
@MainActor
public struct WDTabBarAccessory {
  /// 图标语义名（`WDIconName`；语义为「创建 / 记录 / 捕捉」类，不与栏内任何 Tab 图标重复）。
  public let icon: WDIconName
  /// 读屏标签（库内零文案，由调用方给：2–6 字动词短语；**必填** —— 缺名即读屏不可用）。
  public let label: Text
  /// 动作位**左侧**的 Tab 数（0…n；`nil` = 缺省 `floor(n/2)`；越界由组件夹取到 0…n）。
  public let slotIndex: Int?
  /// 可用性（缺省 `true`；禁用不隐藏：保留位置与可读性，读「不可用」）。
  public let isEnabled: Bool
  /// 单一动作（**不得**改变 `selection`：不切页、不重置导航栈、不滚动内容）。
  public let action: () -> Void

  /// 构造（`label` 必填；`slotIndex` 缺省 = 栏中点、越界夹取；`isEnabled` 缺省 = 可用）。
  public init(
    icon: WDIconName,
    label: Text,
    slotIndex: Int? = nil,
    isEnabled: Bool = true,
    action: @escaping () -> Void
  ) {
    self.icon = icon
    self.label = label
    self.slotIndex = slotIndex
    self.isEnabled = isEnabled
    self.action = action
  }
}

/// 动作位按钮（内部；视觉/动效/语义按 `docs/15` §5/§8/§10/§11 落地）。
///
/// 结构上它是 **tab 行的 sibling**：`WDTabBar` 用 `overlay` 把它叠到 44pt 槽位，
/// 因此它**不在** tab 组容器内（T3 证据：`iOS/.review-temp/n1-a11y-proto/REPORT.md`）。
struct WDTabBarAccessoryButton: View {
  /// 配置值。
  let accessory: WDTabBarAccessory
  /// 栏内高（热区 = 列宽 × 栏内高；视觉圆 44 垂直居中，`docs/15` §7.7）。
  let rowHeight: CGFloat

  @Environment(\.wdColors) private var colors
  @Environment(\.wdEffectsBudget) private var budget
  @Environment(\.colorScheme) private var colorScheme
  /// 读屏焦点落点（B18 口径：聚焦光环只在读屏聚焦时出现）。
  @State private var focusTarget: WDFocusRingTarget?

  var body: some View {
    WDAccessibilityFocusHost(focused: $focusTarget, target: .single) { button }
  }

  private var button: some View {
    Button {
      // 禁用走 `.disabled`（读屏读「不可用」）；这里再守一道，避免任何路径穿透执行。
      guard accessory.isEnabled else { return }
      WDHaptics.shared.play(.press, budget: budget)
      accessory.action()
    } label: {
      ZStack {
        Circle()
          .fill(colors.textBrand)
          .frame(width: Self.slotWidth, height: Self.slotWidth)
        WDIcon(icon: accessory.icon, size: .lg)
          .foregroundStyle(iconColor)
      }
      // 热区 = 列宽 × 栏内高（视觉圆 44 居中；不侵入相邻 Tab：列宽 = 槽位宽）。
      .frame(width: Self.slotWidth, height: rowHeight)
      .contentShape(Rectangle())
    }
    .buttonStyle(WDTabBarAccessoryPressStyle())
    .wdFocusRing(Circle(), isPresented: focusTarget != nil && accessory.isEnabled)
    // 禁用不隐藏（设计 34 §8）：留在无障碍树，读「不可用」，不可激活。
    .disabled(!accessory.isEnabled)
    .opacity(accessory.isEnabled ? 1 : Self.disabledOpacity)
    .accessibilityLabel(accessory.label)
  }

  /// 图标色：浅色 `text.on-dark`（白）/ 深色 `text.on-light-primary`（深墨）。
  ///
  /// 与 `WDIconButton.filled` 同口径（F17：`gradient.mid` + 白在浅端仅 2.51:1，不达 3:1）。
  private var iconColor: Color {
    colorScheme == .dark ? colors.textOnLightPrimary : colors.textOnDark
  }

  /// 动作位列宽 = 44（设计 34 §3 的「附属动作位列宽 iOS 44」）。
  private static let slotWidth: CGFloat = WDTabBar.accessorySlot

  /// 禁用整体 40%（`state.disabled.alpha`）。
  private static let disabledOpacity: CGFloat = WDState.disabledAlpha / Self.percentScale

  /// 百分数换算分母。
  private static let percentScale: CGFloat = 100  // wd-structure-check:disable R7 — 百分数
}

/// 动作位按下态（`docs/15` §8/§10）。
///
/// 默认：缩放 0.97 / 100ms（`motion.duration.instant`）；
/// 减弱动态：**取消缩放**、改 150ms 亮度 96%（`state.pressed.brightness`，`motion.duration.reduced`），不位移。
private struct WDTabBarAccessoryPressStyle: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .scaleEffect(scale(isPressed: configuration.isPressed))
      .brightness(brightness(isPressed: configuration.isPressed))
      .animation(animation, value: configuration.isPressed)
  }

  /// 按下缩放（减弱动态不位移）。
  private func scale(isPressed: Bool) -> CGFloat {
    isPressed && !reduceMotion ? Self.pressedScale : 1
  }

  /// 减弱动态的替代信号：亮度 96%（差值 −4%），不位移。
  private func brightness(isPressed: Bool) -> Double {
    isPressed && reduceMotion ? Self.pressedBrightnessDelta : 0
  }

  private var animation: Animation {
    .easeOut(duration: reduceMotion ? WDMotion.Duration.reduced : WDMotion.Duration.instant)
  }

  /// 按下缩放 0.97（设计 34 §9）。
  private static let pressedScale: CGFloat = 0.97  // wd-structure-check:disable R7 — 设计 34 §9
  /// 亮度差 = `state.pressed.brightness` 96% − 100% = −4%。
  private static let pressedBrightnessDelta: Double =
    Double(WDState.pressedBrightness) / Self.percentScale - 1
  /// 百分数换算分母。
  private static let percentScale: Double = 100  // wd-structure-check:disable R7 — 百分数
}
