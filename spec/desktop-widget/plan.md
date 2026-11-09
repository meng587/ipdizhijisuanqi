# Implementation Plan: 桌面快捷入口卡片

**Input**: Feature specification from `spec/desktop-widget/spec.md`

## Summary

为「IP地址计算器」新增一张动态 ArkTS 服务卡片（快捷入口），支持 1x2 / 2x2 / 2x4 三种尺寸。卡片提供功能按钮，点击后通过 postCardAction router 事件拉起应用 EntryAbility 并携带目标面板参数，由 EntryAbility（onCreate/onNewWant）写入 AppStorage，Index 页面监听该键并调用现有 `openFuncPage()` 直达对应功能面板，冷启动与热启动均生效。

## Technical Context

**Language/Version**: ArkTS (API 26, HarmonyOS, DevEco Studio 26.0)  
**Primary Dependencies**: Form Kit（FormExtensionAbility / formBindingData / formInfo）、ArkUI（postCardAction，卡片内全局函数无需导入）、Ability Kit（UIAbility Want）  
**State Management**: 沿用项目现有 State Management V1（@State/@StorageLink/@Watch），不引入 V2  
**Storage**: AppStorage（单键 `card_target_func`，跨 Ability 与页面传递卡片路由目标）；无持久化需求  
**Testing**: 真机验证（Mate 70 Pro 无线调试）——卡片不支持断点调试，以真机添加卡片+点击直达为准  
**Target Platform**: HarmonyOS 手机（phone），API 26  
**Project Type**: 既有 HarmonyOS 应用（单 entry 模块，SPA 单页架构：Index 主页 + funcPage 状态驱动 15 个功能面板）  
**Performance Goals**: 卡片点击后 2 秒内可见目标面板；卡片为纯静态入口无刷新开销  
**Constraints**: 卡片内组件受限（仅声明式基础组件）；postCardAction router 仅可在 onClick 中触发；卡片不支持调试  
**Scale/Scope**: 新增 2 个 ArkTS 文件 + 1 个配置文件，修改 4 个既有文件

## Project Structure

### Documentation (this feature)

```text
spec/desktop-widget/
├── spec.md              # 需求规格（已确认）
├── plan.md              # 本文件
└── tasks.md             # 任务拆解（Phase 3 生成）
```

### Source Code (repository root: /Volumes/SSD/IPSubnetCalculator)

```text
entry/src/main/ets/
├── entryability/
│   └── EntryAbility.ets           # [修改] onCreate/onNewWant 解析卡片路由参数 → AppStorage
├── entryformability/
│   └── EntryFormAbility.ets       # [新增] FormExtensionAbility：onAddForm 读取尺寸传入卡片
├── widget/
│   └── pages/
│       └── QuickEntryCard.ets     # [新增] 卡片 UI：单文件三尺寸自适应（1x2/2x2/2x4）
└── pages/
    └── Index.ets                  # [修改] @StorageLink 监听卡片目标 → openFuncPage/closeFuncPage

entry/src/main/resources/
└── base/
    ├── profile/
    │   └── form_config.json       # [新增] 卡片配置（supportDimensions 3 档）
    └── element/
        └── string.json            # [修改] 新增卡片名称/描述字符串资源

entry/src/main/module.json5        # [修改] extensionAbilities 注册 EntryFormAbility (type: form)
AppScope/app.json5                 # [修改] 版本 1.6.0 / 1000011
```

**Structure Decision**: 遵循项目既有架构（SPA 单页 + model/panels 分层），不引入 MVVM 迁移。新增 `widget/pages/` 与 `entryformability/` 为卡片标准目录（HarmonyOS 卡片工程惯例），共新增 2 个 ArkTS 文件，卡片无业务逻辑故不需要 viewmodel/service 层。状态管理沿用 V1。

## Complexity Tracking

无 Constitution 违规。

## Research & Decisions

### D1: 动态 ArkTS 卡片 vs 静态卡片（FormLink）

- **Decision**: 采用动态 ArkTS 卡片（form_config `isDynamic: true`），按钮用 `postCardAction` router 事件。
- **Rationale**: 官方文档「卡片跳转到应用页面（router事件）」提供了与本项目需求完全一致的范例（相机卡片多按钮拉起不同页面）；动态卡片开发路径成熟、真机验证案例多；本项目卡片仅一张，内存开销差异可忽略。
- **Alternatives considered**: 静态卡片（FormLink，内存更小）——交互约束更严格、可参考资料少，且本项目已有真机兼容性排查历史，优先选成熟路径。

### D2: 单卡多尺寸自适应 vs 三张独立卡片

- **Decision**: 一张卡片（`QuickEntryCard`），`supportDimensions: ["1*2","2*2","2*4"]`，`EntryFormAbility.onAddForm` 通过 `want.parameters[formInfo.FormParam.DIMENSION_KEY]` 读取尺寸并经 formBindingData 传入卡片，卡片页 `@LocalStorageProp("dimension")` 分档渲染。
- **Rationale**: 桌面卡片选择器中呈现为一张卡（三档尺寸可切换），体验一致；官方 FAQ 明确给出此模式。
- **Alternatives considered**: 三张独立卡片（每尺寸一页）——卡片选择器出现三个入口，冗余；仅当各尺寸 UI 差异极大时才值得。

### D3: 深链路由机制（卡片 → 目标面板）

- **Decision**: 卡片按钮 `postCardAction(this, { action: 'router', abilityName: 'EntryAbility', params: { funcPage: N } })` → EntryAbility `onCreate`/`onNewWant` 解析 `want.parameters.params`（兼容 string/object 两种形态）→ `AppStorage.setOrCreate('card_target_func', N)` → Index 页 `@StorageLink('card_target_func') @Watch` 回调 → 复用现有 `openFuncPage(N)` / `closeFuncPage()`。
- **Rationale**: 项目为 SPA，无法用多页面 loadContent 方案（文档示例是 router 多页应用）；AppStorage 是 V1 体系下 Ability 与页面通信的标准通道，冷启动（loadContent 前写入）与热启动（@Watch 触发）双路径天然覆盖；`funcPage` 与现有面板状态完全复用，不新增路由体系。
- **Alternatives considered**: emitter 事件（需页面已加载，冷启动时序复杂）；新增多个 UIAbility（改动大，无必要）。

### D4: 目标值语义与冷启动时序

- **Decision**: `funcPage` 值域：`-1` = 主页（IP 子网计算器，执行 closeFuncPage），`0~14` = 对应功能面板；哨兵值 `-2` 表示"无待处理目标"（@Watch 回调处理后立即回写 `-2` 防止重复触发）。冷启动：Index `aboutToAppear` 读到有效目标后，用短延时（约 100ms）执行打开，确保 UIContext/animateTo 就绪。
- **Rationale**: 避免 @Watch 在 AppStorage 初始化时误触发；冷启动时 aboutToAppear 阶段 animateTo 尚不可用，延时到首帧后执行。
- **Alternatives considered**: onPageShow 处理（需额外标志位区分冷热启动，更复杂）。

### D5: EntryCard 快照与版本

- **Decision**: 不生成 EntryCard 快照目录（可选项，不影响真机功能）；版本升至 1.6.0 / 1000011（新特性 minor bump）。
- **Rationale**: 快照由 DevEco Studio 向导渲染生成，CLI 流程无法产出；真机添加卡片时按 form_config 实时渲染。缺快照仅影响部分场景的预览图，不影响添加与使用。
- **Alternatives considered**: 手工制作快照图——收益低，跳过。

## Data Model

### 卡片路由参数（postCardAction params → want.parameters.params）

| 字段 | 类型 | 说明 |
|---|---|---|
| funcPage | number | 目标面板：-1 = 主页；1 = 子网划分；5 = Ping 测试；8 = 局域网扫描；9 = MAC 厂商查询；14 = 证书查询 |

### AppStorage 单键

| 键 | 类型 | 值域 | 写入方 | 读取方 |
|---|---|---|---|---|
| `card_target_func` | number | -2（无待处理）/ -1（主页）/ 0~14（面板） | EntryAbility（onCreate/onNewWant，处理后由 Index 回写 -2） | Index（@StorageLink + @Watch） |

### 卡片尺寸属性（FormBindingData → LocalStorageProp）

| 字段 | 类型 | 值域 |
|---|---|---|
| dimension | string | 'Dimension_1_2' / 'Dimension_2_2' / 'Dimension_2_4' |

### 卡片按钮布局（三尺寸）

| 尺寸 | 布局 | 按钮（→ funcPage） |
|---|---|---|
| 1x2 | 应用图标 + 应用名，整卡可点 | 整卡 → -1（主页） |
| 2x2 | 顶部图标+名称，下方 2x2 按钮宫格 | IP 计算(-1)、子网划分(1)、Ping 测试(5)、MAC 查询(9) |
| 2x4 | 顶部图标+名称，下方 2行x3列 按钮宫格 | 上述 4 项 + 证书查询(14)、局域网扫描(8) |

## Contracts & Interfaces

### EntryFormAbility（FormExtensionAbility）

- `onAddForm(want: Want): formBindingData.FormBindingData` —— 读取 `want.parameters[formInfo.FormParam.DIMENSION_KEY]`，映射为尺寸字符串，返回 `{ dimension: <string> }`
- 其余生命周期（onRemoveForm/onFormEvent/onUpdateForm 等）留空实现

### QuickEntryCard（卡片页）

- `@Entry @Component struct QuickEntryCard`，`@LocalStorageProp('dimension') dimension: string`
- build 内按 dimension 分档：if/else 三套布局；每个可点区域 onClick 中调用 `postCardAction(this, { action: 'router', abilityName: 'EntryAbility', params: { funcPage: N } })`
- 视觉：应用图标（`app.media.startIcon`）、应用名、品牌色按钮；四周保留 12vp 安全间距；深浅色跟随系统

### EntryAbility（修改）

- `onCreate(want)` / `onNewWant(want)`：解析 `want.parameters.params`（string 则 JSON.parse，object 则直接读取），提取 `funcPage`（number，校验值域 -1~14），`AppStorage.setOrCreate('card_target_func', funcPage)`
- 不改动既有窗口逻辑；launchType 默认 singleton，onNewWant 热启动路径成立

### Index 页面（修改）

- 新增 `@StorageLink('card_target_func') @Watch('onCardTargetFuncChange') cardTargetFunc: number = -2`
- `onCardTargetFuncChange()`：值合法时——若 `showDetail` 为真先 `closeDetail()`；目标 -1 则 `closeFuncPage()`，0~14 则 `openFuncPage(目标)`；处理后回写哨兵 -2
- `aboutToAppear`：初值合法时延时约 100ms 执行同一处理逻辑（冷启动路径）

### form_config.json（新增）

- 单卡 `QuickEntryCard`：`uiSyntax: "arkts"`、`isDynamic: true`、`isDefault: true`、`supportDimensions: ["1*2","2*2","2*4"]`、`defaultDimension: "2*2"`、`updateEnabled: false`（纯静态入口无刷新）

### module.json5（修改）

- `extensionAbilities` 追加 `EntryFormAbility`（`type: "form"`，`metadata: ohos.extension.form → $profile:form_config`，exported: false）
- 不新增权限

## Changelog

- 2026-11-05: 初版，基于 spec/desktop-widget/spec.md 生成。
