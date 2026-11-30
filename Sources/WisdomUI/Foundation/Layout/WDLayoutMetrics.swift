import SwiftUI

/// 只读布局度量（design D5）：**唯一宽度真源 = 容器实测宽**。
///
/// 字段口径见 design D5 与设计 `09-layout.md` §5.5：
/// 组件只读本值，**不得**写 Environment、**不得**新增默认参数、**不得**再读屏幕宽 /
/// `horizontalSizeClass` / `WindowSizeClass` 做第二次判断。
///
/// 写入入口只有 `Foundation/Theme/WDEnvironment.swift` 的 `WDLayoutMetricsScope`
/// （R18：写入口唯一；组件内不得调用）。未注入时 = `portraitCompact`（竖屏 Compact），
/// 因此旧的 1.1 页面像素不变（design「风险：metrics 注入缺失」）。
public struct WDLayoutMetrics: Sendable, Equatable {
  /// 容器方向（由容器实测宽高比推导；不是设备方向）。
  public enum Orientation: String, CaseIterable, Sendable, Equatable {
    /// 竖屏（容器宽 ≤ 高）。
    case portrait
    /// 横屏（容器宽 > 高）。
    case landscape
  }

  /// 导航标题形态（P3 的 `WDNavigationBar` 消费）。
  public enum NavTitleMode: String, CaseIterable, Sendable, Equatable {
    /// 不强制：沿用调用方传入的 mode（竖屏 Compact 保留大标题）。
    case callerDefault
    /// 强制内联 44：横屏或 widthClass ≥ regular（设计 §5.1/§5.5.1）。
    case inline
  }

  /// Tab 栏形态（P3 的 `WDTabBar` 消费）。
  public enum TabBarLayout: String, CaseIterable, Sendable, Equatable {
    /// 底部等宽（MVP 唯一形态；不产出侧轨，侧轨标【未验证】）。
    case bottomEqualWidth
  }

  /// 容器尺寸类别（按容器实测宽解析，见 `WDSizeClass.resolve(containerWidth:)`）。
  public let widthClass: WDSizeClass
  /// 容器方向。
  public let orientation: Orientation
  /// 容器实测宽（pt；未注入时为 0）。
  public let containerWidth: CGFloat
  /// 内容最大宽（pt）：compact / regular = 640，expanded = 720（U 令牌 `content.maxWidth.*`）。
  public let contentMaxWidth: CGFloat
  /// list pane 宽（pt）：令牌 `pane.listWidth.default` = 320，夹在 320…360。
  ///
  /// 单列时该值不参与布局（列表按 `contentMaxWidth` 限宽）；分栏时由
  /// `WDListDetailContainer` 用作 list 列宽。
  public let paneWidth: CGFloat
  /// 导航标题形态。
  public let navTitleMode: NavTitleMode
  /// Tab 栏形态。
  public let tabBarLayout: TabBarLayout
  /// Sheet 最大宽（pt；令牌 `size.sheet.max-width` = 480）。
  public let sheetMaxWidth: CGFloat
  /// Alert 定宽（pt；F 键 `alert.maxWidth` = 270，不进共享 U 令牌）。
  public let alertMaxWidth: CGFloat
  /// 横向安全区（pt；取 leading / trailing 的较大一侧，每侧各自只承担一次）。
  public let safeAreaHorizontal: CGFloat
  /// 底部安全区（pt）。
  public let safeAreaBottom: CGFloat

  /// 未注入时的默认值：**竖屏 Compact**（design D10 的「metrics 注入缺失」风险项）。
  public static let portraitCompact = WDLayoutMetrics(
    containerSize: .zero,
    safeAreaInsets: EdgeInsets()
  )

  /// 由容器实测尺寸与安全区推导（Foundation 适配层内部使用；测试可 `@testable` 注入）。
  ///
  /// - Parameters:
  ///   - containerSize: 容器实测尺寸（`onGeometryChange` 单值重载给出的 `proxy.size`）。
  ///   - safeAreaInsets: 容器安全区（`proxy.safeAreaInsets`）。
  init(containerSize: CGSize, safeAreaInsets: EdgeInsets) {
    let width = max(containerSize.width, 0)
    let resolvedClass = WDSizeClass.resolve(containerWidth: width)
    self.widthClass = resolvedClass
    self.orientation = containerSize.width > containerSize.height ? .landscape : .portrait
    self.containerWidth = width
    self.contentMaxWidth =
      resolvedClass == .expanded
      ? WDResponsiveTokens.ContentMaxWidth.expanded
      : WDResponsiveTokens.ContentMaxWidth.compact
    self.paneWidth = min(
      max(WDResponsiveTokens.PaneListWidth.defaultWidth, WDResponsiveTokens.PaneListWidth.min),
      WDResponsiveTokens.PaneListWidth.max
    )
    self.navTitleMode =
      (self.orientation == .landscape || resolvedClass != .compact) ? .inline : .callerDefault
    self.tabBarLayout = .bottomEqualWidth
    self.sheetMaxWidth = WDSize.sheetMaxWidth
    self.alertMaxWidth = Self.alertMaxWidthConstant
    self.safeAreaHorizontal = max(safeAreaInsets.leading, safeAreaInsets.trailing)
    self.safeAreaBottom = max(safeAreaInsets.bottom, 0)
  }

  /// F 键 `alert.maxWidth` = 270（设计 §5.5.6：平台常量，不进共享 U 令牌）。
  static let alertMaxWidthConstant: CGFloat = 270  // wd-structure-check:disable R7 — F 键定宽

  /// 是否由适配层实测注入（默认值 `containerWidth == 0` = 未注入）。
  ///
  /// 组件用它保护旧路径：未注入 ⇒ 不套新布局（1.1 页面像素逐字节不变，design D10）。
  var isMeasured: Bool { containerWidth > 0 }
}
