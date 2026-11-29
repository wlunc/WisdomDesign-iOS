import SwiftUI
import Testing
import WisdomUI

/// WDListRowWithAccessory 的 8 态快照（浅/深 × 默认/AX3 × LTR/RTL）。
@MainActor
@Suite("WDListRowWithAccessory 快照", .serialized)
struct WDListRowWithAccessorySnapshotTests {
  static let canvas = CGSize(width: 360, height: 420)

  private struct Sample: View {
    let values: WDColorValues

    var body: some View {
      VStack(spacing: 0) {
        WDListRowWithAccessory(
          title: Text(verbatim: "菠菜"),
          subtitle: Text(verbatim: "冰箱 · 500 g"),
          leading: .icon(.plant),
          action: {}
        ) {
          WDStatusSelector(
            options: options,
            selection: .constant("full"),
            label: Text(verbatim: "库存状态")
          )
        }
        WDListRowWithAccessory(
          title: Text(verbatim: "牛奶"),
          subtitle: Text(verbatim: "冰箱 · 1 L"),
          leading: .icon(.meal)
        ) {
          WDStatusSelector(
            options: options,
            selection: .constant("low"),
            label: Text(verbatim: "库存状态")
          )
        }
        WDListRowWithAccessory(
          title: Text(verbatim: "鸡蛋"),
          subtitle: Text(verbatim: "冰箱 · 6 枚"),
          leading: .icon(.plant),
          isSelected: true,
          action: {}
        ) {
          WDStatusSelector(
            options: options,
            selection: .constant("none"),
            label: Text(verbatim: "库存状态")
          )
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(values.bgCanvas)
      .wdTheme(WDTheme(colors: values))
    }

    private var options: [WDStatusOption] {
      [
        WDStatusOption(
          id: "full", label: Text(verbatim: "充足"), icon: .statusAvailable, tone: .success),
        WDStatusOption(
          id: "low", label: Text(verbatim: "少量"), icon: .statusLimited, tone: .warning),
        WDStatusOption(
          id: "none", label: Text(verbatim: "没了"), icon: .statusUnavailable, tone: .danger),
      ]
    }
  }

  @Test("WDListRowWithAccessory：8 态基线一致（缺失 = fail）")
  func snapshots() {
    for state in SnapshotSupport.matrix {
      SnapshotSupport.verify(
        name: "listrow-with-accessory-\(state.id)",
        view: Sample(values: SnapshotSupport.values(for: state)),
        state: state,
        size: Self.canvas
      )
    }
  }
}
