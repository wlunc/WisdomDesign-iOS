import SwiftUI

/// 标签栏一项（设计 34；值数组 `items`）。
public struct WDTabBarItem: Identifiable, Sendable, Equatable {
  /// 稳定身份。
  public let id: String
  /// 图标语义名。
  public let icon: WDIconName
  /// 标签文案（设计：≤4 个汉字）。
  public let label: Text
  /// 角标（M5 增量：`WDBadgeValue` 的 label/count/dot 三种值形态）；nil = 无角标。
  public let badge: WDBadgeValue?

  /// 构造：身份 + 图标 + 标签 + 可选角标。
  public init(id: String, icon: WDIconName, label: Text, badge: WDBadgeValue? = nil) {
    self.id = id
    self.icon = icon
    self.label = label
    self.badge = badge
  }
}

/// 标签栏（SPEC §2.10-#34；M5）。
///
/// 设计口径（设计 34）：
/// - iOS 悬浮玻璃胶囊：高 **58**（令牌 `size.tab-bar` = **56**，Q3 采用令牌并登记 2pt 差）；
/// - 距左右 16、距底部安全区 8；图标 22（token 最近档 20，差 2pt 登记）；标签 10（token caption2 11）；
/// - 2–5 项等分；未选 `text.tertiary`、选中 `text.brand` + 加粗 + 4pt 圆点；
/// - **浅色悬浮 = `glass-strong`；深色端改不透明表面**（O-13：`WDGlass.resolve` + `surface.card-solid`）；
/// - 角标复用 `WDBadge` 值形态（Q7），不计入无障碍焦点。
///
/// B15 增量（设计 34 §6/§9）：只读 `wdScrollOffsetY`（nil = 不联动，默认路径像素不变）。
/// 向下滚动超过阈值 ⇒ 收起标签行（**无标签胶囊**），向上滚立即展开；选中态与热区不变，
/// 也不新增 init 参数。胶囊高度靠动态字体行盒撑开，标签行只用 `maxHeight` 压到 0，
/// 不使用固定高度、也不裁切（U7/F13）。
///
/// 角色 `tablist`/`tab` 与"第 n 项，共 m 项"（SwiftUI 无对应 trait）差异登记在
/// `docs/M5-EXIT-REPORT.md`。
public struct WDTabBar: View {
  private let items: [WDTabBarItem]
  @Binding private var selection: String
  /// N1 附属动作位（nil = 未配置；旧 init 一律 nil ⇒ 旧路径像素/行为逐帧不变）。
  private let accessory: WDTabBarAccessory?

  @Environment(\.wdColors) private var colors
  @Environment(\.wdAppearance) private var appearance
  @Environment(\.wdEffectsBudget) private var budget
  /// 滚动 offset（B15 接线件；nil = 不联动）。
  @Environment(\.wdScrollOffsetY) private var scrollOffsetY
  /// 只读布局度量（P3 横版：MVP 恒底部等宽、不产侧轨）。
  @Environment(\.wdLayoutMetrics) private var layoutMetrics

  /// 构造：项数组 + 受控选中 id（**签名与行为不变**；D-2 只新增重载）。
  public init(items: [WDTabBarItem], selection: Binding<String>) {
    self.items = items
    self._selection = selection
    self.accessory = nil
  }

  /// 构造（N1 附属动作位；2026-11-29 裁决 D-2 的「新增重载」支路）。
  ///
  /// `accessory` **无默认值**（只新增重载，不给旧 init 追加默认参数 ⇒ 旧 init 的符号与像素都不动）；
  /// `nil` = 未配置动作位，等价于旧 init。
  ///
  /// - Parameters:
  ///   - items: 2–5 个 Tab（设计 34 §5）。
  ///   - selection: 受控选中 id。
  ///   - accessory: 附属动作位（值类型；语义是 button，不是 tab）。
  public init(
    items: [WDTabBarItem],
    selection: Binding<String>,
    accessory: WDTabBarAccessory?
  ) {
    self.items = items
    self._selection = selection
    self.accessory = accessory
  }

  /// 悬浮胶囊 + 等分项目（+ 可选动作位）。
  ///
  /// P3 横版（design iOS 矩阵）：只读 `tabBarLayout`，MVP **恒为底部等宽**（不产侧轨，
  /// 侧轨标【未验证】）；横屏底部安全区由宿主的 `.safeAreaInset` 承担一次（F 键
  /// `insets.strategy.*` 不叠加），组件不再重复加底部内边距。
  public var body: some View {
    tabRow
      .padding(.horizontal, WDSpacing.s3)
      .frame(minHeight: WDSize.tabbarHeight)
      // 滚动收起 = 只让标签行（图标下方那一条）逐项压到 0：胶囊高度与选中标记都不变，
      // 不会把图标一起切掉；不联动时标签行高度恒为原值 ⇒ 像素不变（U7/F13）。
      //
      // **不在这里 `.clipped()`**（B19 修复）：胶囊的 `elevation.2` 阴影画在视图边界之外，
      // 一旦裁切就整条消失（2026-11-20 快照：底边一圈阴影被吃掉，像素差 0.7%）。
      // 收起的裁切已由标签行自己的 `.frame(maxHeight: 0) + .clipped()` 完成。
      .frame(
        maxHeight: Self.isCollapsed(scrollOffsetY: scrollOffsetY) ? Self.collapsedCapsuleLimit : nil
      )
      .background(capsule)
      .padding(.horizontal, WDSpacing.s5)
      .padding(.bottom, WDSpacing.s3)
      .animation(WDMotion.Spring.gentle, value: isCollapsed)
      .accessibilityElement(children: .contain)
      .onAppear {
        assert(
          (Self.minItems...Self.maxItems).contains(items.count),
          "WDTabBar 项目数须为 2–5（设计 34 §5）"
        )
      }
  }

  // MARK: - P3 横版（design iOS 矩阵）

  /// 当前 Tab 栏形态（MVP 只有底部等宽一档；分支保留给后续侧轨 change）。
  private var layout: WDLayoutMetrics.TabBarLayout {
    Self.resolvedLayout(layoutMetrics)
  }

  /// 由 metrics 解析 Tab 栏形态（纯函数，便于单测；不新增公开参数）。
  static func resolvedLayout(_ metrics: WDLayoutMetrics) -> WDLayoutMetrics.TabBarLayout {
    metrics.tabBarLayout
  }

  @ViewBuilder private var tabRow: some View {
    switch layout {
    case .bottomEqualWidth:
      tabRowContent
    }
  }

  // MARK: - Tab 行（+ 动作位）

  /// Tab 行 = 旧路径（像素/语义逐帧不变）或「一行 Tab + 叠加动作位」的新路径。
  ///
  /// 新路径的语义结构（T3 唯一可行形态，证据 `iOS/.review-temp/n1-a11y-proto/REPORT.md`）：
  /// 胶囊容器 `.contain` → 内层 **tab 组容器** `.contain`（n 个 Tab）+ **同级**动作位 Button。
  /// 硬前提是视觉仍为**一行**：n 个等分 Tab 中留一个 44pt 槽位，动作位叠加到槽位上 ——
  /// 不是左右两组 HStack（会出两个容器、把「共 m 项」拆坏），也不是把动作位插成第 n+1 个子元素。
  @ViewBuilder private var tabRowContent: some View {
    if let accessory {
      HStack(spacing: 0) {
        slotSpacedTabs(
          slotIndex: Self.resolvedSlotIndex(accessory.slotIndex, itemCount: items.count))
      }
      // tab 组容器（动作位**不**进这里）。
      .accessibilityElement(children: .contain)
      .overlay { accessoryOverlay(accessory) }
    } else {
      HStack(spacing: 0) {
        ForEach(items) { item in
          tabButton(item)
        }
      }
    }
  }

  /// n 个等分 Tab + 第 k 槽位的 44pt 间隔（间隔只是几何占位，不是无障碍元素）。
  @ViewBuilder private func slotSpacedTabs(slotIndex: Int) -> some View {
    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
      if index == slotIndex {
        // 只占横向槽位：`Color` 是弹性视图，不给 `height: 0` 会在非滚动容器里吸收竖向余量（栏变高）。
        Color.clear.frame(width: Self.accessorySlot, height: 0)
      }
      tabButton(item)
    }
    if slotIndex == items.count {
      Color.clear.frame(width: Self.accessorySlot, height: 0)
    }
  }

  /// 动作位叠加到第 k 槽位（列宽 × 栏内高；圆底垂直居中；**不参与** B15 收缩与展开动画）。
  ///
  /// `GeometryReader` 只做定位（不包内容、不改布局流）：槽位中心 = k 个 Tab 宽 + 半个槽位宽。
  /// **x 一律按 leading 量测**（`slotIndex` 的"左侧 Tab 数"在 RTL 下仍按逻辑顺序解释，docs/15 §11.7）：
  /// SwiftUI 在 RTL 下会镜像 `.position` 的 x（2026-11-29 实测：RTL 子树里 x 从 leading 边量起），
  /// 因此这里**不手工镜像**，否则会镜像两次。
  /// 动作位自身不占布局宽度 ⇒ Tab 宽度仍 = (内容宽 − 44) / n（设计 34 §6）。
  private func accessoryOverlay(_ accessory: WDTabBarAccessory) -> some View {
    GeometryReader { proxy in
      WDTabBarAccessoryButton(accessory: accessory, rowHeight: proxy.size.height)
        .position(
          x: Self.accessoryCenterX(
            rowWidth: proxy.size.width,
            itemCount: items.count,
            slotIndex: Self.resolvedSlotIndex(accessory.slotIndex, itemCount: items.count)
          ),
          y: proxy.size.height / Self.half
        )
    }
  }

  // MARK: - 项目

  private func tabButton(_ item: WDTabBarItem) -> some View {
    let isSelected = item.id == selection
    let badgeText = item.badge?.accessibilityText
    return Button {
      guard !isSelected else { return }
      selection = item.id
      WDHaptics.shared.play(.toggle, budget: budget)
    } label: {
      VStack(spacing: WDSpacing.s1) {
        ZStack(alignment: .topTrailing) {
          WDIcon(icon: item.icon, size: .md)
            .foregroundStyle(isSelected ? colors.textBrand : colors.textTertiary)
          if let badge = item.badge {
            WDBadge(value: badge)
              .offset(x: Self.badgeOffsetX, y: -Self.badgeOffsetY)
          }
        }
        item.label
          .wdFont(WDType.caption2)
          .wdLineBox(WDType.caption2)
          .fontWeight(isSelected ? .semibold : .medium)
          .foregroundStyle(isSelected ? colors.textBrand : colors.textTertiary)
          .lineLimit(Self.labelLineLimit)
          // 收起时标签行压到 0：只压高度（maxHeight），宽度不动 ⇒ 标签位仍然占位、不裁字（U7）。
          .frame(maxHeight: isCollapsed ? 0 : nil)
          .clipped()
        Circle()
          .fill(isSelected ? colors.textBrand : Color.clear)
          .frame(width: Self.selectionDot, height: Self.selectionDot)
      }
      .frame(maxWidth: .infinity, minHeight: WDSize.tabbarHeight)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    // B17：显式挂标签。此前只靠子视图合成，收起态标签被压到 0 时读屏拿不到稳定名称；
    // 标签文案由调用方给（L-B），库内不拼任何字。
    .accessibilityLabel(item.label)
    // B18：角标并入宿主朗读（设计 34 §10；`WDBadge` 自身 `accessibilityHidden`，不独立进焦点）。
    // 值文案原样透传调用方的 `Text`/计数数字，库内不拼分隔符（与 `WDListRow` 同口径）。
    .modifier(WDTabBarBadgeValue(value: badgeText))
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }

  // MARK: - 背景

  private var capsule: some View {
    Capsule()
      .fill(containerFill)
      .overlay(Capsule().stroke(colors.borderHairline, lineWidth: 1))
      .overlay(topHighlight)
      .wdShadow(WDElevation.e2)
  }

  /// 浅色玻璃强档；深色端由 `WDGlass.resolve` 返回 `opaque`，改用实底（O-13）。
  private var containerFill: Color {
    switch WDGlass.resolve(
      textLevel: .secondary,
      appearance: appearance,
      capabilities: WDGlassCapabilities(supportsGlass: Self.runtimeSupportsGlass()),
      budget: budget,
      level: .thick
    ) {
    case .glass: return colors.surfaceGlass
    case .glassStrong: return colors.surfaceGlassStrong
    case .opaque: return colors.surfaceCardSolid
    }
  }

  @ViewBuilder private var topHighlight: some View {
    if appearance.colorScheme == .dark {
      LinearGradient(
        colors: [colors.borderGlassTop, Color.clear],
        startPoint: .top,
        endPoint: .bottom
      )
      .clipShape(Capsule())
      .allowsHitTesting(false)
    }
  }

  // MARK: - 滚动联动（B15，纯函数便于单测）

  /// 是否收起标签行：向下滚动 offset 超过阈值 ⇒ 收起；回到阈值以内（含负值回弹）⇒ 展开。
  ///
  /// 阈值取一条标签行的安全占用（行盒 13 + 选中圆点 4）。
  static func isCollapsed(scrollOffsetY: CGFloat?) -> Bool {
    guard let scrollOffsetY else { return false }
    return scrollOffsetY > collapseThreshold
  }

  private var isCollapsed: Bool {
    Self.isCollapsed(scrollOffsetY: scrollOffsetY)
  }

  /// 动作位落位的槽位下标（设计 34 §6 / docs/15 §6.1）：缺省 `floor(n/2)`，越界夹取到 0…n。
  ///
  /// 语义 = **动作位左侧的 Tab 数**（逻辑顺序，不是视觉格序号）；RTL 下解释不变（镜像由布局方向负责）。
  static func resolvedSlotIndex(_ slotIndex: Int?, itemCount: Int) -> Int {
    let fallback = max(itemCount, 1) / 2  // wd-structure-check:disable R7 — floor(n/2)
    return min(max(slotIndex ?? fallback, 0), max(itemCount, 0))
  }

  /// Tab 宽公式（设计 34 §6）：动作位是**固定列**，n 个 Tab 在剩余宽度里等分。
  ///
  /// `contentWidth` = 胶囊内容宽（iOS = 屏宽 − 2×space.5 − 2×space.3 = W − 48）。
  /// 例：320 / n=5 ⇒ (320 − 48 − 44) / 5 = **45.6**（与设计矩阵 §7.3 一致）。
  static func tabWidth(contentWidth: CGFloat, itemCount: Int) -> CGFloat {
    let count = max(itemCount, 1)
    return max(contentWidth - Self.accessorySlot, 0) / CGFloat(count)
  }

  /// 动作位中心 x（局部坐标，**从 leading 边量起**）：槽位中心 = k 个 Tab 宽 + 半个槽位宽。
  ///
  /// RTL 由 SwiftUI 的 `.position` 自己镜像（见 `accessoryOverlay` 注释），本函数不区分方向。
  static func accessoryCenterX(
    rowWidth: CGFloat, itemCount: Int, slotIndex: Int
  ) -> CGFloat {
    Self.tabWidth(contentWidth: rowWidth, itemCount: itemCount) * CGFloat(slotIndex)
      + Self.accessorySlot / Self.half
  }

  /// 运行时是否支持玻璃（iOS 26+；DF-10 默认执行项 = 17–25 纯色降级）。
  private static func runtimeSupportsGlass() -> Bool {
    if #available(iOS 26.0, *) { return true }
    return false
  }

  /// 项目数下限 2（设计 34 §5）。
  private static let minItems = 2  // wd-structure-check:disable R7 — 设计
  /// 项目数上限 5（设计 34 §5）。
  private static let maxItems = 5  // wd-structure-check:disable R7 — 设计
  /// 标签允许 2 行（U7；§2.10 矩阵的文本策略）。
  private static let labelLineLimit = 2  // wd-structure-check:disable R7 — 设计 34 §6 的两行上限
  /// 选中圆点 4pt（设计 34 §5）。
  private static let selectionDot: CGFloat = 4  // wd-structure-check:disable R7 — 设计值
  /// 角标横向偏移 10（设计未给值，取默认）。
  private static let badgeOffsetX: CGFloat = 10  // wd-structure-check:disable R7 — 设计未给值
  /// 角标纵向偏移 6（设计未给值，取默认）。
  private static let badgeOffsetY: CGFloat = 6  // wd-structure-check:disable R7 — 设计未给值
  /// 收起阈值 = 一条标签行的安全占用 17（caption2 行盒 13 + 选中圆点 4），
  /// 设计 34 §6 只写「滚动时可收缩」，未给阈值 ⇒ 取"滚过一行文字就不碍事"的档。
  private static let collapseThreshold: CGFloat = 17  // wd-structure-check:disable R7 — 设计未给值
  /// 收起态胶囊的高度上限 = 令牌 56（只挡标签行，图标与圆点在 56 内的上部，不被切）。
  private static let collapsedCapsuleLimit: CGFloat = WDSize.tabbarHeight
  /// 动作位列宽 = 44（设计 34 §3「附属动作位列宽 iOS 44」；与 `size.touch-target-min-ios` 同值）。
  static let accessorySlot: CGFloat = 44  // wd-structure-check:disable R7 — 设计 34 §3
  /// 二分之一（槽位中心与垂直居中的换算分母）。
  private static let half: CGFloat = 2  // wd-structure-check:disable R7 — 换算分母
}

/// 角标并入宿主朗读（设计 34 §10）：有角标时给整项挂 `accessibilityValue`。
///
/// 没有角标（或角标是纯装饰圆点）⇒ 什么都不加，读屏行为与 B18 之前逐字一致。
private struct WDTabBarBadgeValue: ViewModifier {
  let value: Text?

  @ViewBuilder func body(content: Content) -> some View {
    if let value {
      content.accessibilityValue(value)
    } else {
      content
    }
  }
}
