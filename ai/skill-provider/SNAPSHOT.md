# iOS Provider 快照与复现（0.1.0）

> 维护者：iOS Provider（`ai/skill-provider`）。本文件登记**当前基线、复现命令、两提交发布模型与已知偏差**。
> 2026-11-29 按 0.1.0 发布重写；旧的 `c3c32f3 / 64539fe / 33 张卡 / stale` 记录作废。

## 1. 当前快照状态：current

| 项 | 值 |
| --- | --- |
| 内容提交 A | `d33fc832a52e4f5cfd30a7988e4a1e1b48d59f2c`（clean） |
| API 快照 | `api/WisdomUI.api.json` sha256 `5bdd7cff…3357100`（1455 symbols） |
| 图标生成物 | `WDIconName.swift` sha256 `fc89ad39…57b959`（契约 v1.1.0，47 图标） |
| 卡片 | **83 张**（79 张既有 + `WDStatusSelector` ×3 + `WDListRowWithAccessory` ×1），index 与磁盘一致 |
| 语义组件 | **38**（`WDStatusSelector` 为第 38；`WDListRowWithAccessory` 是 18-A 行变体，不单列组件） |
| 生成器 pin | `EXPECTED_API_SHA = 5bdd7cff…`、`EXPECTED_ICON_SHA = fc89ad39…` |
| 内容哈希 | `2cc8d83f…72daa0d` = 对 `ai/skill-provider` 子树在**提交 A** 上按配方计算的哈希（见 §3） |
| 声明位置 | `provider.json#/source`、`verification.json#/snapshot`（status=current）、`api-cards/SOURCES.json#/baseline`（stale=false）、`wisdomdesign/ai/skill/m0/baseline.json#/repositories/ios` |

## 2. 复现（对当前 API 重放）

```bash
node iOS/ai/skill-provider/api-cards/generate_api_cards.js
# exit 0 → "wrote 83 API cards … (api sha256=5bdd7cff…)"
git -C iOS status --short -- ai/skill-provider/api-cards   # 卡片零 diff（index.json 也逐字节一致）
node iOS/ai/skill-provider/validate_provider.js            # exit 0
```

- 生成器 pin 与 API/图标哈希不符时**故意 exit 1**（防漂移），而不是产出无法复现的卡集。
- 83 张卡全部来自公开符号快照：`sourceRefs` 指向 `api/WisdomUI.api.json#<symbol>` 与
  `ai/skill-provider/api-cards/SOURCES.json#/baseline/apiSnapshotSha256`；参数标签在 `signature` 逐字保留，
  iOS 标签映射写在允许字段 `limitations`（`iOS label mapping: …`）。

## 3. 两提交发布模型与 contentHash 配方（口径 B，2026-11-29）

Provider 用两个提交发布，**哈希只覆盖内容提交 A**：

| 提交 | 内容 | 是否入哈希 |
| --- | --- | --- |
| **A（内容）** | 组件源码与 `api/WisdomUI.api.json` 基线、`api-cards/*`、`capabilities.json`、`templates/**`、`tools/**`、生成器 | ✅ |
| **B（metadata）** | `provider.json`、`verification.json`、`api-cards/SOURCES.json`、`SNAPSHOT.md`、`libraryVersion` 与 tag | ❌（排除） |

配方：`sha256` over 排序后的 `"<path>\\0<file sha256>"` 行，范围 `ai/skill-provider`，排除上述四个 metadata 文件。
实现 = `wisdomdesign/tools/ai-skill/lib/manifest.js#REPOSITORIES.ios.exclude`，重算断言 =
`wisdomdesign/tools/ai-skill/tests/provenance-hash.test.js`（从 `baseline.repositories.ios.commit` 复算并比对）。

理由：`provider.json` 记录的就是这个哈希，把它自己算进去会自指（历史事故：`ce8f39d` 声明 `e4397bba`，而写入声明后
自身树哈希为 `2b9f59d`），使 R1（`source.commit == baseline.commit`）与 R4（`contentHash == baseline hash`）无法同时成立。
排除 metadata 后，重跑 re-baseline 只改 B，不会让它自己失效。

## 4. ⚠️ 已知偏差：B 期还有两个“内容”编辑未并入 A

本 metadata 提交期间还改了两个**内容**文件（rebaseline 验证要求：生成器 pin 与能力覆盖）：

- `api-cards/generate_api_cards.js`（`EXPECTED_API_SHA/EXPECTED_ICON_SHA` → 新值 + 追加 4 条新类型卡定义；
  没有它无法复现 83 张卡，validator 的 pin 检查也不会通过）
- `capabilities.json#/componentCoverage/experimental`（补 `WDStatusSelector`；38 组件目录下覆盖率必须为 37）

后果：**工作区**按同配方计算为 `b37be91e…9a54`，而 `provider.json`/`baseline` 声明的是提交 A 的 `2cc8d83f…`。
两者在 `validate_provider.js` 里都能通过（它比较声明值），但在打 tag 前必须二选一收口：

1. **推荐**：把这两个内容文件并入内容提交（amend A 或新开 A′），由设计侧重 pin
   `baseline.repositories.ios`（commit=A′、`trackedContentHash=b37be91e…`），再把 `provider.json#/source.contentHash`
   改成同一值；此时 R1/R4 与实际树三者一致，`provenance-hash.test.js` 也会对 A′ 复算通过。
2. 或把生成器视作 metadata 并扩展排除配方（需 t7 口径变更 + 设计侧重 pin）；`capabilities.json` 仍属内容，
   仍需要 A′。

## 5. dist 状态

`wisdomdesign/dist/ai-skill/v1.0.0/` 当前是 **core-only**（`packages/wisdom-page-core.zip`，97 files / 38 cards）；
iOS provider payload 尚未嵌入，旧记录里的 `wisdom-page-ios/manifest.json` 已不存在，
`verification.json#/distAudit` 因此改为 “core-only-not-embedded”。平台 payload 由流水线负责人在本基线之后重打包。

## 6. 刷新（re-baseline）步骤

1. iOS 侧先落**内容提交 A′**（含生成器 pin、能力覆盖、卡片），确认 `git status --short` 在 `ai/skill-provider` 下只剩 metadata 编辑。
2. 设计侧重 pin `ai/skill/m0/baseline.json#/repositories/ios`（commit、dirty=false、`trackedContentHash` 用 §3 配方在 A′ 上重算、`apiSnapshotSha256`）。
3. 更新 `provider.json#/source`（commit/contentHash/libraryVersion）与 `verification.json#/snapshot`、`api-cards/SOURCES.json#/baseline`。
4. `node iOS/ai/skill-provider/validate_provider.js` 必须 exit 0；`node iOS/ai/skill-provider/api-cards/generate_api_cards.js` 必须零 diff。
5. 打 tag（`libraryVersion` 与 tag 同提交，packager 的 `assertProviderTagAlignment` 会强制）。

## 7. 未验证

- 真机/模拟器 UI 矩阵、VoiceOver 焦点顺序（见 `verification.json#/unverified`）。
- 平台 provider payload 的重新打包与 dist 校验（本文件不重写 dist）。
