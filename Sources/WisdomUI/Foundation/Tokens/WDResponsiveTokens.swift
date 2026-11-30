import SwiftUI

// 横版 MVP 的响应式令牌镜像（U 键；设计 `09-layout.md` §5.5.5）。
//
// **为什么是手写镜像**：真源 = `../wisdomdesign/tokens/wisdom.tokens.json`
// （tokens v1.1.0 · sha256:e13e40ce8d8d）已新增 `breakpoint.*` / `content.maxWidth.*` /
// `pane.listWidth.*` 三组，但生成器 `tools/token-build/build.js` 目前只 emit
// size / space / radius / typography / color / material / motion 等组，**尚未 emit 这三组**
// ⇒ `Foundation/generated/WDTokens.swift` 里没有对应常量；`build.js --check` 绿只证明 banner
// 的 sha 一致，不证明这三组有产物。
//
// 按 R12「不手改生成物」，镜像放在手写令牌层（本文件在 R7 的 `Tokens/` 白名单内，与
// `WDTokenTypes.swift` 同层）。`WDResponsiveTokenTests` 直接读设计仓令牌 JSON 逐键断言，
// 漂移即红。
//
// TODO(t8 / OpenSpec 1.7)：生成器补齐 `breakpoint.*` / `content.maxWidth.*` /
// `pane.listWidth.*` 三组并两端重生成后，删除本文件、改用 `generated/` 常量
// （调用点不变：`WDResponsiveTokens.X.Y` → 生成的同名常量）。
//
// 镜像的九个值全部是 U 令牌（两端必须一致）；detail pane 最小 480 与分栏阈值 840 是布局
// 规则、不建令牌（令牌文件 `pane` 组的 `$description` 明确登记），因此不在本文件。

/// 响应式布局的 U 令牌镜像（内部；组件不得直接读，只读 `WDLayoutMetrics`）。
enum WDResponsiveTokens {
  /// 容器宽断点（pt）：Compact < 428、Regular 428–743、Expanded ≥ 744。
  enum Breakpoint {
    /// `breakpoint.compact.max` = 427（Compact 上界 = 428 − 1；不是一个设计档位）。
    static let compactMax: CGFloat = 427
    /// `breakpoint.regular.min` = 428（Regular 下界）。
    static let regularMin: CGFloat = 428
    /// `breakpoint.expanded.min` = 744（Expanded 下界）。
    static let expandedMin: CGFloat = 744
  }

  /// 内容最大宽（pt；Page Spec 只引符号名，不写数值）。
  enum ContentMaxWidth {
    /// `content.maxWidth.compact` = 640（手机，含横屏，单列）。
    static let compact: CGFloat = 640
    /// `content.maxWidth.expanded` = 720（平板 / 宽容器）。
    static let expanded: CGFloat = 720
  }

  /// list pane 宽（pt；分栏时列表限宽，detail 最小宽另算）。
  enum PaneListWidth {
    /// `pane.listWidth.min` = 320。
    static let min: CGFloat = 320
    /// `pane.listWidth.default` = 320。
    static let defaultWidth: CGFloat = 320
    /// `pane.listWidth.max` = 360。
    static let max: CGFloat = 360
  }
}
