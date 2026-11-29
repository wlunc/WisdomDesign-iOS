# iOS Provider 快照与复现（基线 0.1.1 / 0.2.0 候选）

> 维护者：iOS Provider（`ai/skill-provider`）。本文件登记**当前基线、复现命令、两提交发布模型与已知偏差**。
> 2026-11-29 按 0.1.1 发布重写；同日晚（P1 / t10）追加 0.2.0 N1「Tab 动作位」候选卡，声明状态由 `current` 改为 `stale`。
> 旧的 `c3c32f3 / 64539fe / 33 张卡` 记录作废。

## 1. 当前快照状态：stale（0.2.0 候选未提交）

| 项 | 值 |
| --- | --- |
| 内容提交 A（基线） | `6c67b27761406d94503b6b21d428105b22369fdb`（clean） |
| 发布 tag | `0.1.1` → `12170161a0b79944fa3670eaf7e3a8beccd3a304`（metadata 提交 B：provider.json / SOURCES / verification / SNAPSHOT 与 libraryVersion） |
| 基线 API 快照 | `api/WisdomUI.api.json` sha256 `5bdd7cff…3357100`（1455 symbols，83 张卡） |
| 当前工作区 API | sha256 `fabc9aa9…25e810`（1463 symbols，+8 = `WDTabBarAccessory` 类型与其 6 成员 + `WDTabBar.init(items:selection:accessory:)`） |
| 图标生成物 | `WDIconName.swift` sha256 `fc89ad39…57b959`（契约 v1.1.0，47 图标；N1 未改，两种 pin 共用） |
| 卡片 | **85 张** = 83 张 0.1.1 基线卡 + 2 张 0.2.0 候选卡（`WDTabBar.accessory`、`WDTabBarAccessory.main`）；另有 1 张基线卡 `WDTabBar.main` 在候选模式追加 1 行交叉引用 |
| 语义组件 | **38**（动作位不是第 39 个组件：`WDTabBarAccessory` 是 `WDTabBar` 的值类型/槽位，契约 `contracts/WDTabBar.yaml`） |
| 生成器 pin | 双 pin：`EXPECTED_API_SHA = 5bdd7cff…`（基线回放）+ `CANDIDATE_API_SHA = fabc9aa9…`（0.2.0 候选）；图标 pin 两种模式共用 |
| 内容哈希（声明） | `b37be91e…9a54` = `ai/skill-provider` 子树在**提交 A / tag 0.1.1** 上的哈希（§3 配方，已用干净 worktree 复算相等） |
| 内容哈希（工作区） | `f3172315…1b46`（含 0.2.0 候选内容，未提交；§4 已知偏差） |
| 声明位置 | `provider.json#/source`、`verification.json#/snapshot`（status=`stale`）、`api-cards/SOURCES.json#/baseline`（stale=`true` + `candidate` 块）、`wisdomdesign/ai/skill/m0/baseline.json#/repositories/ios` |

## 2. 复现（两种 pin，都必须可复跑）

```bash
# 1) 基线回放：用 tag 0.1.1 的 api blob（干净 worktree 或 git show）
git -C iOS worktree add --detach /tmp/wd-ios-0.1.1 0.1.1
node iOS/ai/skill-provider/api-cards/generate_api_cards.js \
  --api /tmp/wd-ios-0.1.1/api/WisdomUI.api.json --out /tmp/api-cards-baseline
# exit 0 → "wrote 83 API cards … (snapshot=baseline …)"；与 0.1.1 卡集逐字节相同

# 2) 候选回放：当前工作区（0.2.0 N1）
node iOS/ai/skill-provider/api-cards/generate_api_cards.js
# exit 0 → "wrote 85 API cards … (snapshot=candidate …)"；对树内 index 零 diff

# 3) 校验
node iOS/ai/skill-provider/validate_provider.js   # exit 0
```

- 生成器对**任何其他 API/图标哈希对**故意 exit 1（防漂移）：卡集只能来自被 pin 的两个快照之一，不会产出"没有 commit 能复现"的卡。
- 85 张卡全部来自公开符号快照：`sourceRefs` 指向 `api/WisdomUI.api.json#<symbol>` 与
  `ai/skill-provider/api-cards/SOURCES.json#/baseline/apiSnapshotSha256`；参数标签在 `signature` 逐字保留，
  iOS 标签映射写在允许字段 `limitations`（`iOS label mapping: …`）。
- 候选卡在 `limitations` 里逐条注明「0.2.0 候选，未随 0.1.1 发布 / 未做 consumer build 与 UI 矩阵验证」，
  `evidence` 仍为 `discovered`（只来自公开符号图）。

## 3. 两提交发布模型与 contentHash 配方（口径 B，2026-11-29）

Provider 用两个提交发布，**哈希只覆盖内容提交 A**：

| 提交 | 内容 | 是否入哈希 |
| --- | --- | --- |
| **A（内容）** | 组件源码与 `api/WisdomUI.api.json` 基线、`api-cards/*`（含生成器）、`capabilities.json`、`templates/**`、`tools/**`、`CI-INTEGRATION.md` | ✅ |
| **B（metadata）** | `provider.json`、`verification.json`、`api-cards/SOURCES.json`、`SNAPSHOT.md`、`libraryVersion` 与 tag | ❌（排除） |

配方：`sha256` over 排序后的 `"<path>\\0<file sha256>"` 行，范围 `ai/skill-provider`，排除上述四个 metadata 文件。
实现 = `wisdomdesign/tools/ai-skill/lib/manifest.js#REPOSITORIES.ios.exclude`，重算断言 =
`wisdomdesign/tools/ai-skill/tests/provenance-hash.test.js`（从 `baseline.repositories.ios.commit` 复算并比对）。

理由：`provider.json` 记录的就是这个哈希，把它自己算进去会自指（历史事故：`ce8f39d` 声明 `e4397bba`，而写入声明后
自身树哈希为 `2b9f59d`），使 R1（`source.commit == baseline.commit`）与 R4（`contentHash == baseline hash`）无法同时成立。
排除 metadata 后，重跑 re-baseline 只改 B，不会让它自己失效。

## 4. ⚠️ 已知偏差：工作区内容领先于声明的内容提交

1. **0.1.1 期遗留（已登记，未关闭）**：`api-cards/generate_api_cards.js` 的 pin 与 `capabilities.json#/componentCoverage/experimental`
   是在 metadata 期改的内容文件。0.1.1 的处置是把它们折进内容提交 A（tag 0.1.1 的树哈希 `b37be91e` 已含这两处）。
2. **0.2.0 候选（本轮新增）**：`api-cards/{WDTabBar.accessory,WDTabBarAccessory.main}.json`、`WDTabBar.main.json` 的候选行、
   `generate_api_cards.js` 的候选模式与 `CI-INTEGRATION.md` 的数字更新都属**内容**，但**尚未提交**。
   因此工作区按 §3 配方 = `f3172315…`，而 `provider.json#/source.contentHash` 仍声明 `b37be91e…`（= 提交 A / tag 0.1.1）。
   `validate_provider.js` 通过（它比较"声明值 == 设计仓 baseline 记录"），**但这不代表工作区等于 A**。
3. 收口（打 0.2.0 tag 前必须做）：把候选内容写成**内容提交 A′** → 设计侧重 pin `baseline.repositories.ios`
   （commit=A′、`trackedContentHash`=A′ 树哈希、`apiSnapshotSha256=fabc9aa9…`）→ 同步 `provider.json#/source` 与
   `SOURCES.json#/baseline`（stale=`false`、删 `candidate` 块）→ `CANDIDATE_API_SHA` 折叠为 `EXPECTED_API_SHA`、
   删掉卡上的 `candidate` 标记 → 复核 `validate_provider.js` exit 0 与两种回放。

## 5. dist 状态

`wisdomdesign/dist/ai-skill/v1.0.0/` 当前是 **core-only**（`packages/wisdom-page-core.zip`，97 files / 38 cards）；
iOS provider payload 尚未嵌入（`verification.json#/distAudit` = `core-only-not-embedded`，其中 `apiCardFiles=83` 描述的是
**上一次 0.1.1 打包**，树内现为 85）。平台 payload 由流水线负责人在 0.2.0 重基线之后重打包。

## 6. 刷新（re-baseline）步骤

1. iOS 侧先落**内容提交 A′**（含两张候选卡、`WDTabBar.main` 候选行、生成器 pin 折叠、`CI-INTEGRATION.md` 数字），
   确认 `git status --short` 在 `ai/skill-provider` 下只剩 metadata 编辑。
2. 设计侧重 pin `ai/skill/m0/baseline.json#/repositories/ios`（commit=A′、dirty=false、`trackedContentHash` 用 §3 配方在 A′ 上重算、`apiSnapshotSha256`）。
3. 更新 `provider.json#/source`（commit/contentHash/libraryVersion）、`verification.json#/snapshot`（status=current）、
   `api-cards/SOURCES.json#/baseline`（stale=false、删 candidate）。
4. `node iOS/ai/skill-provider/validate_provider.js` 必须 exit 0；两种回放都必须 exit 0 且基线回放 83 张逐字节不变。
5. 打 tag（`libraryVersion` 与 tag 同提交，packager 的 `assertProviderTagAlignment` 会强制）。

## 7. 未验证

- 真机/模拟器 UI 矩阵、VoiceOver 焦点顺序（见 `verification.json#/unverified`）。
- 两张 0.2.0 候选卡：未跑 consumer build / 最小 typecheck / UI 矩阵（沿用 0.1.1 的证据，未针对新重载重跑）；
  动作位视觉截图（浅/深、非默认槽位、RTL）与真机禁用态读屏仍为未验证。
- 平台 provider payload 的重新打包与 dist 校验（本文件不重写 dist）。
