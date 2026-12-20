# iOS Provider 快照与复现（0.2.8 基线 · 96 卡）

> 维护者：iOS Provider（`ai/skill-provider`）。本文件登记**当前基线、复现命令、两提交发布模型与已知偏差**。
> 2026-12-20 重钉：从停滞在 0.2.5-era 的 A‴ `aa5b89e`（API `a26cb5d0` / 1537 symbols / 92 卡）前移到 **0.2.8 内容提交 A `a6d2b13`**（API `9d01f130` / **1567 symbols** / **96 卡**）。本次把 0.2.6 v0.4 `spans` / `maxSpanLanes` / 六色、0.2.7 `WDCalendarMark.accentCount` 与 0.2.8 `WDCalendarDayState.accentCount` 的无障碍出口一并带入 API 卡与验证证据；0.2.6 / 0.2.7 遗留的 provider 欠账在 0.2.8 清偿。

## 1. 当前状态：**current**（卡片与 API 同一快照）

| 项 | 值 |
| --- | --- |
| 内容提交 A | **`a6d2b13e17d365c7dedcd5b3a239a459b2db23c4`**（clean；0.2.7 / 0.2.8 源码、测试、demo、基线图、文档 + 重生成的 provider payload） |
| metadata 提交 B | 本文件所在提交（分支 `main`；`provider.json` / `verification.json` / `api-cards/SOURCES.json` / `SNAPSHOT.md` + 本仓 tag `0.2.8`）；metadata-only，不入 trackedContentHash |
| trackedContentHash | **`cac7e2233c0656f750f3886595bb30c68be8a6e7f3696289f95e1900f1b61f06`**（`ai/skill-provider` 排除下列四个 metadata 文件；A / B 同值） |
| 真实 API dump | `api/WisdomUI.api.json` sha256 **`9d01f1300e45b1b2e7c1e891e56fc79a2841383294fbb8702e02ceec0ceaa10f`** = **1567 symbol entries**（`Scripts/dump-api.sh` 从带 `WD_API_SMOKE` 的模拟器构建模块生成） |
| 卡片 | **96 张** = 原 92 + 4 个 v0.4 公开 span 值类型卡（`WDCalendarSpans`、`WDCalendarSpan`、`WDCalendarSpanState`、`WDCalendarSpanTone`）；原 92 = 85 + #39 `WDCalendarMonth` 及其 6 个值类型 |
| 变更的旧卡 | `WDCalendarMark.main`：`init(count:isOverdue:accentCount:)`，说明强调优先于逾期与状态出口；`WDCalendarDayState.main`：七字段签名与读屏口径；`WDCalendarMonth.main`：15 参数 init / v0.4 纠正旧「无动效」述 |
| 卡片覆盖 | **38/39** catalog 组件（`WDAssigneePicker` 仍 spec-only）；`apiCardCoverage.foundationEntryPoints = 15`（校验器口径 = 全部卡片 component 名去重 − catalog 覆盖）；foundation 实际入口点计数沿用旧口径，非本次新增语义 |
| 生成器 pin | `EXPECTED_API_SHA = 9d01f130…`、`EXPECTED_ICON_SHA = 4b4798f9…`（49 图标，未变） |
| 快照状态 | `snapshot.status = current`（baseline API == current API == `9d01f130`）；`SOURCES.baseline.stale = false`；`validate_provider.js`：**96 cards, coverage=38/39, status=experimental, snapshot=current** |
| 语义组件 | **39**（#39 `WDCalendarMonth` 已落地；动作位仍是 `WDTabBar` 的值类型 / 槽位） |
| 跨仓对齐 | `wisdomdesign/ai/skill/m0/baseline.json#/repositories/ios` = commit **A `a6d2b13`** / `trackedContentHash cac7e223…` / `apiSnapshotSha256 9d01f130…` / `apiSnapshotSymbolCount 1567` / toolchain Xcode 27.2 · Swift 6.4.2 · iphonesimulator27.2；与 provider 声明一致 |
| 发布 tag | `0.2.7` = `56ff723`（历史 tag 保留不动，当时 provider 未重钉）；`0.2.8` = 本 metadata 提交 B。`manifest.js#assertProviderTagAlignment` 要求 HEAD 唯一 semver tag 与 `libraryVersion` 首个 semver 一致，当前均为 `0.2.8` |

## 2. 复现

```bash
# ① 卡片重放（只认 pin 指向的 0.2.8 api；96 张，exit 0）
node iOS/ai/skill-provider/api-cards/generate_api_cards.js \
  --api iOS/api/WisdomUI.api.json --out /tmp/api-cards-0.2.8
# → wrote 96 API cards … (snapshot=baseline: 0.2.8 baseline (WDCalendarMonth 15-param / v0.4 spans / accentCount), api sha256=9d01f130…)

# ② 平台门禁（exit 0）
node iOS/ai/skill-provider/validate_provider.js
# → M2 iOS provider validation passed: 96 cards, recomputed status=experimental, snapshot=current, coverage=38/39

# ③ 真实 API dump 自证（需要先在当前内容树 build-for-testing）
xcodebuild build-for-testing -scheme WisdomDesign-iOS-Package -destination "platform=iOS Simulator,id=<UDID>" \
  -derivedDataPath .build/dd SWIFT_ACTIVE_COMPILATION_CONDITIONS='$(inherited) WD_API_SMOKE'
Scripts/dump-api.sh     # 与基线零 diff（symbols=1567）；clean commit 后 exit 0
```

生成器只写 `api-cards/*.json` 与 `api-cards/index.json`；`SOURCES.json`、`provider.json`、`verification.json`、本文件是随 pin 维护的 metadata。重跑默认输出会得到相同 96 张卡与 index。

## 3. 两提交发布模型与 contentHash 配方

| 提交 | 内容 | 是否入哈希 |
| --- | --- | --- |
| **A（内容）** | 组件源码、测试、demo、基线图、文档与 `api/WisdomUI.api.json`、`ai/skill-provider/api-cards/*`（含生成器）、`capabilities.json`、`templates/**`、`tools/**`、`CI-INTEGRATION.md` | ✅ |
| **B（metadata）** | `provider.json`、`verification.json`、`api-cards/SOURCES.json`、`SNAPSHOT.md`、`libraryVersion` 与 tag（本仓 `0.2.8`）；跨仓 baseline 的 iOS 段 | ❌（排除） |

配方：sha256 over 排序后的 UTF-8 `"<path>\0<file sha256>"` 行，范围 `ai/skill-provider`，排除上述四个 metadata 文件。实现 = `wisdomdesign/tools/ai-skill/lib/manifest.js#REPOSITORIES.ios.exclude`；`repoState('ios')` 在干净 B 树上重算得到 `cac7e223…`，与 A 内容同值。

## 4. 已知偏差与边界

1. **历史欠账已清偿**：0.2.6 只把 `libraryVersion` 改为 0.2.6 并在旧 `SNAPSHOT.md` 记偏差，没有重钉 1537-symbol 卡片；0.2.7 tag 完全没有改 `ai/skill-provider`，旧 `provider.json#status.reason` 342 字还超出 schema 300 上限。0.2.8 改为 194 字内、重新生成 96 卡并更新全部证据；旧 tag `0.2.6` / `0.2.7` 不移动、不删除。
2. **卡片 symbol 长度上限（api-card.schema.json）**：`WDCalendarMonth` 的 15 参数 init 路径超过 `symbol.maxLength = 200` ⇒ `WDCalendarMonth.main` 仍锚在**类型符号** `WDCalendarMonth` 上；完整 init 逐字 decl 在 api 快照与冻结档 §2。单条 `limitations` 也受 schema 300 字上限约束，本次新说明已拆成多条（最终 validator schema 全绿）。
3. **tag / 打包时序**：内容 A 提交时 HEAD 无新 tag；metadata B 提交后在本仓 HEAD 打 `0.2.8`。`manifest.js#assertProviderTagAlignment` 读取 HEAD 的 tag，要求首个 semver 与 `provider.json#/libraryVersion` 一致。A 的 metadata 仍是历史旧值，只有 B 起声明新 pin；打包必须基于 B 的干净树。
4. **卡片证据等级**：96 张卡仍全部 `evidence = discovered`（只读公开符号图），provider 推导状态是 `experimental`，不冒充 `verified`。
5. **基础入口计数**：当前 `foundationEntryPoints` 由 validator 的「卡片 component 去重数 − catalog 覆盖数」机械推导；新增四个 span 值类型各占一张类型卡后为 15。值类型卡不是 catalog 语义组件；catalog 仍 39 组件 / 38 有卡。
6. **历史文件保留**：`CI-INTEGRATION.md` 等按当时事实记录的内容不改写；当前状态以本文件、`provider.json`、`verification.json` 为准。`verification.json` 内既有命令证据按历史执行日期保留，本轮重新执行的命令另记本轮日期与结果。

## 5. 未验证（不得写成已通过）

- 真机 / 真机 VoiceOver、独立设计签发、键盘与系统返回交互、host load 未验证；`verification.json#/unverified` 保留。
- 本轮执行了 iOS simulator build-for-testing、完整 `WisdomUITests`、日历两套原有快照 + 新增 accent 8 态、demo 编译、provider 卡重放与校验、设计 catalog 测试、本地全量 skill 打包；**没有**重跑 AIStarter 的完整 GoldenPageMatrix UI 矩阵或全量 400+ 张跨组件快照，也没有为 `WDCalendarMonth` 写通过的消费者页面运行结果。AI 页面生成器应依据 96 张卡的真实签名与 `experimental` 状态使用，不将 discovered 卡当作真机 verified。
- 新强调色点的浅 / 深 / AX3 / RTL 8 张快照已由套件回放一致并人工抽看代表图；真机观感、实际 VoiceOver 朗读顺序未验，不把像素基线等同真机无障碍验收。
