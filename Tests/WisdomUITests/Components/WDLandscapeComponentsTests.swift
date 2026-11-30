import SwiftUI
import Testing
import UIKit

@testable import WisdomUI

/// P3 横版组件适配（design iOS 8 组件矩阵；OpenSpec 3.1）。
///
/// 验收口径（task 3.1）：inline 44 / 底部等宽 / sheet ≤ 480 / alert 270 /
/// list pane 限宽 / form ≤ 720 / card 列数 / empty ≤ 240。组件一律**只读**
/// `@Environment(\.wdLayoutMetrics)`，不新增 init 参数、不改 38 组件签名。
@MainActor
@Suite("P3 横版组件适配（8 组件）")
struct WDLandscapeComponentsTests {
  private struct Item: Identifiable {
    let id: String
    let title: String
  }

  private final class WidthBox {
    var width: CGFloat = 0
  }

  private struct WidthProbe: View {
    let box: WidthBox

    var body: some View {
      Color.clear
        .onGeometryChange(for: CGFloat.self) { proxy in
          proxy.size.width
        } action: { width in
          box.width = width
        }
    }
  }

  private static func metrics(width: CGFloat, height: CGFloat) -> WDLayoutMetrics {
    WDLayoutMetrics(
      containerSize: CGSize(width: width, height: height),
      safeAreaInsets: EdgeInsets()
    )
  }

  private static var phoneLandscape: WDLayoutMetrics { metrics(width: 844, height: 390) }
  private static var padLandscape: WDLayoutMetrics { metrics(width: 1024, height: 768) }
  private static var splitView: WDLayoutMetrics { metrics(width: 600, height: 800) }
  private static var phonePortrait: WDLayoutMetrics { metrics(width: 390, height: 800) }

  private static func host<V: View>(_ view: V, size: CGSize, settle: TimeInterval = 0.2) {
    let controller = UIHostingController(rootView: view)
    let window = UIWindow(frame: CGRect(origin: .zero, size: size))
    window.rootViewController = controller
    window.makeKeyAndVisible()
    controller.view.frame = CGRect(origin: .zero, size: size)
    controller.view.setNeedsLayout()
    controller.view.layoutIfNeeded()
    RunLoop.main.run(until: Date(timeIntervalSinceNow: settle))
    window.resignKey()
    window.rootViewController = nil
  }

  // MARK: - 共享限宽（ListSection / FormRow / Card / EmptyState 的 640 / 720 真源）

  @Test("内容限宽：未注入 = 原样；compact 注入 640；expanded 注入 720")
  func contentMaxWidthLimits() {
    func probeWidth(metrics: WDLayoutMetrics?, hostWidth: CGFloat) -> CGFloat {
      let box = WidthBox()
      let base = WidthProbe(box: box)
      let view =
        metrics.map { AnyView(base.modifier(WDContentMaxWidthScope(metrics: $0))) } ?? AnyView(base)
      Self.host(
        view.frame(width: hostWidth, height: 60), size: CGSize(width: hostWidth, height: 60))
      return box.width
    }
    #expect(abs(probeWidth(metrics: Self.padLandscape, hostWidth: 1024) - 720) <= 0.5)
    #expect(abs(probeWidth(metrics: Self.phonePortrait, hostWidth: 1024) - 640) <= 0.5)
    #expect(abs(probeWidth(metrics: nil, hostWidth: 1024) - 1024) <= 0.5)
    #expect(abs(probeWidth(metrics: .portraitCompact, hostWidth: 1024) - 1024) <= 0.5)
  }

  // MARK: - WDNavigationBar

  @Test("WDNavigationBar：横屏 / regular+ 强制内联；竖屏 Compact 沿用调用方 mode")
  func navigationBarResolvedMode() {
    #expect(
      WDNavigationBar.resolvedMode(mode: .largeTitle, metrics: Self.phoneLandscape) == .inline)
    #expect(WDNavigationBar.resolvedMode(mode: .largeTitle, metrics: Self.padLandscape) == .inline)
    #expect(WDNavigationBar.resolvedMode(mode: .largeTitle, metrics: Self.splitView) == .inline)
    #expect(
      WDNavigationBar.resolvedMode(mode: .largeTitle, metrics: Self.phonePortrait) == .largeTitle)
    #expect(WDNavigationBar.resolvedMode(mode: .standard, metrics: .portraitCompact) == .standard)
  }

  @Test("WDNavigationBar：横屏实测栏高 44（inline）；未注入 = 96（旧路径）")
  func navigationBarHeight() {
    func height(metrics: WDLayoutMetrics?) -> CGFloat {
      let bar = WDNavigationBar(title: Text(verbatim: "今天"), mode: .largeTitle)
      let view = metrics.map { AnyView(bar.environment(\.wdLayoutMetrics, $0)) } ?? AnyView(bar)
      let controller = UIHostingController(rootView: view)
      return controller.sizeThatFits(
        in: CGSize(width: 844, height: CGFloat.greatestFiniteMagnitude)
      ).height
    }
    #expect(abs(height(metrics: Self.phoneLandscape) - 44) <= 0.5)
    #expect(abs(height(metrics: Self.padLandscape) - 44) <= 0.5)
    #expect(abs(height(metrics: nil) - 96) <= 0.5)
  }

  // MARK: - WDTabBar

  @Test("WDTabBar：横版恒底部等宽（无侧轨）；2–5 项等分、栏高 ≥ 56")
  func tabBarLayout() {
    #expect(WDTabBar.resolvedLayout(Self.phoneLandscape) == .bottomEqualWidth)
    #expect(WDTabBar.resolvedLayout(Self.padLandscape) == .bottomEqualWidth)

    // 旧路径（无动作位）：每项等分 = 内容宽 / n；公式在动作位路径下先扣固定列 44。
    let contentWidth: CGFloat = 844 - 48
    for count in 2...5 {
      let legacyCell = contentWidth / CGFloat(count)
      #expect(legacyCell > 0)
      #expect(abs(legacyCell * CGFloat(count) - contentWidth) <= 0.001)
      let accessoryCell = WDTabBar.tabWidth(contentWidth: contentWidth, itemCount: count)
      #expect(
        abs(accessoryCell * CGFloat(count) - (contentWidth - WDTabBar.accessorySlot)) <= 0.001)
    }

    let items = (0..<4).map { index in
      WDTabBarItem(id: "\(index)", icon: .home, label: Text(verbatim: "项"))
    }
    let bar = WDTabBar(items: items, selection: .constant("0"))
      .environment(\.wdLayoutMetrics, Self.phoneLandscape)
    let controller = UIHostingController(rootView: bar)
    let height = controller.sizeThatFits(
      in: CGSize(width: 844, height: CGFloat.greatestFiniteMagnitude)
    ).height
    #expect(height >= WDSize.tabbarHeight)
  }

  // MARK: - WDBottomSheet

  @Test("WDBottomSheet：Compact 全宽；Regular/Expanded 居中卡片 ≤ 480")
  func bottomSheetWidths() {
    #expect(
      WDBottomSheetMetrics.panelWidth(containerWidth: 390, metrics: Self.phonePortrait) == 390)
    #expect(
      WDBottomSheetMetrics.panelWidth(containerWidth: 1024, metrics: Self.padLandscape) == 480)
    #expect(WDBottomSheetMetrics.panelWidth(containerWidth: 390, metrics: Self.padLandscape) == 390)
    #expect(Self.padLandscape.sheetMaxWidth == WDSize.sheetMaxWidth)
  }

  // MARK: - WDAlert

  @Test("WDAlert：两档同宽 270，不随容器拉伸")
  func alertWidths() {
    #expect(Self.phonePortrait.alertMaxWidth == 270)
    #expect(Self.padLandscape.alertMaxWidth == 270)
    #expect(WDLayoutMetrics.alertMaxWidthConstant == 270)
  }

  // MARK: - WDListSection / WDListRow

  @Test("WDListSection/WDListRow：分栏 pane 内行宽 ≤ pane；单列限宽 640 / 720")
  func listSectionWidths() {
    let items = [
      Item(id: "1", title: "整理储物间"),
      Item(id: "2", title: "擦窗"),
    ]
    func measuredRowWidth(hostWidth: CGFloat, metrics: WDLayoutMetrics) -> CGFloat {
      let box = WidthBox()
      let section = WDListSection(items: items, header: Text(verbatim: "今天")) { _, _ in
        WidthProbe(box: box)
      }
      Self.host(
        section
          .environment(\.wdLayoutMetrics, metrics)
          .frame(width: hostWidth, height: 300),
        size: CGSize(width: hostWidth, height: 300)
      )
      return box.width
    }
    #expect(measuredRowWidth(hostWidth: 320, metrics: Self.padLandscape) <= 320.5)
    #expect(abs(measuredRowWidth(hostWidth: 1024, metrics: Self.padLandscape) - 720) <= 0.5)
    #expect(abs(measuredRowWidth(hostWidth: 1024, metrics: Self.phonePortrait) - 640) <= 0.5)
  }

  // MARK: - WDCard

  @Test("WDCard：列数由容器宽计算（Regular+ 且每列 ≥ 300 才两列）；媒体最小高 96")
  func cardColumns() {
    #expect(WDCardColumns.count(containerWidth: 390) == 1)
    #expect(WDCardColumns.count(containerWidth: 600) == 1)
    #expect(WDCardColumns.count(containerWidth: 611) == 1)
    #expect(WDCardColumns.count(containerWidth: 612) == 2)
    #expect(WDCardColumns.count(containerWidth: 744) == 2)
    #expect(WDCardColumns.count(containerWidth: 1024) == 2)
    #expect(WDCardColumns.minColumnWidth == 300)
    #expect(WDSize.cardMediaMinHeight == 96)
  }

  // MARK: - WDEmptyState

  @Test("WDEmptyState：文本最大宽 240（与容器宽无关）")
  func emptyStateTextWidth() {
    #expect(WDEmptyState.textMaxWidth == 240)
  }
}
