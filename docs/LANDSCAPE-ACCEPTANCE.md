# Landscape 跨端验收登记（iOS）

> 登记者：t7 / verifier-hy4b（跨端验收工程师）；时点 2026-12-01；OpenSpec change `add-landscape-layout-support`。
> 口径：只把**真实跑通**的项写“已验证”；未跑项一律标【未验证】。本文不替换 `docs/SPEC.md` 的冻结表，不改 tasks.md 勾选，不 archive。
> 说明：`ai/skill-provider/capabilities.json` 属于 provider contentHash 跟踪范围（option B，`tools/ai-skill/lib/manifest.js` 的 REPOSITORIES.ios.scopes），
> 改动会使已绿的 `node tools/ai-skill/cli.js check` 变红并牵连 provider re-baseline。按“本轮不修 re-baseline”的口径，
> capabilities 侧登记落在本文件，verification 侧登记落在 `ai/skill-provider/verification.json#landscapeAcceptance`（该文件被 hash 排除）。

## 1. metrics 契约（OpenSpec 2.7 / 4.1）——已验证（契约与注入单测层）

| 项 | iOS 实现 | 证据 |
| --- | --- | --- |
| 唯一断点真源 | 容器宽；`WDSizeClass` + `WDLayoutMetrics`（12 键），`WDLayoutMetricsScope` 用 `onGeometryChange(for: CGFloat.self)` 单值重载（iOS 16+；未用 iOS 18 双值重载） | `Scripts/ci.sh pr` 全绿；t3 的 21 条注入/分栏单测随 PR 通过 |
| 断点值 | compact < 428 / regular 428–743 / expanded ≥ 744（生成枚举 `WDBreakpoint`） | token build --check exit 0；generated 常量与设计仓 JSON 漂移单测绿 |
| 内容最大宽 | compact 640 / expanded 720（`WDContentMaxWidth`） | 同上；手写镜像已删（t10） |
| pane 宽 | min 320 / default 320 / max 360（`WDPaneListWidth`） | 同上 |
| 默认态 | 未注入 metrics = 竖屏 Compact；旧 1.1 页面像素不变 | 1.1 回归检查见 §8 |

**组件只读**：8 个适配组件（导航栏 / Tab / BottomSheet / Alert / ListSection+ListRow / FormRow / Card / EmptyState）只读 metrics，公开签名零新增；组件内不写 Environment。已验证（源码 + `dump-api` 零 diff）。

## 2. 容器边界（OpenSpec 2.7 / 4.1）——已验证

- 独立类型 `WDListDetailContainer`：唯一宽度真源；≥840 两栏（list 320 + detail ≥480）；受控选中 + 回调；空详情插槽；显式 `single`/`listDetail` 退化；不接管导航、不做状态恢复。
- 不进 38 组件 enum，不新增既有组件默认参数；容器单独建快照（390/600/1024 × 默认/AX3 + 空详情，7 张）。
- **符号回归**：`api/WisdomUI.api.json` main..landscape diff = 378 行新增 / **0 删除**；按 38 canonical 组件逐个统计符号数，main 与 landscape 完全一致（路径前缀法 628=628、子串法 1088=1088、逐组件差 0）。t10 报告的 662 为其分类口径，差异仅为统计方法，不影响“零变更”结论。

## 3. F 键与快照口径（OpenSpec 4.1）——已验证（登记层）

- F 键（各端自由、只登记不共享）：`nav.bar.height.landscape`、`tabBar.height.landscape`、`sheet.maxWidth=480`、`alert.maxWidth=270`、`insets.strategy.*`。
- 设计矩阵“字体 200%”按 F8 落为**默认档 + AX3**（不写“fontScale 2.0 已验证”）。
- 快照口径：iOS golden/组件基线由 `UIHostingController` + `drawHierarchy` 渲染，基线为 2x 像素（844×390 → 1688×780；1024×768 → 2048×1536），按 **逻辑点** 与 Android 1x 截图对照；玻璃类材质不在 `drawHierarchy` 中呈现，故并排时导航栏图文不可见属渲染器差异，非布局语义差异。
- **C-15 命名表**：新增类型均为容器 / 生成令牌 / 适配层类型，不进 38 组件受控值表；C-15 无未登记差异（38 组件符号逐项零 diff、1.1 模板字节一致）。

## 4. Page Spec 1.2 承接（OpenSpec 4.1）——已验证（校验/预览层）

- 根级 `layout` 全可选；1.1 三模板 validate-spec 全过且输出字节未变；1.2 模板 validate-spec 全过。
- `render-spec`：1.1 仅输出 390px 竖屏框；1.2 横屏一级页输出 landscape 844×390，iPad 分栏输出 split 1024×768，compact 退化输出 degraded 844×390。
- validate-spec 正反例矩阵：10 个 valid → `valid=true`，5 个 invalid → `valid=false`，合计 15/15 通过。

## 5. 两端 golden page 并排核对（OpenSpec 3.3）——已验证（并排核对层）

| 页 | iOS 基线（2x） | Android 截图（1x） | 并排结论 |
| --- | --- | --- | --- |
| 横屏一级页 844×390 | `Baselines/golden-landscape-primary-light.png` | `docs/evidence/landscape/golden-landscape-primary.png` | 单列、内联导航 44、640 居中、底部等宽 4 项 Tab，两端语义一致 |
| iPad 分栏 1024×768（选中） | `golden-ipad-split-selected-light.png` | `golden-split-selected.png` | list pane 320（选中高亮）+ detail（擦窗/状态/负责人/备注卡），两端语义一致 |
| iPad 分栏 1024×768（空详情） | `golden-ipad-split-empty-light.png` | `golden-split-empty.png` | list pane 320 + 居中空状态（文本 240 限宽），两端语义一致 |

交互：iOS `WDGoldenPageInteractionTests`（未选中→空详情、选中→详情、返回清空→空详情、横屏宿主渲染）随 `ci.sh pr` 通过；
**点击级 XCUITest【未验证】**（包内测试 target 非 XCUITest host）。Android 交互见其登记文档（Compose `performClick` 真实命中）。
按各自 Page Spec 口径看：横屏一级页 Page Spec `maxContentWidth=640`，组件 metrics expanded=720 在该页不生效。

## 6. 组合矩阵抽检（OpenSpec 3.4）

| 组合 | 状态 | 证据 |
| --- | --- | --- |
| 横屏 × compact × 默认字号 | 已验证 | 两端横屏一级页 golden 快照 + 交互 |
| 横屏/分屏 × regular/expanded × 默认字号 | 已验证 | 两端 iPad 分栏 golden 快照 + 交互；Android 分栏 pane ≤320 / detail ≥480 断言 |
| 横屏 × 分屏 × AX3（= 矩阵“200%”按 F8 落档） | 已验证（快照层） | iOS `landscape-form-ipad-720-ax3`、`listdetail-*-ax3`；Android `landscape-form-ipad-720-ax3`；两端随全门禁复跑零 diff |
| 横屏 × 分屏 × RTL | 【未验证】 | 两端 golden 均为 LTR；RTL fixture 未执行 |
| 深色 × 横版新增页 | 【未验证】 | 横版新增 golden 仅 light；AIStarter 旧态矩阵有 dark，但不覆盖新增横版页 |
| 真机 fontScale 2.0 观感 | 【未验证】 | 仅 AX3 快照，真机缩放手感未测 |

## 7. 全量门禁（OpenSpec 4.2）

| 命令 | 结果 |
| --- | --- |
| `node tools/token-build/build.js --check`（设计仓） | 已验证 exit 0；tokens v1.1.0 · sha256:e13e40ce8d8d，7 个两端生成文件全 ✓ |
| `node tools/pwa/build.js --check`（设计仓） | 已验证 exit 0（PWA build up to date, version 1c69f89c7810） |
| validate-spec 正反例（15 个 fixture） | 已验证 15/15 符合预期 |
| `node tools/ai-skill/cli.js test` | 已验证 exit 0（34/34 + 15/15 + 3/3）——t8 记录的 releaseKind 已知红在 t10/t11 提交后**已转绿** |
| `node tools/ai-skill/cli.js check` | 已验证 exit 0（110 files match reproducible rebuild） |
| `Scripts/ci.sh pr`（iOS） | 已验证 exit 0：442 passed / 0 failed / 2 known；dump-api 零 diff symbols=1526；Foundation 覆盖率 96.25%；77.99s |
| iOS `ai/skill-provider/validate_provider.js` | 【未验证】exit 1：`verification.snapshot.currentApiSnapshotSha256 != actual api file hash`（声明 fabc9aa9… / 实际 b181017d…）。既有 re-baseline 欠账，按口径本轮不修 |

## 8. 1.1 回归检查（OpenSpec 4.3）——已验证

- 1.1 模板：`git diff --exit-code main..landscape -- ai/skill/page-spec/examples/task-list.valid.json settings-form.valid.json` = 0；`validate-spec` 两模板 valid=true；`render-spec` 仅 390px 竖屏。
- 竖屏快照：`git diff --name-status main..landscape -- Tests/WisdomUISnapshotTests/Baselines/` = 19 个 **新增** PNG + `manifest.json` 新增 19 行；**0 个既有 PNG 被修改**。WDCard 8 态基线的本机环境漂移未重录，故未产生 diff。
- 38 组件符号快照：见 §2，两端逐组件零 diff；iOS API 为纯新增（378 行 / 0 删除）。

## 9. 【未验证】总清单（不得写成已通过）

1. **iOS 17 runtime 实体**：本机仅 26.5/27.2 模拟器；以部署目标 iOS 17.0 编译+全测通过，但 iOS 17 runtime 未跑。
2. **provider re-baseline follow-up**：`validate_provider.js` 因 API snapshot SHA 过期失败（见 §7），本轮不修。
3. Stage Manager / 多窗口、折叠铰链、侧向安全区、横屏键盘：未跑。
4. 点击级 XCUITest、真机 fontScale 2.0 观感、深色 × 横版新增页、RTL 组合矩阵：未跑（见 §6）。
5. 独立设计复核、host load：未跑（既有 provider 未验证项）。
