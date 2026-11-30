import SwiftUI
import Testing

@testable import WisdomUI

/// P3 横版 8 组件快照（design iOS 矩阵的命名基线；OpenSpec 3.1）。
///
/// 每张都注入 `WDLayoutMetricsScope`（容器宽 = canvas 宽）并走 `verifyHierarchy`：
/// 导航/Tab/Sheet 含玻璃效果，且度量依赖一次真实布局（`onGeometryChange`）。
@MainActor
@Suite("P3 横版组件快照（8 组件）", .serialized)
struct WDLandscapeComponentsSnapshotTests {
  private static func verify<V: View>(
    name: String,
    width: CGFloat,
    height: CGFloat,
    typeSize: SnapshotSupport.TypeSize = .default,
    @ViewBuilder sample: (WDColorValues) -> V
  ) {
    let state = SnapshotSupport.State(appearance: .light, typeSize: typeSize, direction: .ltr)
    let values = SnapshotSupport.values(for: state)
    SnapshotSupport.verifyHierarchy(
      name: name,
      view: WDGoldenPageFixtures.widthCanvas(sample(values), values: values),
      state: state,
      size: CGSize(width: width, height: height),
      settle: 0.25
    )
  }

  @Test("WDNavigationBar：iPhone 横屏内联 44")
  func navigationBarInline() {
    Self.verify(name: "landscape-navbar-inline", width: 844, height: 120) { _ in
      WDNavigationBar(
        title: Text(verbatim: "今天"),
        mode: .largeTitle,
        style: .glass,
        actions: [
          .init(id: "add", icon: .add, accessibilityLabel: Text(verbatim: "新建任务"), action: {})
        ]
      )
    }
  }

  @Test("WDTabBar：iPhone 横屏底部等宽（不转侧轨）")
  func tabBarBottomEqualWidth() {
    Self.verify(name: "landscape-tabbar-bottom", width: 844, height: 180) { _ in
      WDTabBar(items: WDGoldenPageFixtures.tabItems, selection: .constant("today"))
    }
  }

  @Test("WDBottomSheet：iPad 横屏居中卡片（≤ 480）")
  func sheetCentered() {
    Self.verify(name: "landscape-sheet-ipad-centered", width: 1024, height: 520) { values in
      WDBottomSheetPanel(
        title: Text(verbatim: "筛选任务"),
        closeButtonAccessibilityLabel: Text(verbatim: "关闭"),
        onClose: {},
        content: VStack(alignment: .leading, spacing: WDSpacing.s3) {
          Text(verbatim: "状态")
            .wdFont(WDType.headline)
            .foregroundStyle(values.textPrimary)
          Text(verbatim: "全部任务")
            .wdFont(WDType.body)
            .foregroundStyle(values.textSecondary)
          Text(verbatim: "只看未完成")
            .wdFont(WDType.body)
            .foregroundStyle(values.textSecondary)
        },
        footer: EmptyView()
      )
    }
  }

  @Test("WDAlert：iPad 横屏定宽 270（不随容器拉伸）")
  func alertFixedWidth() {
    Self.verify(name: "landscape-alert-ipad-270", width: 1024, height: 520) { values in
      Color.clear
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(values.bgGrouped)
        .wdAlert(
          isPresented: .constant(true),
          title: Text(verbatim: "删除这条任务？"),
          message: Text(verbatim: "删除后无法恢复。"),
          actions: [
            .init(label: Text(verbatim: "取消"), role: .cancel, action: {}),
            .init(label: Text(verbatim: "删除"), role: .destructive, action: {}),
          ]
        )
    }
  }

  @Test("WDListSection/WDListRow：list pane 320")
  func listPane320() {
    Self.verify(name: "landscape-list-pane-320", width: 320, height: 420) { _ in
      WDGoldenPageFixtures.listSection()
        .padding(WDSpacing.s4)
    }
  }

  @Test("WDFormRow：iPad 横屏居中限宽 720（字体 100% / AX3）")
  func form720() {
    for typeSize in [SnapshotSupport.TypeSize.default, .ax3] {
      let suffix = typeSize == .default ? "base100" : "ax3"
      Self.verify(
        name: "landscape-form-ipad-720-\(suffix)",
        width: 1024,
        height: 360,
        typeSize: typeSize
      ) { values in
        VStack(alignment: .leading, spacing: WDSpacing.s3) {
          WDFormRow(label: Text(verbatim: "任务名称"), helper: Text(verbatim: "给任务起一个名字")) {
            Text(verbatim: "整理储物间")
              .wdFont(WDType.body)
              .foregroundStyle(values.textPrimary)
          }
          WDFormRow(label: Text(verbatim: "负责人")) {
            Text(verbatim: "妈妈")
              .wdFont(WDType.body)
              .foregroundStyle(values.textPrimary)
          }
          WDFormRow(label: Text(verbatim: "截止时间"), helper: Text(verbatim: "今天 18:00 前")) {
            Text(verbatim: "今天 18:00")
              .wdFont(WDType.body)
              .foregroundStyle(values.textPrimary)
          }
        }
        .padding(.horizontal, WDSpacing.s5)
        .padding(.vertical, WDSpacing.s4)
      }
    }
  }

  @Test("WDCard：iPad 横屏两列（每列 ≥ 300）")
  func cardGridTwoColumns() {
    Self.verify(name: "landscape-card-grid-ipad-2col", width: 1024, height: 560) { values in
      let columns = WDCardColumns.count(containerWidth: 1024)
      return LazyVGrid(
        columns: Array(
          repeating: GridItem(.flexible(), spacing: WDCardColumns.spacing),
          count: columns
        ),
        spacing: WDCardColumns.spacing
      ) {
        ForEach(0..<4, id: \.self) { index in
          if index == 0 {
            WDCard(style: .media, media: WDCardMedia(nil)) {
              Self.cardContent(index, values: values)
            }
          } else {
            WDCard {
              Self.cardContent(index, values: values)
            }
          }
        }
      }
      .padding(WDSpacing.s5)
    }
  }

  @Test("WDEmptyState：iPad 横屏居中限宽（文本 ≤ 240）")
  func emptyState() {
    Self.verify(name: "landscape-empty-ipad", width: 1024, height: 320) { _ in
      WDEmptyState(
        icon: .task,
        title: Text(verbatim: "还没有任务"),
        message: Text(verbatim: "新建第一个任务，把要做的事记下来。")
      )
    }
  }

  private static func cardContent(_ index: Int, values: WDColorValues) -> some View {
    VStack(alignment: .leading, spacing: WDSpacing.s2) {
      Text(verbatim: "家务清单 \(index + 1)")
        .wdFont(WDType.headline)
        .foregroundStyle(values.textPrimary)
      Text(verbatim: "本周完成 2 项")
        .wdFont(WDType.footnote)
        .foregroundStyle(values.textSecondary)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}
