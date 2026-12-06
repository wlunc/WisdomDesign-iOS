import Foundation
import SwiftUI

/// 性能样本的统一测量与输出（采集器 = `Scripts/collect-perf.sh`，判定器 = `Scripts/check-perf.sh`）。
///
/// 输出两行：
///   · `WDPERF <组> <样本> median=<ms> min=<ms> n=<int>` —— **采集器只认这一行**；
///   · `<组>PERF <样本> avg=<ms> min=<ms> n=<int>` —— M4/M5 出口报告引用的历史格式，保留不删。
///
/// **为什么每轮渲染 `rendersPerSample` 次再折算**：单次 `ImageRenderer` 只有 1–2ms，
/// 实测中位数跨轮波动 **63%**（P90 240%），噪声完全盖过信号 ⇒ 无法支撑阈值判定。
/// 循环后按单次折算，把信号抬到几十 ms 量级（对齐 `docs/SPEC.md` §1.5.5 的「渲染 1 次 × N 循环」），
/// 同样的 3 轮实测下波动降到可用于容差判定的量级。
enum WDPerfReport {
  /// 每轮计时的渲染次数（折算为单次耗时）。
  static let rendersPerSample = 20

  /// 预热轮次（前若干轮丢弃：首帧与模块懒加载会把均值拉高）。
  static let warmupIterations = 3

  /// 计时轮次。
  static let measuredIterations = 15

  /// 预热丢弃后的样本集合（毫秒，已折算为单次渲染）。
  struct Timings {
    let values: [Double]

    /// 参与统计的样本数。
    var count: Int { values.count }

    /// 均值（历史行用；不参与容差判定）。
    var avg: Double {
      values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
    }

    /// 中位数（偶数个取中间两个的均值；空集为 0）。**判定指标**。
    var median: Double {
      guard !values.isEmpty else { return 0 }
      let sorted = values.sorted()
      let middle = sorted.count / 2
      return sorted.count.isMultiple(of: 2)
        ? (sorted[middle - 1] + sorted[middle]) / 2
        : sorted[middle]
    }

    /// 最小值（稳态，离群点最少）。
    var min: Double { values.min() ?? 0 }
  }

  /// 测量一个视图的单次渲染墙钟耗时（毫秒）。
  ///
  /// - Parameters:
  ///   - view: 待测视图；宽度由调用方给定以保持与历史基线可比。
  ///   - width: 画布宽度（pt）。
  @MainActor
  static func measure(_ view: AnyView, width: CGFloat) -> Timings {
    var samples: [Double] = []
    samples.reserveCapacity(measuredIterations - warmupIterations)
    for index in 0..<measuredIterations {
      let start = Date()
      for _ in 0..<rendersPerSample {
        let renderer = ImageRenderer(
          content: view.frame(width: width, alignment: .topLeading))
        renderer.scale = 1
        _ = renderer.uiImage
      }
      let elapsed = Date().timeIntervalSince(start) * 1000 / Double(rendersPerSample)
      if index >= warmupIterations { samples.append(elapsed) }
    }
    return Timings(values: samples)
  }

  /// 输出一个样本的两行结果。
  static func emit(group: String, name: String, timings: Timings) {
    print(
      String(
        format: "%@PERF %@ avg=%.2f min=%.2f n=%d",
        group, name, timings.avg, timings.min, timings.count))
    print(
      String(
        format: "WDPERF %@ %@ median=%.2f min=%.2f n=%d",
        group, name, timings.median, timings.min, timings.count))
  }
}
