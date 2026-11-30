import SwiftUI
import Testing

@testable import WisdomUI

/// 横版 · 分栏容器（`WDListDetailContainer`）的独立基线：**3 档宽 × 2 档字体**。
///
/// ## 字体档口径
///
/// 设计矩阵写的是「字体 100% / 200%」；iOS 侧按 **F8**（验收档 = 默认档 + AX3 放大档，
/// **禁止写成百分比**、禁止「系数 × 设计字号」对照）落成两档：
/// - 100% → `SnapshotSupport.TypeSize.default`（系统默认 `.large`）；
/// - 200% → `SnapshotSupport.TypeSize.ax3`（`DynamicTypeSize.accessibility3`，仓库既有放大档；
///   实测行高系数见 `Tests/WisdomUITests/Foundation/Typography/LanguageLineBoxFixture.swift`）。
/// 真机「200% 观感」仍标【未验证】（`docs/DEV-PLAN.md` §8 U-05）。
///
/// ## 三档宽
///
/// `390`（Compact，竖屏）/ `600`（Regular，分屏口径）/ `1024`（Expanded，≥840 ⇒ 两栏）。
/// 容器自己 `onGeometryChange` 量宽 ⇒ 渲染器必须用 `UIHostingController` + `drawHierarchy`
/// （`verifyHierarchy`），并给足 settle 让一次布局提交完成；`ImageRenderer` 单帧拿不到量测结果。
///
/// ## 基线
///
/// 基线 = `Tests/WisdomUISnapshotTests/Baselines/listdetail-*.png`（6 + 1 张空详情）。
/// 缺失 = fail 并写盘（见 `SnapshotSupport.record`），重跑零 diff 即绿。
@MainActor
@Suite("横版 · 分栏容器快照（3 档宽 × 字体 2 档）", .serialized)
struct WDListDetailContainerSnapshotTests {
  /// 三档容器宽（高固定 640 给列表/详情留出内容）。
  enum Canvas: String, CaseIterable, Sendable {
    case compact390
    case regular600
    case expanded1024

    /// 画布宽（= 容器实测宽）。
    var width: CGFloat {
      switch self {
      case .compact390: return 390
      case .regular600: return 600
      case .expanded1024: return 1024
      }
    }

    /// 画布高。
    var height: CGFloat { 640 }

    /// 该档是否应分栏（≥840 才两栏）。
    var isSplit: Bool { width >= 840 }
  }

  /// 字体两档（F8：默认档 / AX3 放大档）。
  enum FontTier: String, CaseIterable, Sendable {
    case base100
    case ax3

    /// 映射到快照矩阵的 `TypeSize` 轴。
    var typeSize: SnapshotSupport.TypeSize {
      switch self {
      case .base100: return .default
      case .ax3: return .ax3
      }
    }
  }

  private struct Sample: View {
    let values: WDColorValues
    let selection: String?

    var body: some View {
      WDListDetailContainer(selection: .constant(selection)) {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(0..<10, id: \.self) { index in
            Text(verbatim: "任务 \(index + 1)")
              .wdFont(WDType.body)
              .foregroundStyle(values.textPrimary)
              .frame(maxWidth: .infinity, alignment: .leading)
              .padding(.horizontal, WDSpacing.s4)
              .padding(.vertical, WDSpacing.s3)
            Rectangle()
              .fill(values.borderHairline)
              .frame(height: 1)
          }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(values.surfaceCard)
      } detail: { id in
        VStack(alignment: .leading, spacing: WDSpacing.s3) {
          Text(verbatim: "任务 \(id)")
            .wdFont(WDType.title2)
            .foregroundStyle(values.textPrimary)
          Text(verbatim: "选中项的详情内容")
            .wdFont(WDType.body)
            .foregroundStyle(values.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(WDSpacing.s5)
        .background(values.bgCanvas)
      } emptyDetail: {
        Text(verbatim: "选择左侧的任务查看详情")
          .wdFont(WDType.body)
          .foregroundStyle(values.textTertiary)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(values.bgCanvas)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(values.bgCanvas)
      .wdTheme(WDTheme(colors: values))
    }
  }

  /// 按档位构造样本（分栏档选中一项 → 详情；窄档选中无效果 → 只有列表）。
  private func sample(for canvas: Canvas, selection: String?, values: WDColorValues) -> some View {
    Sample(values: values, selection: canvas.isSplit ? selection : nil)
  }

  @Test("3 档宽 × 字体 2 档")
  func widthsAndFontTiers() {
    for canvas in Canvas.allCases {
      for tier in FontTier.allCases {
        let state = SnapshotSupport.State(
          appearance: .light,
          typeSize: tier.typeSize,
          direction: .ltr
        )
        let name = "listdetail-\(canvas.rawValue)-\(tier.rawValue)"
        SnapshotSupport.verifyHierarchy(
          name: name,
          view: sample(for: canvas, selection: "3", values: SnapshotSupport.values(for: state)),
          state: state,
          size: CGSize(width: canvas.width, height: canvas.height),
          settle: 0.25
        )
      }
    }
  }

  @Test("空详情：1024 分栏 + 未选中（默认字体档）")
  func emptyDetail() {
    let state = SnapshotSupport.State(appearance: .light, typeSize: .default, direction: .ltr)
    SnapshotSupport.verifyHierarchy(
      name: "listdetail-expanded1024-empty-base100",
      view: sample(for: .expanded1024, selection: nil, values: SnapshotSupport.values(for: state)),
      state: state,
      size: CGSize(width: Canvas.expanded1024.width, height: Canvas.expanded1024.height),
      settle: 0.25
    )
  }
}
