# iOS Provider 快照与复现（0.2.0 基线）

> 维护者：iOS Provider（`ai/skill-provider`）。本文件登记**当前基线、复现命令、两提交发布模型与已知偏差**。
> 2026-11-29 按 **0.2.0**（N1 Tab 动作位）重写；旧的 0.1.1 基线记录作废。

## 1. 当前快照状态：current（0.2.0 已提交并打 tag）

| 项 | 值 |
| --- | --- |
| 内容提交 A | `33a19369b3046656bc91188fcce2e35be74a0359`（clean） |
| 发布 tag | `0.2.0`（指向 metadata 提交 B：provider.json / SOURCES / verification / SNAPSHOT 与 libraryVersion） |
| 基线 API 快照 | `api/WisdomUI.api.json` sha256 `fabc9aa9…`（1463 symbols，85 张卡） |
| 图标生成物 | `WDIconName.swift` sha256 `fc89ad39…57b959`（契约 v1.1.0，47 图标；N1 未改） |
| 卡片 | **85 张** = 0.2.0 全量（含 `WDTabBar.accessory` 与 `WDTabBarAccessory.main` 两张新卡；`WDTabBar.main` 追加 1 行交叉引用） |
| 语义组件 | **38**（动作位是 `WDTabBar` 的值类型/槽位，不是第 39 个组件） |
| 生成器 pin | 单 pin：`EXPECTED_API_SHA = fabc9aa9…`（0.2.0 基线）；图标 pin 共用 |
| 内容哈希（声明） | `64cc7ace0c75…da4a` = `ai/skill-provider` 子树在**提交 A** 上的哈希（§3 配方） |
| 声明位置 | `provider.json#/source`、`verification.json#/snapshot`（status=`current`）、`api-cards/SOURCES.json#/baseline`（stale=`false`）、`wisdomdesign/ai/skill/m0/baseline.json#/repositories/ios` |

## 2. 复现

```bash
# 从 tag 0.2.0 或内容提交 A 复现 85 张卡
git -C iOS worktree add --detach /tmp/wd-ios-0.2.0 0.2.0
node iOS/ai/skill-provider/api-cards/generate_api_cards.js \
  --api /tmp/wd-ios-0.2.0/api/WisdomUI.api.json --out /tmp/api-cards-020
# exit 0 → "wrote 85 API cards … (snapshot=baseline: 0.2.0 baseline (tag 0.2.0))"

node iOS/ai/skill-provider/validate_provider.js   # exit 0
```

- 生成器对任何其他 API/图标哈希对故意 exit 1（防漂移）。
- 0.1.1 的 83 张卡仍可从 tag `0.1.1` 用该版本的生成器复现；0.2.0 起单 pin 指向新基线。

## 3. 两提交发布模型与 contentHash 配方

| 提交 | 内容 | 是否入哈希 |
| --- | --- | --- |
| **A（内容）** | 组件源码与 `api/WisdomUI.api.json`、`api-cards/*`（含生成器）、`capabilities.json`、`templates/**`、`tools/**`、`CI-INTEGRATION.md` | ✅ |
| **B（metadata）** | `provider.json`、`verification.json`、`api-cards/SOURCES.json`、`SNAPSHOT.md`、`libraryVersion` 与 tag | ❌（排除） |

配方：sha256 over 排序后的 `"<path>\0<file sha256>"` 行，范围 `ai/skill-provider`，排除上述四个 metadata 文件。
实现 = `wisdomdesign/tools/ai-skill/lib/manifest.js#REPOSITORIES.ios.exclude`，重算断言 =
`wisdomdesign/tools/ai-skill/tests/provenance-hash.test.js`（从 `baseline.repositories.ios.commit` 复算）。

## 4. 已知偏差

1. **0.1.1 期遗留**：`api-cards/generate_api_cards.js` 的 pin 与 `capabilities.json#/componentCoverage/experimental` 曾在 metadata 期改动，0.1.1 已折进内容提交 A；0.2.0 起二者都在 A 内。
2. **dist 状态**：`wisdomdesign/dist/ai-skill/v1.0.0/` 由 0.2.0 打包流程重建（core / ios / android / all 四包），见 `checksums.json`；本文件不记录 dist 内容。

## 5. 未验证

- 真机/模拟器 UI 矩阵、VoiceOver 焦点顺序（见 `verification.json#/unverified`）。
- 两张 0.2.0 新卡：未针对新重载重跑 consumer build / 最小 typecheck / UI 矩阵（沿用 0.1.1 证据）。
- 动作位视觉截图（浅/深、非默认槽位、RTL）与真机禁用态读屏仍为【未验证】。
