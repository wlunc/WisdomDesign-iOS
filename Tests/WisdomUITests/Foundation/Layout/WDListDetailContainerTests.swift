import SwiftUI
import Testing
import UIKit

@testable import WisdomUI

/// 分栏容器（WDListDetailContainer）：纯判定内核 + 宿主渲染行为 + 受控选中回调。
@MainActor
@Suite("分栏容器（WDListDetailContainer）")
struct WDListDetailContainerTests {
  /// 渲染探针：记录各插槽是否被渲染、回调、子树读到的 metrics。
  private final class Probe {
    var width: CGFloat = 0
    var listRenders = 0
    var detailIDs: [String] = []
    var emptyRenders = 0
    var callbacks: [String?] = []
    var childMetrics: WDLayoutMetrics?
  }

  private struct ChildMetricsProbe: View {
    @Environment(\.wdLayoutMetrics) private var metrics
    let probe: Probe

    var body: some View {
      probe.childMetrics = metrics
      return Color.clear
    }
  }

  private struct Harness: View {
    @State private var selection: String?
    let probe: Probe
    let variant: WDListDetailVariant
    let width: CGFloat

    init(selection: String?, variant: WDListDetailVariant, width: CGFloat, probe: Probe) {
      _selection = State(initialValue: selection)
      self.variant = variant
      self.width = width
      self.probe = probe
    }

    var body: some View {
      WDListDetailContainer(
        variant: variant,
        selection: $selection,
        onSelectionChange: { probe.callbacks.append($0) }
      ) {
        ChildMetricsProbe(probe: probe)
          .onAppear { probe.listRenders += 1 }
      } detail: { id in
        Text(verbatim: "detail")
          .onAppear { probe.detailIDs.append(id) }
      } emptyDetail: {
        Text(verbatim: "empty")
          .onAppear { probe.emptyRenders += 1 }
      }
      .frame(width: width, height: 640)
    }
  }

  private struct CallbackHarness: View {
    @State private var selection: String?
    let probe: Probe

    var body: some View {
      WDListDetailContainer(
        selection: $selection,
        onSelectionChange: { probe.callbacks.append($0) }
      ) {
        Text(verbatim: "list")
      } detail: { _ in
        Text(verbatim: "detail")
      } emptyDetail: {
        Text(verbatim: "empty")
      }
      .frame(width: 1024, height: 640)
      .task {
        selection = "b"
      }
    }
  }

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

  private static func metrics(width: CGFloat, height: CGFloat = 800) -> WDLayoutMetrics {
    WDLayoutMetrics(
      containerSize: CGSize(width: width, height: height),
      safeAreaInsets: EdgeInsets()
    )
  }

  @Test("阈值：≥840 两栏（list 320 / detail ≥480），<840 单列")
  func splitThreshold() {
    #expect(
      WDListDetailLayout.resolve(metrics: Self.metrics(width: 840), variant: .listDetail)
        == .split(paneWidth: 320, detailWidth: 520)
    )
    #expect(
      WDListDetailLayout.resolve(metrics: Self.metrics(width: 1024), variant: .listDetail)
        == .split(paneWidth: 320, detailWidth: 704)
    )
    #expect(
      WDListDetailLayout.resolve(metrics: Self.metrics(width: 839), variant: .listDetail) == .single
    )
    #expect(
      WDListDetailLayout.resolve(metrics: Self.metrics(width: 820), variant: .listDetail) == .single
    )
    #expect(
      WDListDetailLayout.resolve(metrics: Self.metrics(width: 390), variant: .listDetail) == .single
    )
  }

  @Test("显式退化：variant=.single 恒单列（宽容器也不升级为两栏）")
  func explicitSingleNeverUpgrades() {
    #expect(
      WDListDetailLayout.resolve(metrics: Self.metrics(width: 1024), variant: .single) == .single)
    #expect(
      WDListDetailLayout.resolve(metrics: Self.metrics(width: 390), variant: .single) == .single)
  }

  @Test("list pane 宽夹到令牌区间 320…360")
  func paneWidthClamping() {
    #expect(WDListDetailLayout.clampPaneWidth(300) == 320)
    #expect(WDListDetailLayout.clampPaneWidth(320) == 320)
    #expect(WDListDetailLayout.clampPaneWidth(360) == 360)
    #expect(WDListDetailLayout.clampPaneWidth(400) == 360)
  }

  @Test("分栏 + 未选中：渲染空详情插槽，不渲染 detail")
  func splitWithoutSelectionShowsEmptyDetail() {
    let probe = Probe()
    probe.width = 1024
    Self.host(
      Harness(selection: nil, variant: .listDetail, width: 1024, probe: probe),
      size: CGSize(width: 1024, height: 640)
    )
    #expect(probe.emptyRenders > 0)
    #expect(probe.detailIDs.isEmpty)
    #expect(probe.childMetrics?.widthClass == .expanded)
    #expect(probe.childMetrics?.containerWidth == 1024)
  }

  @Test("分栏 + 已选中：渲染 detail(id)，不渲染空详情")
  func splitWithSelectionShowsDetail() {
    let probe = Probe()
    probe.width = 1024
    Self.host(
      Harness(selection: "b", variant: .listDetail, width: 1024, probe: probe),
      size: CGSize(width: 1024, height: 640)
    )
    #expect(probe.detailIDs == ["b"])
    #expect(probe.emptyRenders == 0)
    #expect(probe.childMetrics?.widthClass == .expanded)
  }

  @Test("不足 840：单列只显示 list（detail 由宿主导航，不隐式展示）")
  func narrowShowsListOnly() {
    let probe = Probe()
    probe.width = 820
    Self.host(
      Harness(selection: "b", variant: .listDetail, width: 820, probe: probe),
      size: CGSize(width: 820, height: 640)
    )
    #expect(probe.listRenders > 0)
    #expect(probe.detailIDs.isEmpty)
    #expect(probe.emptyRenders == 0)
    #expect(probe.childMetrics?.widthClass == .expanded)
  }

  @Test("显式退化 variant=.single：宽容器也单列（不渲染 detail / 空详情）")
  func explicitSingleRendersListOnly() {
    let probe = Probe()
    probe.width = 1024
    Self.host(
      Harness(selection: "b", variant: .single, width: 1024, probe: probe),
      size: CGSize(width: 1024, height: 640)
    )
    #expect(probe.listRenders > 0)
    #expect(probe.detailIDs.isEmpty)
    #expect(probe.emptyRenders == 0)
  }

  @Test("受控选中回调：selection 变化只通知宿主（不导航）")
  func selectionCallback() {
    let probe = Probe()
    Self.host(
      CallbackHarness(probe: probe),
      size: CGSize(width: 1024, height: 640),
      settle: 0.3
    )
    #expect(probe.callbacks == ["b"])
  }
}
