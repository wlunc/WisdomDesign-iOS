#!/usr/bin/env node
/**
 * Generate the iOS API cards from the checked-in public API snapshot only.
 *
 * The pins below name the baseline this card set belongs to: content commit A on the
 * 0.2.8 line with apiSnapshotSha256=9d01f130… (1567 symbols, 96 cards) and
 * generatedIconNamesSha256=4b4798f9… (49 icons).
 * Regenerating from any other API/icon pair fails on purpose instead of silently
 * producing a card set that no commit can reproduce; see ai/skill-provider/SNAPSHOT.md.
 *
 * 0.2.0 adds WDTabBarAccessory plus WDTabBar.init(items:selection:accessory:); both cards
 * belong to the released set. The 0.1.1 set stays reproducible from tag 0.1.1 with the
 * generator as it was then.
 *
 * Usage:
 *   node ai/skill-provider/api-cards/generate_api_cards.js [--api PATH] [--out DIR]
 *
 * Defaults:
 *   --api  api/WisdomUI.api.json (iOS repo root)
 *   --out  ai/skill-provider/api-cards
 */
"use strict";

const crypto = require("node:crypto");
const fs = require("node:fs");
const path = require("node:path");

const ROOT = path.resolve(path.dirname(fs.realpathSync(__filename)), "..", "..", "..");
const API = path.join(ROOT, "api", "WisdomUI.api.json");
const OUT = path.join(ROOT, "ai", "skill-provider", "api-cards");
// 0.2.8 baseline (2026-12-20): re-pinned from the stale 0.2.5-era baseline (aa5b89e) to the
// 0.2.8 API, covering v0.4 spans / six tones, accentCount on WDCalendarMark and its
// WDCalendarDayState accessibility outlet. The icon set is unchanged (same 49-icon hash).
const EXPECTED_API_SHA = "9d01f1300e45b1b2e7c1e891e56fc79a2841383294fbb8702e02ceec0ceaa10f";
const EXPECTED_ICON_SHA = "4b4798f91bbf27abf4fe84df458044f49a114690bc588230adfe2cee35a06df7";
// All cards point at the same pinned snapshot evidence (M0 baseline); the
// canonical per-card symbol evidence is the api/WisdomUI.api.json entry.
const SOURCE_REF_SNAPSHOT = "ai/skill-provider/api-cards/SOURCES.json#/baseline/apiSnapshotSha256";

// Card specs: [name, component, canonicalParam, symbol, label mapping, callShape, limitations].
const CARD_SPECS = [
  ["WDButton.main","WDButton","label","WDButton.init(_:variant:size:isLoading:loadingAccessibilityText:leadingIcon:trailingIcon:action:)","unlabeled LocalizedStringKey + real labels","WDButton(\"新建\", variant: .filled, action: {})",["Three real overloads exist; this is the LocalizedStringKey overload."]],
  ["WDButton.viewBuilder","WDButton","label","WDButton.init(variant:size:isLoading:loadingAccessibilityText:leadingIcon:trailingIcon:action:label:)","@ViewBuilder label closure","WDButton(variant: .tonal) { Text(verbatim: label) }",[]],
  ["WDButton.verbatim","WDButton","label","WDButton.init(verbatim:variant:size:isLoading:loadingAccessibilityText:leadingIcon:trailingIcon:action:)","verbatim String","WDButton(verbatim: dynamicTitle, action: {})",[]],
  ["WDButtonStyle.wd","WDButton","variant","ButtonStyle.wd(_:size:)","static func wd(_ variant:size:)","ButtonStyle.wd(.filled, size: .md)",[]],
  ["WDListRow.main","WDListRow","title","WDListRow.init(title:subtitle:leading:trailing:isSelected:swipeAction:showsSeparator:action:)","title/subtitle/leading/trailing/isSelected/swipeAction/showsSeparator/action","WDListRow(title: Text(verbatim: title), trailing: .disclosure) {}",[]],
  ["WDListRowLeading.icon","WDListRow","leading","WDListRowLeading.icon(_:)","enum case icon(WDIconName)",".icon(.task)",[]],
  ["WDListRowTrailing.disclosure","WDListRow","trailing","WDListRowTrailing.disclosure","enum case disclosure",".disclosure",[]],
  ["WDListSection.noFooter","WDListSection","items","WDListSection.init(items:selection:header:headerAction:row:)","items/selection/header/headerAction/@ViewBuilder row","WDListSection(items: items, header: header) { item, ctx in }",["Generic Item: Identifiable, Row: View."]],
  ["WDListSection.withFooter","WDListSection","items","WDListSection.init(items:selection:header:headerAction:row:footer:)","items/selection/header/headerAction/@ViewBuilder row/@ViewBuilder footer","WDListSection(items: items, header: header, row: { ... }, footer: { ... })",["Generic Item: Identifiable, Row: View, Footer: View."]],
  ["WDListSectionRowContext","WDListSection","itemPattern","WDListSectionRowContext","let isSelected: Bool; let isLast: Bool","row closure receives (Item, WDListSectionRowContext)",[]],
  ["WDListSectionAction","WDListSection","headerAction","WDListSectionAction.init(label:action:)","label/action","WDListSectionAction(label: Text(verbatim: \"Clear\"), action: {})",[]],
  ["WDEmptyState.main","WDEmptyState","title","WDEmptyState.init(icon:title:message:action:)","icon/title/message/action","WDEmptyState(icon: .task, title: Text(verbatim: \"No tasks\"))",[]],
  ["WDEmptyStateAction","WDEmptyState","action","WDEmptyStateAction.init(label:isLoading:action:)","label/isLoading/action","WDEmptyStateAction(label: Text(verbatim: \"Retry\"), action: {})",[]],
  ["WDSkeleton.main","WDSkeleton","loading","WDSkeleton.init(variant:lineCount:accessibilityLabel:)","variant/lineCount/accessibilityLabel","WDSkeleton(variant: .list, lineCount: 3)",[]],
  ["WDSkeletonVariant.list","WDSkeleton","loading","WDSkeletonVariant.list","enum case list","WDSkeleton(variant: .list)",[]],
  ["WDBanner.main","WDBanner","error","WDBanner.init(isVisible:variant:message:action:dismissAccessibilityLabel:)","isVisible/variant/message/action/dismissAccessibilityLabel","WDBanner(isVisible: $errorVisible, variant: .danger, message: message)",[]],
  ["WDFAB.main","WDFAB","primaryAction","WDFAB.init(icon:accessibilityLabel:size:shape:actions:action:showsScrimWhenExpanded:avoidsTabBar:)","icon/accessibilityLabel/size/shape/actions/action/showsScrimWhenExpanded/avoidsTabBar","WDFAB(icon: .add, accessibilityLabel: label, avoidsTabBar: true, action: {})",["avoidsTabBar is the real iOS label for tab-safe-area."]],
  ["WDTextField.main","WDTextField","text","WDTextField.init(text:label:appearance:isEditable:onSubmit:onEditingChanged:)","text/label/appearance/isEditable/onSubmit/onEditingChanged","WDTextField(text: $query, label: Text(verbatim: \"Search\"))",["label is required on iOS."]],
  ["WDTextFieldAppearance","WDTextField","appearance","WDTextFieldAppearance.init(variant:placeholder:prefix:accessory:helper:isSecure:submitLabel:)","variant/placeholder/prefix/accessory/helper/isSecure/submitLabel","WDTextFieldAppearance(variant: .inset)",[]],
  ["WDFormRow.main","WDFormRow","label","WDFormRow.init(label:layout:helper:error:requiredLabel:control:)","label/layout/helper/error/requiredLabel/@ViewBuilder control","WDFormRow(label: label) { control }",["Generic Control: View."]],
  ["View.wdTheme","WDTheme","theme","View.wdTheme(_:)","wdTheme(_ theme:)","view.wdTheme(.dark)",[]],
  ["View.wdThemeScheme","WDTheme","colorScheme","View.wdTheme(scheme:)","wdTheme(scheme:)","view.wdTheme(scheme: \"dark\")",["Unknown scheme is a no-op."]],
  ["View.wdFont","WDTextStyle","typography","View.wdFont(_:)","wdFont(_ style:)","view.wdFont(WDType.body)",[]],
  ["View.wdLineBox","WDTextStyle","typography","View.wdLineBox(_:lines:)","wdLineBox(_ style:lines:)","view.wdLineBox(WDType.body, lines: 2)",[]],
  ["View.wdAnnouncer","WDSemantics","announcements","View.wdAnnouncer(_:)","wdAnnouncer(_:) closure","view.wdAnnouncer { text, priority in }",[]],
  ["View.wdPullRefresh","WDPullRefresh","refresh","View.wdPullRefresh(isRefreshing:label:onRefreshError:timeout:texts:onRefresh:)","wdPullRefresh(isRefreshing:label:onRefreshError:timeout:texts:onRefresh:)","view.wdPullRefresh(isRefreshing: $refreshing, onRefresh: {})",["onRefresh is async throws."]],
  ["View.wdEffectsBudget","WDEffectsBudget","effectsBudget","View.wdEffectsBudget(_:)","wdEffectsBudget(_:)","view.wdEffectsBudget(.minimal)",["Only lowers the current budget."]],
  ["WDEffectsBudget.default","WDEffectsBudget","effectsBudget","WDEffectsBudget.default","static let default","WDEffectsBudget.default",[]],
  ["WDGlass.resolve","WDGlass","effectResolution","WDGlass.resolve(textLevel:appearance:capabilities:budget:level:)","static func resolve(textLevel:appearance:capabilities:budget:level:)","WDGlass.resolve(textLevel: .primary, appearance: appearance, capabilities: caps, budget: budget)",[]],
  ["WDGlassCapabilities","WDGlass","capabilities","WDGlassCapabilities.init(supportsGlass:)","supportsGlass","WDGlassCapabilities(supportsGlass: true)",[]],
  ["WDSemantics.joinText","WDSemantics","announcements","WDSemantics.join(_:separator:)","static func join(_ parts: [Text], separator: Text)","WDSemantics.join([label, value], separator: Text(verbatim: \" \"))",["Text and String overloads both exist."]],
  ["WDSemantics.joinStrings","WDSemantics","announcements","WDSemantics.join(_:separator:)","static func join(_ parts: [String], separator: String)","WDSemantics.join([label, value], separator: \" \")",["Text and String overloads both exist."]],
  ["WDSemantics.positional","WDSemantics","announcements","WDSemantics.positional(label:positionText:separator:)","static func positional(label:positionText:separator:)","WDSemantics.positional(label: name, positionText: position, separator: Text(verbatim: \", \"))",[]],
  ["WDCard.main","WDCard","content","WDCard.init(style:content:)","style/@ViewBuilder content (default .elevated)","WDCard(style: .elevated) { content }",["Three init overloads: plain, action, and media."]],
  ["WDCard.action","WDCard","action","WDCard.init(style:action:content:)","style/action/@ViewBuilder content","WDCard(style: .outlined, action: { open() }) { content }",[]],
  ["WDCard.media","WDCard","media","WDCard.init(style:media:action:content:)","style/media/action/@ViewBuilder content","WDCard(style: .media, media: WDCardMedia(image), action: { open() }) { content }",["media is nil for placeholder; .media requires this init."]],
  ["WDCardMedia","WDCard","media","WDCardMedia.init(_:accessibilityLabel:)","init(_ image: Image?, accessibilityLabel: Text? = nil)","WDCardMedia(Image(systemName: \"photo\"))",[]],
  ["WDSwitch.main","WDSwitch","isOn","WDSwitch.init(isOn:label:)","isOn/label","WDSwitch(isOn: $enabled, label: Text(verbatim: \"Enable\"))",[]],
  ["WDSwitch.description","WDSwitch","description","WDSwitch.init(isOn:label:description:size:)","isOn/label/description/size","WDSwitch(isOn: $on, label: label, description: hint, size: .standard)",[]],
  ["WDSwitch.onWriteFailure","WDSwitch","onWriteFailure","WDSwitch.init(isOn:label:description:size:onWriteFailure:)","isOn/label/description/size/onWriteFailure","WDSwitch(isOn: $on, label: label, description: nil, size: .standard, onWriteFailure: nil)",[]],
  ["WDCheckbox.main","WDCheckbox","isChecked","WDCheckbox.init(isChecked:label:isIndeterminate:)","isChecked/label","WDCheckbox(isChecked: $checked, label: Text(verbatim: \"Done\"))",[]],
  ["WDCheckbox.size","WDCheckbox","size","WDCheckbox.init(isChecked:label:size:isIndeterminate:)","isChecked/label/size/isIndeterminate","WDCheckbox(isChecked: $checked, label: label, size: .standard, isIndeterminate: false)",[]],
  ["WDCheckbox.accessibility","WDCheckbox","accessibilityLabel","WDCheckbox.init(isChecked:accessibilityLabel:size:isIndeterminate:)","isChecked/accessibilityLabel/size/isIndeterminate","WDCheckbox(isChecked: $checked, accessibilityLabel: label, size: .standard, isIndeterminate: false)",["Use when there is no visible label."]],
  ["WDChip.main","WDChip","label","WDChip.init(label:leadingIcon:size:)","label/leadingIcon/size","WDChip(label: Text(verbatim: \"Filter\"))",[]],
  ["WDChip.selected","WDChip","isSelected","WDChip.init(label:isSelected:leadingIcon:size:)","label/isSelected/leadingIcon/size","WDChip(label: label, isSelected: $selected)",[]],
  ["WDChip.deletable","WDChip","onDelete","WDChip.init(label:leadingIcon:size:deleteAccessibilityLabel:onDelete:)","label/leadingIcon/size/deleteAccessibilityLabel/onDelete","WDChip(label: label, deleteAccessibilityLabel: label, onDelete: { remove() })",[]],
  ["WDSegmentedControl.main","WDSegmentedControl","selection","WDSegmentedControl.init(items:selection:style:positionText:positionSeparator:)","items/selection/style/positionText/positionSeparator","WDSegmentedControl(items: items, selection: $tab)",["selection is a String id."]],
  ["WDSlider.main","WDSlider","value","WDSlider.init(value:label:in:step:onEditingChanged:)","value/label/bounds/step/onEditingChanged","WDSlider(value: $level, label: label, in: 0...1)",[]],
  ["WDSlider.range","WDSlider","range","WDSlider.init(range:label:in:step:onEditingChanged:showsValueLabel:rangeText:lowerAccessibilityLabel:upperAccessibilityLabel:rangeAnnouncementText:)","range/label/bounds/step/onEditingChanged/showsValueLabel","WDSlider(range: $span, label: label, in: 0...1)",["Use for a two-handle range."]],
  ["WDStepper.main","WDStepper","value","WDStepper.init(value:label:in:step:size:unit:)","value/label/bounds/step/size/unit","WDStepper(value: $count, label: label, in: 1...99)",[]],
  ["WDRadio.main","WDRadio","selection","WDRadio.init(selection:label:options:)","selection/label/options","WDRadio(selection: $choice, label: label, options: options)",[]],
  ["WDAvatar.main","WDAvatar","value","WDAvatar.init(value:)","value","WDAvatar(value: .init(label: Text(verbatim: \"Mom\")))",[]],
  ["WDAvatar.size","WDAvatar","size","WDAvatar.init(value:size:isOnline:isDisabled:tone:hostColor:)","value/size/isOnline/isDisabled/tone/hostColor","WDAvatar(value: value, size: .md, isOnline: true)",[]],
  ["WDBadge.main","WDBadge","label","WDBadge.init(label:)","label","WDBadge(label: Text(verbatim: \"3\"))",[]],
  ["WDBadge.variant","WDBadge","variant","WDBadge.init(label:variant:)","label/variant","WDBadge(label: label, variant: .shared)",[]],
  ["WDBadge.value","WDBadge","value","WDBadge.init(value:)","value","WDBadge(value: .count(3))",[]],
  ["WDDivider.main","WDDivider","divider","WDDivider.init()","no arguments","WDDivider()",[]],
  ["WDDivider.style","WDDivider","style","WDDivider.init(style:)","style","WDDivider(style: .inset)",[]],
  ["WDIcon.main","WDIcon","icon","WDIcon.init(icon:size:)","icon/size","WDIcon(icon: .calendar, size: .md)",[]],
  ["WDIconButton.main","WDIconButton","icon","WDIconButton.init(icon:accessibilityLabel:variant:size:isLoading:action:)","icon/accessibilityLabel/variant/size/isLoading/action","WDIconButton(icon: .more, accessibilityLabel: label) {}",["accessibilityLabel is required."]],
  ["WDIconButton.shape","WDIconButton","shape","WDIconButton.init(icon:accessibilityLabel:variant:size:shape:isLoading:action:)","icon/accessibilityLabel/variant/size/shape/isLoading/action","WDIconButton(icon: .more, accessibilityLabel: label, shape: .circle) {}",[]],
  ["WDProgressBar.value","WDProgressBar","value","WDProgressBar.init(value:label:valueText:)","value/label/valueText","WDProgressBar(value: 0.6, label: label, valueText: valueText)",[]],
  ["WDProgressBar.segments","WDProgressBar","segments","WDProgressBar.init(segments:completed:label:valueText:)","segments/completed/label/valueText","WDProgressBar(segments: 5, completed: 3, label: label)",[]],
  ["WDProgressRing.main","WDProgressRing","value","WDProgressRing.init(value:size:label:valueText:)","value/size/label/valueText","WDProgressRing(value: 0.8, size: .standard)",[]],
  ["WDSearchField.main","WDSearchField","text","WDSearchField.init(text:placeholder:leadingIcon:clearAccessibilityLabel:onSubmit:resultCount:announcer:)","text/placeholder/leadingIcon/clearAccessibilityLabel/onSubmit","WDSearchField(text: $query, placeholder: Text(verbatim: \"Search\"), clearAccessibilityLabel: clearLabel)",[]],
  ["WDSearchField.cancel","WDSearchField","onCancel","WDSearchField.init(text:placeholder:leadingIcon:clearAccessibilityLabel:cancelLabel:onCancel:onSubmit:resultCount:announcer:)","text/placeholder/leadingIcon/clearAccessibilityLabel/cancelLabel/onCancel/onSubmit","WDSearchField(text: $query, placeholder: placeholder, clearAccessibilityLabel: clearLabel, cancelLabel: cancelLabel, onCancel: { dismiss() })",[]],
  ["WDTabBar.main","WDTabBar","selection","WDTabBar.init(items:selection:)","items/selection","WDTabBar(items: items, selection: $current)",["0.2.0 新增：另有 init(items:selection:accessory:) 动作位重载（见 WDTabBar.accessory 与 WDTabBarAccessory.main 卡）；本卡签名与默认路径不变。"]],
  ["WDToolbar.main","WDToolbar","items","WDToolbar.init(items:accessibilityLabel:overflowAccessibilityLabel:showsTooltips:)","items/accessibilityLabel/overflowAccessibilityLabel/showsTooltips","WDToolbar(items: items, accessibilityLabel: label)",[]],
  ["WDNavigationBar.main","WDNavigationBar","title","WDNavigationBar.init(title:mode:style:backAccessibilityLabel:onBack:actions:followsScroll:)","title/mode/style/backAccessibilityLabel/onBack/actions","WDNavigationBar(title: Text(verbatim: \"Tasks\"), onBack: { dismiss() })",[]],
  ["WDPicker.main","WDPicker","selection","WDPicker.init(selection:label:options:placeholder:style:)","selection/label/options/placeholder/style","WDPicker(selection: $choice, label: label, options: options)",[]],
  ["WDDatePicker.main","WDDatePicker","date","WDDatePicker.init(date:label:mode:placeholder:quickOptions:in:)","date/label/mode/placeholder/quickOptions/bounds","WDDatePicker(date: $date, label: label, mode: .date)",[]],
  ["WDAvatarStack.main","WDAvatarStack","items","WDAvatarStack.init(items:accessibilityLabel:size:)","items/accessibilityLabel/size","WDAvatarStack(items: items, accessibilityLabel: label)",[]],
  ["WDAvatarStack.overflow","WDAvatarStack","onOverflowTap","WDAvatarStack.init(items:accessibilityLabel:size:onOverflowTap:)","items/accessibilityLabel/size/onOverflowTap","WDAvatarStack(items: items, accessibilityLabel: label, size: .md, onOverflowTap: { showAll() })",[]],
  ["WDBottomSheet.detents","WDBottomSheet","detents","WDBottomSheetDetents","enum all / fixed(_:)","WDBottomSheetDetents.all",["Presented through View.wdSheet, not a standalone view."]],
  ["WDBottomSheet.detent","WDBottomSheet","initialDetent","WDBottomSheetDetent","enum half / large","WDBottomSheetDetent.half",[]],
  ["View.wdSheet","WDBottomSheet","presented","View.wdSheet(isPresented:detents:initialDetent:interactiveDismissDisabled:title:closeButtonAccessibilityLabel:onCloseButtonTap:onDismiss:content:footer:)","isPresented/detents/initialDetent/interactiveDismissDisabled/title/closeButtonAccessibilityLabel/onCloseButtonTap/onDismiss/@ViewBuilder content/@ViewBuilder footer","view.wdSheet(isPresented: $showing) { sheetContent }",["Modifier on the anchor view; there is no WDBottomSheet view."]],
  ["View.wdAlert","WDAlert","presented","View.wdAlert(isPresented:title:message:actions:onDismiss:)","isPresented/title/message/actions/onDismiss","view.wdAlert(isPresented: $showing, title: title, message: message, actions: actions)",["Content overload also exists."]],
  ["View.wdActionSheet","WDActionSheet","presented","View.wdActionSheet(isPresented:title:message:items:onSelect:onCancel:)","isPresented/title/message/items/onSelect/onCancel","view.wdActionSheet(isPresented: $showing, items: items, onSelect: { item in })",[]],
  ["View.wdToast","WDToast","presented","View.wdToast(isPresented:variant:message:action:durationMilliseconds:onDismiss:)","isPresented/variant/message/action/durationMilliseconds/onDismiss","view.wdToast(isPresented: $showing, variant: .success, message: message)",[]],
  // --- earlier release specs (design 38 / 18-A row variant) ---
  ["WDStatusSelector.main","WDStatusSelector","selection","WDStatusSelector.init(options:selection:label:positionText:positionSeparator:)","options/selection/label/positionText/positionSeparator","WDStatusSelector(options: options, selection: $selection, label: label)",["options/label are the contract slots (contracts/WDStatusSelector.yaml); positionText injects caller-owned positional wording, the library ships zero copy.","Segment count must stay 2-4; each segment is an independent focus target (accessibilityElement(children: .contain))."]],
  ["WDStatusSelector.option","WDStatusSelector","options","WDStatusOption.init(id:label:icon:tone:)","id/label/icon/tone","WDStatusOption(id: \"available\", label: Text(verbatim: label), icon: .statusAvailable, tone: .success)",["Value type for WDStatusSelector.options; Identifiable by id (String), Equatable, Sendable."]],
  ["WDStatusSelector.tone","WDStatusSelector","options","WDStatusTone","enum success / warning / danger","WDStatusTone.success",["String rawValue + CaseIterable + Sendable; a new case is source-breaking (F-20).","Tone selects status.<tone> / status-soft.<tone>; semantic colors are never placed on glass."]],
  ["WDListRowWithAccessory.main","WDListRow","accessory","WDListRowWithAccessory.init(title:subtitle:leading:isSelected:swipeAction:showsSeparator:action:accessory:)","title/subtitle/leading/isSelected/swipeAction/showsSeparator/action/@ViewBuilder accessory","WDListRowWithAccessory(title: Text(verbatim: title), leading: .icon(.task)) { WDStatusSelector(options: options, selection: $selection, label: label) }",["Generic Accessory: View. Contract family = WDListRow, variant 18-A (contracts/WDListRowWithAccessory.yaml) - it is not a new catalog component.","Row action covers the text area only; the accessory stays independently operable (two accessibility focus targets)."]],
  // --- 0.2.0 specs: N1 accessory (WDTabBar value type + new overload) ---
  // Component stays WDTabBar: the accessory is a slot/value type of the tab bar, not a 39th
  // catalog component (contracts/WDTabBar.yaml, D-2/A2). Both cards belong to the 0.2.0 set.
  ["WDTabBar.accessory","WDTabBar","accessory","WDTabBar.init(items:selection:accessory:)","items/selection/accessory","WDTabBar(items: items, selection: $current, accessory: WDTabBarAccessory(icon: .add, label: Text(verbatim: \"记一下\"), action: {}))",["动作位重载（0.2.0 新增）：只新增 init(items:selection:accessory:)，旧 init 签名与默认路径不变（contracts/WDTabBar.yaml，A2）。","accessory 无默认值：必须显式走本重载；不给旧 init 追加带默认值的参数，也不做独立 composite（拿不到栏内第 k 格）。","动作位占第 k 格间隔（k 缺省 floor(n/2)、越界夹取）：Tab 仍单行等分，动作位叠加定位，默认字号单行时不改变栏高。","语义：胶囊容器 → 一个 tab 组容器（m 个 tab）+ 同级 button；动作位不计数、不标 selected，读「label，按钮」，禁用读「label，不可用」。","点击只执行调用方 action：不切换页面、不改 selection、不滚动内容；面板关闭后的焦点归还属调用方职责。","未做 consumer build / UI 矩阵验证（沿用 0.1.1 证据）；真机读屏与视觉截图仍为未验证。"]],
  ["WDTabBarAccessory.main","WDTabBar","accessory","WDTabBarAccessory.init(icon:label:slotIndex:isEnabled:action:)","icon/label/slotIndex/isEnabled/action","WDTabBarAccessory(icon: .add, label: Text(verbatim: \"记一下\"), slotIndex: 2, action: {})",["值类型（0.2.0 新增）：icon/label/slotIndex/isEnabled/action，@MainActor，未声明 Equatable/Sendable。","label 必填（Text，2–6 字动词短语，由调用方给；库内零文案）——缺失即无名称按钮，API 不给 nil 兜底（F-08/L-B）。","slotIndex 省略时取 floor(n/2)，组件内夹取到 0…n；isEnabled 省略时为 true，禁用不隐藏、保留可读性且不可激活。","action 是单一动作：不改变 WDTabBar.selection、不切换页面、不重置导航栈；无圆底放大成面板的联动动画。","未做 consumer build / UI 矩阵验证（沿用 0.1.1 证据）；真机 VoiceOver 朗读与视觉截图仍为未验证。"]],
  // --- 0.2.8 specs: #39 WDCalendarMonth (contracts/WDCalendarMonth.yaml, 15 params + v0.4 spans + accentCount) ---
  // One card per public type in the current API: WDCalendarMonth + ten value types
  // (WDCalendarTodayButtonLabels is internal, so it has no card).
  // Symbol note: the 15-param init path exceeds api-card.schema.json symbol.maxLength (200),
  // so the component card anchors on the public type symbol; the full init signature stays
  // verbatim in api/WisdomUI.api.json (WDCalendarMonth.init(...)) and docs/M7-SIGNATURE-FREEZE.md.
  ["WDCalendarMonth.main","WDCalendarMonth","selection","WDCalendarMonth","type symbol (init signature in freeze doc 2 / api snapshot)","WDCalendarMonth(month: $month, selection: $day, today: today, weekStart: .monday, weekdaySymbol: { Text(verbatim: \"日\") }, title: title, previousMonthAccessibilityLabel: prev, nextMonthAccessibilityLabel: next, todayButtonAccessibilityLabel: todayLabel, dayAccessibilityLabel: { day, state in label }, maxCellSize: 53.6)",["C-15 canonical controlled value = selection; month is the secondary value entry (C-15 row 39).","todayButtonTitle (D-2) is a copy param, not a C-15 controlled value: nil falls back to todayButtonAccessibilityLabel; the accessible name never depends on it.","The 15-param init symbol path exceeds the api-card schema limit (symbol maxLength 200), so this card anchors on the type; the init decl (including spans: WDCalendarSpans = .empty, maxSpanLanes: Int = 0 and todayButtonTitle: Text? = nil) is verbatim in the api snapshot.","Multi-day spans use the separate WDCalendarSpan / WDCalendarSpans / WDCalendarSpanState / WDCalendarSpanTone cards; single-day marks stay in WDCalendarMark and never become span bars.","Grid/gridcell accessibility roles are unavailable in SwiftUI: the container is a group (.contain) and each cell is one focusable element with .isSelected. The component emits zero copy; dayAccessibilityLabel receives WDCalendarDayState."]],
  ["WDMonth.main","WDMonth","month","WDMonth.init(year:month:)","year/month","WDMonth(year: 2024, month: 9)",["Identity is integer year+month; no Date, no time zone. advanced(by:) is pure Int arithmetic.","Value-type card: canonicalParam names the primary accessor; it is not a C-15 controlled value."]],
  ["WDCalendarDay.main","WDCalendarDay","day","WDCalendarDay.init(year:month:day:)","year/month/day","WDCalendarDay(year: 2024, month: 9, day: 23)",["Identity is integer y/m/d; no Date or time zone (09 6-8). Debug asserts and Release normalizes out-of-range values.","Value-type card: canonicalParam names the primary accessor; it is not a C-15 controlled value."]],
  ["WDCalendarMark.main","WDCalendarMark","count","WDCalendarMark.init(count:isOverdue:accentCount:)","count/isOverdue/accentCount","WDCalendarMark(count: 2, isOverdue: false, accentCount: 1)",["count = 0 equals a missing key (no events). At most 3 dots are drawn; the true count goes to WDCalendarDayState.count for the accessibility / list template.","accentCount defaults to 0 (legacy visuals unchanged) and is clamped to 0...count in Release (Debug asserts out-of-range input). It counts personal-source events within count, not extra events.","Leading min(accentCount, visible dots) dots are text.brand circles and take precedence over overdue; the rest are text.tertiary circles, or status.danger squares on non-accent dots when isOverdue.","When accentCount covers every visible dot and isOverdue is true, only brand circles are drawn (no danger square); WDCalendarDayState still reports both isOverdue and the full normalized accentCount so a host template can announce overdue and personal source without color-only reliance.","Value-type card: canonicalParam names the primary accessor; it is not a C-15 controlled value."]],
  ["WDCalendarMarks.main","WDCalendarMarks","marks","WDCalendarMarks.init(_:)","storage day-to-mark dictionary","WDCalendarMarks([day: WDCalendarMark(count: 2)])",["Value wrapper around a day-to-mark dictionary; the raw dictionary is not part of the API (Android G6 stability). Missing key means no events; the 42-day window may span 1-3 months.","Value-type card: canonicalParam names the primary accessor; it is not a C-15 controlled value."]],
  ["WDCalendarSpans.main","WDCalendarSpans","spans","WDCalendarSpans.init(_:)","ordered spans array","WDCalendarSpans([span])",["Ordered value wrapper around WDCalendarSpan values; caller order is priority and is never auto-sorted. The init defaults to empty; count / isEmpty / subscript read the stored items.","Render and state derivation drop invalid spans (empty id or end <= start); the wrapper itself does not mutate input.","Value-type card: canonicalParam names the primary accessor; it is not a C-15 controlled value."]],
  ["WDCalendarSpan.main","WDCalendarSpan","id","WDCalendarSpan.init(id:start:end:isOverdue:tone:)","id/start/end/isOverdue/tone","WDCalendarSpan(id: \"trip\", start: startDay, end: endDay, isOverdue: false, tone: .tone2)",["id is the stable, non-empty, non-displayed identity. start and end are inclusive WDCalendarDay values; end must be later than start (at least 2 days) or render / state derivation drops the span.","isOverdue defaults to false and is event-level. An overdue span renders as status.danger with square ends, overriding tone visually without mutating the stored tone. tone defaults to .tone1 and is a host-defined category, never assigned by lane number or input order.","Only true multi-day events belong in spans; never duplicate a single-day event or a multi-day event in marks. Value-type card: canonicalParam names the primary accessor; it is not a C-15 controlled value."]],
  ["WDCalendarSpanState.main","WDCalendarSpanState","state","WDCalendarSpanState.init(isOverdue:tone:dayIndex:dayCount:)","isOverdue/tone/dayIndex/dayCount","WDCalendarSpanState(isOverdue: false, tone: .tone2, dayIndex: 1, dayCount: 3)",["One valid span covering the cell day: event-level isOverdue, category tone, dayIndex (1-based within the event) and inclusive dayCount.","WDCalendarDayState.spans lists every valid covering span in caller priority order, including entries hidden by maxSpanLanes overflow. count / isOverdue on the state describe single-day marks only; total events = state.count + state.spans.count.","Value-type card: canonicalParam names the primary accessor; it is not a C-15 controlled value."]],
  ["WDCalendarSpanTone.main","WDCalendarSpanTone","tone","WDCalendarSpanTone","enum tone1...tone6 (raw tone-1...tone-6)","WDCalendarSpanTone.tone1",["Closed six-case category palette: tone1..tone4 are common, tone5/tone6 extended; raw values tone-1..tone-6; String, CaseIterable, Sendable.","fill is the scheme-resolved bar color; tone1 equals text.brand. The host maps categories stably and never auto-assigns by lane index or input order. This is a private component palette, not a status color and not a new semantic color slot.","Event-level isOverdue overrides the rendered bar to status.danger; accentCount is a separate single-day source-emphasis attribute, not a tone. Value-type card: canonicalParam names the primary accessor; it is not a C-15 controlled value."]],
  ["WDCalendarDayState.main","WDCalendarDayState","state","WDCalendarDayState.init(count:isOverdue:isToday:isSelected:isOutsideMonth:spans:accentCount:)","count/isOverdue/isToday/isSelected/isOutsideMonth/spans/accentCount","WDCalendarDayState(count: 2, isOverdue: false, isToday: true, isSelected: false, isOutsideMonth: false, accentCount: 1)",["Second parameter of dayAccessibilityLabel (F4-amendment-1). Field order is a contract: count, isOverdue, isToday, isSelected, isOutsideMonth, then appended spans, then appended accentCount.","spans defaults to [] and carries every valid covering multi-day span (tone / isOverdue / 1-based dayIndex / dayCount), untruncated by visible lanes.","accentCount defaults to 0 and is the full normalized marks[day]?.accentCount ?? 0; it may exceed the 3-dot cap and never includes spans. count already includes accentCount, so total events = count + spans.count.","Personal source is color-only in dots (text.brand vs text.tertiary, same circle). Host templates can append a phrase like 含 N 条个人来源日程 before overdue when accentCount > 0, and still announce isOverdue even if no danger square is drawn. The library emits zero copy.","Value-type card: canonicalParam names the primary accessor; it is not a C-15 controlled value."]],
  ["WDWeekday.main","WDWeekday","weekday","WDWeekday","enum sunday...saturday (String raw)","WDWeekday.monday",["String rawValue + CaseIterable + Sendable; no @frozen (a new case is source-breaking, F-20).","The case order is the internal ordinal source (sunday = 0); weekStart decides column order only.","Value-type card: canonicalParam names the primary accessor; it is not a C-15 controlled value."]],
];

function sha256(filePath) {
  return crypto.createHash("sha256").update(fs.readFileSync(filePath)).digest("hex");
}

function compareCodePoints(a, b) {
  const left = Array.from(a);
  const right = Array.from(b);
  const length = Math.min(left.length, right.length);
  for (let index = 0; index < length; index += 1) {
    const leftCode = left[index].codePointAt(0);
    const rightCode = right[index].codePointAt(0);
    if (leftCode !== rightCode) return leftCode - rightCode;
  }
  return left.length - right.length;
}

function usage() {
  return "usage: generate_api_cards.js [-h] [--api API] [--out OUT]";
}

// Snapshot resolution: a card set may only come from a pinned public API snapshot.
// The icon generator is identical in both snapshots (N1 added no icon), so it is checked
// against EXPECTED_ICON_SHA in both modes.
function resolveSnapshot(apiSha, iconSha) {
  if (iconSha !== EXPECTED_ICON_SHA) {
    console.error("public snapshot drift: icon=" + iconSha + " (pinned " + EXPECTED_ICON_SHA
      + "); regenerate from a pinned snapshot (see ai/skill-provider/SNAPSHOT.md)");
    process.exit(1);
  }
  if (apiSha === EXPECTED_API_SHA) {
    return {name: "baseline", label: "0.2.8 baseline (WDCalendarMonth 15-param / v0.4 spans / accentCount)"};
  }
  console.error("public snapshot drift: api=" + apiSha + " is not the pinned 0.2.8 baseline ("
    + EXPECTED_API_SHA + "); regenerate from a pinned snapshot (see ai/skill-provider/SNAPSHOT.md)");
  process.exit(1);
}

function printHelp() {
  console.log(usage());
  console.log("");
  console.log("Generate the pinned iOS API card set from the public API snapshot.");
  console.log("  pinned snapshot (0.2.8 api blob) -> 96 cards");
  console.log("");
  console.log("options:");
  console.log("  -h, --help  show this help message and exit");
  console.log("  --api API   public symbol snapshot (default: api/WisdomUI.api.json)");
  console.log("  --out OUT   output directory (default: ai/skill-provider/api-cards)");
}

function parseArgs(argv) {
  let api = API;
  let out = OUT;
  for (let index = 0; index < argv.length; index += 1) {
    const argument = argv[index];
    if (argument === "-h" || argument === "--help") {
      printHelp();
      process.exit(0);
    } else if (argument === "--api") {
      if (index + 1 >= argv.length) {
        console.error(usage());
        console.error("generate_api_cards.js: error: argument --api: expected one argument");
        process.exit(2);
      }
      api = argv[index + 1];
      index += 1;
    } else if (argument.startsWith("--api=")) {
      api = argument.slice("--api=".length);
    } else if (argument === "--out") {
      if (index + 1 >= argv.length) {
        console.error(usage());
        console.error("generate_api_cards.js: error: argument --out: expected one argument");
        process.exit(2);
      }
      out = argv[index + 1];
      index += 1;
    } else if (argument.startsWith("--out=")) {
      out = argument.slice("--out=".length);
    } else {
      console.error(usage());
      console.error("generate_api_cards.js: error: unrecognized arguments: " + argument);
      process.exit(2);
    }
  }
  return {api, out};
}

function main() {
  const args = parseArgs(process.argv.slice(2));
  const apiPath = path.resolve(process.cwd(), args.api);
  const outDir = path.resolve(process.cwd(), args.out);
  const apiSha = sha256(apiPath);
  const iconSha = sha256(path.join(ROOT, "Sources", "WisdomUI", "Foundation", "generated", "WDIconName.swift"));
  const snapshot = resolveSnapshot(apiSha, iconSha);
  const specs = CARD_SPECS;
  const payload = JSON.parse(fs.readFileSync(apiPath, "utf8"));
  const byPath = new Map();
  for (const item of payload.symbols) {
    if (!byPath.has(item.path)) byPath.set(item.path, []);
    byPath.get(item.path).push(item);
  }
  const missing = specs.filter((spec) => !byPath.has(spec[3])).map((spec) => spec[3]);
  if (missing.length > 0) {
    console.error("missing public symbols (" + snapshot.name + " snapshot): " + missing.join(", "));
    process.exit(1);
  }
  fs.mkdirSync(outDir, {recursive: true});
  const names = [];
  for (const [name, component, canonical, symbolPath, label, call, limits] of specs) {
    const found = byPath.get(symbolPath);
    const publicDecls = found.filter((item) => item.access === "public").map((item) => item.decl);
    const decls = publicDecls.length > 0 ? publicDecls : found.map((item) => item.decl);
    const card = {
      schemaVersion: "1.0",
      platform: "ios",
      component,
      canonicalParam: canonical,
      symbol: symbolPath,
      signature: decls.join(" | "),
      // iosLabel used to be a custom property; api-card.schema.json has
      // additionalProperties:false, so the label mapping lives in the
      // allowed limitations array and the exact labels stay in signature.
      callShape: call,
      evidence: "discovered",
      sourceRefs: ["api/WisdomUI.api.json#" + symbolPath, SOURCE_REF_SNAPSHOT],
      limitations: ["Public symbol graph only; overloads and associated types preserved verbatim."]
        .concat(["iOS label mapping: " + label])
        .concat(limits),
    };
    fs.writeFileSync(path.join(outDir, name + ".json"), JSON.stringify(card, null, 2) + "\n", "utf8");
    names.push(name + ".json");
  }
  const index = {
    schemaVersion: "1.0",
    platform: "ios",
    evidenceMinimum: "discovered",
    cards: names.slice().sort(compareCodePoints),
  };
  fs.writeFileSync(path.join(outDir, "index.json"), JSON.stringify(index, null, 2) + "\n", "utf8");
  console.log("wrote " + names.length + " API cards to " + path.normalize(args.out)
    + " (snapshot=" + snapshot.name + ": " + snapshot.label + ", api sha256=" + apiSha + ")");
}

main();