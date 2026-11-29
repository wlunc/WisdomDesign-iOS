import SwiftUI
import Testing
import WisdomUI

/// WDStatusSelector 的 8 态快照（浅/深 × 默认/AX3 × LTR/RTL）。
@MainActor
@Suite("WDStatusSelector 快照", .serialized)
struct WDStatusSelectorSnapshotTests {
  static let canvas = CGSize(width: 360, height: 300)

  private struct Sample: View {
    let values: WDColorValues

    var body: some View {
      VStack(alignment: .leading, spacing: WDSpacing.s4) {
        WDStatusSelector(
          options: [
            WDStatusOption(
              id: "full", label: Text(verbatim: "充足"), icon: .statusAvailable, tone: .success),
            WDStatusOption(
              id: "low", label: Text(verbatim: "少量"), icon: .statusLimited, tone: .warning),
            WDStatusOption(
              id: "none", label: Text(verbatim: "没了"), icon: .statusUnavailable, tone: .danger),
          ],
          selection: .constant("full"),
          label: Text(verbatim: "库存状态"),
          positionText: { index, count in Text(verbatim: "第\(index)项，共\(count)项") },
          positionSeparator: Text(verbatim: "，")
        )
        WDStatusSelector(
          options: [
            WDStatusOption(
              id: "full", label: Text(verbatim: "充足"), icon: .statusAvailable, tone: .success),
            WDStatusOption(
              id: "low", label: Text(verbatim: "少量"), icon: .statusLimited, tone: .warning),
            WDStatusOption(
              id: "none", label: Text(verbatim: "没了"), icon: .statusUnavailable, tone: .danger),
          ],
          selection: .constant("low"),
          label: Text(verbatim: "库存状态")
        )
        WDStatusSelector(
          options: [
            WDStatusOption(
              id: "full", label: Text(verbatim: "充足"), icon: .statusAvailable, tone: .success),
            WDStatusOption(
              id: "low", label: Text(verbatim: "少量"), icon: .statusLimited, tone: .warning),
            WDStatusOption(
              id: "none", label: Text(verbatim: "没了"), icon: .statusUnavailable, tone: .danger),
          ],
          selection: .constant("none"),
          label: Text(verbatim: "库存状态")
        )
        .disabled(true)
      }
      .padding(WDSpacing.s5)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(values.bgCanvas)
      .wdTheme(WDTheme(colors: values))
    }
  }

  @Test("WDStatusSelector：8 态基线一致（缺失 = fail）")
  func snapshots() {
    for state in SnapshotSupport.matrix {
      SnapshotSupport.verify(
        name: "statusselector-\(state.id)",
        view: Sample(values: SnapshotSupport.values(for: state)),
        state: state,
        size: Self.canvas
      )
    }
  }
}
