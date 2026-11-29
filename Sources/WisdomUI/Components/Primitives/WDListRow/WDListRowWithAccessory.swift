import SwiftUI

/// 带行尾 accessory 的列表行（设计 18-A；M7）。
///
/// 与 WDListRow 的区别：
/// - 行尾不是封闭的 trailing 枚举，而是一个**可独立操作**的 accessory（本版只服务 WDStatusSelector）；
/// - 外层 `.accessibilityElement(children: .contain)`，形成**两个焦点**：文字区 + accessory；
/// - 行 action 只覆盖文字区（leading + 标题/副标题），不覆盖 accessory；
/// - 44/60 行内横排；AX3/窄屏用 `ViewThatFits` 改为纵排（文字在上、accessory 第二行）；
/// - 行背景 / 选中条 / 分隔线仍由行容器绘制；accessory 不自绘卡片。
public struct WDListRowWithAccessory<Accessory: View>: View {
  private let title: Text
  private let subtitle: Text?
  private let leading: WDListRowLeading
  private let isSelected: Bool
  private let swipeAction: WDListRowSwipeAction
  private let showsSeparator: Bool
  private let action: (() -> Void)?
  private let accessory: Accessory

  @Environment(\.wdColors) private var colors
  @Environment(\.wdDensity) private var density
  @Environment(\.wdEffectsBudget) private var budget
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  /// 构造：文字/前导/行状态 + 一个 accessory。
  public init(
    title: Text,
    subtitle: Text? = nil,
    leading: WDListRowLeading = .none,
    isSelected: Bool = false,
    swipeAction: WDListRowSwipeAction = .none,
    showsSeparator: Bool = true,
    action: (() -> Void)? = nil,
    @ViewBuilder accessory: () -> Accessory
  ) {
    self.title = title
    self.subtitle = subtitle
    self.leading = leading
    self.isSelected = isSelected
    self.swipeAction = swipeAction
    self.showsSeparator = showsSeparator
    self.action = action
    self.accessory = accessory()
  }

  /// 横排优先；放不下（AX3/窄屏）→ 纵排。
  public var body: some View {
    Group {
      if dynamicTypeSize.isAccessibilitySize {
        verticalLayout
      } else {
        ViewThatFits(in: .horizontal) {
          horizontalLayout
          verticalLayout
        }
      }
    }
    .padding(.horizontal, WDSpacing.s5)
    .frame(minHeight: rowHeight, alignment: .leading)
    .background(rowBackground)
    .overlay(alignment: .leading) { selectionBar }
    .overlay(alignment: .bottom) { separatorView }
    .accessibilityElement(children: .contain)
    .modifier(WDListRowWithAccessorySwipe(swipe: swipeAction))
    .modifier(WDListRowWithAccessoryCustomAction(swipe: swipeAction))
  }

  // MARK: - 布局

  private var horizontalLayout: some View {
    HStack(spacing: WDSpacing.s4) {
      textArea
        .frame(minWidth: RowAccessoryMetrics.textMinWidth, maxWidth: .infinity, alignment: .leading)
      accessory
        .frame(width: RowAccessoryMetrics.accessoryIdealWidth)
        .accessibilityElement(children: .contain)
    }
  }

  private var verticalLayout: some View {
    VStack(alignment: .leading, spacing: WDSpacing.s3) {
      textArea
      accessory
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
  }

  // MARK: - 文字区

  @ViewBuilder private var textArea: some View {
    if let action {
      Button {
        WDHaptics.shared.play(.press, budget: budget)
        action()
      } label: {
        textContent.contentShape(Rectangle())
      }
      .buttonStyle(WDListRowWithAccessoryButtonStyle())
      .accessibilityAddTraits(isSelected ? .isSelected : [])
    } else {
      textContent
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
  }

  private var textContent: some View {
    HStack(spacing: WDSpacing.s4) {
      leadingView
      VStack(alignment: .leading, spacing: WDSpacing.s1) {
        titleView
        if let subtitle {
          subtitleView(subtitle)
        }
      }
    }
    .frame(minHeight: WDSize.touchTargetMin, alignment: .leading)
    .accessibilityElement(children: .combine)
  }

  @ViewBuilder private var leadingView: some View {
    switch leading {
    case .none:
      EmptyView()
    case .icon(let icon):
      RoundedRectangle(cornerRadius: WDRadius.sm, style: .continuous)
        .fill(colors.surfaceTint)
        .frame(width: RowAccessoryMetrics.leadingBase, height: RowAccessoryMetrics.leadingBase)
        .overlay {
          WDIcon(icon: icon, size: .md)
            .foregroundStyle(colors.textOnSoft)
        }
    case .avatar(let value):
      WDAvatar(value: value)
    case .checkbox:
      WDCheckboxBox(isChecked: isSelected)
    case .selectionIndicator:
      selectionIndicatorView
    }
  }

  private var selectionIndicatorView: some View {
    Circle()
      .stroke(colors.borderHairlineStrong, lineWidth: 1)
      .frame(width: RowAccessoryMetrics.indicatorSize, height: RowAccessoryMetrics.indicatorSize)
      .overlay {
        if isSelected {
          Circle()
            .fill(colors.textBrand)
            .frame(
              width: RowAccessoryMetrics.indicatorInner, height: RowAccessoryMetrics.indicatorInner)
        }
      }
  }

  private var titleView: some View {
    title
      .wdFont(WDType.subheadline)
      .wdLineBox(WDType.subheadline)
      .foregroundStyle(colors.textPrimary)
      .lineLimit(1)
  }

  private func subtitleView(_ subtitle: Text) -> some View {
    subtitle
      .wdFont(WDType.caption1)
      .wdLineBox(WDType.caption1)
      .foregroundStyle(colors.textSecondary)
      .lineLimit(1)
  }

  // MARK: - 行高 / 状态

  /// 行高 = max(密度下限, 单行 44 / 双行 60)；accessory 不触发 76 档。
  private var rowHeight: CGFloat {
    let slots = subtitle == nil ? WDSize.rowHeightCompact : WDSize.rowHeightComfortable
    return max(density.rowMinHeight, slots)
  }

  private var rowBackground: Color {
    isSelected ? colors.surfaceTint : Color.clear
  }

  @ViewBuilder private var selectionBar: some View {
    if isSelected {
      Rectangle()
        .fill(colors.textBrand)
        .frame(width: RowAccessoryMetrics.selectionBarWidth)
    }
  }

  @ViewBuilder private var separatorView: some View {
    if showsSeparator {
      Rectangle()
        .fill(colors.borderHairline)
        .frame(height: 1)
        .padding(.leading, separatorInset)
    }
  }

  private var separatorInset: CGFloat {
    switch leading {
    case .none: return WDSpacing.s5
    default: return WDSpacing.s5 + RowAccessoryMetrics.leadingBase + WDSpacing.s4
    }
  }

}

/// 行变体的设计值（泛型类型不能持有 static stored property）。
private enum RowAccessoryMetrics {
  /// 3 段 selector 的理想宽 174（设计 18-A §3）。
  static let accessoryIdealWidth: CGFloat = 174  // wd-structure-check:disable R7 — 设计值
  /// 文字区最小宽 120（设计 18-A §3）。
  static let textMinWidth: CGFloat = 120  // wd-structure-check:disable R7 — 设计值
  /// 图标底座边长 34（继承 18）。
  static let leadingBase: CGFloat = 34  // wd-structure-check:disable R7 — 设计值
  /// 单选指示圆点直径 20（继承 18）。
  static let indicatorSize: CGFloat = 20  // wd-structure-check:disable R7 — 设计值
  /// 单选指示内点 10（继承 18）。
  static let indicatorInner: CGFloat = 10  // wd-structure-check:disable R7 — 设计值
  /// 选中态左侧品牌条 3（继承 18）。
  static let selectionBarWidth: CGFloat = 3  // wd-structure-check:disable R7 — 设计值
}

/// 按下反馈：文字区 fill.pressed（100ms；继承 18）。
private struct WDListRowWithAccessoryButtonStyle: ButtonStyle {
  @Environment(\.wdColors) private var colors

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .background(configuration.isPressed ? colors.fillPressed : Color.clear)
      .animation(.easeOut(duration: WDMotion.Duration.instant), value: configuration.isPressed)
  }
}

/// 左滑删除（继承 18；只在 List/ForEach 内生效）。
private struct WDListRowWithAccessorySwipe: ViewModifier {
  let swipe: WDListRowSwipeAction

  @ViewBuilder func body(content: Content) -> some View {
    if case .delete(let title, let onDelete) = swipe {
      content.swipeActions(edge: .trailing, allowsFullSwipe: true) {
        Button(role: .destructive, action: onDelete) { title }
      }
    } else {
      content
    }
  }
}

/// 删除的无障碍快捷方式（继承 18）。
private struct WDListRowWithAccessoryCustomAction: ViewModifier {
  let swipe: WDListRowSwipeAction

  @ViewBuilder func body(content: Content) -> some View {
    if case .delete(let title, let onDelete) = swipe {
      content.accessibilityAction(named: title) { onDelete() }
    } else {
      content
    }
  }
}
