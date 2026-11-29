import SwiftUI
import Testing
import UIKit

@testable import WisdomUI

/// `WDTabBar` 的 B15 增量（设计 34 §6/§9）：滚动收起标签行、向上滚立即展开；
/// 选中态与热区不变，也不新增 init。
@MainActor
@Suite("WDTabBar（B15 滚动收起）")
struct WDTabBarTests {
  private static var items: [WDTabBarItem] {
    [
      WDTabBarItem(id: "today", icon: .home, label: Text(verbatim: "今天")),
      WDTabBarItem(id: "tasks", icon: .todo, label: Text(verbatim: "任务")),
      WDTabBarItem(id: "family", icon: .members, label: Text(verbatim: "家庭")),
    ]
  }

  private static func measuredHeight(offset: CGFloat?) -> CGFloat {
    let bar = WDTabBar(items: items, selection: .constant("today"))
      .wdTheme(.light)
      .wdScrollOffsetY(offset)
    let controller = UIHostingController(rootView: bar)
    return controller.sizeThatFits(in: CGSize(width: 390, height: CGFloat.infinity)).height
  }

  // MARK: - 收起判定（纯函数）

  @Test("收起判定：nil（不联动）⇒ 展开")
  func nilOffsetStaysExpanded() {
    #expect(!WDTabBar.isCollapsed(scrollOffsetY: nil))
  }

  @Test("收起判定：顶部与向上滚/下拉回弹（≤ 0）⇒ 展开")
  func nonPositiveOffsetStaysExpanded() {
    #expect(!WDTabBar.isCollapsed(scrollOffsetY: 0))
    #expect(!WDTabBar.isCollapsed(scrollOffsetY: -12))
    #expect(!WDTabBar.isCollapsed(scrollOffsetY: -0.001))
  }

  @Test("收起判定：阈值边界（恰在阈值仍展开，越过 1pt 才收起）")
  func thresholdBoundary() {
    #expect(!WDTabBar.isCollapsed(scrollOffsetY: 17))
    #expect(WDTabBar.isCollapsed(scrollOffsetY: 17.001))
    #expect(WDTabBar.isCollapsed(scrollOffsetY: 18))
    #expect(WDTabBar.isCollapsed(scrollOffsetY: 120))
  }

  @Test("收起判定：随 offset 单调（一旦收起就不再闪回展开）")
  func monotonicCollapse() {
    var hasCollapsed = false
    for offset in stride(from: CGFloat(-10), through: 60, by: 1) {
      let collapsed = WDTabBar.isCollapsed(scrollOffsetY: offset)
      if collapsed { hasCollapsed = true }
      if hasCollapsed { #expect(collapsed, "offset \(offset) 处不应回弹成展开") }
    }
  }

  // MARK: - 视图回归

  @Test("默认路径：nil offset 的测量高度 = 显式 0 的高度（不联动不改变像素）")
  func defaultPathUnchanged() {
    #expect(abs(Self.measuredHeight(offset: nil) - Self.measuredHeight(offset: 0)) <= 0.5)
  }

  @Test("默认路径：高度仍满足令牌下限 56（B15 之前的口径）")
  func defaultHeightMeetsToken() {
    #expect(Self.measuredHeight(offset: nil) >= WDSize.tabbarHeight)
  }

  @Test("收起态判定直接喂进视图：60 收起、0 展开（同一条纯函数）")
  func collapsedFlagForView() {
    #expect(WDTabBar.isCollapsed(scrollOffsetY: 60))
    #expect(!WDTabBar.isCollapsed(scrollOffsetY: 0))
  }

  // MARK: - N1 附属动作位（D-2 = 值类型 + 新增重载）

  /// 无动作位的旧路径尺寸。
  private static var legacySize: CGSize {
    size(WDTabBar(items: items, selection: .constant("today")).wdTheme(.light))
  }

  /// 新重载（accessory 可为 nil；offset 非 nil = 喂 B15 收起态）尺寸。
  private static func overloadSize(
    _ accessory: WDTabBarAccessory?, offset: CGFloat? = nil
  ) -> CGSize {
    size(
      WDTabBar(items: items, selection: .constant("today"), accessory: accessory)
        .wdTheme(.light)
        .wdScrollOffsetY(offset)
    )
  }

  private static func size<V: View>(_ view: V, width: CGFloat = 390) -> CGSize {
    UIHostingController(rootView: view)
      .sizeThatFits(in: CGSize(width: width, height: CGFloat.infinity))
  }

  @Test("slotIndex：缺省 = floor(n/2)；越界夹取到 0…n（不崩溃、不产生第二个动作位）")
  func slotIndexDefaultAndClamp() {
    #expect(WDTabBar.resolvedSlotIndex(nil, itemCount: 4) == 2)
    #expect(WDTabBar.resolvedSlotIndex(nil, itemCount: 5) == 2)
    #expect(WDTabBar.resolvedSlotIndex(nil, itemCount: 2) == 1)
    #expect(WDTabBar.resolvedSlotIndex(0, itemCount: 4) == 0)
    #expect(WDTabBar.resolvedSlotIndex(4, itemCount: 4) == 4)
    #expect(WDTabBar.resolvedSlotIndex(-3, itemCount: 4) == 0)
    #expect(WDTabBar.resolvedSlotIndex(9, itemCount: 4) == 4)
  }

  @Test("动作位中心 x：k 个 Tab 宽 + 半个槽位；边缘位圆仍完整（RTL 由 .position 自己镜像）")
  func accessoryCenterX() {
    let rowWidth: CGFloat = 370  // 390 − 2×space.5 − 2×space.3
    let slot = WDTabBar.accessorySlot
    let cell = (rowWidth - slot) / 4
    let center = WDTabBar.accessoryCenterX(rowWidth: rowWidth, itemCount: 4, slotIndex: 2)
    #expect(abs(center - (cell * 2 + slot / 2)) < 0.001)
    // 槽位与左右 Tab 不重叠：槽位 = [center − 22, center + 22] 恰等于第 2 个间隔
    #expect(abs(center - 22 - cell * 2) < 0.001)
    // 边缘位（0 / n）
    #expect(
      abs(WDTabBar.accessoryCenterX(rowWidth: rowWidth, itemCount: 4, slotIndex: 0) - slot / 2)
        < 0.001)
    #expect(
      abs(
        WDTabBar.accessoryCenterX(rowWidth: rowWidth, itemCount: 4, slotIndex: 4)
          - (rowWidth - slot / 2)) < 0.001)
  }

  @Test("新重载：accessory = nil 时与旧 init 同尺寸（旧路径像素/布局不变）")
  func nilAccessoryMatchesLegacySize() {
    let legacy = Self.legacySize
    let overload = Self.overloadSize(nil)
    #expect(abs(legacy.width - overload.width) < 0.001)
    #expect(abs(legacy.height - overload.height) < 0.001)
  }

  @Test("新重载：动作位不改变栏高（叠加定位，不占布局宽度/高度）")
  func accessoryKeepsBarHeight() {
    let accessory = WDTabBarAccessory(
      icon: .add, label: Text(verbatim: "记一下"), action: {})
    let legacy = Self.legacySize
    let withAccessory = Self.overloadSize(accessory)
    #expect(abs(legacy.height - withAccessory.height) < 0.5)
    #expect(abs(legacy.width - withAccessory.width) < 0.001)
  }

  // MARK: - 宽度公式（设计 34 §6/§7.2/§7.3）

  /// 设计 §7.2：内容宽 = 屏宽 − 2×space.5 − 2×space.3。
  private static func contentWidth(_ screenWidth: CGFloat) -> CGFloat {
    screenWidth - WDSpacing.s5 * 2 - WDSpacing.s3 * 2
  }

  @Test("Tab 宽公式：n=2…5 × 320/375/414 与设计矩阵 §7.3 一致")
  func tabWidthFormula() {
    // 设计 §7.3 的 iOS 两列（5 Tab / 4 Tab）；2/3 Tab 用同一公式推出。
    let design: [CGFloat: [Int: CGFloat]] = [
      320: [5: 45.6, 4: 57.0],
      375: [5: 56.6, 4: 70.8],
      414: [5: 64.4, 4: 80.5],
    ]
    for screen in [CGFloat(320), 375, 414] {
      let content = Self.contentWidth(screen)
      for count in 2...5 {
        let width = WDTabBar.tabWidth(contentWidth: content, itemCount: count)
        // ① 与「(内容宽 − 44)/n」逐点相等（公式本身）
        #expect(abs(width - (content - WDTabBar.accessorySlot) / CGFloat(count)) < 0.001)
        // ② 与设计矩阵对齐（只对设计给了值的 4/5 Tab；设计值是 1 位小数）
        if let expected = design[screen]?[count] {
          #expect(
            abs(width - expected) <= 0.1, "屏宽 \(screen) / \(count) Tab：\(width) vs 设计 \(expected)")
        }
        // ③ 不裁 Tab：320 下 5 Tab 仍 ≥ 44（设计 §7.4 的验收下限）
        if screen == 320 {
          #expect(width >= WDSize.touchTargetMin - 0.001, "320/\(count) Tab 宽 \(width) 低于 44")
        }
      }
    }
  }

  @Test("动作位落位：0…n 全部在行内、单调递增、槽位与相邻 Tab 不重叠")
  func slotLanesInsideRow() {
    let rowWidth = Self.contentWidth(375)
    let count = 5
    let cell = WDTabBar.tabWidth(contentWidth: rowWidth, itemCount: count)
    var previous = -CGFloat.infinity
    for slot in 0...count {
      let center = WDTabBar.accessoryCenterX(
        rowWidth: rowWidth, itemCount: count, slotIndex: slot)
      // 圆完整落在行内（左/右边缘也成立 ⇒ 允许 0 与 n）
      #expect(center - WDTabBar.accessorySlot / 2 >= -0.001)
      #expect(center + WDTabBar.accessorySlot / 2 <= rowWidth + 0.001)
      // 槽位逐格右移
      #expect(center > previous)
      previous = center
      // 相邻 Tab 不重叠：槽位左右边界恰是第 k 个与第 k+1 个 Tab 的分界
      #expect(abs(center - WDTabBar.accessorySlot / 2 - cell * CGFloat(slot)) < 0.001)
    }
  }

  @Test("收起不变式：动作位不参与 B15 —— 收起/展开的栏高与宽度都不因动作位改变")
  func collapseKeepsAccessoryLayout() {
    let accessory = WDTabBarAccessory(icon: .add, label: Text(verbatim: "记一下"), action: {})
    let expanded = Self.overloadSize(accessory)
    let collapsed = Self.overloadSize(accessory, offset: 60)
    // 动作位是 overlay：栏高由 Tab 决定；收起态由胶囊上限压回，高度不得因动作位变化
    #expect(abs(expanded.height - collapsed.height) < 0.5)
    #expect(expanded.height >= WDSize.tabbarHeight)
    #expect(abs(expanded.width - collapsed.width) < 0.001)
    // 旧路径同一口径：收起不改变高度（B15 既有行为）
    #expect(
      abs(
        Self.legacySize.height
          - Self.size(
            WDTabBar(items: Self.items, selection: .constant("today")).wdTheme(.light)
              .wdScrollOffsetY(60)
          ).height) < 0.5)
  }

  @Test("默认路径不变：320/375/414 三种宽度下，旧 init 与新重载(nil) 同尺寸")
  func legacyEqualsNilAccessoryAcrossWidths() {
    for width in [CGFloat(320), 375, 414] {
      let legacy = Self.size(
        WDTabBar(items: Self.items, selection: .constant("today")).wdTheme(.light), width: width)
      let overload = Self.size(
        WDTabBar(items: Self.items, selection: .constant("today"), accessory: nil).wdTheme(.light),
        width: width)
      #expect(abs(legacy.width - overload.width) < 0.001, "宽度 \(width)")
      #expect(abs(legacy.height - overload.height) < 0.001, "宽度 \(width)")
    }
  }

}
