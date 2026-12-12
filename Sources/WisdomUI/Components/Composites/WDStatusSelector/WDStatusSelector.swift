import SwiftUI

/// 状态色调（38；与 status / status-soft 令牌一一对应）。
///
/// 只表达语义，不承载具体色值；与 WDBadgeVariant 的 success/warning/danger 做映射断言。
public enum WDStatusTone: String, CaseIterable, Sendable, Equatable {
  /// 充足 / 可用。
  case success
  /// 少量 / 受限。
  case warning
  /// 没了 / 不可用。
  case danger
}

/// 状态选择器的一项（38；值数组 options）。
public struct WDStatusOption: Identifiable, Sendable, Equatable {
  /// 稳定身份。
  public let id: String
  /// 段文字（调用方给，库内零文案）。
  public let label: Text
  /// 形状不同的状态图标。
  public let icon: WDIconName
  /// 语义色调。
  public let tone: WDStatusTone

  /// 构造：身份 + 文字 + 图标 + 色调。
  public init(id: String, label: Text, icon: WDIconName, tone: WDStatusTone) {
    self.id = id
    self.label = label
    self.icon = icon
    self.tone = tone
  }
}

/// 状态选择器（设计 38；M7）。
///
/// 设计口径（设计 38 §2–§10）：
/// - 容器 fill.field、视觉高 32（内边距 3）、radius.full；2–4 段等分，单段最小宽 56；
/// - 选中段 = status-soft.<tone> 底 + status.<tone> 图标 + text.on-soft 文字 600；
///   未选段 = 透明底 + text.tertiary 图标 + text.secondary 文字 500；
/// - 每段直接可点，点已选项不重复回调；不做拖动、不做滑动指示块；
/// - 触控热区 ≥44（视觉 32，上下透明扩展）；图标锁死 16（WDIconSize.sm，设计稿 14 就近取令牌）；
/// - 组标签必填；位置措辞由调用方注入；每段独立焦点，不被父级 combine 合并；
/// - 禁用整体 40%；语义色不上玻璃，宿主需要时先垫 surface.card-solid。
public struct WDStatusSelector: View {
  private let options: [WDStatusOption]
  @Binding private var selection: String
  private let label: Text
  private let positionText: ((Int, Int) -> Text)?
  private let positionSeparator: Text

  @Environment(\.wdColors) private var colors
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.wdEffectsBudget) private var budget

  /// 构造：选项 + 受控选中 id + 组标签 + 可选位置措辞。
  public init(
    options: [WDStatusOption],
    selection: Binding<String>,
    label: Text,
    positionText: ((Int, Int) -> Text)? = nil,
    // 默认空串 = 库内零标点（R21 豁免只在本行）。
    positionSeparator: Text = Text(verbatim: "")  // wd-structure-check:disable R21 — 默认为空串
  ) {
    self.options = options
    self._selection = selection
    self.label = label
    self.positionText = positionText
    self.positionSeparator = positionSeparator
  }

  /// 容器 + 等分段落。
  public var body: some View {
    ZStack {
      // 视觉容器：32 高；外层热区 44，不改变视觉高度。
      Capsule()
        .fill(colors.fillField)
        .frame(height: Self.containerHeight)
        .accessibilityHidden(true)

      WDStatusSelectorLayout(
        count: options.count,
        minSegmentWidth: Self.minSegmentWidth,
        padding: Self.containerPadding,
        height: WDSize.touchTargetMin
      ) {
        ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
          segment(option, index: index)
        }
      }
    }
    .frame(minHeight: WDSize.touchTargetMin)
    .disabled(!isEnabled)
    .opacity(isEnabled ? 1 : disabledOpacity)
    .animation(.easeOut(duration: WDMotion.Duration.fast), value: selection)
    .accessibilityElement(children: .contain)
    .accessibilityLabel(label)
    .onAppear {
      if !(Self.minOptions...Self.maxOptions).contains(options.count) {
        WDLog.warning("WDStatusSelector 选项数须为 2–4（设计 38 §3）")
      }
    }
  }

  // MARK: - 段

  @ViewBuilder private func segment(_ option: WDStatusOption, index: Int) -> some View {
    let isSelected = option.id == selection
    Button {
      commit(option)
    } label: {
      ZStack {
        if isSelected {
          Capsule()
            .fill(softFill(option.tone))
            .padding(.vertical, Self.selectedInset)
            .accessibilityHidden(true)
        }
        HStack(spacing: WDSpacing.s2) {
          WDIcon(icon: option.icon, size: .sm)
            .foregroundStyle(isSelected ? toneColor(option.tone) : colors.textTertiary)
          option.label
            .wdFont(WDType.footnote)
            .wdLineBox(WDType.footnote)
            .fontWeight(isSelected ? .semibold : .medium)
            .foregroundStyle(isSelected ? colors.textOnSoft : colors.textSecondary)
            .lineLimit(1)
        }
      }
      .frame(maxWidth: .infinity, minHeight: WDSize.touchTargetMin)
      .contentShape(Rectangle())
    }
    .buttonStyle(WDStatusPressStyle())
    .accessibilityLabel(accessibilityLabel(for: option, index: index))
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }

  // MARK: - 交互

  /// 唯一提交路径：点未选项写 binding + 轻触觉；点已选项不重复。
  private func commit(_ option: WDStatusOption) {
    guard isEnabled, option.id != selection else { return }
    selection = option.id
    WDHaptics.shared.play(.toggle, budget: budget)
  }

  // MARK: - 无障碍

  /// 段的位置朗读标签：位置措辞与分隔符都由调用方给（库内零标点）。
  func accessibilityLabel(for option: WDStatusOption, index: Int) -> Text {
    guard let positionText else { return option.label }
    let position = positionText(index + 1, options.count)
    return WDSemantics.positional(
      label: option.label,
      positionText: position,
      separator: positionSeparator
    )
  }

  // MARK: - 颜色

  private func softFill(_ tone: WDStatusTone) -> Color {
    switch tone {
    case .success: return colors.statusSoftSuccess
    case .warning: return colors.statusSoftWarning
    case .danger: return colors.statusSoftDanger
    }
  }

  private func toneColor(_ tone: WDStatusTone) -> Color {
    switch tone {
    case .success: return colors.statusSuccess
    case .warning: return colors.statusWarning
    case .danger: return colors.statusDanger
    }
  }

  /// 禁用态整体不透明度（state.disabled.alpha = 40，百分数换算）。
  private var disabledOpacity: CGFloat {
    WDState.disabledAlpha / Self.percentScale
  }

  // MARK: - 设计值（令牌无对应键；逐条绑定理由）

  /// 容器视觉高 32（设计 38 §3）。
  private static let containerHeight: CGFloat = 32  // wd-structure-check:disable R7 — 设计值
  /// 容器内边距 3（设计 38 §3）。
  private static let containerPadding: CGFloat = 3  // wd-structure-check:disable R7 — 设计值
  /// 选中段上下内缩 9：44 热区 − 18（选中视觉）= 26（设计 38 §3）。
  private static let selectedInset: CGFloat = 9  // wd-structure-check:disable R7 — 设计值
  /// 单段最小宽 56（设计 38 §3）。
  private static let minSegmentWidth: CGFloat = 56  // wd-structure-check:disable R7 — 设计值
  /// 选项数下限 2（设计 38 §3）。
  private static let minOptions = 2  // wd-structure-check:disable R7 — 设计
  /// 选项数上限 4（设计 38 §3）。
  private static let maxOptions = 4  // wd-structure-check:disable R7 — 设计
  /// 百分数换算的分母。
  private static let percentScale: CGFloat = 100  // wd-structure-check:disable R7 — 百分数
}

/// 状态选择器布局：按内容算最小宽，按可用宽等分；最小宽用于 accessory 的 fixedSize 场景。
private struct WDStatusSelectorLayout: Layout {
  let count: Int
  let minSegmentWidth: CGFloat
  let padding: CGFloat
  let height: CGFloat

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let contentWidth = subviews.reduce(CGFloat(0)) { partial, subview in
      partial + max(minSegmentWidth, subview.sizeThatFits(.unspecified).width)
    }
    let minimum = contentWidth + padding * 2  // wd-structure-check:disable R7 — 左右内边距
    let width = max(proposal.width ?? minimum, minimum)
    return CGSize(width: width, height: height)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    guard count > 0, subviews.count >= count else { return }
    let available = max(bounds.width - padding * 2, 0)  // wd-structure-check:disable R7 — 左右内边距
    let segmentWidth = available / CGFloat(count)
    for index in 0..<count {
      subviews[index].place(
        at: CGPoint(x: bounds.minX + padding + segmentWidth * CGFloat(index), y: bounds.minY),
        proposal: ProposedViewSize(width: segmentWidth, height: bounds.height)
      )
    }
  }
}

/// 按下时内容降到 70% 不透明度（设计 38 §5）。
private struct WDStatusPressStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .opacity(configuration.isPressed ? 0.7 : 1)  // wd-structure-check:disable R7 — 设计值
      .animation(.easeOut(duration: WDMotion.Duration.instant), value: configuration.isPressed)
  }
}
