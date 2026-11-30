import SwiftUI

/// 内容最大宽的只读限宽（P3 组件共用；**内部**，不新增公开 API）。
///
/// 只有 metrics 由适配层实测注入（`isMeasured`）时才生效：
/// - 未注入 ⇒ 原样返回（旧 1.1 页面像素逐字节不变）；
/// - 已注入 ⇒ 按 `contentMaxWidth`（compact/regular 640、expanded 720）限宽并水平居中。
///
/// 分栏场景里 list pane 已被 `WDListDetailContainer` 固定为 320：该宽度 < 限宽 ⇒ 本修饰符
/// 不改变任何几何（列表按 pane 限宽，不套整版 640/720）。
struct WDContentMaxWidthScope: ViewModifier {
  /// 当前布局度量（组件从 `@Environment(\.wdLayoutMetrics)` 读，只读）。
  let metrics: WDLayoutMetrics

  @ViewBuilder func body(content: Content) -> some View {
    if metrics.isMeasured {
      content
        .frame(maxWidth: metrics.contentMaxWidth, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .center)
    } else {
      content
    }
  }
}
