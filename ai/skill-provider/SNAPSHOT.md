# iOS Provider 快照与复现（M2 基线 · 92 卡）

> 维护者：iOS Provider（`ai/skill-provider`）。本文件登记**当前基线、复现命令、两提交发布模型与已知偏差**。
> 2026-12-13 按 **M2（#39 WDCalendarMonth）** 重钉：卡片基线从 0.2.0 的 api 前移，新增 7 张卡（卡片 85 → **92**）。随后 t64 的 `text.on-brand`（第 33 槽位）新增公开符号，api 再前移到 `a26cb5d0…` / **1537 symbol entries**（当前值，见下表）。
> 2026-12-13 三次重钉：**t38** → 内容提交 **A `43b08d3…`**（`91cd70ef…`）；**t50** → **A′ `6f487a5…`**（`1638c8a1…`）；**t69** → **A‴ `aa5b89e…`**（`b790b47a…`，api 同时前移到 `a26cb5d0…` / **1537**：t64 的 `text.on-brand` 第 33 槽位新增公开符号，生成器 pin 随之前移）。跨仓 baseline 与 provider metadata 现在都指向 **A‴**；metadata-only 提交（B `4dfefb5`、B′ `32baaec`、本提交 B‴）不改变 contentHash。
> 重钉的**原因**：新公开类型在 0.2.0 的 api 里不存在，生成器无法为它们建卡 ⇒ 生成器 pin 与 `SOURCES.baseline` 必须一起前移。

## 1. 当前状态：**current**（卡片与 api 同一快照；跨仓 commit/contentHash 仍是 0.2.0）

| 项 | 值 |
| --- | --- |
| 内容提交 A‴ | **`aa5b89e94abc0de905c0ffd2b810f72053dba557`**（clean；A′ 内容 + t64 的 `text.on-brand` 33 槽位与 api 1537 + 生成器 pin 前移） |
| metadata 提交 | B = `4dfefb5`、B′ = `32baaec`、B‴ = 本文件所在提交（分支 `main`，随 `0.2.6` release commit 更新；`libraryVersion 0.2.6`）；metadata-only，不入 trackedContentHash |
| 真实 API dump（工作树） | `api/WisdomUI.api.json` sha256 `a26cb5d0…540681` = **1537 symbol entries**（`Scripts/dump-api.sh` 复跑零 diff，symbols=1537） |
| 卡片 | **92 张** = 原 85 + 7（`WDCalendarMonth` + 6 个值类型；`WDCalendarTodayButtonLabels` 是 internal，无卡） |
| 卡片覆盖 | **38/39** catalog 组件（`WDAssigneePicker` 仍 spec-only）；foundationEntryPoints = 11 |
| 生成器 pin | `EXPECTED_API_SHA = a26cb5d0…`、`EXPECTED_ICON_SHA = 4b4798f9…`（49 图标） |
| 快照状态 | `snapshot.status = current`（baseline api == current api == a26cb5d0）；`SOURCES.baseline.stale = false` |
| 语义组件 | **39**（#39 `WDCalendarMonth` 已落地；动作位仍是 `WDTabBar` 的值类型/槽位） |
| 跨仓对齐 | **已重钉到 A‴**（t69 + 本提交 B‴）：`wisdomdesign/ai/skill/m0/baseline.json#/repositories/ios` = commit **aa5b89e** / `trackedContentHash b790b47a…` / `apiSnapshotSha256 a26cb5d0…` / `apiSnapshotSymbolCount 1537`；`provider.source.commit/contentHash` 与之一致。 |

## 2. 复现

```bash
# ① 卡片重放（只认 pin 指向的 api；92 张，exit 0）
node iOS/ai/skill-provider/api-cards/generate_api_cards.js \
  --api iOS/api/WisdomUI.api.json --out /tmp/api-cards-m2
# → wrote 92 API cards … (snapshot=baseline: M2 baseline (post-#39 WDCalendarMonth), api sha256=a26cb5d0…)

# ② 平台门禁（exit 0）
node iOS/ai/skill-provider/validate_provider.js

# ③ 真实 API dump 自证（需要先跑 PR-1 的 build-for-testing）
xcodebuild build-for-testing -scheme WisdomDesign-iOS-Package -destination "platform=iOS Simulator,id=<UDID>" \
  -derivedDataPath .build/dd SWIFT_ACTIVE_COMPILATION_CONDITIONS='$(inherited) WD_API_SMOKE'
Scripts/dump-api.sh     # → 与基线零 diff（symbols=1537）；未提交时 exit 1 来自 git diff 那一步
```

## 3. 两提交发布模型与 contentHash 配方

| 提交 | 内容 | 是否入哈希 |
| --- | --- | --- |
| **A（内容）** | 组件源码与 `api/WisdomUI.api.json`、`api-cards/*`（含生成器）、`capabilities.json`、`templates/**`、`tools/**`、`CI-INTEGRATION.md` | ✅ |
| **B（metadata）** | `provider.json`、`verification.json`、`api-cards/SOURCES.json`、`SNAPSHOT.md`、`libraryVersion` 与 tag | ❌（排除） |

配方：sha256 over 排序后的 `"<path>\0<file sha256>"` 行，范围 `ai/skill-provider`，排除上述四个 metadata 文件。
实现 = `wisdomdesign/tools/ai-skill/lib/manifest.js#REPOSITORIES.ios.exclude`。

## 4. 已知偏差

1. **跨仓 baseline 已重钉到 A‴（2026-12-13，t69 + 本提交 B‴）**：`wisdomdesign/ai/skill/m0/baseline.json` 的 iOS 段 = commit **A‴ `aa5b89e…`** / `trackedContentHash b790b47a…` / `apiSnapshotSha256 a26cb5d0…`（1537）；本仓 `provider.source.commit/contentHash` 同步为 A‴ / `b790b47a…`，`verification.snapshot.baselineCommit` 与 `SOURCES.baseline.iosCommit` 也是 A‴。**两个字段描述同一棵树**（A‴ 的内容；metadata-only 提交被排除在 hash 外）。`currentRepoHead` = A‴（内容提交），`currentTagNote` 明确写「HEAD 可能是其后的 metadata-only 提交」，不再绑定某个 HEAD sha。
2. **卡片 symbol 长度上限（api-card.schema.json）**：`WDCalendarMonth` 的 13 参数 init 路径约 226 字符（schema `symbol.maxLength = 200`）⇒ `WDCalendarMonth.main` 卡锚在**类型符号** `WDCalendarMonth` 上，init 的逐字 decl 只存在于 api 快照与冻结档 §2。若要卡内直接给 init 签名，需放宽 schema 上限（跨仓）。
3. **tag / 打包时序**：`0.2.6` 为当前发布 tag（上一版 `0.2.5` 在 `e2373a1`）。`manifest.js#assertProviderTagAlignment` 判 HEAD 上的 tag；`libraryVersion` 为 `0.2.5`，与 tag 对齐（tag 只增不改）。
4. **动效 not-implemented**：组件按规格 §9 本批未实现动效（相邻月位移 / 非相邻交叉淡化 / 选中缩放 / 按下缩放 / Reduce Motion），组件当前零动画；规格侧需 design-lead 补 not-implemented 标记。
5. **`CI-INTEGRATION.md` 是提交 A 的文件**：其历史行按当时事实保留；当前状态以本文件与 `verification.json#/snapshot` 为准。

5. **0.2.6 已知偏差**：`WDCalendarMonth` v0.4 新增 `spans` / `maxSpanLanes`、`WDCalendarSpan` / `WDCalendarSpans` / `WDCalendarSpanState` / `WDCalendarSpanTone`，公开 API 为 1565 symbols；本 release 只更新版本元数据，未重钉 provider API 卡 / baseline / 验证证据（当前旧卡片对 0.2.6 API 校验会报签名 / 符号缺失，需后续 provider 重钉）。

## 5. 未验证

- 真机/模拟器 UI 矩阵、VoiceOver 焦点顺序（见 `verification.json#/unverified`）。
- consumer build / 最小 typecheck 未在 M2 之后重跑（沿用 0.2.0 证据）；M2 的 92 张卡与新参数 `todayButtonTitle` 未过消费方编译。
- 8 张 `calendar-*` 快照基线已人工目视（T2.5），但**真机**、AX 实排观感、横屏未验证。
- `provider.source.contentHash` 与内容树的一致性（见 §4-1）。
