# Tasks: 桌面快捷入口卡片

**Input**: Design documents from `spec/desktop-widget/`  
**Prerequisites**: plan.md (required), spec.md (required for user stories)  
**Project Root**: /Volumes/SSD/IPSubnetCalculator

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2)
- Include exact file paths in descriptions

## Path Conventions

- 既有 HarmonyOS 工程：项目根 `/Volumes/SSD/IPSubnetCalculator`
- 源码位于 `entry/src/main/ets/`（entryability / entryformability / widget / pages）
- 资源位于 `entry/src/main/resources/`（base/profile、base/element）
- 卡片配置不走 main_pages.json（由 form_config.json 的 src 指定）

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: 卡片配置与资源基座

- [X] T001 新增卡片配置文件 `entry/src/main/resources/base/profile/form_config.json`：单卡 QuickEntryCard，uiSyntax arkts、isDynamic true、isDefault true、supportDimensions ["1*2","2*2","2*4"]、defaultDimension "2*2"、updateEnabled false，src 指向 ./ets/widget/pages/QuickEntryCard.ets
- [X] T002 [P] 新增卡片字符串资源到 `entry/src/main/resources/base/element/string.json`：卡片显示名（快捷入口）、卡片描述、EntryFormAbility_label、EntryFormAbility_desc
- [X] T003 [P] 升级版本号：`AppScope/app.json5` versionCode 1000011、versionName 1.6.0

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: 卡片注册与深链通道，所有用户故事的前置

- [X] T004 新增 FormExtensionAbility `entry/src/main/ets/entryformability/EntryFormAbility.ets`：onAddForm 读取 want.parameters[formInfo.FormParam.DIMENSION_KEY] 并映射为 'Dimension_1_2'/'Dimension_2_2'/'Dimension_2_4'，经 formBindingData.createFormBindingData({ dimension }) 返回；其余生命周期留空
- [X] T005 修改 `entry/src/main/module.json5`：extensionAbilities 追加 EntryFormAbility（srcEntry ./ets/entryformability/EntryFormAbility.ets，type form，exported false，metadata ohos.extension.form → $profile:form_config）；不新增权限
- [X] T006 修改 `entry/src/main/ets/entryability/EntryAbility.ets`：抽取私有方法解析 want.parameters.params（string 则 JSON.parse、object 则直接读取，提取 funcPage 并校验值域 -1~14），onCreate 与 onNewWant 均调用，写入 AppStorage.setOrCreate('card_target_func', funcPage)

**Checkpoint**: 卡片注册与参数通道就绪

---

## Phase 3: User Story 1 - 添加卡片到桌面 + 直达（P1）🎯 MVP

**Goal**: 卡片可添加、可渲染、按钮可直达面板（冷/热启动）

**Independent Test**: 真机长按应用图标 → 服务卡片 → 添加 2x2；点击「子网划分」按钮，验证直达面板

- [X] T007 [US1] 新增卡片 UI `entry/src/main/ets/widget/pages/QuickEntryCard.ets`：@Entry @Component，@LocalStorageProp('dimension') 分档渲染——1x2 为图标+应用名整卡可点（postCardAction router funcPage -1）；2x2 为头部+2x2 按钮宫格（IP 计算 -1、子网划分 1、Ping 测试 5、MAC 厂商查询 9）；2x4 为头部+2行x3列宫格（增加证书查询 14、局域网扫描 8）；按钮 onClick 调用 postCardAction(this, { action: 'router', abilityName: 'EntryAbility', params: { funcPage: N } })；四周 12vp 安全间距，深浅色跟随系统
- [X] T008 [US1] 修改 `entry/src/main/ets/pages/Index.ets`：新增 @StorageLink('card_target_func') @Watch('onCardTargetFuncChange') cardTargetFunc: number = -2；回调中若 showDetail 先 closeDetail()，目标 -1 执行 closeFuncPage()、0~14 执行 openFuncPage(目标)，处理后回写哨兵 -2；aboutToAppear 中初值合法时延时约 100ms 执行同一逻辑（冷启动路径）

**Checkpoint**: MVP——卡片添加 + 按钮直达完整可用

---

## Phase 4: User Story 2 - 1x2 小卡入口（P2）

**Goal**: 1x2 尺寸极简入口，点击打开主页

**Independent Test**: 添加 1x2 卡片，点击任意区域验证打开主页

- [X] T009 [US2] 在 `entry/src/main/ets/widget/pages/QuickEntryCard.ets` 中完善 Dimension_1_2 分档布局：横向图标+应用名，整卡 onClick router funcPage -1，保证极窄（Minimum）预览场景文字不截断

**Checkpoint**: 三尺寸卡片全部可用

---

## Phase 5: User Story 3 - 2x4 宽卡扩展直达（P2）

**Goal**: 2x4 宽卡 6 按钮直达

**Independent Test**: 添加 2x4 卡片，逐一点击 6 个按钮验证直达正确

- [X] T010 [US3] 在 `entry/src/main/ets/widget/pages/QuickEntryCard.ets` 中完善 Dimension_2_4 分档布局：头部图标+名称，下方 2 行 3 列按钮宫格（IP 计算 -1、子网划分 1、Ping 测试 5、MAC 厂商查询 9、证书查询 14、局域网扫描 8）

**Checkpoint**: 全部按钮直达可用

---

## Phase 6: Polish & Cross-Cutting Concerns

**Purpose**: 收尾与防护

- [X] T011 对 `entry/src/main/ets/widget/pages/QuickEntryCard.ets` 与 `entry/src/main/ets/pages/Index.ets` 运行 arkts_check 静态检查并修复全部报错
- [X] T012 在 `entry/src/main/ets/pages/Index.ets` 深链回调中加入防护：目标面板值非法（越界）时不执行跳转、只回写哨兵 -2，防止白屏（对应 spec 边界用例）

---

## Phase 7: Verification

<!-- verification_scope: build-only -->

**Purpose**: 构建、部署验证（用户选择：仅构建验证）

- [X] T013 构建项目并修复编译错误（`devecocli build`，迭代修复直至成功）
- [X] T014 部署应用到真机（`devecocli run --skip-build --device "192.168.3.134:46741"`），确认安装与启动成功（Smoke: PASS）

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: 无依赖，可立即开始；T001/T002 完成后才能做 T005 注册
- **Foundational (Phase 2)**: 依赖 Setup；阻塞全部用户故事
- **User Stories (Phase 3–5)**: 依赖 Foundational 完成；US1 为 MVP 核心，US2/US3 依赖 US1 的卡片 UI 文件
- **Polish (Phase 6)**: 依赖全部用户故事完成
- **Verification (Phase 7)**: 依赖 Polish 完成

### User Story Dependencies

- **User Story 1 (P1)**: Foundational 后即可开始——MVP，无跨故事依赖
- **User Story 2 (P2)**: 依赖 US1 的 QuickEntryCard.ets 已创建（同文件追加）
- **User Story 3 (P2)**: 依赖 US1 的 QuickEntryCard.ets 已创建（同文件追加）；与 US2 串行

### Within Each User Story

- 配置先于代码（form_config/module.json5 先于卡片 UI）
- 卡片 UI 先于 Index 深链回调（深链直达需卡片路由参数定义先确定）
- 静态检查与防护最后做

### Parallel Opportunities

- T002 + T003（不同资源文件）可并行
- T004 + T006（不同源文件）可并行
- T009 与 T010 同文件，必须串行

---

## Parallel Example: User Story 1

```bash
# 并行执行 Foundational 中互不冲突的任务：
Task: "T004 新增 EntryFormAbility.ets"
Task: "T006 修改 EntryAbility.ets 参数解析"

# Setup 阶段并行：
Task: "T002 string.json 字符串资源"
Task: "T003 app.json5 版本号"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. 完成 Phase 1: Setup（T001–T003）
2. 完成 Phase 2: Foundational（T004–T006）
3. 完成 Phase 3: US1（T007–T008）
4. **STOP and VALIDATE**: 真机添加 2x2 卡片验证直达
5. 部署/演示

### Incremental Delivery

1. Setup + Foundational → 卡片注册与通道就绪
2. US1 → 三尺寸卡片骨架 + 2x2 直达（MVP！）
3. US2 → 1x2 极简入口
4. US3 → 2x4 六按钮扩展
5. Polish → 静态检查 + 越界防护
6. Verification → 构建 + 真机部署

---

## Notes

- [P] tasks = 不同文件、无依赖，可并行
- [Story] 标签将任务映射到 spec.md 的用户故事
- 卡片不支持断点调试，验证以真机添加卡片 + 人工点击为准
- 本期验证范围为 build-only；卡片渲染/点击交互由用户在真机人工确认
- 总任务数 14：Setup 3 / Foundational 3 / US1 2 / US2 1 / US3 1 / Polish 2 / Verification 2
- MVP 建议：T001–T008
