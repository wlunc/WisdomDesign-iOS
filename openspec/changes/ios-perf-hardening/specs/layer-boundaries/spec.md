# Spec Delta

## Purpose

用机器校验守住组件层与系统框架之间的依赖边界，使「组件层不直接使用 UIKit」成为可被结构检查器验证的约束，而不是依赖文件头的 import 语句显式声明。

## ADDED Requirements

### Requirement: 组件层不得引用白名单外的 UIKit 符号

结构检查器 SHALL 对组件层源文件做 UIKit 符号级校验，判定 MUST NOT 依赖文件是否显式 import UIKit。

#### Scenario: 仅 import SwiftUI 但使用 UIKit 符号

- **WHEN** 组件层某个文件没有 import UIKit，却在代码中使用了 UIKit 符号
- **THEN** 检查器报错，并给出文件、行号与命中符号

#### Scenario: 注释与字符串中的符号不误报

- **WHEN** UIKit 符号只出现在注释或字符串字面量中
- **THEN** 检查器不产生 finding

#### Scenario: 内部层不受该规则约束

- **WHEN** 同一符号出现在内部实现层
- **THEN** 该规则不报错（内部层是 UIKit 的合法载体）

### Requirement: 规则变更须带一正一反样本

新增或收紧的检查规则 SHALL 在检查器自测中提供至少一个通过样本与一个失败样本。

#### Scenario: 反例必须被拦

- **WHEN** 运行检查器自测
- **THEN** 新增规则的失败样本产生 finding，通过样本不产生 finding

#### Scenario: 自测本身失败即门禁失败

- **WHEN** 任一正反样本的预期与实际不一致
- **THEN** 自测以非零退出

### Requirement: 收紧规则不得放松既有判定

本次收紧 SHALL NOT 使既有规则对当前源码的判定结果减少。

#### Scenario: 既有规则 findings 不减少

- **WHEN** 在改动前后分别对同一份源码以严格模式运行检查器
- **THEN** 既有规则的 finding 集合不会变少（允许新增，不允许消失）

#### Scenario: 严格模式仍然整仓通过

- **WHEN** 本 change 完成后以严格模式运行检查器
- **THEN** 退出码为零，且不存在依赖新增豁免的 finding
