import SwiftUI
import Testing

@testable import WisdomUI

/// iOS golden page 快照（OpenSpec 3.3 的 iOS 半）：**横屏一级页**与 **iPad 分栏**。
///
/// - 渲染器：页面含 `WDNavigationBar`/`WDTabBar`（玻璃类）且用 `onGeometryChange` 量宽
///   ⇒ 必须 `UIHostingController` + `drawHierarchy`（`verifyHierarchy`）并给足 settle；
/// - 基线：`Tests/WisdomUISnapshotTests/Baselines/golden-*.png`；缺失 = fail 并写盘。
@MainActor
@Suite("Golden page 快照（横屏一级页 / iPad 分栏）", .serialized)
struct WDGoldenPageSnapshotTests {
  private static func lightState(
    typeSize: SnapshotSupport.TypeSize = .default
  ) -> SnapshotSupport.State {
    SnapshotSupport.State(appearance: .light, typeSize: typeSize, direction: .ltr)
  }

  @Test("横屏一级页：844×390（iPhone landscape，单列 + 内联导航 + 底部等宽 Tab）")
  func landscapePrimaryPage() {
    let state = Self.lightState()
    SnapshotSupport.verifyHierarchy(
      name: "golden-landscape-primary-light",
      view: WDGoldenPageFixtures.LandscapePrimaryPage(values: SnapshotSupport.values(for: state)),
      state: state,
      size: CGSize(width: 844, height: 390),
      settle: 0.3
    )
  }

  @Test("iPad 分栏：1024×768（已选中详情 + 空详情）")
  func padSplitPage() {
    let state = Self.lightState()
    let values = SnapshotSupport.values(for: state)
    for selection in ["task-2", nil] as [String?] {
      let name =
        selection == nil ? "golden-ipad-split-empty-light" : "golden-ipad-split-selected-light"
      SnapshotSupport.verifyHierarchy(
        name: name,
        view: WDGoldenPageFixtures.PadSplitPage(
          values: values,
          selection: .constant(selection),
          onBack: {}
        ),
        state: state,
        size: CGSize(width: 1024, height: 768),
        settle: 0.35
      )
    }
  }
}
