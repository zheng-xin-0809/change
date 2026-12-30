# 第一阶段验收记录

日期：2026-10-09。平台：Windows 11；独立 Conda 环境 fitness_app_dev。

## 已完成的检查

- 原始 Flutter 工程：默认计数器测试通过，默认 Android 调试 APK 构建通过，然后才增加基础功能。
- Flutter 3.47.6 / Dart 3.13.5 / OpenJDK 17.0.18；flutter doctor 的 Android 工具链检查通过，Android 许可已接受。
- flutter gen-l10n：成功；中英文 ARB 各 93 个业务资源键一致，未缺少翻译。系统控件使用 Flutter 自带中文/英文本地化。
- flutter analyze：No issues found。
- flutter test：12 项通过（9 项界面/主题/计算接口测试，3 项真实 SQLite 文件测试）。
- 测试包含五页导航、中文系统与英文回退、语言保存和恢复、系统语言变化、体重输入校验与首页刷新、保存失败恢复、启动失败重试、窄屏英文 150% 字号、无公式时明确不可用。
- 数据库测试包含关闭并重新打开文件、同日更新/不同日保留、非法值不覆盖、外键约束、仅一个启用计划、日期安排约束、自由文本不翻译。
- 已查看 build/qa 下的中文首页、饮食、日历、设置和英文大字号设置截图；为电脑端 Flutter 测试渲染，未冒充手机截图。测试仅从电脑加载系统字体，APK 不打包 Windows 字体。
- tools/dev.py、tools/setup_env.py 的 Python 语法检查通过。已检查 Widget 固定文字来自 ARB；Android 桌面名称使用 Android 中文/英文资源。
- 已安装并应用 `apple-design` skill 的可读层级、克制圆角、间距和对比度原则；强调色编辑覆盖十六进制、RGB、非法输入和本地恢复。

## 训练计划管理小步

- 训练计划支持创建、重命名、切换当前计划、取消删除和确认删除。
- 首个计划自动成为当前计划；删除当前计划后最早创建的剩余计划自动接替；删除全部计划后可重新创建。
- 名称会去除首尾空格并限制为 1–60 个 Unicode 字符；计划名称是用户输入，不随语言切换翻译。
- 所有写操作使用 SQLite 事务；失败时不会留下半完成的当前计划切换或删除结果。
- `flutter analyze`：No issues found。
- `flutter test`：17 项全部通过；包含计划 CRUD、重启恢复、级联删除、事务回滚、名称校验、保存失败恢复、中文/英文和 150% 大字号截图。

## 最终 APK

- UI/强调色版本 `flutter build apk --debug` 成功（44.5 秒）。
- 文件：build/app/outputs/flutter-apk/app-debug.apk；183,662,909 字节，约 175.2 MiB。这是个人验收用调试版，尚未配置正式发布签名。
- aapt2 核对：com.local.fitnotes.fit_notes；版本 0.1.0（1）；minSdk 24（Android 7.0），targetSdk / compileSdk 36；支持 arm64-v8a、armeabi-v7a、x86_64。
- aapt2 核对桌面名称：英文 Fit Notes；zh / zh-CN / zh-HK / zh-TW / zh-Hant 均为健食日记。
- SHA256：A918F796873A3332776A531E0156C8D1C59654A11EDE5820B7D5E749CFCFE581。

## 训练计划版本 APK

- `flutter build apk --debug`：成功（96.4 秒）。
- 文件：`build/app/outputs/flutter-apk/app-debug.apk`；183,678,743 字节，约 175.2 MiB。
- SHA256：`FE449572FA0833584F835EAB975A721DCB8E4E1BD6AA2F859257CFA255CF32FE`。

## 尚需手机验收

当前 devices 未发现 Android 手机或模拟器，因此 Android 原生插件集成测试、真实启动、系统杀进程重启、飞行模式、输入键盘与 USB 安装尚未实测。

连接 Android 7.0 或以上手机后，按 README 的 USB 步骤安装。先检查五页、中英文切换和重启保存，再检查体重保存、强行停止后读取和飞行模式使用。可运行隔离测试：

```powershell
python tools/dev.py integration -d 设备ID
```

每周训练安排和单日修改已在 2026-10-11 小步实现，实际打卡已在 2026-10-12 加入。餐食记录、背景和拍照仍属于后续阶段。没有导入动作数据或媒体，没有加入减脂公式。

## 每周安排与单日修改（2026-10-11）

- 每个计划保存独立七天模板；训练需选择四个时段之一和至少一个部位，休息日没有训练详情；未设置日期不自动算休息。
- 日期修改优先于当前周模板，切换/删除计划后保留；恢复每周安排会清除单日修改。首页显示今天的安排。
- 沿用预留 schema version 1 表，无数据库升级；周模板和日期修改分别使用 plan_days / day_overrides，固定 ID 存储，显示名来自中英文 ARB。
- 格式化、本地化生成通过；flutter analyze：No issues found；flutter test：22 项全部通过。
- 新增测试验证七天/跨周读取、覆盖优先级、模板不受影响、恢复、重启保留、计划切换与删除、训练必填、休息约束、日期格式、事务写入/删除失败保留旧记录，以及中英文 360px / 150% 字号。
- 已查看 build/qa 中 weekly_zh_large、weekly_en_large、schedule_dialog_zh_large、schedule_dialog_en_large、date_override_zh_large、date_override_en_large 截图。它们是电脑 Widget 测试渲染；编辑内容可滚动，保存和取消固定可见，未见溢出。
- Android 插件集成测试已补充周模板与日期覆盖重建恢复断言，但 devices 仍没有 Android 设备，尚未执行真实 Android 集成/USB/飞行模式验收。
- flutter build apk --debug：成功，94.4 秒；183,700,656 字节。
- APK：build/app/outputs/flutter-apk/app-debug.apk。
- SHA256：72755A0A6AE026AA00A927DF98280A1767E63F89EBF08F9A8539342FC9F0B38F。
- 构建出现 SDK XML v3/v4 工具版本警告，未阻止生成 APK；真实设备运行仍待验收。
- 未加入减脂公式，未导入动作数据和图片；打卡留到下一小步。

手机验收操作见 README 的“每周安排与单日修改：本次验收”。覆盖安装旧版本后，重点检查周模板跨周重复、单日修改不影响模板、恢复和强行停止后的本地恢复。

## 训练完成与休息打卡（2026-10-12）

- 支持今天及过去日期的训练完成、休息打卡；需先有训练或休息安排；未来日期不能提前打卡，未设置不自动算休息。
- 每个本地日期一条记录，完成时保存部位快照；修改/切换/删除计划和单日安排均不重写历史。支持取消撤销、确认撤销和重新打卡。
- 使用 table_calendar（锁定解析版本 3.3.0）展示月历，实心/空心标记区分训练与休息；当月历史显示日期和部位，点击定位当日详情。中英文短星期名来自 ARB，完整名称供无障碍读取。
- check_ins 沿用预留 schema version 1；固定部位 ID 保存 JSON，完成时间保存 UTC，日历日期保存本地 YYYY-MM-DD。SQLite 插入拒绝覆盖既有记录，写入/删除失败不改界面缓存和旧记录。
- flutter gen-l10n、flutter analyze 通过（No issues found）；flutter test：29 项全部通过。
- 新增测试覆盖训练及休息记录、过去补打、未来/未设置拦截、重复保存、不可变快照、计划删除、文件重新打开、真实 SQLite 事务失败、界面保存/撤销失败恢复、确认取消、月历标记和当月历史。
- 已查看 build/qa/checkin_calendar_zh_large.png、checkin_calendar_en_large.png、checkin_detail_en_large.png 和 checkin_history_zh_large.png 等电脑 Widget 测试渲染。360px / 150% 字号未发现溢出；截图检查后修正了中文星期截断问题。
- devices 当前仅发现 Windows、Chrome、Edge，没有 Android 手机/模拟器。Android 原生插件集成测试已补充打卡重建恢复和历史保护断言，但未实际运行；USB 安装、强行停止/重开及飞行模式仍待手机验收。
- 手机验收操作见 README 的“训练完成与休息打卡：本次验收”。保持同签名覆盖安装，无须卸载。
- 本阶段仍未导入运动媒体或实现减脂公式。
- flutter build apk --debug：成功，184.8 秒；APK 183,800,309 字节，约 175.3 MiB，个人验收调试版。
- APK：build/app/outputs/flutter-apk/app-debug.apk。
- SHA256：2840BE69F5BDA7F92F93EAD8EEE048471DF015A90BB53C5C5C1FE5CC4095C1BD。
- 构建仍有 SDK XML v3/v4 工具版本警告，未阻止 APK 生成；真实手机运行仍待验收。

## 可自定义营养公式、首页仪表盘与四餐轻量记录（2026-12-25）

- 新增可自定义 `NutritionConfig`（训练日 / 休息日 `g/kg` 碳蛋脂系数 + 四种训练时段及休息日共五种场景的四餐百分比分配），通过 `SharedPreferencesAsync` 持久化，支持恢复默认与严格 100% 合计校验。
- 新增 `ConfigurableCalculationService`（同时保留 `PendingCalculationService` 与既有接口契约），结合最新体重与当日训练时段或休息日实时计算每日总量、估算热量和四餐碳蛋脂目标。
- 升级首页为日常仪表盘：展示今日安排（含无活跃计划时的单日覆盖）、快捷修改今日安排、一键今日打卡、今日四餐营养目标与「调整公式」入口；统一使用注入的 `controller.now()`，修复删除计划时清理 `_weekly` 缓存以及强调色预览复用 `textOnAccent`。
- 升级饮食页：支持前一天 / 后一天 / 回到今天日期切换、每日碳蛋脂进度条、基于 SQLite `meal_entries`（沿用 schema version 1，无迁移）的四餐增删改与「按目标记一笔」快捷记录；暂不引入拍照。
- 格式化、`flutter gen-l10n`（`untranslated_messages.json` 为 `{}`）、`flutter analyze`（No issues found）通过；`flutter test`：**37 项全部通过**（含公式边界/JSON 往返、SQLite 餐食重启持久化、首页实时重算与快捷打卡、中英文 360px / 150% 大字号饮食与公式弹窗测试）。
- 已查看 `build/qa/home_nutrition_zh.png`、`build/qa/diet_meals_zh_large.png`、`build/qa/formula_dialog_zh_large.png` 与 `build/qa/formula_dialog_en_large.png` 电脑端 Widget 测试截图，未见溢出或截断。
- `integration_test/app_test.dart` 已补充营养公式偏好与当日餐食记录的重建恢复断言；本机当前未连接 Android 设备，真机覆盖安装与离线重启仍待手机验收。
- `flutter build apk --debug`：成功，89.7 秒；183,867,591 字节，约 175.3 MiB。
- APK：`build/app/outputs/flutter-apk/app-debug.apk`。
- SHA256：`DFCEF6411568A25995F698AF7C65858121716314762729E17A50B442075B0B7D`。
- 构建仍有 SDK XML v3/v4 工具版本警告，未阻止 APK 生成；同签名覆盖安装无需卸载旧版。

## 视觉精致化、图表可视化、快捷交互与动效升级（2026-12-30）

- 升级整体视觉系统（`app_theme.dart`、`motion.dart`、`visual_widgets.dart`）：20px 柔和圆角卡片与细描边层级、强调色渐变主卡（自动满足 WCAG >= 4.5:1 前景对比度）、碳水/蛋白质/脂肪语义色彩体系、精选 8 款强调色圆点预设与彩色 RGB 滑块、表格等宽数字排版。
- 新增纯 Flutter SDK 自绘可视化与动效组件：`CalorieRingGauge`（热量进度环）、`AnimatedMacroBar`（彩色营养素进度条）、`MacroSplitBar`（热量占比彩条）、`WeightTrendSparkline`（平滑贝塞尔体重趋势折线 + 较上次变化徽标）、`FadeSlideIn`、`TactilePress`、`SmoothTabSwitcher` 与轻触反馈；全部动效为有限时长并自动尊重系统减少动效设置。
- 丰富五页核心交互：首页新增「快捷切换今日时段」芯片条（单点切换训练时段或休息日并实时重算四餐目标，支持一键恢复周模板）、连续打卡天数/当月训练徽标、首页直达记体重入口；饮食页集成体重趋势折线与热量环进度；计划页新增 7 天可视化周概览条；日历页新增当月训练/休息/连续打卡统计条；公式弹窗新增实时克数与占比预览卡片。
- 沿用 SQLite schema version 1（通过 `recentWeights` 查询既有 `weight_entries`），覆盖安装无迁移风险。
- 格式化、`flutter gen-l10n`（`untranslated_messages.json` 为 `{}`）、`flutter analyze`（No issues found）通过；`flutter test`：**38 项全部通过**。
- 已检查 `build/qa/home_polished_zh.png`、`build/qa/home_nutrition_zh.png`、`build/qa/diet_polished_zh.png`、`build/qa/accent_dialog_zh.png` 与 `build/qa/calendar_zh.png` 等渲染截图，视觉层级、配色对比度及 150% 大字号适配均正常。
- `flutter build apk --debug`：成功，474.7 秒；183,930,009 字节，约 175.4 MiB。
- APK：`build/app/outputs/flutter-apk/app-debug.apk`。
- SHA256：`E78BD5B5C645516AF4CA46B71077AA0E458B6D7B6D87D0A8A1071F728E8097A9`。

## 多智能体深度迭代：深色模式、常用食物、复制昨日、左滑撤销与全面打磨（2026-12-30）

- 通过 3 路并行评审（UI/动效、健身日常交互、架构/边界）+ 3 路并行模块开发 + 视觉 QA 复查完成整轮迭代，保持 SQLite `schemaVersion = 1` 零迁移兼容。
- **自适应深浅色模式**：新增 `LocalThemeModeStore`（`SharedPreferencesAsync` 持久化 `system/light/dark`）、顶栏快速明暗切换按钮、设置页单行高对比度 `SegmentedButton` 与 `AppSurfacePalette` ThemeExtension；修复浅色模式橙色/蓝色胶囊对比度至 WCAG AA >= 4.5:1，修复暗色模式 `readableAccent` 亮度自适应，缓存 `ThemeData` 避免重复构建。
- **零阻力日常饮食交互**：录餐弹窗新增基于既有 `meal_entries` 频次统计的「常用食物快选」芯片、实时热量与本餐剩余宏量预览以及智能「按剩余目标填入」；首页四餐支持直接点开录餐并展示三宏量动画进度；饮食页新增「一键复制昨日餐食（含撤销）」及餐食左滑/点击删除「撤销」恢复。
- **可视化与动效打磨**：接入 `AnimatedMetricText` 滚动数字、`CalorieRingGauge` 渐变弧与超标提醒、`WeightTrendSparkline` 虚线参考线与本地化单位、Interval 级联错落入场、方向感知横向切页动效、消除 SnackBar 堆叠与黑边、修复计划页 7 天概览条周日换行及首页热量环 360px 排版、补齐无障碍 `Semantics` 与 48dp 触控区。
- **P0/P1 边界修复**：限制体重上限（<= 500 kg）防止溢出崩溃、修复夏令时日期增减与连续打卡计算、修复非当日餐食缓存一致性与并发切日竞态、统一达标阈值（95%）、清理浮点精度噪声与体重 0 变化中性图标。
- 格式化、`flutter gen-l10n`（`untranslated_messages.json` 为 `{}`）、`flutter analyze`（No issues found）通过；`flutter test`：**41 项全部通过**。
- 已完成浅色、深色与 150% 大字号共 12 张截图的视觉 QA 复查与收尾验证。
- `flutter build apk --debug`：成功，105.8 秒；183,985,182 字节，约 175.5 MiB。
- APK：`build/app/outputs/flutter-apk/app-debug.apk`。
- SHA256：`0A0BB317B41C7C87537E686E9819F5B1D149B462DA538AAE767F8C8CA6C9370F`。

## 第三轮多智能体迭代：7 天营养柱状图、周模板、份量缩放、状态保持与离线备份（2026-12-30）

- 通过 3 路并行实现子智能体完成功能扩展与体验闭环，沿用 SQLite `schemaVersion = 1` 零迁移兼容，不新增任何外部依赖。
- **近 7 天饮食与训练趋势图**：新增 `mealsInRange` 范围查询与 `WeeklyCaloriesChart` 可交互圆角柱状图（虚线日均目标参考线、按达标/超标语义着色、点击任意一天切换当日碳蛋脂与打卡详情、预加载近 7 天餐食）。
- **100% 离线 JSON 备份与原子恢复**：新增 `BackupService`（严格版本与全字段校验）与设置页 `BackupDialog`（实时汇总记录数、一键复制 JSON 到剪贴板、粘贴实时预览与二次确认原子事务恢复）。
- **计划周分化模板与录餐提效**：计划页新增 3 套一键套用周模板（推拉腿 6 练 1 休 / 上下肢 4 练 3 休 / 三分化 3 练 4 休，事务批量写入）；录餐弹窗新增 `×0.5 / ×1.5 / ×2` 份量缩放芯片；体重折线补充近期均重显示；首页未配置体重或今日安排时提供直达引导按钮。
- **状态保持切页容器**：新增 `PreservedTabSwitcher`（`IndexedStack` + 220ms 方向感知淡入微滑），在五个 Tab 之间切换不再丢失饮食页所选日期、日历页所选月份与页面滚动位置。
- 格式化、`flutter gen-l10n`（`untranslated_messages.json` 为 `{}`）、`flutter analyze`（No issues found）通过；`flutter test`：**45 项全部通过**（新增 `test/backup_test.dart` 与端到端界面测试）。
- 已核对 `calendar_weekly_zh.png`、`plans_templates_zh.png`、`backup_dialog_zh.png`、`meal_dialog_zh.png` 与 `home_zh.png` 渲染截图，布局与视觉效果均正常。
- `flutter build apk --debug`：成功，92.7 秒；184,060,955 字节，约 175.5 MiB。
- APK：`build/app/outputs/flutter-apk/app-debug.apk`。
- SHA256：`20CE53876A9F3954E3FAFA4B3EF83A78B54FE971CF906705EE3D7D1A920BDC99`。
