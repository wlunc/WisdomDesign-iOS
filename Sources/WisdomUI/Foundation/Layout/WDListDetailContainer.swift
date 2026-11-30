import SwiftUI

/// 分栏形态（与 Page Spec 1.2 的 `layout.layoutVariant` 取值一一对应；design D3/D7）。
///
/// 退化必须**显式**：宿主按 Page Spec 的 `adaptiveRules` 传 `.single`；容器只做单向
/// （`.listDetail → .single`），**不会**把 `.single` 升级成两栏，也不会把两栏压窄。
public enum WDListDetailVariant: String, CaseIterable, Sendable, Equatable {
  /// 单列（显式退化后的形态；只显示 list，detail 由宿主导航呈现）。
  case single
  /// list + detail 两栏（容器宽 ≥ 840 时生效；不足 840 按规则退化为单列）。
  case listDetail
}

/// 分栏布局的纯判定（无 SwiftUI 依赖的可测内核）。
enum WDListDetailLayout {
  /// 分栏阈值（设计 `09-layout.md` §5.5.2：容器总宽 ≥ 840；**不是 U 令牌**）。
  static let splitMinWidth: CGFloat = 840  // wd-structure-check:disable R7 — 设计 §5.5.2 阈值
  /// detail pane 最小宽（设计 `09-layout.md` §5.5.2：detail ≥ 480；**不是 U 令牌**）。
  static let detailMinWidth: CGFloat = 480  // wd-structure-check:disable R7 — 设计 §5.5.2 detail 最小宽

  /// 判定结果：单列，或两栏（list 固定宽 + detail 剩余宽）。
  enum PaneLayout: Equatable {
    /// 单列：只显示 list。
    case single
    /// 两栏：list 宽 `paneWidth`，detail 宽 `detailWidth`（≥ 480）。
    case split(paneWidth: CGFloat, detailWidth: CGFloat)
  }

  /// 由 metrics + 规格声明的 variant 判定 pane 布局。
  ///
  /// - Parameters:
  ///   - metrics: 容器实测度量（唯一宽度真源）。
  ///   - variant: Page Spec 声明的形态；`.single` 恒单列（显式退化）。
  static func resolve(metrics: WDLayoutMetrics, variant: WDListDetailVariant) -> PaneLayout {
    guard variant == .listDetail else { return .single }
    guard metrics.containerWidth >= splitMinWidth else { return .single }
    let pane = clampPaneWidth(metrics.paneWidth)
    let detailWidth = metrics.containerWidth - pane
    guard detailWidth >= detailMinWidth else { return .single }
    return .split(paneWidth: pane, detailWidth: detailWidth)
  }

  /// list pane 宽夹到令牌区间 `pane.listWidth.min…max`（320…360）。
  static func clampPaneWidth(_ width: CGFloat) -> CGFloat {
    min(max(width, WDResponsiveTokens.PaneListWidth.min), WDResponsiveTokens.PaneListWidth.max)
  }
}

/// 只读分栏容器原语（**不是 38 canonical 组件**；design D7）。
///
/// 职责边界：
/// - **唯一宽度真源**：容器内只用一次 `onGeometryChange`（iOS 16+ 的单值重载）量容器宽，
///   两个 pane 不再各自量宽，也**不用** `GeometryReader` 包内容；
/// - **pane 布局**：容器宽 ≥ 840 且 `variant == .listDetail` 时两栏（list 320–360、
///   detail 剩余且 ≥ 480），否则单列；
/// - **受控选中 + 回调**：`selection` 由宿主持有（`Binding`），容器只读；变化时通过
///   `onSelectionChange` 通知宿主；
/// - **空详情插槽**：两栏且未选中时渲染 `emptyDetail`（不留白、不自动跳页）。
///
/// **不负责**：导航、push、返回清空选中、状态恢复——这些由宿主按 Page Spec 与自己的
/// 导航栈处理（design D7）。单列时只显示 list，detail 由宿主导航呈现。
public struct WDListDetailContainer<
  ID: Hashable, ListContent: View, DetailContent: View, EmptyDetail: View
>: View {
  private let variant: WDListDetailVariant
  @Binding private var selection: ID?
  private let onSelectionChange: ((ID?) -> Void)?
  private let list: () -> ListContent
  private let detail: (ID) -> DetailContent
  private let emptyDetail: () -> EmptyDetail

  /// 容器实测度量（首帧 = 默认竖屏 Compact，`onGeometryChange` 一次布局后更新）。
  @State private var metrics: WDLayoutMetrics = .portraitCompact

  /// 构造：受控选中 + 分栏形态 + 三个内容插槽。
  ///
  /// - Parameters:
  ///   - variant: Page Spec 1.2 的 `layoutVariant` 裁决；缺省 `.listDetail`（按宽度规则分栏）。
  ///   - selection: 宿主持有的受控选中（`nil` = 未选中 → 两栏时显示空详情）。
  ///   - onSelectionChange: 选中变化回调（只通知，不导航）；缺省不回调。
  ///   - list: 列表插槽（分栏时固定为 list pane 宽；单列时占满）。
  ///   - detail: 详情插槽（仅在两栏且已选中时渲染）。
  ///   - emptyDetail: 空详情插槽（仅在两栏且未选中时渲染）。
  public init(
    variant: WDListDetailVariant = .listDetail,
    selection: Binding<ID?>,
    onSelectionChange: ((ID?) -> Void)? = nil,
    @ViewBuilder list: @escaping () -> ListContent,
    @ViewBuilder detail: @escaping (ID) -> DetailContent,
    @ViewBuilder emptyDetail: @escaping () -> EmptyDetail
  ) {
    self.variant = variant
    self._selection = selection
    self.onSelectionChange = onSelectionChange
    self.list = list
    self.detail = detail
    self.emptyDetail = emptyDetail
  }

  /// 视图体：先按 metrics 判定 pane 布局，再把同一份 metrics 注入子树（唯一宽度真源）。
  public var body: some View {
    panes
      .modifier(WDLayoutMetricsModifier(onMetricsChange: { metrics = $0 }))
      .onChange(of: selection) { _, newValue in
        onSelectionChange?(newValue)
      }
  }

  /// 单列 / 两栏两种 pane 布局。
  @ViewBuilder
  private var panes: some View {
    switch WDListDetailLayout.resolve(metrics: metrics, variant: variant) {
    case .single:
      list()
        .frame(maxWidth: .infinity, alignment: .leading)
    case let .split(paneWidth, _):
      HStack(spacing: 0) {
        list()
          .frame(width: paneWidth, alignment: .leading)
        detailPane
          .frame(maxWidth: .infinity, alignment: .topLeading)
      }
    }
  }

  /// 两栏的 detail 侧：有选中渲染详情，未选中渲染空详情插槽。
  @ViewBuilder
  private var detailPane: some View {
    if let selected = selection {
      detail(selected)
    } else {
      emptyDetail()
    }
  }
}
