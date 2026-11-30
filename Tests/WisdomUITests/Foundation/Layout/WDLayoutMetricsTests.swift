import SwiftUI
import Testing
import UIKit

@testable import WisdomUI

/// 布局度量（WDLayoutMetrics）：默认竖屏 Compact、容器宽推导、注入与派生字段。
@MainActor
@Suite("布局度量（WDLayoutMetrics）")
struct WDLayoutMetricsTests {
  /// 环境探针（记录子树读到的 metrics）。
  private final class Probe {
    var latest: WDLayoutMetrics?
    var history: [WDLayoutMetrics] = []
  }

  private struct ProbeView: View {
    @Environment(\.wdLayoutMetrics) private var metrics
    let probe: Probe

    var body: some View {
      probe.latest = metrics
      probe.history.append(metrics)
      return Color.clear
    }
  }

  /// 把视图挂进固定尺寸的离屏窗口并跑一次布局 + runloop（`onGeometryChange` 的回调时机）。
  private static func host<V: View>(_ view: V, size: CGSize, settle: TimeInterval = 0.15) {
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

  @Test("未注入时默认 = 竖屏 Compact（旧 1.1 页面像素不变）")
  func defaultsToPortraitCompact() {
    #expect(WDLayoutMetrics.portraitCompact.widthClass == .compact)
    #expect(WDLayoutMetrics.portraitCompact.orientation == .portrait)
    #expect(WDLayoutMetrics.portraitCompact.containerWidth == 0)
    #expect(
      WDLayoutMetrics.portraitCompact.contentMaxWidth == WDResponsiveTokens.ContentMaxWidth.compact)
    #expect(
      WDLayoutMetrics.portraitCompact.paneWidth == WDResponsiveTokens.PaneListWidth.defaultWidth)
    #expect(WDLayoutMetrics.portraitCompact.navTitleMode == .callerDefault)
    #expect(WDLayoutMetrics.portraitCompact.tabBarLayout == .bottomEqualWidth)
    #expect(WDLayoutMetrics.portraitCompact.sheetMaxWidth == WDSize.sheetMaxWidth)
    #expect(WDLayoutMetrics.portraitCompact.alertMaxWidth == WDLayoutMetrics.alertMaxWidthConstant)
    #expect(WDLayoutMetrics.portraitCompact.safeAreaHorizontal == 0)
    #expect(WDLayoutMetrics.portraitCompact.safeAreaBottom == 0)

    let probe = Probe()
    Self.host(ProbeView(probe: probe), size: CGSize(width: 390, height: 800))
    #expect(probe.latest == .portraitCompact)
  }

  @Test("竖屏 390：Compact / portrait / 内容最大宽 640 / 不强制内联")
  func portraitCompactDerivation() {
    let metrics = WDLayoutMetrics(
      containerSize: CGSize(width: 390, height: 800),
      safeAreaInsets: EdgeInsets()
    )
    #expect(metrics.widthClass == .compact)
    #expect(metrics.orientation == .portrait)
    #expect(metrics.containerWidth == 390)
    #expect(metrics.contentMaxWidth == 640)
    #expect(metrics.navTitleMode == .callerDefault)
  }

  @Test("分屏 600：Regular（按容器实测宽，不按设备型号）")
  func splitViewRegularDerivation() {
    let metrics = WDLayoutMetrics(
      containerSize: CGSize(width: 600, height: 800),
      safeAreaInsets: EdgeInsets()
    )
    #expect(metrics.widthClass == .regular)
    #expect(metrics.orientation == .portrait)
    #expect(metrics.contentMaxWidth == WDResponsiveTokens.ContentMaxWidth.compact)
    #expect(metrics.navTitleMode == .inline)
  }

  @Test("横屏 844×390：Expanded / landscape / 内容最大宽 720 / 强制内联")
  func landscapeExpandedDerivation() {
    let metrics = WDLayoutMetrics(
      containerSize: CGSize(width: 844, height: 390),
      safeAreaInsets: EdgeInsets()
    )
    #expect(metrics.widthClass == .expanded)
    #expect(metrics.orientation == .landscape)
    #expect(metrics.contentMaxWidth == WDResponsiveTokens.ContentMaxWidth.expanded)
    #expect(metrics.navTitleMode == .inline)
  }

  @Test("安全区：横向取较大一侧、底部按边；其余派生字段取令牌")
  func safeAreaAndTokenFields() {
    let metrics = WDLayoutMetrics(
      containerSize: CGSize(width: 1024, height: 768),
      safeAreaInsets: EdgeInsets(top: 0, leading: 44, bottom: 34, trailing: 0)
    )
    #expect(metrics.safeAreaHorizontal == 44)
    #expect(metrics.safeAreaBottom == 34)
    #expect(metrics.paneWidth == 320)
    #expect(metrics.sheetMaxWidth == 480)
    #expect(metrics.alertMaxWidth == 270)
    #expect(metrics.tabBarLayout == .bottomEqualWidth)
  }

  @Test("注入：WDLayoutMetricsScope 用 onGeometryChange 单值重载，竖/横/分屏三档都更新")
  func geometryInjectionUpdatesMetrics() {
    let compact = Probe()
    Self.host(
      ProbeView(probe: compact)
        .modifier(WDLayoutMetricsScope())
        .frame(width: 390, height: 800),
      size: CGSize(width: 390, height: 800)
    )
    #expect(compact.latest?.widthClass == .compact)
    #expect(compact.latest?.orientation == .portrait)
    #expect(abs((compact.latest?.containerWidth ?? 0) - 390) <= 0.5)

    let split = Probe()
    Self.host(
      ProbeView(probe: split)
        .modifier(WDLayoutMetricsScope())
        .frame(width: 600, height: 800),
      size: CGSize(width: 600, height: 800)
    )
    #expect(split.latest?.widthClass == .regular)
    #expect(abs((split.latest?.containerWidth ?? 0) - 600) <= 0.5)

    let landscape = Probe()
    Self.host(
      ProbeView(probe: landscape)
        .modifier(WDLayoutMetricsScope())
        .frame(width: 844, height: 390),
      size: CGSize(width: 844, height: 390)
    )
    #expect(landscape.latest?.widthClass == .expanded)
    #expect(landscape.latest?.orientation == .landscape)
    #expect(abs((landscape.latest?.containerWidth ?? 0) - 844) <= 0.5)
  }
}
