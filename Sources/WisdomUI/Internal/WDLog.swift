import os

/// 库内诊断日志（**仅 Internal 层**；`Internal/` 是 R15 的日志白名单目录）。
///
/// 用途 = 契约违例的**非中断**记录（漏传必填文案、项目数越界等）。
/// **只在 DEBUG 构建输出**：release 编译为 no-op —— 不写日志、不断言，宿主进程永不因契约违例中断。
/// 子系统 = 库固定标识（不从宿主 bundle 推导）；不进公开 API（R6：Internal 零 public）。
enum WDLog {
  #if DEBUG
    /// 日志子系统；宿主可在 Console 里按它过滤本库的诊断输出。
    private static let logger = Logger(subsystem: "io.github.wlunc.wisdom", category: "diagnostics")
  #endif

  /// 记录一条契约违例的 warning（**仅 DEBUG**；release 为 no-op、不中断执行）。
  static func warning(_ message: String) {
    #if DEBUG
      logger.warning("\(message, privacy: .public)")
    #endif
  }
}
