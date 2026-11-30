import Foundation
import Testing

@testable import WisdomUI

/// 响应式令牌镜像（U 键）与设计仓令牌源的同批自证。
///
/// 背景：`breakpoint.*` / `content.maxWidth.*` / `pane.listWidth.*` 已进
/// `../wisdomdesign/tokens/wisdom.tokens.json`，但生成器尚未 emit（TODO(t8)），
/// 所以 iOS 侧是手写镜像。本套用例**直接读令牌源**逐键断言：设计仓改值而镜像没跟上 ⇒ 红。
/// 缺令牌文件/缺键 = **fail**（不 skip；与 `WDContractsTests` 同一纪律）。
@Suite("响应式令牌镜像（U 键）")
struct WDResponsiveTokenTests {
  /// 令牌源读取失败（缺文件 / 缺键 / 值不是数字）。
  enum TokenSourceError: Error {
    /// 找不到令牌源文件。
    case missingSource(String)
    /// 路径不通或 `$value` 不是数字。
    case malformed(path: [String])
  }

  /// 设计仓根目录（`WDContracts.locate()` 给的是 `wisdomdesign/contracts`）。
  private static func designRoot() throws -> URL {
    try WDContracts.locate().deletingLastPathComponent()
  }

  /// 读 `tokens/wisdom.tokens.json` 的一个 `$type: dimension` 叶子（值是字符串）。
  private static func dimension(_ path: [String]) throws -> CGFloat {
    let url = try designRoot().appendingPathComponent("tokens/wisdom.tokens.json")
    guard let data = try? Data(contentsOf: url) else {
      throw TokenSourceError.missingSource(url.path)
    }
    guard var node = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
      throw TokenSourceError.malformed(path: path)
    }
    for key in path {
      guard let next = node[key] as? [String: Any] else {
        throw TokenSourceError.malformed(path: path)
      }
      node = next
    }
    guard let raw = node["$value"] as? String, let value = Double(raw) else {
      throw TokenSourceError.malformed(path: path)
    }
    return CGFloat(value)
  }

  @Test("断点令牌：breakpoint.compact.max / regular.min / expanded.min")
  func breakpointTokens() throws {
    let compactMax = try Self.dimension(["breakpoint", "compact", "max"])
    let regularMin = try Self.dimension(["breakpoint", "regular", "min"])
    let expandedMin = try Self.dimension(["breakpoint", "expanded", "min"])
    #expect(compactMax == WDResponsiveTokens.Breakpoint.compactMax)
    #expect(regularMin == WDResponsiveTokens.Breakpoint.regularMin)
    #expect(expandedMin == WDResponsiveTokens.Breakpoint.expandedMin)
    // 令牌语义：compact.max = regular.min − 1（Compact 上界不是设计档位）。
    #expect(compactMax + 1 == regularMin)
  }

  @Test("内容最大宽令牌：content.maxWidth.compact / expanded")
  func contentMaxWidthTokens() throws {
    let compact = try Self.dimension(["content", "maxWidth", "compact"])
    let expanded = try Self.dimension(["content", "maxWidth", "expanded"])
    #expect(compact == WDResponsiveTokens.ContentMaxWidth.compact)
    #expect(expanded == WDResponsiveTokens.ContentMaxWidth.expanded)
  }

  @Test("list pane 宽令牌：pane.listWidth.min / default / max")
  func paneListWidthTokens() throws {
    let minimum = try Self.dimension(["pane", "listWidth", "min"])
    let defaultValue = try Self.dimension(["pane", "listWidth", "default"])
    let maximum = try Self.dimension(["pane", "listWidth", "max"])
    #expect(minimum == WDResponsiveTokens.PaneListWidth.min)
    #expect(defaultValue == WDResponsiveTokens.PaneListWidth.defaultWidth)
    #expect(maximum == WDResponsiveTokens.PaneListWidth.max)
  }

  @Test("镜像值有序：pane.min ≤ pane.default ≤ pane.max；content.compact < content.expanded")
  func mirrorValuesAreOrdered() {
    #expect(WDResponsiveTokens.PaneListWidth.min <= WDResponsiveTokens.PaneListWidth.defaultWidth)
    #expect(WDResponsiveTokens.PaneListWidth.defaultWidth <= WDResponsiveTokens.PaneListWidth.max)
    #expect(
      WDResponsiveTokens.ContentMaxWidth.compact < WDResponsiveTokens.ContentMaxWidth.expanded)
  }
}
