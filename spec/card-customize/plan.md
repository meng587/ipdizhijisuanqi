# Implementation Plan: 卡片功能自定义

**Input**: Feature specification from `spec/card-customize/spec.md`

## Summary

桌面快捷入口卡片（QuickEntryCard）的按钮组合从硬编码升级为用户自定义：新增「卡片设置」页（全量 15+1 选、拖拽排序、上限 6 / 下限 1 校验），配置持久化后通过 `formProvider.updateForm` 按每个卡片实例的尺寸裁剪并主动刷新；长按桌面卡片「编辑」通过 `formConfigAbility` 拉起独立 `EntryEditAbility` 进入同一设置页（官方全屏卡片编辑模式）。深链链路（postCardAction → EntryAbility → AppStorage → Index @Watch）保持不变。

## Technical Context

**Language/Version**: ArkTS（HarmonyOS API 26，DevEco Studio 26.0）
**Primary Dependencies**: Form Kit（formProvider / formBindingData / formInfo）、ArkData preferences、ArkUI
**State Management**: 沿用项目现有 State Management V1（@State / @LocalStorageProp / @StorageLink / @Watch），不引入 V2
**Storage**: preferences（store `func_settings`，新增键 `card_func_config`、`card_form_registry`）
**Testing**: devecocli build + 真机手动验证（hdc 无线连接 192.168.3.134:46741）
**Target Platform**: HarmonyOS 真机（Mate 70 Pro）
**Project Type**: mobile-app（既有应用增量迭代）
**Performance Goals**: 保存配置后 5 秒内所有已添加卡片刷新完成
**Constraints**: ArkTS 严格模式（禁 any/ESObject）；卡片组件受限集（Column/Row/Stack/Text/Image/Button/Flex/ForEach）；卡片不可调试断点；form_config 五元组（bundleName/moduleName/abilityName/formName/formDimension）不得变更
**Scale/Scope**: 新增 3 个源文件 + 1 个页面，修改 6 个既有文件，单模块（entry）内闭环

## Project Structure

### Documentation (this feature)

```text
spec/card-customize/
├── spec.md              # 需求规格（/spec-specify 输出）
├── plan.md              # 本文件（/spec-plan 输出）
└── tasks.md             # 任务拆解（/spec-tasks 输出）
```

### Source Code (repository root)

```text
entry/src/main/
├── ets/
│   ├── entryability/
│   │   ├── EntryAbility.ets          # [不改] 深链解析链路保持
│   │   └── EntryEditAbility.ets      # [新增] 全屏卡片编辑 UIAbility（onCreate/onNewWant 接 want.parameters.formId）
│   ├── pages/
│   │   ├── Index.ets                 # [修改] 主页头部增加「卡片设置」入口（router.pushUrl）
│   │   └── CardSettings.ets          # [新增] 卡片设置页（@Entry）：已选列表拖拽排序 + 可选功能点选增删 + 上限/下限校验 + 保存刷新
│   ├── entryformability/
│   │   └── EntryFormAbility.ets      # [修改] onAddForm 注册 formId+dimension 并下发 btnList；onRemoveForm 注销；onUpdateForm 重下发
│   ├── widget/pages/
│   │   └── QuickEntryCard.ets        # [修改] 2x2/2x4 分支改为 ForEach(btnList) 动态渲染；1x2 不变
│   └── model/
│       ├── FuncOrderStore.ets        # [不改] 'card_order' 键继续服务主页功能排序
│       └── CardFuncConfigStore.ets   # [新增] 卡片按钮配置 + formId 注册表 + 按钮数据组装（单一 model 文件，含三段静态类职责）
├── resources/base/profile/
│   └── form_config.json              # [修改] 增加 "formConfigAbility": "ability://EntryEditAbility"
├── resources/base/element/
│   └── string.json                   # [修改] 卡片设置页字符串（标题/提示/按钮）
├── module.json5                      # [修改] abilities 注册 EntryEditAbility（exported: true）
└── main_pages.json (resources/base/profile)  # [修改] 增加 "pages/CardSettings"
```

**Structure Decision**: 遵循既有项目架构（panels/model/pages/entryformability/widget 分层，非 MVVM 强制分层）。新增页面 CardSettings 为独立 @Entry 页面（非 Index SPA 内嵌视图），原因：全屏卡片编辑要求 `EntryEditAbility` 直接 `loadContent('pages/CardSettings')`，独立页面可被「应用内入口」与「卡片编辑入口」双路复用，避免主 SPA 状态机复杂化；formId 注册表与配置持久化合并进一个 model 文件（CardFuncConfigStore），与既有 FuncOrderStore 模式一致，避免文件碎片化。

## Research & Decisions

### 调研结论

1. **卡片主动刷新**：`formProvider.updateForm(formId, formBindingData)` 可由提供方应用（UIAbility/FormExtensionAbility）按 formId 精确刷新卡片数据（`@kit.FormKit`，API 9+）。
2. **数组数据下发**：`formBindingData.createFormBindingData` 支持复杂数据（对象/数组）；卡片侧 `@LocalStorageProp` 接收后可用 `ForEach` 渲染（ForEach 在 ArkTS 卡片中自 API 9 起支持）。
3. **全屏卡片编辑**（官方模式）：`form_config.json` 配置 `"formConfigAbility": "ability://EntryEditAbility"` → 桌面长按菜单出现「编辑」→ 以 `want.parameters.formId` 拉起指定 UIAbility（onCreate 冷启动 / onNewWant 热启动均携带）→ 编辑页保存后 updateForm 刷新。
4. **半模态卡片编辑**（API 18+ FormEditExtensionAbility）：平台宿主内嵌编辑区+预览区，需独立 ExtensionAbility 与编辑 UIExtension 页，复杂排序布局在有限编辑区内体验受限。
5. **五元组稳定性**：formConfigAbility 字段不属于五元组，新增该字段不会导致已添加卡片被系统删除。
6. **formId 生命周期**：onAddForm 可取 `want.parameters` 中 IDENTITY_KEY（formId）与 DIMENSION_KEY；onRemoveForm 携带 formId，可注销。

### 关键决策与权衡

| 决策 | 选择 | 备选与否决理由 |
|---|---|---|
| 卡片编辑入口形态 | **全屏编辑**（独立 EntryEditAbility + 复用 CardSettings 页） | 半模态编辑需 FormEditExtensionAbility + UIExtension 页 + 预览区逻辑，工作量约翻倍且拖拽排序在小编辑区体验差；全屏模式一页双入口（应用内 / 长按编辑）统一 |
| 卡片按钮动态渲染 | **ForEach + btnList 数组下发** | 备选「固定 6 槽位扁平字段（btn0Label/btn0Func...）+ if 渲染」字段多、布局代码重复；ForEach 为官方支持路径。风险缓解：item 形状保持最简 `{label, func}`；若真机数组下发异常再回退扁平槽位方案 |
| 配置裁剪位置 | **提供方裁剪**（按每个 formId 注册的 dimension 截断后下发） | 卡片端裁剪需在 build 内 slice/filter，违反 build 纯 UI 约束；提供方持有 formId→dimension 注册表，可精确裁剪 |
| formId 追踪 | **preferences 注册表**（onAddForm 注册 / onRemoveForm 注销 / 保存时遍历 updateForm） | 内存 Map 随进程死亡丢失；注册表落盘后冷启动保存配置也能刷新所有卡片 |
| 配置存储 | **preferences store `func_settings` 新键 `card_func_config`**（CSV，复用 FuncOrderStore 模式） | 与主页功能排序（`card_order`）同 store 不同键，升级用户无感；JSON 数组解析链路更重，CSV 与既有先例一致 |
| 应用内入口位置 | **主页头部设置图标 → router.pushUrl('pages/CardSettings')** | 主功能列表（funcCardOrder）承载 15 个功能卡，插入"设置项"会污染数据模型与拖拽排序语义；头部图标独立于功能列表 |
| 状态管理 | **沿用 V1**（@State/@LocalStorageProp） | 项目既有 V1 体系，增量迭代不混用两代观察模型 |

### 异常与回退设计

- **配置损坏/为空**：解析失败或空串 → 回退默认 `[-1,1,5,9,14,8]`；解析时逐项过滤非法值（非 -1~14 整数）。
- **updateForm 失败**（卡片已被用户移除但注册表残留）：catch 记录 hilog 后继续下一个 formId，不中断批量刷新；onRemoveForm 正常路径会清理注册表。
- **EntryEditAbility 异常启动（无 formId）**：CardSettings 仍正常打开并全局保存（配置本身是全局的，无单卡上下文不影响正确性）。
- **btnList 缺失防御**：CardSettings 下限校验保证至少 1 项；卡片端 btnList 默认值回退为默认 4 按钮数据，避免空白卡。
- **升级用户默认值**：默认配置 = 1.6.0 卡片现状（[-1,1,5,9] + [14,8]），老用户升级后卡片视觉零变化。

## Data Model

```text
CardButton（interface，可序列化，卡片 LocalStorageProp 数组元素）
├── label: string    // 按钮文案（复用功能名，'IP 计算' 对应 -1）
└── func: number     // 深链目标：-1（主页/IP 计算）或 0~14 面板 ID

配置（持久化）
├── 存储键: 'card_func_config'（store 'func_settings'）
├── 格式: CSV string，如 "-1,1,5,9,14,8"
├── 语义: 有序 funcPage ID 列表；顺序即卡片按钮顺序；上限 6、下限 1
└── 默认值: "-1,1,5,9,14,8"（1.6.0 卡片现状）

formId 注册表（持久化）
├── 存储键: 'card_form_registry'（store 'func_settings'）
├── 格式: JSON string，Record<formId: string, dimension: string>，dimension 取 'Dimension_1_2' | 'Dimension_2_2' | 'Dimension_2_4'
└── 语义: 当前桌面已添加的全部卡片实例及其尺寸；保存配置时按尺寸裁剪并逐个 updateForm

formBindingData 下发数据
├── onAddForm（全量）: { 'dimension': string, 'btnList': CardButton[] }
└── updateForm（增量）: { 'btnList': CardButton[] }（dimension 不变不下发）

尺寸容量映射
├── Dimension_1_2 → 0（固定布局，不消费 btnList）
├── Dimension_2_2 → 4（取配置前 4 项，Flex wrap 2 列）
└── Dimension_2_4 → 6（取配置前 6 项，Flex wrap 3 列）
```

## Contracts & Interfaces

```text
CardFuncConfigStore（model/CardFuncConfigStore.ets，全静态方法，无 this）
├── loadConfig(context): Promise<number[]>
│     读 'card_func_config' → CSV 解析 → 过滤非法值（保留 -1 与 0~14）→ 空则默认 [-1,1,5,9,14,8]
├── saveConfig(context, ids: number[]): Promise<void>
│     校验 1 ≤ ids.length ≤ 6 → CSV 写入 + flush
├── registerForm(context, formId: string, dimension: string): Promise<void>
│     注册表 JSON 增/改一条
├── removeForm(context, formId: string): Promise<void>
│     注册表删一条（不存在时静默成功）
├── listForms(context): Promise<Record<string, string>>
│     返回 formId → dimension 映射（解析失败返回空 Record）
└── buildButtons(ids: number[], dimension: string): CardButton[]
      按 dimension 容量裁剪 ids → 映射为 CardButton[]（label 取共享功能名表）

共享功能名表（同文件导出）
└── FUNC_LABELS: Record<number, string>（-1 与 0~14 → 中文功能名，CardSettings 与卡片数据组装共用单一数据源）

EntryEditAbility（entryability/EntryEditAbility.ets，UIAbility）
├── onCreate(want) / onNewWant(want)
│     读 want.parameters.formId（可能缺省）→ 存 AppStorage 'edit_form_id'（全局配置保存不依赖它，仅日志用途）
└── onWindowStageCreate → windowStage.loadContent('pages/CardSettings')

CardSettings（pages/CardSettings.ets，@Entry @Component，V1 状态）
├── @State selectedIds: number[]（已选有序列表，长按拖拽排序，复用 Index 拖拽模式）
├── @State availableIds: number[]（未选功能，点选添加；selectedIds 满员时禁加）
├── 保存流程: saveConfig → listForms → 逐个 buildButtons + formProvider.updateForm → 结果 toast（成功 N 张 / 失败 M 张）
└── 返回: router.back（应用内入口） / terminateSelf 由 EntryEditAbility 场景自然返回

QuickEntryCard（widget/pages/QuickEntryCard.ets）
├── @LocalStorageProp('btnList') btnList: CardButton[]（默认值 = 默认 4 按钮数据，防御数据缺失）
├── 2x2 / 2x4 分支: CardHeader + Flex(wrap) + ForEach(btnList) → CardGridButton(item.label, item.func)
├── 1x2 分支: 不变（固定整卡直达主页）
└── postCardAction 深链参数结构不变: { 'action': 'router', 'abilityName': 'EntryAbility', 'params': { 'funcPage': item.func } }

EntryFormAbility（entryformability/EntryFormAbility.ets）
├── onAddForm: registerForm(formId, dimension) → loadConfig → buildButtons → createFormBindingData({ dimension, btnList })
├── onRemoveForm: removeForm(formId)
└── onUpdateForm: loadConfig → buildButtons → updateForm（响应系统侧数据请求）

配置文件契约
├── form_config.json: 现有字段全部保留，仅新增 "formConfigAbility": "ability://EntryEditAbility"
├── module.json5: abilities 数组新增 EntryEditAbility（exported: true，label/icon 沿用应用资源）
└── main_pages.json: 新增 "pages/CardSettings"
```
