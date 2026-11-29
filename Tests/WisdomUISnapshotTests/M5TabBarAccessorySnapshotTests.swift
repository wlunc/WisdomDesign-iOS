import SwiftUI
import Testing

@testable import WisdomUI

/// N1 附属动作位（\`WDTabBarAccessory\`）的快照矩阵：**浅/深 × 默认/AX3 × LTR/RTL × 展开/收起 = 16 态**。
///
/// ## 为什么默认 \`.disabled\`
///
/// 本机（Xcode 27.2 / iOS 26.5 sim / iPhone 17）对**既有** tabbar 8 态基线已有 **1.8%–4.2% 的环境性漂移**：
/// 把 HEAD 源码（无动作位）临时还原后重跑，漂移量**逐位相同** ⇒ 差异来自主机渲染，不是本改动
/// （证据：\`iOS/.review-temp/n1-accessory/logs/snapshot-tests.log\` 与 \`snapshot-head.log\`；
/// 结论沉淀在 \`iOS/docs/N1-A11Y-PROTOTYPE.md\` §4）。因此**新增基线不能在本机录制入库**——
/// 那会把主机侧渲染差异固化成"基线"，在金标机上重跑就会红。
///
/// ## 金标机录制步骤（录完把 \`.disabled(...)\` 删掉即可）
///
/// 1. 删除本 Suite 的 \`.disabled(...)\`；
/// 2. 跑 \`xcodebuild test -scheme WisdomDesign-iOS-Package -only-testing:WisdomUISnapshotTests/M5TabBarAccessorySnapshotTests\`
///    —— 基线缺失 = fail 并写盘（\`BASELINES\` 里出现 16 张 \`tabbar-accessory-*.png\`，日志打印 \`BASELINE-B64\`）；
/// 3. 更新 \`Tests/WisdomUISnapshotTests/Baselines/manifest.json\` 的 \`sha256\` 与环境（\`SnapshotSupport.currentManifest\` 口径）；
/// 4. 复跑零 diff 即绿；**既有 8 态基线不得改动**（本机漂移与本次功能无关）。
///
/// ## 状态轴
///
/// - 外观 / 字号 / 方向：\`SnapshotSupport.matrix\`（既有六态口径 = 8 态）；
/// - 展开 / 收起：B15（\`wdScrollOffsetY(60)\` 收起；\`nil\` 展开）；
/// - 渲染器：玻璃类（WDTabBar）走 \`verifyHierarchy\`（UIHostingController + drawHierarchy，SPEC §1.6）。
@MainActor
@Suite(
  "M5 · N1 动作位快照（16 态；基线待金标机录制）",
  .serialized,
  .disabled(
    "0.2.0 基线未入库：需金标机录制；本机对既有 tabbar 基线已有 1.8–4.2% 环境漂移（见 docs/N1-A11Y-PROTOTYPE.md §4）"
  )
)
struct M5TabBarAccessorySnapshotTests {
  /// 画布：360 宽（内容宽 312）够 5 Tab + 动作位；高 320 给两档（展开 56 / 收起 56）留白。
  static let canvas = CGSize(width: 360, height: 320)

  /// B15 的两档。
  enum Collapse: String, CaseIterable, Sendable {
    case expanded
    case collapsed
    /// 收起 = 滚过一行标签的阈值（\`WDTabBar\` 的 17pt）以上。
    var offsetY: CGFloat? { self == .collapsed ? 60 : nil }
  }

  private static let items: [WDTabBarItem] = [
    WDTabBarItem(id: "today", icon: .home, label: Text(verbatim: "今天")),
    WDTabBarItem(id: "tasks", icon: .todo, label: Text(verbatim: "任务")),
    WDTabBarItem(id: "family", icon: .members, label: Text(verbatim: "家庭")),
    WDTabBarItem(id: "me", icon: .profile, label: Text(verbatim: "我的")),
  ]

  @State private var selection = "today"

  private func framed<V: View>(_ view: V, values: WDColorValues) -> some View {
    view
      .padding(WDSpacing.s5)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(values.bgCanvas)
      .wdTheme(WDTheme(colors: values))
  }

  private func sample(collapse: Collapse) -> some View {
    WDTabBar(
      items: Self.items,
      selection: .constant("today"),
      accessory: WDTabBarAccessory(icon: .add, label: Text(verbatim: "记一下"), action: {})
    )
    .wdScrollOffsetY(collapse.offsetY)
  }

  @Test("WDTabBar + 动作位：16 态（玻璃类渲染器）")
  func tabBarAccessory() {
    for state in SnapshotSupport.matrix {
      for collapse in Collapse.allCases {
        let values = SnapshotSupport.values(for: state)
        let view = framed(sample(collapse: collapse), values: values)
        SnapshotSupport.verifyHierarchy(
          name: "tabbar-accessory-\(collapse.rawValue)-\(state.id)",
          view: view,
          state: state,
          size: Self.canvas
        )
      }
    }
  }
}
