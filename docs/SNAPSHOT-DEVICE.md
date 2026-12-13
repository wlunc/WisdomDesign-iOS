# 快照基准设备（Scripts/snapshot-device.env）

> 本文回答一个问题：**nightly 的六态快照跑在哪台模拟器上，为什么必须固定。**

## 1. 结论（一行）

`Scripts/ci.sh nightly` 的快照阶段**只认** `Scripts/snapshot-device.env` 里的 `WD_SNAPSHOT_SIM_UDID`；
该设备不可用时**直接失败（exit 2）**，不回退到「最新可用运行时」。

## 2. 为什么（t92 实测）

| 场景 | 漂移张数 |
| --- | --- |
| 同一份代码 + 同一份基线，跑在 **iPhone 17**（`0369cae` 批基线录制设备） | **128** |
| 同一份代码 + 同一份基线，跑在 **iPhone 18 Pro Max**（nightly 之前按「最新可用」挑的） | **263** |

两者相差 **135 张**，且 128 ⊂ 263（iPhone 17 上漂的每一张在 18 Pro Max 上也漂）⇒ 多出来的 135 张**纯粹是设备/渲染环境差异**，与组件内容无关。

> 环境差异不止机型：**iPhone 17 在 iOS 26.5 运行时**（`com.apple.CoreSimulator.SimRuntime.iOS-26-5`），而「最新可用」选中的 iPhone 18 Pro Max 在 **iOS 27.2**。所以固定设备顺带固定了**运行时版本**——这也解释了为什么连 `textfield` / `bottomsheet` / `actionsheet` 这些零源码改动的组件都会漂。

若不固定设备，任何一次系统升级/新设备出现都会让 nightly 多出上百张假红，掩盖真实回归（t92 里真正需要用图判断的只有 24 张）。

## 3. 怎么工作

```
Scripts/snapshot-device.env
  WD_SNAPSHOT_SIM_UDID=4FB9B249-76EC-4722-8D6B-75CEA9ABE82A
  WD_SNAPSHOT_SIM_NAME=iPhone 17（iOS 26.5 运行时）
```

- `ci.sh` 的 `load_snapshot_device()` 读这个文件（只解析 `KEY=VALUE`，不 source 脚本）；同名环境变量优先（排查用）。
- `resolve_snapshot_dest()` 先校验该 UDID 在 `xcrun simctl list -j devices available` 里且 `isAvailable`，再拼 `platform=iOS Simulator,id=<UDID>`。
- 校验失败 → 打印设备名与 UDID，并给出两条出路（启动该模拟器 / 换基准设备并重录基线），然后 **exit 2**。
- 仍然遵守 **B6**：不按设备名硬编码、不取「第一个/最新」设备；UDID 是唯一句柄，设备名只是提示用。

## 4. 什么时候需要改这个文件

**只有一种情况**：故意更换基准设备（例如统一到新机型）。此时必须：

1. 启动目标模拟器并用它**重录全部快照基线**（`rm -f Tests/WisdomUISnapshotTests/Baselines/*.png` 后跑一遍快照套件）；
2. 更新 `Scripts/snapshot-device.env` 的 UDID 与设备名；
3. 在证据文档里写明「基线由哪台设备、哪个 Xcode/SDK 录制」，否则下次换机又会重演假红。

## 5. 与 pr 的关系

`ci.sh pr` **不跑快照**（快照属 nightly），因此 `pr` 仍按 `WD_SIM_ID` / 最新可用设备解析 destination；
这条不变，避免把「基准设备缺失」变成提交阻塞。

## 6. 已知残留（不在本文件范围）

- 基线本身仍有两类漂移：**b2 历史漂移 104 张**（组件在 `0369cae..HEAD` 改过但没重录）与 **(c?) 24 张**（textfield / bottomsheet / actionsheet 零源码改动却两台都漂，根因指向 harness 变更 `b5ca9ac` 与工具链 26.6→27.2）。两者都要在「重录任务」里逐张看图处理。
- 见 `redesign/wdcalendar/29-stale-baselines-inventory.md`。
