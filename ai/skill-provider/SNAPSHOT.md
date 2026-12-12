# iOS Provider 快照与复现（0.3.0-SNAPSHOT 版本声明 · 卡片仍钉 0.2.0 内容基线）

> 维护者：iOS Provider（`ai/skill-provider`）。本文件登记**当前基线、复现命令、两提交发布模型与已知偏差**。
> 2026-12-12 按 **T1.7 re-baseline** 重写、**T1.7b** 修订：`libraryVersion` 改为**预发布 `0.3.0-SNAPSHOT`**（未打 tag 分支也能构建），并把「真实 API dump」与「卡片基线」分开登记。
> 两轮都**没有新增/修改任何组件 API 与卡片**：只改 4 个 metadata 文件（provider.json / verification.json / api-cards/SOURCES.json / 本文件）。

## 1. 当前状态：**stale**（版本 0.3.0-SNAPSHOT 预发布；卡片基线仍是 0.2.0）

| 项 | 值 |
| --- | --- |
| 平台 HEAD | `f15322771f98ee747fb5c68d0f9d4837e018a6d9`（tag **0.2.1**，branch `feat/wdcalendar-month`） |
| 真实 API dump（工作树） | `api/WisdomUI.api.json` sha256 `8b3347e3…c1c08e3` = **1474 symbol entries / 1473 个唯一 path**（`Scripts/dump-api.sh` 复跑零 diff，symbols=1474） |
| 卡片内容提交 A | `33a19369b3046656bc91188fcce2e35be74a0359`（tag 0.2.0，clean）；api `fabc9aa9…` / **1463** symbol entries |
| 卡片 | **85 张**（未变）。从提交 A 重放：`wrote 85 API cards … exit 0`（2026-12-12 复跑） |
| Provider 版本 | `libraryVersion = 0.3.0-SNAPSHOT`（**预发布**：本分支未打 tag；写成 release 口径会在提交后立刻触发 `manifest.js#assertProviderTagAlignment` 的「HEAD 无版本 tag」） |
| 语义组件 | **39**（T1.3 新增 #39 `WDCalendarMonth`；动作位仍是 `WDTabBar` 的值类型/槽位） |
| 卡片覆盖 | **37/39**；无卡：`WDAssigneePicker`（本切片无卡）、`WDCalendarMonth`（新组件，iOS 卡随 T2 实现批次；当前 spec-only） |
| 生成器 pin | `EXPECTED_API_SHA = fabc9aa9…`、`EXPECTED_ICON_SHA = fc89ad39…`（**未改**，仍指向提交 A） |
| 内容哈希（声明） | `64cc7ace0c75…da4a` = `ai/skill-provider` 子树在**提交 A** 上的哈希（§3 配方）；本轮 4 个文件全在排除清单内，哈希不变（已用 `manifest.js#repoState('ios')` 复算实证） |
| 声明位置 | `provider.json#/libraryVersion`（= `0.3.0-SNAPSHOT …`）、`verification.json#/snapshot`（status=`stale`；`currentTag` 记 **0.2.1** —— 那是 api dump 的真实来源）、`verification.json#/apiCardCoverage`（39 / 37 / 2）、`api-cards/SOURCES.json#/baseline`（stale=`true`）、`wisdomdesign/ai/skill/m0/baseline.json#/repositories/ios`（**仍是 0.2.0，本仓不可改**） |

**为什么是 stale（而不是 current）**：卡片基线（提交 A）与工作树 API 相差 **+11 个符号**，全部是 Foundation 布局令牌，**没有一个是被卡片覆盖的组件或值类型**：

```
+ WDBreakpoint / WDBreakpoint.compactMax / .expandedMin / .regularMin
+ WDContentMaxWidth / WDContentMaxWidth.compact / .expanded
+ WDPaneListWidth / WDPaneListWidth.defaultWidth / .max / .min
```

所以 85 张卡仍然成立；但 `api/WisdomUI.api.json` 已不是卡片重放时的那份文件，按 `validate_provider.js` 的口径必须声明 stale。
**另一条与 stale 无关的变更（T1.7b）**：设计目录已增至 **39 个语义组件**（#39 `WDCalendarMonth`），所以 `apiCardCoverage` 从 `38 / 37 / 1` 改为 **`39 / 37 / 2`**（无卡：`WDAssigneePicker`、`WDCalendarMonth`），`foundationEntryPoints` 仍 5（卡片集合未变）。
**要转成 current** 需要跨仓 re-pin（不在本仓范围）：把 `wisdomdesign/ai/skill/m0/baseline.json` 的 `commit / trackedContentHash / apiSnapshotSha256` 同步到 `f153227 / 新 contentHash / 8b3347e3…`，再把生成器 pin 与 `SOURCES.baseline` 一起改（后者属提交 A，需单独 PR）——见 §4-3。

## 2. 复现

```bash
# ① 卡片重放（只认内容提交 A 的 api 文件；85 张，exit 0）
git -C iOS worktree add --detach /tmp/wd-ios-0.2.0 33a19369b3046656bc91188fcce2e35be74a0359
node iOS/ai/skill-provider/api-cards/generate_api_cards.js \
  --api /tmp/wd-ios-0.2.0/api/WisdomUI.api.json --out /tmp/api-cards-020
# → wrote 85 API cards to /tmp/api-cards-020 (snapshot=baseline: 0.2.0 baseline (tag 0.2.0), api sha256=fabc9aa9…)
git -C iOS worktree remove --force /tmp/wd-ios-0.2.0

# ② 平台门禁（exit 0）
node iOS/ai/skill-provider/validate_provider.js

# ③ 真实 API dump 自证（需要先跑 PR-1 的 build-for-testing）
xcodebuild build-for-testing -scheme WisdomDesign-iOS-Package -destination "platform=iOS Simulator,id=<UDID>" \
  -derivedDataPath .build/dd SWIFT_ACTIVE_COMPILATION_CONDITIONS='$(inherited) WD_API_SMOKE'
Scripts/dump-api.sh     # → 与基线零 diff（symbols=1474）
```

- **对工作树直接跑生成器是预期失败**：pin 指向提交 A，工作树 api 是 0.2.1，生成器故意 exit 1（"any other API/icon pair exits 1"）——这是防漂移，不是故障。
- 0.1.1 的 83 张卡仍可从 tag `0.1.1` 用该版本的生成器复现；0.2.0 起单 pin 指向提交 A。

## 3. 两提交发布模型与 contentHash 配方

| 提交 | 内容 | 是否入哈希 |
| --- | --- | --- |
| **A（内容）** | 组件源码与 `api/WisdomUI.api.json`、`api-cards/*`（含生成器）、`capabilities.json`、`templates/**`、`tools/**`、`CI-INTEGRATION.md` | ✅ |
| **B（metadata）** | `provider.json`、`verification.json`、`api-cards/SOURCES.json`、`SNAPSHOT.md`、`libraryVersion` 与 tag | ❌（排除） |

配方：sha256 over 排序后的 `"<path>\0<file sha256>"` 行，范围 `ai/skill-provider`，排除上述四个 metadata 文件。
实现 = `wisdomdesign/tools/ai-skill/lib/manifest.js#REPOSITORIES.ios.exclude`，重算断言 =
`wisdomdesign/tools/ai-skill/tests/provenance-hash.test.js`（从 `baseline.repositories.ios.commit` 复算）。

**T1.7 的改法就是这条模型的具体用法**：只改 4 个 B 文件 → `repoState('ios').contentHash` 仍等于 `64cc7ace…`（工作树实测），因此 `provider.json#/source` 的 `commit` / `contentHash` 一个字都不用动。

## 4. 已知偏差

1. **0.1.1 期遗留**：`api-cards/generate_api_cards.js` 的 pin 与 `capabilities.json#/componentCoverage/experimental` 曾在 metadata 期改动，0.1.1 已折进内容提交 A；0.2.0 起二者都在 A 内。
2. **dist 状态**：`wisdomdesign/dist/ai-skill/v1.0.0/` 由 0.2.0 打包流程重建（core / ios / android / all 四包），见 `checksums.json`；本文件不记录 dist 内容。
3. **0.2.1 起 snapshot=stale（新增，2026-12-12）**：卡片内容基线停在提交 A（0.2.0）。HEAD 0.2.1 的 11 个新符号是 Foundation 布局令牌，无卡片、无消费方 typecheck 覆盖。转 current 的唯一路径是跨仓 re-pin（`wisdomdesign/ai/skill/m0/baseline.json` + 生成器 pin + `SOURCES.baseline` 同批改），责任 = 流水线负责人，本仓不自行改跨仓基线。
4. **`CI-INTEGRATION.md` 是提交 A 的文件**，其 §"平台责任与后续接线"里的历史行（"0.2.0 … snapshot=current"）按当时事实保留、不回改；当前状态以本文件与 `verification.json#/snapshot` 为准。
5. **tag / 打包时序（T1.7 记录，T1.7b 已改口径）**：`manifest.js#assertProviderTagAlignment` 判的是「**HEAD 上的 tag** vs `libraryVersion`」。T1.7 曾写 `libraryVersion = 0.2.1`，那只在「HEAD 恰好钉着 0.2.1 tag」的瞬间成立；**提交后 HEAD 不在任何 tag 上**，release 口径会立刻触发「HEAD 无版本 tag」而让 build 失败（等于把门禁变成"不许提交"）。T1.7b 因此改为**预发布 `0.3.0-SNAPSHOT`**：`assertProviderTagAlignment` 对未打 tag 的 HEAD 只要求版本带 `-`（预发布）即可通过，所以**提交前后都能构建**。
   **发布时（M5）要补的动作**：① 把 `libraryVersion` 从 `0.3.0-SNAPSHOT` bump 成 `0.3.0`；② 在**同一个提交**上打 tag `0.3.0`（tag 只增不改；`0.2.1` 已发布、`0.2.2` 被 `fix/wdbutton-loading-log` 占用，都不能复用）；③ 重跑本文件的 §2 两条命令。

## 5. 未验证

- 真机/模拟器 UI 矩阵、VoiceOver 焦点顺序（见 `verification.json#/unverified`）。
- 0.2.0 的两张新卡（`WDTabBar.accessory` / `WDTabBarAccessory.main`）：未针对新重载重跑 consumer build / 最小 typecheck / UI 矩阵（沿用 0.1.1 证据）。
- 动作位视觉截图（浅/深、非默认槽位、RTL）与真机禁用态读屏仍为【未验证】。
- **0.2.1 的 +11 个 Foundation 令牌符号**：无卡片、无消费方编译证据；本轮只跑了 library `build-for-testing` + `dump-api` 零 diff + `validate_provider`，**没有**跑 consumer build / UI 矩阵 / 真机。
- **#39 `WDCalendarMonth` 无 iOS API 卡**：设计目录已把它算作语义组件（39），但 iOS 侧还没有这个组件的源码与卡（随 T2 实现批次）；本轮只是把它如实登记进 `apiCardCoverage.withoutCards`（spec-only），**没有**为它造卡、也没有声称它可用。
