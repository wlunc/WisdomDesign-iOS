import SwiftUI
import Testing

@testable import WisdomUI

/// 月历动效的**纯逻辑判据**（设计 39 §9 / 56 号规格）：方向、分支、令牌、触发条件。
/// 观感（位移顺滑度 / spring 过弹 / 真机 Reduce Motion 开关）不在单测覆盖内。
@Suite("WDCalendarMonth 动效·纯逻辑")
struct WDCalendarMonthMotionTests {
  // MARK: 切月方向 / 分支

  @Test("相邻月 +1 → slide(forward: true)（下一月：新内容自右进入）")
  func adjacentForward() {
    let from = WDMonth(year: 2024, month: 9)
    let to = WDMonth(year: 2024, month: 10)
    #expect(WDCalendarMonthMotion.monthDelta(from: from, to: to) == 1)
    #expect(WDCalendarMonthMotion.branch(from: from, to: to) == .slide(forward: true))
  }

  @Test("相邻月 -1 → slide(forward: false)（上一月：镜像）")
  func adjacentBackward() {
    let from = WDMonth(year: 2024, month: 9)
    let to = WDMonth(year: 2024, month: 8)
    #expect(WDCalendarMonthMotion.monthDelta(from: from, to: to) == -1)
    #expect(WDCalendarMonthMotion.branch(from: from, to: to) == .slide(forward: false))
  }

  @Test("跨年 +1（12 月 → 次年 1 月）仍算相邻位移")
  func adjacentAcrossYear() {
    let from = WDMonth(year: 2024, month: 12)
    let to = WDMonth(year: 2025, month: 1)
    #expect(WDCalendarMonthMotion.monthDelta(from: from, to: to) == 1)
    #expect(WDCalendarMonthMotion.branch(from: from, to: to) == .slide(forward: true))
  }

  @Test("非相邻（|Δ|>1）：只交叉淡化，不位移")
  func nonAdjacentFades() {
    let from = WDMonth(year: 2024, month: 9)
    #expect(WDCalendarMonthMotion.branch(from: from, to: WDMonth(year: 2024, month: 11)) == .fade)
    #expect(WDCalendarMonthMotion.branch(from: from, to: WDMonth(year: 2024, month: 7)) == .fade)
    #expect(WDCalendarMonthMotion.branch(from: from, to: WDMonth(year: 2025, month: 9)) == .fade)
  }

  @Test("同月：不产生过渡")
  func sameMonth() {
    let m = WDMonth(year: 2024, month: 9)
    #expect(WDCalendarMonthMotion.branch(from: m, to: m) == .none)
  }

  // MARK: 时长 / Reduce Motion

  @Test("切月时长：fast 160ms；Reduce Motion → reduced 150ms")
  func monthDuration() {
    #expect(WDCalendarMonthMotion.monthDuration(reduceMotion: false) == WDMotion.Duration.fast)
    #expect(WDCalendarMonthMotion.monthDuration(reduceMotion: true) == WDMotion.Duration.reduced)
    #expect(WDCalendarMonthMotion.monthDuration(reduceMotion: false) == 0.16)
    #expect(WDCalendarMonthMotion.monthDuration(reduceMotion: true) == 0.15)
  }

  @Test("Reduce Motion 下：相邻位移也退化为交叉淡化")
  func reduceMotionFadesAdjacent() {
    let slide = WDCalendarMonthMotion.MonthBranch.slide(forward: true)
    #expect(WDCalendarMonthMotion.effect(for: slide, reduceMotion: true) == .fade)
    #expect(WDCalendarMonthMotion.effect(for: slide, reduceMotion: false) == .slide(forward: true))
    #expect(WDCalendarMonthMotion.effect(for: .fade, reduceMotion: true) == .fade)
    #expect(WDCalendarMonthMotion.effect(for: .none, reduceMotion: true) == .none)
  }

  @Test("按下缩放：0.97（press-scale 令牌）；Reduce Motion 取消缩放")
  func pressScale() {
    #expect(WDCalendarMonthMotion.pressScale == 0.97)
    #expect(WDCalendarMonthMotion.pressScale(reduceMotion: false) == 0.97)
    #expect(WDCalendarMonthMotion.pressScale(reduceMotion: true) == 1)
  }

  // MARK: 选中入场（58 号 R-1：0.9 → 1.0）

  @Test("选中入场：只在「变为选中」触发；旧格/同格/取消选中都不触发")
  func selectionEntryTrigger() {
    let a = WDCalendarDay(year: 2024, month: 9, day: 12)
    let b = WDCalendarDay(year: 2024, month: 9, day: 13)
    #expect(WDCalendarMonthMotion.selectionEntry(from: nil, to: a) == a)
    #expect(WDCalendarMonthMotion.selectionEntry(from: b, to: a) == a)
    #expect(WDCalendarMonthMotion.selectionEntry(from: a, to: a) == nil)
    #expect(WDCalendarMonthMotion.selectionEntry(from: a, to: nil) == nil)
    #expect(WDCalendarMonthMotion.selectionEntry(from: nil, to: nil) == nil)
  }

  @Test("选中入场：起点 0.9、终点 1.0（与 Android 同口径，不再是 1.05 脉冲）")
  func selectionEntryScaleIsNineToTen() {
    #expect(WDCalendarMonthMotion.selectionEntryStartScale == 0.9)
    // 终点是 1.0：没有独立的「脉冲幅度」常量，入场只会从 0.9 弹回 1.0。
    #expect(WDCalendarMonthMotion.selectionEntryStartScale < 1)
    #expect(WDCalendarMonthMotion.selectionEntrySettle == WDMotion.Duration.slower)
  }
}
