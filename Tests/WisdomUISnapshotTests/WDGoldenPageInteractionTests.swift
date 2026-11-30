import Combine
import SwiftUI
import Testing
import UIKit

@testable import WisdomUI

/// Golden page 交互测试（OpenSpec 3.3 的 iOS 半：选中 / 空详情 / 返回清空选中）。
///
/// 形态：`UIHostingController` + 固定尺寸窗口（真实布局 + 真实 SwiftUI 状态刷新），
/// 用页面自己的 `onDetailAppear` / `onEmptyAppear` 钩子断言"哪一栏被渲染"。
/// 包的测试 target 不是 XCUITest host ⇒ 这里驱动的是**同一套页面状态机**
///（返回按钮调用的就是 `onBack` → 清空选中），点击级证据见 demo 层（t7 汇总时说明）。
@MainActor
@Suite("Golden page 交互（选中 / 空详情 / 返回清空选中）")
struct WDGoldenPageInteractionTests {
  @MainActor
  private final class Model: ObservableObject {
    @Published var selection: String?
    var detailIDs: [String] = []
    var emptyAppearCount = 0

    /// 返回按钮的宿主动作（design D7：容器不接管导航，宿主负责清空选中）。
    func back() {
      selection = nil
    }
  }

  private struct Harness: View {
    @ObservedObject var model: Model

    var body: some View {
      WDGoldenPageFixtures.PadSplitPage(
        values: .light,
        selection: $model.selection,
        onBack: { model.back() },
        onDetailAppear: { model.detailIDs.append($0) },
        onEmptyAppear: { model.emptyAppearCount += 1 }
      )
      .frame(width: 1024, height: 768)
    }
  }

  private static func settle(_ seconds: TimeInterval) {
    RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
  }

  private static func mount<V: View>(_ view: V, size: CGSize) -> (UIWindow, UIHostingController<V>)
  {
    let controller = UIHostingController(rootView: view)
    let window = UIWindow(frame: CGRect(origin: .zero, size: size))
    window.rootViewController = controller
    window.makeKeyAndVisible()
    controller.view.frame = CGRect(origin: .zero, size: size)
    controller.view.setNeedsLayout()
    controller.view.layoutIfNeeded()
    settle(0.35)
    return (window, controller)
  }

  private static func unmount(_ window: UIWindow) {
    window.resignKey()
    window.rootViewController = nil
  }

  @Test("分栏页：未选中 = 空详情；选中 = 详情；返回清空选中后回到空详情")
  func splitSelectionFlow() {
    let model = Model()
    let size = CGSize(width: 1024, height: 768)
    let (window, controller) = Self.mount(Harness(model: model), size: size)
    controller.view.frame = CGRect(origin: .zero, size: size)
    Self.settle(0.35)

    #expect(model.emptyAppearCount >= 1)
    #expect(model.detailIDs.isEmpty)

    model.selection = "task-2"
    Self.settle(0.35)
    #expect(model.detailIDs.contains("task-2"))

    model.back()
    Self.settle(0.35)
    #expect(model.selection == nil)
    #expect(model.emptyAppearCount >= 2)

    Self.unmount(window)
  }

  @Test("横屏一级页：844×390 宿主渲染（导航 / 列表 / Tab 组装可布局）")
  func landscapePrimaryRenders() {
    let size = CGSize(width: 844, height: 390)
    let (window, controller) = Self.mount(
      WDGoldenPageFixtures.LandscapePrimaryPage(values: .light),
      size: size
    )
    controller.view.frame = CGRect(origin: .zero, size: size)
    Self.settle(0.35)
    #expect(abs(controller.view.bounds.width - 844) <= 0.5)
    #expect(abs(controller.view.bounds.height - 390) <= 0.5)
    Self.unmount(window)
  }
}
