# N1 附属动作位 · iOS 语义容器原型与实装证据（tracked 证据文档）

- 归属：**N1 / WDTabBarAccessory（0.2.0）**
- 首版：2026-11-29（任务 T3 原型 → T5 实装 → **T6 固化为本 tracked 文档**）
- 关联：`docs/15-tabbar-accessory.md`（设计真源 §11）、`docs/specs/02-advanced.md` #34 §3/§6/§8–§10、`docs/SPEC.md` §2.9、契约 `contracts/WDTabBar.yaml`
- 本文件的目的：把「语义容器能否表达 / 哪种形态可行」的**原型结论**从临时目录沉淀为**入库可查**的证据；
  `iOS/.review-temp/**` 只是过程日志，**不作为唯一证据**，也不进 git。

---

## 1. 结论（TL;DR）

**能表达，但只有一个可行形态**：

```text
胶囊容器（.accessibilityElement(children: .contain)，不可聚焦、无名称）
├─ tab 组容器（.accessibilityElement(children: .contain)；m 个 Tab Button）
└─ 动作位 Button（sibling；不挂 selected、不是 tab、不计入 m）
```

**硬前提：视觉上 Tab 必须仍是「一行」**——一个 HStack 排 n 个 Tab（宽 = (内容宽 − 44)/n），
在第 k 槽位留 **44pt 间隔**，动作位用 `overlay` **叠加定位**到该间隔；
不是左右两组 HStack、不是 `.center` 对齐、不是把动作位插成行容器第 n+1 个子元素。

---

## 2. 环境与复跑命令

| 项 | 值 |
| --- | --- |
| 工具链 | **Xcode 27.2 (27B52)** |
| 模拟器 | **iPhone 17 · iOS 26.5** · UDID `4FB9B249-76EC-4722-8D6B-75CEA9ABE82A` |
| 渲染器 | TabBar 属玻璃类 ⇒ `UIHostingController + drawHierarchy`（SPEC §1.6） |

**复跑（tracked 路径；全部在 `iOS/` 下执行）**

```bash
# ① 语义 / 几何 / 交互断言（tracked demo 场景 + tracked XCUITest）
xcodebuild test -project Examples/WisdomUIDemo/WisdomUIDemo.xcodeproj -scheme WisdomUIDemo \\
  -destination 'platform=iOS Simulator,id=<UDID>' \\
  -only-testing:WisdomUIDemoUITests/TabBarAccessoryUITests

# ② 纯逻辑单测（槽位夹取 / 宽度公式 / 展开-收起不变式 / 旧路径同尺寸）
xcodebuild test -scheme WisdomDesign-iOS-Package -destination 'platform=iOS Simulator,id=<UDID>' \\
  -derivedDataPath .build/dd -only-testing:WisdomUITests/Components/WDTabBarTests

# ③ 全量 PR 门禁（结构 / 格式 / 编译 / 单测 / 符号快照）
Scripts/ci.sh pr
```

- ① 的断言在 `Examples/WisdomUIDemo/WisdomUIDemoUITests/WisdomUIDemoUITests.swift` 的 `TabBarAccessoryUITests`；
  demo 场景在 `Examples/WisdomUIDemo/WisdomUIDemo/DemoM5Variants.swift` 的 `DemoTabBarAccessorySample`（详情页 → WDTabBar → 「档位/形态」段）。
- ② 的纯函数在 `Sources/WisdomUI/Components/Composites/WDTabBar/WDTabBar.swift`（`resolvedSlotIndex` / `tabWidth` / `accessoryCenterX`）。
- 原型期（T3）的临时清单（a/b/c 三候选）**已还原**；重建方法见 §3.3。

**本次实跑（2026-11-29，T6）**

| 命令 | 结果 |
| --- | --- |
| `Scripts/ci.sh pr` | **全绿**：PR-0 6.87s / PR-1a 59.93s / PR-1b 196.81s（**414 tests / 49 suites passed，2 known issues**，passed=412 failed=0）/ PR-2 10.63s（`与基线零 diff，symbols=1463`） |
| `-only-testing:WisdomUIDemoUITests/TabBarAccessoryUITests` | **passed**（18.6s，TEST EXECUTE SUCCEEDED） |
| 快照：`M5SnapshotTests` + `M5TabBarAccessorySnapshotTests` | 新增 16 态 **skipped**（基线未入库，零 PNG 写盘、Baselines 零改动）；既有 WDTabBar 8 态仍为本机环境漂移（1.8%–4.2%，与 T5 对照实验逐位相同） |

> **跑 PR 门禁的前置说明**：本仓 `Scripts/dump-api.sh` 的 PR-2 会比较 `git diff --exit-code -- api/WisdomUI.api.json`；
> 本地验收时把改动 `git add`（**不提交**）即可模拟"已提交"状态，跑完 `git reset` 还原为未暂存——本次就是这样跑的（CI_EXIT=0）。

---

## 3. 关键证据

### 3.1 语义树（真 WDTabBar + 动作位，XCUITest 原文，2026-11-29）

```text
AXGLOBAL tab=0 tabGroup=0 tabBar=0                     # F5：iOS 无 tab / tablist / tabBar 角色

胶囊（旧 init）：Other → 4 × Button（无组容器、无动作位）
胶囊（新重载）：Other → [ Other（tab 组容器，buttons=4）, Button（记一下，selected=false） ]
禁用动作位    ：Button enabled=false（仍在树里）
```

- 组内计数 = m（实测 4），动作位不进组、不计数；
- 动作位 `selected=false`、类型 = Button；全屏 `tab/tabGroup/tabBar = 0`。

### 3.2 几何与 B15（默认字号）

| 指标 | 实测 |
| --- | --- |
| 槽位中心 | k × (内容宽 − 44) / n + 22；与相邻 Tab 不重叠（偏差 **0.67pt**，亚像素） |
| B15 展开 vs 收起（`wdScrollOffsetY(60)`） | offX **0.0pt** / offY **0.0pt** / 宽 **0.0pt** / 高 **0.0pt**（浮点噪声级） |
| RTL（slot 1，非对称位） | 动作位中心 = 胶囊宽 − LTR 中心，偏差 **0.33pt**；Tab midX 序列严格镜像 |

> RTL 实现口径：SwiftUI 在 RTL 子树里**已经按 leading 边量测** `.position` 的 x，
> **不手工镜像**（手工镜像会镜像两次：早期版本实测偏 138.7pt）。

### 3.3 三候选与否决理由（可重建）

| 候选 | 语义树结果 | 判定 |
| --- | --- | --- |
| **a** 左右两组各 `.contain` | 胶囊下 **2 个**组容器，计数 2 / 3；读序变成「左组 → 动作位 → 右组」 | **否决**（「共 m 项」被拆坏） |
| **b** 单个 `.contain` 拍平 + `accessibilitySortPriority` | 胶囊下 **m+1 个同级子元素**（无组容器） | **否决**（等于把动作位算进 tab 组） |
| **c** `accessibilityChildren` 虚拟子元素 | 结构合格（1 组容器 + 同级按钮），但虚拟焦点框是全宽 **370×20** 条带（组容器 370×60 越出胶囊）、坐标点击映射到错误元素 | **仅兜底**（视觉必须拆两段时用，并登记两项代价） |
| **d/e** 单行 + 槽位 overlay + 内层 `.contain` | 目标结构达成、几何正确 | **采用（实装形态）** |

**重建方法**：在任意 demo 场景里渲染三个 5-Tab 行（4 Tab 亦可）——
(a) `HStack{ 左 2 项.contain ; 动作位 ; 右 3 项.contain }.contain`；
(b) 单行 + 胶囊 `.contain`（不建组容器）+ 动作位 `sortPriority(0)`；
(c) 视觉同 a，但语义用 `.accessibilityChildren { VStack{ VStack{5 Button}.contain ; Button } }`；
用 XCUITest 打印 `XCUIApplication().debugDescription` 与 `children(matching:)` 计数即可复现上表。

### 3.4 平台限制

| # | 限制 | 依据 |
| --- | --- | --- |
| 1 | 没有 `tab` / `tablist` 角色，tab 组只能是匿名 `.other` 容器 | 全屏 `tab=0 tabGroup=0 tabBar=0`（F5，M5 已登记） |
| 2 | 没有「第 n 项，共 m 项」位置文案 | 同上（语义树无位置属性） |
| 3 | 容器「不可聚焦」无法用 XCUITest 直接断言 | 只能证明容器 label 为空、无 action（**未验证**细节） |
| 4 | `accessibilitySortPriority` 对读屏顺序的作用未隔离验证 | 现形态靠**视图顺序**（动作位 overlay 在 Tab 行之后）已满足「Tab 组 → 动作位」，本功能**不依赖** sortPriority |

---

## 4. 快照：既有基线零改动 + 新增基线的状态

- **既有 WDTabBar 8 态基线：零改动**。本机跑 `WisdomUISnapshotTests/M5SnapshotTests` 时 8 态漂移 **1.8%–4.2%**；
  把 **HEAD 源码**（无动作位）临时还原后重跑，漂移量**逐位相同**（例：`light-default-ltr 0.018333333333333333`、
  `dark-default-ltr 0.03588477366255144`）⇒ **主机渲染环境差异，不是本功能回归**。
- **新增 16 态（浅/深 × 默认/AX3 × LTR/RTL × 展开/收起）**：测试代码已入库
  （`Tests/WisdomUISnapshotTests/M5TabBarAccessorySnapshotTests.swift`），但**默认 `.disabled`、基线未入库**。
  理由：本机无法区分「新增基线是否与金标机一致」，按裁决**不为绿而重录**。状态 = **【未验证】**；
  金标机录制步骤写在该文件头注释（删 `.disabled` → 跑一次写盘 → 更新 `Baselines/manifest.json` sha256 与环境 → 复跑零 diff）。

---

## 5. 未验证（不得写成「通过」）

| # | 项 | 状态 |
| --- | --- | --- |
| 1 | 真机 VoiceOver 实际朗读与焦点顺序（「Tab 组 → 动作位」） | 【未验证】（只有模拟器语义树） |
| 2 | 禁用态真机读屏读「不可用」 | 【未验证】（XCUITest 只到 `enabled=false`） |
| 3 | 视觉截图（浅/深、非默认槽位、RTL）、按下/减弱动态观感 | 【未验证】 |
| 4 | AX3 / 两行标签下的栏高与圆底居中（只按分层口径断言「无横向 reflow + 垂直居中」） | 【未验证】（设计 §7.6 允许栏高增长） |
| 5 | 新增 16 态快照基线 | 【未验证】（待金标机录制，见 §4） |

---

## 6. 变更记录

| 日期 | 变更 |
| --- | --- |
| 2026-11-29（T3） | 原型判定 a / b 否决、c 兜底、d/e 可行；平台限制复核（F5） |
| 2026-11-29（T5） | 实装 `WDTabBarAccessory` + `init(items:selection:accessory:)`；B15 0.0pt / RTL 0.33pt 实测；旧路径像素对照（漂移逐位相同） |
| 2026-11-29（T6） | 结论固化到本文件；tracked XCUITest `TabBarAccessoryUITests` + demo 样本；单测补宽度公式 / 槽位 / 收起不变式；16 态快照测试（基线待金标机） |
