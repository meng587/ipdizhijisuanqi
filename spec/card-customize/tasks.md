# Tasks: 卡片功能自定义

**Input**: Design documents from `spec/card-customize/`
**Prerequisites**: plan.md (required), spec.md (required for user stories)

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3, US4)
- Include exact file paths in descriptions

## Path Conventions

- 项目根：`/Volumes/SSD/IPSubnetCalculator`
- 源码根：`entry/src/main/ets/`（entryability / pages / model / entryformability / widget/pages）
- 配置：`entry/src/main/module.json5`、`entry/src/main/resources/base/profile/{form_config.json,main_pages.json}`、`entry/src/main/resources/base/element/string.json`
- 版本：`AppScope/app.json5`（当前 1.6.0 / 1000011）

---

## Phase 1: Setup

**Purpose**: 版本与注册类 groundwork（不改业务逻辑）

- [X] T001 升级版本号：`AppScope/app.json5` versionCode 1000011 → 1000012，versionName 1.6.0 → 1.7.0
- [X] T002 [P] `entry/src/main/resources/base/profile/main_pages.json` 增加 `"pages/CardSettings"`；`entry/src/main/resources/base/element/string.json` 增加卡片设置页字符串（页面标题「卡片设置」、已选区标题、可添加区标题、容量提示、保存按钮、保存结果提示、上限提示、下限提示）

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: 配置存储与数据组装——所有用户故事的公共依赖

**⚠️ CRITICAL**: US1~US4 全部依赖本阶段完成

- [X] T003 [US4] 新建 `entry/src/main/ets/model/CardFuncConfigStore.ets` 第一部分：`CardButton` 接口（label: string, func: number）、共享功能名表 `FUNC_LABELS`（-1=IP 计算、0~14=各面板中文名）、`loadConfig(context): Promise<number[]>`（读 preferences store `func_settings` 键 `card_func_config`，CSV 解析，过滤非法值仅保留 -1 与 0~14，空/损坏回退默认 `[-1,1,5,9,14,8]`）、`saveConfig(context, ids): Promise<void>`（CSV 写入 + flush，保存前校验 1 ≤ 长度 ≤ 6）
- [X] T004 [US4] 同文件第二部分：formId 注册表——`registerForm(context, formId, dimension)`、`removeForm(context, formId)`、`listForms(context): Promise<Record<string, string>>`（preferences 键 `card_form_registry`，JSON 序列化 formId → dimension，解析失败返回空 Record）；`buildButtons(ids, dimension): CardButton[]`（容量映射 Dimension_2_2→4、Dimension_2_4→6、其余→0，裁剪 ids 后经 FUNC_LABELS 映射为 CardButton[]）

**Checkpoint**: 存储层就绪，四个用户故事可并行展开

---

## Phase 3: User Story 1 - 应用内卡片设置页 (Priority: P1) 🎯 MVP

**Goal**: 应用内完整自定义页：全量可选、拖拽排序、上限/下限校验、保存即刷新

**Independent Test**: 构建成功后，主页头部设置图标 → 打开卡片设置页 → 增删/排序功能 → 保存 → 重新进入页面配置保持

### Implementation for User Story 1

- [X] T005 [US1] 新建 `entry/src/main/ets/pages/CardSettings.ets` 页面骨架：@Entry @Component（V1 状态），`@State selectedIds: number[]`（aboutToAppear 调 CardFuncConfigStore.loadConfig）、`@State availableIds: number[]`（DEFAULT 候选减去已选，候选全集 = [-1,0,1,...,14] 共 16 项）、页面布局（标题栏 + 已选区 + 可添加区 + 容量提示 + 保存按钮），样式对齐应用既有视觉（primary_color 系）
- [X] T006 [US1] 已选列表长按拖拽排序：移植 Index.ets 既有拖拽模式（funcDragItem / funcDragOffsetY / refOffset + translate/zIndex/opacity + PanGesture，拖过半项高即 splice 交换），拖拽结束自动 saveConfig（与 Index funcCardOrder 行为一致）
- [X] T007 [US1] 可添加区点选添加、已选项移除按钮：添加时 selectedIds 满 6 则提示上限并禁用（视觉置灰 + promptAction 提示）；移除时仅剩 1 项则提示下限拒绝；任一变更后同步刷新 availableIds 并即时 saveConfig（可选：仅保存按钮触发持久化，二选一以「即时保存」为准，保存按钮职责改为「立即刷新桌面卡片」）
- [X] T008 [US1] 「立即刷新」流程：listForms → 遍历注册表 → buildButtons(配置, dimension) → `formProvider.updateForm(formId, formBindingData.createFormBindingData({'btnList': buttons}))`（@kit.FormKit），逐个 try/catch（失败 hilog 记录并计数），完成后 toast 提示「已刷新 N 张卡片，失败 M 张」
- [X] T009 [US1] `entry/src/main/ets/pages/Index.ets` 主页头部增加设置图标按钮（SymbolGlyph 或 Image 图标，位置紧邻现有标题行），onClick `router.pushUrl({ url: 'pages/CardSettings' })`（import router from @kit.ArkUI）

**Checkpoint**: US1 完成——应用内可完整自定义并主动刷新已注册卡片

---

## Phase 4: User Story 4 - 持久化与默认值平滑 (Priority: P1)

**Goal**: 卡片添加/移除/更新全生命周期数据下发正确；老用户升级零感知

**Independent Test**: 构建成功后真机添加 2x2/2x4 卡片显示默认按钮组（与 1.6.0 视觉一致），进入设置页改动保存后卡片刷新

- [X] T010 [US4] `entry/src/main/ets/entryformability/EntryFormAbility.ets` 改造：onAddForm——读 IDENTITY_KEY(formId) 与 DIMENSION_KEY，`registerForm` 注册，`loadConfig` + `buildButtons` 后 formBindingData 下发 `{ 'dimension': <现有逻辑>, 'btnList': buttons }`；onRemoveForm——`removeForm` 注销；onUpdateForm——重载配置并 updateForm 重下发 btnList
- [X] T011 [US4] 升级默认值核验（代码走查任务，无新文件）：确认 loadConfig 默认 `[-1,1,5,9,14,8]` 与 1.6.0 卡片硬编码内容逐项一致（2x2 前 4 项 = IP 计算/子网划分/Ping 测试/MAC 查询，2x4 追加 证书查询/局域网扫描，1x2 固定直达主页不变）；确认 form_config.json 五元组零变更（仅后续 T015 追加 formConfigAbility 字段）

**Checkpoint**: US4 完成——配置生命周期与新装/升级两条路径数据正确

---

## Phase 5: User Story 3 - 多卡片多尺寸一致性 (Priority: P2)

**Goal**: 卡片端数据驱动渲染，同配置按尺寸正确裁剪，空位留白

**Independent Test**: 构建部署后，真机同时添加 2x2 与 2x4 卡片，设置页保存 2 项配置 → 两种尺寸均只显示 2 个按钮且留白

- [X] T012 [US3] `entry/src/main/ets/widget/pages/QuickEntryCard.ets` 改造：新增 `@LocalStorageProp('btnList') btnList: CardButton[]`（默认值 = 默认 4 按钮数据，防御下发缺失导致空白卡）；2x2 分支改为 CardHeader + Flex({ wrap: FlexWrap.Wrap }) + ForEach(btnList) 渲染 CardGridButton(item.label, item.func)（每按钮宽 '50%'）；2x4 分支同理（每按钮宽 '33.3%'）；1x2 分支保持整卡直达主页不变；postCardAction 参数改为取 item.func；btnList 为空数组时保留头部（不渲染按钮，不崩溃）

**Checkpoint**: US3 完成——卡片端完全数据驱动

---

## Phase 6: User Story 2 - 长按卡片编辑入口 (Priority: P2)

**Goal**: 桌面长按卡片出现「编辑」，拉起 EntryEditAbility 进入同一卡片设置页（冷/热启动）

**Independent Test**: 构建部署后真机长按桌面卡片 → 菜单出现「编辑」→ 点击进入卡片设置页 → 修改保存 → 卡片刷新

- [X] T013 [US2] 新建 `entry/src/main/ets/entryability/EntryEditAbility.ets`（UIAbility）：onCreate/onNewWant 读 `want.parameters.formId`（缺省容忍）→ hilog 记录（配置为全局，不依赖单卡上下文）；onWindowStageCreate `loadContent('pages/CardSettings')`；`entry/src/main/module.json5` abilities 数组注册（name: EntryEditAbility，exported: true，label/icon 沿用应用资源）
- [X] T014 [US2] `entry/src/main/ets/pages/CardSettings.ets` 兼容 EntryEditAbility 启动场景：页面栈仅一页时返回按钮改用 `terminateSelf`（UIAbility Context）退出编辑场景，router 场景仍走 router.back；两场景其余逻辑（加载/保存/刷新）完全一致
- [X] T015 [US2] `entry/src/main/resources/base/profile/form_config.json` 增加 `"formConfigAbility": "ability://EntryEditAbility"`（其余字段零变更，五元组不受影响）

**Checkpoint**: US2 完成——双入口同一设置页

---

## Phase 7: Polish & Cross-Cutting Concerns

**Purpose**: 日志、清理与静态检查

- [X] T016 [P] 全链路 hilog 日志：EntryFormAbility 注册/注销/下发、CardSettings 刷新成功/失败计数、EntryEditAbility 冷/热启动（TAG 统一前缀，错误日志带 error.code/message，成功日志精简）
- [X] T017 清理调试代码与临时注释，`arkts_check` 对全部改动 .ets 文件（CardFuncConfigStore / CardSettings / EntryEditAbility / EntryFormAbility / QuickEntryCard / Index）0 错误

---

## Phase 8: Verification

<!-- verification_scope: build-only -->

**Purpose**: Build and deploy the implemented feature

- [X] T018 Build project and fix any compilation errors (invoke `devecocli build`; iterate fix → build until success)（✅ 2026-11-05 验证通过：首次构建即 BUILD SUCCESSFUL in 3s 350ms，exitCode=0，零编译错误；仅 ArkTS 弃用类 WARN（getContext/router.back/onScroll 等），无需修复迭代，build_fix_attempts=1/10）
- [X] T019 Deploy application to device (invoke `devecocli run --skip-build --device "192.168.3.134:46741"`；设备断连时先 `hdc tconn 192.168.3.134:46741`；锁屏 Smoke 误报 FAIL_CRASH 为已知例外，安装成功即通过)（✅ 2026-11-05 验证通过：App installed successfully + start ability successfully + Smoke: PASS（未触发锁屏例外）；pack.info 确认设备版本 1.7.0/1000012，EntryEditAbility 与 QuickEntryCard 三尺寸均已注册）

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: Depends on Setup - BLOCKS all user stories（T003/T004 同文件需顺序执行）
- **User Stories (Phase 3~6)**: All depend on Foundational completion
  - US1 (Phase 3) → US4 (Phase 4)：T008 刷新流程需要 T004 的注册表，US1 内部 T005→T006→T007→T008 顺序执行，T009 可与 T005~T008 并行
  - US4 (Phase 4)：T010 依赖 T003/T004 与 T012 的 btnList 契约（字段名 'btnList' 与 CardButton 形状由 plan.md 固定，可先行）
  - US3 (Phase 5)：T012 依赖 T004 buildButtons 契约与 T010 下发字段
  - US2 (Phase 6)：T013/T014 依赖 T005 CardSettings 页存在；T015 无代码依赖
- **Polish (Phase 7)**: Depends on all user stories complete
- **Verification (Phase 8)**: Depends on Phase 7

### User Story Dependencies

- **US1 (P1)**: after Foundational；产出 CardSettings 页是 US2 的前置
- **US4 (P1)**: after Foundational；下发契约（'btnList'）是 US3 的前置
- **US3 (P2)**: after US4（消费其下发数据）
- **US2 (P2)**: after US1（复用 CardSettings 页）

### Within Each User Story

- Models before services: T003/T004（存储）先行
- 下发契约字段名与数据形状以 plan.md Contracts 章节为单一事实源
- Core implementation before integration

### Parallel Opportunities

- T002 可与 T001 并行
- T009 可与 T005~T008 并行（不同文件：Index.ets vs CardSettings.ets）
- T015 可与 T013/T014 并行（不同文件）
- T016 可与 T017 并行（日志补充 vs 静态检查清理，注意同文件冲突时顺序执行）

---

## Parallel Example: User Story 1

```bash
# Launch parallel tasks for User Story 1 together:
Task: "T009 Index.ets 主页头部设置图标入口（entry/src/main/ets/pages/Index.ets）"
Task: "T005 CardSettings.ets 页面骨架（entry/src/main/ets/pages/CardSettings.ets）"

# Then sequential within CardSettings.ets (same file):
Task: "T006 拖拽排序"
Task: "T007 点选增删与校验"
Task: "T008 保存刷新流程"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup（版本号 + 页面/字符串注册）
2. Complete Phase 2: Foundational（CardFuncConfigStore 两段）
3. Complete Phase 3: US1（设置页全功能 + Index 入口）
4. **STOP and VALIDATE**: 应用内自定义 + 刷新链路独立可用
5. Phase 4~6 按依赖顺序交付 US4 → US3 → US2

### Incremental Delivery

1. Setup + Foundational → 存储层就绪
2. US1 → 应用内 MVP（设置页可保存，刷新依赖注册表此时为空——功能完整但需 US4 才有卡片实例注册）
3. US4 → 卡片生命周期数据下发（此时端到端刷新闭环）
4. US3 → 卡片端动态渲染（视觉生效）
5. US2 → 长按编辑入口（体验补全）

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- 卡片端 ForEach 数组下发为官方支持路径，但真机表现需重点回归；若 btnList 数组未生效，回退方案为固定 6 槽位扁平字段（btn0Label/btn0Func...），该回退不改变设置页与存储层
- EntryEditAbility 场景 CardSettings 页面栈仅一页，router.back 行为需实测确认，任务 T014 已列 terminateSelf 兜底
- 写 .ets 前必须加载 hmos-arkui-develop-skill；ArkTS 严格模式（禁 any/ESObject/对象字面量无类型）
- 状态管理沿用 V1，不引入 V2；@LocalStorageProp 卡片侧、@State 页面侧
- 真机部署命令与已知例外见 T019；桌面卡片交互（拖拽/长按编辑）超出自动化验证能力，用户自行真机体验
