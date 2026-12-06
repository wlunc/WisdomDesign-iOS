#if WD_PREVIEWS
  import SwiftUI

  private struct WDToolbarPreviewHost: View {
    @State private var bold = true

    var body: some View {
      VStack(alignment: .leading, spacing: WDSpacing.s5) {
        WDToolbar(
          items: [
            .init(id: "undo", icon: .undo, accessibilityLabel: Text(verbatim: "撤销"), action: {}),
            .init(id: "redo", icon: .redo, accessibilityLabel: Text(verbatim: "重做"), action: {}),
            .init(
              id: "bold", icon: .edit, accessibilityLabel: Text(verbatim: "加粗"),
              isSelected: bold, action: { bold.toggle() }),
            .init(
              id: "off", icon: .delete, accessibilityLabel: Text(verbatim: "删除"),
              isEnabled: false, action: {}),
          ],
          accessibilityLabel: Text(verbatim: "编辑工具")
        )
        WDToolbar(
          items: (1...9).map { index in
            WDToolbarItem(
              id: "\(index)", icon: .task, accessibilityLabel: Text(verbatim: "工具 \(index)"),
              action: {})
          },
          accessibilityLabel: Text(verbatim: "编辑工具"),
          overflowAccessibilityLabel: Text(verbatim: "更多工具")
        )
      }
      .padding(WDSpacing.s5)
    }
  }

  #Preview("WDToolbar 浅色") {
    WDToolbarPreviewHost()
  }

  #Preview("WDToolbar 深色") {
    WDToolbarPreviewHost()
      .preferredColorScheme(.dark)
  }

  /// A-18 回归观察点：长按提示路径（`showsTooltips: true`）。
  /// 0.2.0 该路径没有任何预览/快照，所以「body 求值里写 @State」的回归没被拦到；
  /// 修复后本预览与 CI 日志都不应再出现 "Modifying state during view update"。
  private struct WDToolbarTooltipsPreviewHost: View {
    var body: some View {
      WDToolbar(
        items: [
          .init(id: "undo", icon: .undo, accessibilityLabel: Text(verbatim: "撤销"), action: {}),
          .init(id: "redo", icon: .redo, accessibilityLabel: Text(verbatim: "重做"), action: {}),
          .init(id: "delete", icon: .delete, accessibilityLabel: Text(verbatim: "删除"), action: {}),
        ],
        accessibilityLabel: Text(verbatim: "编辑工具"),
        showsTooltips: true
      )
      .padding(WDSpacing.s5)
    }
  }

  #Preview("WDToolbar 长按提示") {
    WDToolbarTooltipsPreviewHost()
  }
#endif
