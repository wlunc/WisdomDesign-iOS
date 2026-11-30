import SwiftUI

@testable import WisdomUI

/// iOS golden page 的测试侧组合（**不进发布面**；快照与交互测试共用）。
///
/// 组合口径 = design「横屏一级页 / iPad 分栏」：手机横屏单列（边距 20、内容最大宽 640 居中、
/// 导航内联 44、Tab 栏底部等宽）；iPad 分栏 = list（pane 320）+ detail / 空详情。
@MainActor
enum WDGoldenPageFixtures {
  /// 列表项（golden page 的样例数据）。
  struct TaskItem: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let icon: WDIconName
  }

  /// 首页任务（4 条）。
  static let tasks: [TaskItem] = [
    .init(id: "task-1", title: "整理储物间", subtitle: "今天 18:00 前", icon: .task),
    .init(id: "task-2", title: "擦窗", subtitle: "已完成", icon: .chore),
    .init(id: "task-3", title: "更换床单", subtitle: "明天", icon: .chore),
    .init(id: "task-4", title: "采购清洁剂", subtitle: "本周", icon: .shopping),
  ]

  /// Tab 栏四项（2–5 项等分）。
  static let tabItems: [WDTabBarItem] = [
    .init(id: "today", icon: .home, label: Text(verbatim: "今天")),
    .init(id: "tasks", icon: .todo, label: Text(verbatim: "任务")),
    .init(id: "family", icon: .members, label: Text(verbatim: "家庭")),
    .init(id: "me", icon: .profile, label: Text(verbatim: "我的")),
  ]

  /// 固定宽度画布：内部填满宽度，供 `WDLayoutMetricsScope` 量到目标宽（快照 canvas 由外层给）。
  static func widthCanvas<V: View>(_ view: V, values: WDColorValues) -> some View {
    view
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
      .background(values.bgGrouped)
      .modifier(WDLayoutMetricsScope())
      .wdTheme(WDTheme(colors: values))
  }

  /// 列表分组（`onSelect == nil` ⇒ 行不可点；`limit` 只取前 n 条，用于横屏首屏）。
  static func listSection(
    selection: Set<String> = [],
    onSelect: ((String) -> Void)? = nil,
    limit: Int? = nil
  ) -> some View {
    let items = limit.map { Array(tasks.prefix($0)) } ?? tasks
    return WDListSection(items: items, selection: selection, header: Text(verbatim: "今天")) {
      task, context in
      WDListRow(
        title: Text(verbatim: task.title),
        subtitle: Text(verbatim: task.subtitle),
        leading: .icon(task.icon),
        trailing: .disclosure,
        isSelected: context.isSelected,
        showsSeparator: !context.isLast,
        action: onSelect.map { select in { select(task.id) } }
      )
    }
  }

  /// 横屏一级页（iPhone landscape 844×390）。
  struct LandscapePrimaryPage: View {
    let values: WDColorValues

    var body: some View {
      VStack(spacing: 0) {
        WDNavigationBar(
          title: Text(verbatim: "今天"),
          mode: .largeTitle,
          style: .glass,
          actions: [
            .init(
              id: "add", icon: .add, accessibilityLabel: Text(verbatim: "新建任务"), action: {})
          ]
        )
        ScrollView {
          WDGoldenPageFixtures.listSection(limit: 2)
            .frame(maxWidth: WDResponsiveTokens.ContentMaxWidth.compact, alignment: .leading)
            // 设计 09-layout §5.1：手机横屏左右边距 20（非令牌，横向留白规则）。
            .padding(.horizontal, 20)
            .padding(.vertical, WDSpacing.s4)
            .frame(maxWidth: .infinity)
        }
        // Tab 栏：宿主负责安装。fixedSize 让出完整固有高度；底部 24pt 模拟横屏底部安全区
        // （真实 App 由宿主 safeAreaInset / 安全区承担一次，F 键 insets.strategy.*，不叠加）。
        WDTabBar(items: WDGoldenPageFixtures.tabItems, selection: .constant("today"))
          .fixedSize(horizontal: false, vertical: true)
          .padding(.bottom, 24)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
      .background(values.bgGrouped)
      .modifier(WDLayoutMetricsScope())
      .wdTheme(WDTheme(colors: values))
    }

  }

  /// iPad 分栏页（1024×768）：list + detail；未选中显示空详情。
  struct PadSplitPage: View {
    let values: WDColorValues
    @Binding var selection: String?
    let onBack: () -> Void
    var onDetailAppear: ((String) -> Void)?
    var onEmptyAppear: (() -> Void)?

    var body: some View {
      VStack(spacing: 0) {
        WDNavigationBar(
          title: Text(verbatim: "家庭"),
          mode: .largeTitle,
          style: .glass,
          backAccessibilityLabel: selection == nil ? nil : Text(verbatim: "返回列表"),
          onBack: onBack,
          actions: [
            .init(
              id: "edit", icon: .edit, accessibilityLabel: Text(verbatim: "编辑"), action: {})
          ]
        )
        WDListDetailContainer(selection: $selection) {
          ScrollView {
            WDGoldenPageFixtures.listSection(
              selection: selection.map { [$0] } ?? [],
              onSelect: { selection = $0 }
            )
            .padding(.horizontal, WDSpacing.s4)
            .padding(.vertical, WDSpacing.s4)
          }
          .background(values.bgGrouped)
        } detail: { id in
          detailView(id)
            .onAppear { onDetailAppear?(id) }
        } emptyDetail: {
          WDEmptyState(
            icon: .task,
            title: Text(verbatim: "选择左侧的任务"),
            message: Text(verbatim: "这里会显示任务详情。")
          )
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(values.bgGrouped)
          .onAppear { onEmptyAppear?() }
        }
      }
      .modifier(WDLayoutMetricsScope())
      .background(values.bgCanvas)
      .wdTheme(WDTheme(colors: values))
    }

    private func detailView(_ id: String) -> some View {
      let title = WDGoldenPageFixtures.tasks.first(where: { $0.id == id })?.title ?? ""
      return ScrollView {
        VStack(alignment: .leading, spacing: WDSpacing.s5) {
          Text(verbatim: title)
            .wdFont(WDType.title2)
            .foregroundStyle(values.textPrimary)
          WDFormRow(label: Text(verbatim: "状态")) {
            Text(verbatim: "进行中")
              .wdFont(WDType.body)
              .foregroundStyle(values.textPrimary)
          }
          WDFormRow(label: Text(verbatim: "负责人"), helper: Text(verbatim: "可随时改派")) {
            Text(verbatim: "妈妈")
              .wdFont(WDType.body)
              .foregroundStyle(values.textPrimary)
          }
          WDCard(style: .sunken) {
            VStack(alignment: .leading, spacing: WDSpacing.s2) {
              Text(verbatim: "备注")
                .wdFont(WDType.headline)
                .foregroundStyle(values.textPrimary)
              Text(verbatim: "阳台的窗户也一起擦一下。")
                .wdFont(WDType.footnote)
                .foregroundStyle(values.textSecondary)
            }
          }
        }
        .padding(WDSpacing.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .background(values.bgCanvas)
    }
  }
}
