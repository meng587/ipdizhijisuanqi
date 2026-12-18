# Android 移植规范（PORTING.md）

本目录是鸿蒙版 IPSubnetCalculator 的安卓移植工程（Kotlin + Jetpack Compose）。
所有移植任务必须遵守本规范。目标：1:1 复刻鸿蒙版的功能与视觉。

## 源文件对照

- 鸿蒙源码：`entry/src/main/ets/`（相对仓库根 `/Volumes/SSD/IPSubnetCalculator`）
- 安卓目标：`android/app/src/main/java/com/zmc/ipsubnetcalculator/`
- 模型层：`entry/src/main/ets/model/Xxx.ets` → `model/Xxx.kt`
- 界面层：`entry/src/main/ets/panels/XxxPanel.ets` → `ui/screens/XxxScreen.kt`

## 已完成的样板（必须先读）

1. `model/BaseConvert.kt` — 纯逻辑模型移植样板
2. `model/Ipv4Subnet.kt` / `model/Ipv6Subnet.kt` / `model/InputSanitizer.kt` — 核心模型
3. `ui/screens/ConvScreen.kt` — 界面移植样板（ConvPanel.ets 的完整移植）
4. `ui/components/` — 全部共享组件（PanelScaffold/SectionLabel/InputError/ErrorRowArea/CalcButtonArea/ResultCardArea/DetailOverlayArea/AppTextField/CopyUtil/HapticsUtil）
5. `ui/theme/Color.kt` — LocalAppColors 颜色系统（与鸿蒙 color.json 一一对应）

## 模型层移植规则

1. **保持 1:1**：函数名、类名、方法名、常量值、返回值语义完全一致（camelCase 原样保留）。
2. ArkTS `export function` → Kotlin 顶层函数；ArkTS `export class` → Kotlin `class`（纯数据类可用 `data class`）；ArkTS enum → Kotlin `enum class`，成员名一致。
3. ArkTS `bigint` → `java.math.BigInteger`；`number`（整数语义）→ `Int` 或 `Long`（IPv4 地址用 `Long` 防 UInt 溢出，参照 Ipv4Subnet.kt）；`string` → `String`；`boolean` → `Boolean`。
4. ArkTS `Promise<T>` / `async` → Kotlin `suspend fun`（返回 `T` 或 `T?`）。失败时抛异常或返回 null，与原逻辑一致。
5. HTTP：ArkTS `@kit.NetworkKit` 的 `http.createHttp()` → OkHttp：
   ```kotlin
   private val client = OkHttpClient.Builder()
       .connectTimeout(5, TimeUnit.SECONDS)
       .readTimeout(8, TimeUnit.SECONDS)
       .build()
   // GET：
   val request = Request.Builder().url(url).header("Key", key).build()
   client.newCall(request).execute().use { resp ->
       val body = resp.body?.string() ?: ""
       if (!resp.isSuccessful) throw IOException("服务返回 ${resp.code}")
       ...
   }
   ```
6. JSON 解析：用 `org.json`（`JSONObject`/`JSONArray`，Android 内置，无需依赖）。
   原代码 `JSON.parse(x) as SomeRaw` → `JSONObject(body)`，然后 `.optString("field", "")` / `.optBoolean(...)` / `.optInt(...)` 取值。
7. Socket（TCP/UDP）：用 `java.net.Socket` / `java.net.DatagramSocket`，必须在 `Dispatchers.IO` 上运行（用 `withContext(Dispatchers.IO) { ... }` 包裹）。
8. 日志：`android.util.Log`（`Log.i("Tag", msg)` / `Log.w`），对应原 hilog。
9. 异常：`catch (e: Exception)`；禁止裸 `catch` 后吞掉不处理（原代码吞掉的就保持吞掉）。
10. 存储类（Preferences 相关）：用 `android.content.Context.getSharedPreferences`；
    需要传入 `Context` 的函数签名改为 `suspend fun xxx(context: Context, ...)` 或构造函数传 `Context`。
    SharedPreferences 读取用 `runBlocking { }` 或 `.getString()` 同步 API（本来就是同步的，可直接用）。
11. **禁止**：引入新第三方依赖（OkHttp 与 org.json 除外）；使用 `any`/反射；改动原算法逻辑。

## 界面层移植规则

1. 每个屏的顶层结构固定：
   ```kotlin
   @Composable
   fun XxxScreen(onBack: () -> Unit) {
       val c = LocalAppColors.current
       val view = LocalView.current
       val performCopy = rememberPerformCopy()
       // ...remember { mutableStateOf(...) } 状态，对应原 @State
       PanelScaffold(title = "标题", onBack = onBack) {
           // 原_PANEL_ build() 里 PanelScaffold 的内容
       }
   }
   ```
2. 状态映射：`@State xxx: string = ''` → `var xxx by remember { mutableStateOf("") }`；
   `@State n: number` → `mutableIntStateOf(0)`；`@State obj: T | null = null` → `mutableStateOf<T?>(null)`。
3. 视觉映射表（ArkTS → Compose）：
   - `.fontSize(13)` → `fontSize = 13.sp`；`.fontColor($r('app.color.text_secondary_color'))` → `color = c.textSecondary`
   - 颜色对照：primary_color→c.primary；text_primary→c.textPrimary；text_secondary→c.textSecondary；
     input_bg→c.inputBg；card_bg→c.cardBg；card_border→c.cardBorder；divider→c.divider；
     error_bg→c.errorBg；error_text→c.errorText；gradient_start/end→c.gradientStart/End；
     primary_soft→c.primarySoft；primary_soft_end→c.primarySoftEnd；success_text→c.successText；
     warn_text→c.warnText；success_soft→c.successSoft；warn_soft→c.warnSoft；danger_soft→c.dangerSoft；
     neutral_soft→c.neutralSoft；page_bg→c.pageBg；page_bg_top→c.pageBgTop；slider_track→c.sliderTrack
   - `.width('100%')` → `Modifier.fillMaxWidth()`；`.height(48)` → `Modifier.height(48.dp)`
   - `.borderRadius(12)` → `Modifier.clip(RoundedCornerShape(12.dp))`（配合 background）
   - `.border({width:1,color})` → `Modifier.border(1.dp, color, RoundedCornerShape(16.dp))`
   - `.linearGradient({angle:135, colors:[[start,0],[end,1]]})` → `Brush.linearGradient(listOf(start, end))`
   - `.padding(12)` → `Modifier.padding(12.dp)`；`{left:14, right:14}` → `padding(start = 14.dp, end = 14.dp)`
   - `.margin({top:12})` → `Modifier.padding(top = 12.dp)`（Compose 无 margin，并入 padding）
   - `TextInput({placeholder, text})` → `AppTextField(value=…, onValueChange=…, placeholder=…)` 组件
   - `Button`/`CalcButtonArea` → `CalcButtonArea { … }`；渐变大按钮（查询/开始等）参照 ConvScreen 中 Button 的写法用 Box+Brush.linearGradient(gradientStart,gradientEnd)
   - `LoadingProgress()` → `CircularProgressIndicator(modifier = Modifier.size(18.dp), color = ..., strokeWidth = 2.dp)`
   - `SymbolGlyph(chevron_right/xmark/chevron_left)` → `Icons.AutoMirrored.Filled.KeyboardArrowRight` / `Icons.Filled.Close` / `Icons.AutoMirrored.Filled.ArrowBack`
   - `SymbolGlyph(arrow_clockwise)` → `Icons.Outlined.Refresh`
   - `bindSheet` → `if (visible) ModalBottomSheet(onDismissRequest = { visible = false }) { … }`（参照 ConvScreen）
   - `scrollBar(BarState.Off)` → 忽略
   - `.fontFamily('monospace')` → `fontFamily = FontFamily.Monospace`
4. 异步调用：`xxx().then(...)` → 在 `LaunchedEffect` / 回调里用协程：
   ```kotlin
   val scope = rememberCoroutineScope()
   scope.launch {
       try {
           val result = withContext(Dispatchers.IO) { someSuspendOrBlockingCall() }
           ...
       } catch (e: Exception) { ... }
   }
   ```
   （模型层已用 suspend，可直接 `scope.launch { … }`。）
5. 复制：`performCopy(feedback, rowId, text, tapX, tapY)`，feedback.onCopied 里更新 copiedRowId（参照 ConvScreen.copyRowValue）。
6. 触感：`Haptics.tick(view)` 对应 tickHaptic()；`Haptics.success(view)` 对应 successHaptic()。
7. `@Builder InfoLine(label, value)` 之类局部组件 → 私有 `@Composable` 函数放在同文件底部。
8. ArkTS 里 `this.xxx()` 方法 → Kotlin 局部 `fun`（读写状态时注意闭包捕获，状态用 `by remember` 委托即可在局部 fun 中读写）。
9. ForEach → `forEach`/`LazyColumn`（长列表用 LazyColumn，静态小列表用 Column+forEach）。
10. 动画（keyframeAnimateTo/shake/geometryTransition/burst 粒子）：**不移植**，直接设置最终状态即可；
    `animateTo(springMotion)` → 普通赋值。
11. `getContext(this)`（取 Context）→ `LocalContext.current`（一般不需要，存储类才会用）。
12. 文案：所有中文 UI 文案原样保留。
13. **禁止**修改：`ui/components/*`（若发现组件缺失，在用到的 Screen 文件内新建私有 @Composable，不动共享组件）、
    `ui/AppNav.kt`、`ui/Funcs.kt`、`ui/theme/*`、`MainActivity.kt`。屏幕文件签名保持 `fun XxxScreen(onBack: () -> Unit)`。
14. 每个屏写完后必须自查：所有 import 齐全；没有引用不存在的组件；字符串模板 `$` 转义正确。

## 构建验证

环境（已安装完毕）：
```bash
export JAVA_HOME=~/Library/Android/jdk17/Contents/Home
export ANDROID_HOME=~/Library/Android/sdk
```
构建命令（在 `android/` 目录）：
```bash
./gradlew assembleDebug        # wrapper 走腾讯镜像
# 若 wrapper 下载失败，可直接用本地 Gradle：
~/Library/Android/gradle-8.10.2/bin/gradle assembleDebug
```

## 模型层向量回归

两端模型层共用 `spec/model-vectors/vectors.json`（含 IPv4/IPv6 解析、等长/VLSM 划分、输入清洗校验、进制转换）。

```bash
# 安卓：JUnit 单测（ModelVectorsTest 直接读取 vectors.json）
cd android && ./gradlew :app:testDebugUnitTest

# 鸿蒙：本地单元测试（vectors.json → entry/src/test/ModelVectorsData.ets）
node spec/model-vectors/gen-ets-vectors.mjs          # 仅在修改 vectors.json 后执行
/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw \
  --mode module -p module=entry@default -p product=default -p isLocalTest=true test --no-daemon

# 快速校验（不改仓库、无需 IDE，直接跑鸿蒙模型层源码）
node spec/model-vectors/check-arkts-models.mjs
```

修改模型行为时先改 `vectors.json`，再同步两端实现并重新生成鸿蒙数据文件。
