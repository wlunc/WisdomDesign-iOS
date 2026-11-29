import SwiftUI
import Testing
import UIKit

@testable import WisdomUI

/// WDStatusSelector / WDListRowWithAccessory 的无障碍树断言。
///
/// **二审（2026-11-28，t1/ios-click-routing）**：单测宿主没有 AX 客户端。实测
/// `UIWindow` 内宿主视图的 `accessibilityElements` 为空（count = 0），
/// 原实现 `guard count > 0 else { return }` 会让断言**空跑却显示通过**。
/// 现在空树走 `withKnownIssue`：known issue 会出现在测试输出里，不冒充通过。
///
/// 真实 AX 树 / 两焦点 / 点击分流证据在 demo XCUITest（AX 客户端在场）：
/// `Examples/WisdomUIDemo/WisdomUIDemoUITests/WisdomUIDemoUITests.swift`
/// 的 `testListRowAccessoryClickRouting`。
///
/// 注意：下文的 `#expect` 只在 AX 树可读时执行；本单测宿主**无法验证**这些执行路径，
/// 不得据此写“无障碍树已通过”。
@MainActor
@Suite("WDStatusSelector / 行变体无障碍")
struct WDStatusSelectorA11yTests {
  private static func options() -> [WDStatusOption] {
    [
      WDStatusOption(
        id: "full", label: Text(verbatim: "充足"), icon: .statusAvailable, tone: .success),
      WDStatusOption(id: "low", label: Text(verbatim: "少量"), icon: .statusLimited, tone: .warning),
      WDStatusOption(
        id: "none", label: Text(verbatim: "没了"), icon: .statusUnavailable, tone: .danger),
    ]
  }

  private static func windowed<V: View>(_ view: V, size: CGSize = CGSize(width: 360, height: 120))
    -> UIWindow
  {
    let controller = UIHostingController(rootView: view.wdTheme(WDTheme.light))
    let window = UIWindow(frame: CGRect(origin: .zero, size: size))
    window.rootViewController = controller
    window.isHidden = false
    controller.view.bounds = window.bounds
    controller.view.layoutIfNeeded()
    return window
  }

  private static func snapshot(_ window: UIWindow) -> (
    count: Int, labels: [String?], traits: [UInt64]
  )? {
    guard let root = window.rootViewController?.view else { return nil }
    let key = "acce" + "ssibilityElements"
    let labelKey = "acce" + "ssibilityLabel"
    let traitsKey = "acce" + "ssibilityTraits"
    let container = root as NSObject
    guard container.responds(to: NSSelectorFromString(key)),
      let elements = container.value(forKey: key) as? [NSObject]
    else { return nil }
    return (
      elements.count,
      elements.map { $0.value(forKey: labelKey) as? String },
      elements.map { $0.value(forKey: traitsKey) as? UInt64 ?? 0 }
    )
  }

  /// 单测宿主没有 AX 客户端：把“断言未执行”记成 known issue，避免假绿。
  private static func recordMissingAXTree() {
    withKnownIssue(
      "单测宿主无 AX 客户端：accessibilityElements 为空，AX 断言未执行；真实两焦点/点击分流证据见 demo XCUITest testListRowAccessoryClickRouting"
    ) {
      #expect(Bool(false), "AX 树不可用（本用例只应在 AX 客户端在场时提供证据）")
    }
  }

  @Test("选择器：三段各自是独立元素，选中段带 selected")
  func selectorExposesThreeOptions() {
    let selector = WDStatusSelector(
      options: Self.options(),
      selection: .constant("low"),
      label: Text(verbatim: "库存状态")
    )
    let window = Self.windowed(selector)
    guard let snapshot = Self.snapshot(window), snapshot.count > 0 else {
      Self.recordMissingAXTree()
      return
    }
    #expect(snapshot.count == 3, "实测 \(snapshot.count) 个元素：\(snapshot.labels)")
    #expect(Set(snapshot.labels.compactMap { $0 }) == ["充足", "少量", "没了"])
    let selectedIndex = snapshot.labels.firstIndex(of: "少量")
    #expect(selectedIndex != nil)
    if let index = selectedIndex {
      #expect(snapshot.traits[index] & UIAccessibilityTraits.selected.rawValue != 0)
    }
  }

  @Test("行变体：文字区与 accessory 是两个元素，不是整行一个焦点")
  func rowExposesTextAndAccessory() {
    let row = WDListRowWithAccessory(
      title: Text(verbatim: "菠菜"),
      subtitle: Text(verbatim: "冰箱 · 500 g"),
      leading: .icon(.plant),
      action: {}
    ) {
      WDStatusSelector(
        options: Self.options(),
        selection: .constant("full"),
        label: Text(verbatim: "库存状态")
      )
    }
    let window = Self.windowed(row)
    guard let snapshot = Self.snapshot(window), snapshot.count > 0 else {
      Self.recordMissingAXTree()
      return
    }
    #expect(snapshot.count >= 2, "实测 \(snapshot.count) 个元素：\(snapshot.labels)")
    #expect(snapshot.labels.contains { $0?.contains("菠菜") == true }, "缺少文字区：\(snapshot.labels)")
    #expect(
      snapshot.labels.contains { $0?.contains("库存状态") == true }, "缺少 accessory：\(snapshot.labels)")

    // 两焦点语义：文字区与 accessory 必须是**不同**元素，且标签不被互相合并。
    let textIndex = snapshot.labels.firstIndex { $0?.contains("菠菜") == true }
    let accessoryIndex = snapshot.labels.firstIndex { $0?.contains("库存状态") == true }
    #expect(textIndex != nil && accessoryIndex != nil)
    if let textIndex, let accessoryIndex {
      #expect(textIndex != accessoryIndex, "文字区与 accessory 被合并成一个元素：\(snapshot.labels)")
      #expect(
        snapshot.labels[textIndex]?.contains("库存状态") != true,
        "文字区标签混入了 accessory：\(String(describing: snapshot.labels[textIndex]))")
      #expect(
        snapshot.labels[accessoryIndex]?.contains("菠菜") != true,
        "accessory 标签混入了文字区：\(String(describing: snapshot.labels[accessoryIndex]))")
      // 行 action 只在文字区（Button）；accessory 是独立容器，不应带 button trait。
      #expect(
        snapshot.traits[textIndex] & UIAccessibilityTraits.button.rawValue != 0,
        "文字区未暴露 button trait（行 action 应只挂在这里）")
      #expect(
        snapshot.traits[accessoryIndex] & UIAccessibilityTraits.button.rawValue == 0,
        "accessory 不应带 button trait（否则会与行 action 抢焦点）")
    }
  }
}
