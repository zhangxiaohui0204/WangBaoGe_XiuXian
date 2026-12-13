# CodeReview · M10 雇员培养与成长

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-13 |
| 审查对象 | `data/employee_levels.json`、Web `game.mjs` / `ui.mjs`、Godot `systems/employees.gd` / `systems/crafting.gd` / `systems/events_system.gd` / `core/game_state.gd` / `core/data_loader.gd` / `core/rules.gd` / `core/save_manager.gd` / `ui/manage_panel.gd` / `ui/main.gd`、两端测试与模拟、文档 |
| 依据 | `docs/M10_PLAN.md` v1.0；M9 属性体系 |
| 结论 | 可交付。Web 冒烟通过，Godot headless `482 checks` 通过；100 天模拟 12/18，160 天模拟 18/18 并择道；两端 exe 重新打包并启动冒烟 |

---

## 一、审查范围

**新增**：

- `data/employee_levels.json`：5 级经验阈值、工资倍率、属性上限。
- 雇员 `exp` / `level` / `base_wage` / `trainedToday` 字段。
- Web / Godot 的等级推导、经验、培养、护卫等级防御。

**修改**：

- Web `game.mjs`：
  - `employeeLevelInfo` / `syncEmployeeLevels` / `addEmployeeExp` / `trainEmployee` / `employeeTrainCost` / `guardLevelDefense`；
  - 代接、炼制、护卫事件加经验；
  - `endDay` 第 10 参 `employeeLevels`，日结在岗经验、升级、重置培养标记；
  - 存档 v15 与旧雇员迁移。
- Web `ui.mjs`：加载等级表；雇员卡经验/等级/培养按钮；日结晋升提示。
- Godot `employees.gd`：等级、经验、培养、护卫等级防御；招记录 `base_wage`。
- Godot `game_state.gd`：日结经验/升级/重置；旧雇员迁移；`rules.gd` 新增经验与培养常量。
- Godot `crafting.gd` / `events_system.gd`：炼制与护卫事件经验。
- Godot `manage_panel.gd` / `main.gd`：培养入口与升级提示。
- Godot `data_loader.gd` / `save_manager.gd`：等级表、存档 v8。
- 测试与模拟：`smoke_web.mjs`、`test_runner.gd`、`sim_full.mjs`、`sim_100.gd`。
- 文档：`docs/M10_PLAN.md`、两份 README。

**没改**：

- 主线、结局、份额、议价与经济公式。
- 存档槽结构与迁移入口。

## 二、问题与修正

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| M10-1 | **P0** | `core/rules.gd` | 新增 `employeeDailyExp` / `employeeTrainExp` / `employeeTrainBaseCost` 只加到 Web，Godot `game_state.gd` 直接索引失败，autoload 变 Nil、UI 测试连锁失败 | 补进 Godot `RULES`，重跑 482 checks | ✅ 已修 |
| M10-2 | **P0** | `systems/employees.gd` | `add_exp` / `sync_levels` 用 `max(...)` 推断类型，触发警告即错误，`Employees` 解析失败 | `current` / `before` 显式标注 int | ✅ 已修 |
| M10-3 | **P1** | `game_state.gd` / `game.mjs` | 旧档雇员原本有展示用 `level`，直接沿用会让工资按倍率跳涨 | 无 `exp` / `base_wage` 的旧雇员统一 Lv.1、0 经验，`base_wage = wage` | ✅ 已修 |
| M10-4 | **P1** | `smoke_web.mjs` | 培养扣费断言忘记招聘已扣的 60 灵石，测试误报 | 改为记录培养前余额再比较 | ✅ 已修 |
| M10-5 | **P2** | `test_runner.gd` | 插入培养用例时误删队列预算用例的 `plain` 定义 | 恢复 `plain` 并补回对照 | ✅ 已修 |
| M10-6 | **P2** | `smoke_web.mjs` | 属性上限用例先触发「今日已培养」，没有测到上限 | 用例显式重置 `trainedToday` | ✅ 已修 |
| M10-7 | **P3** | 文档 | 数据表 18 → 19、存档 v15 / v8、断言 453 → 482、Review 份数 | 全部同步 | ✅ 已修 |

## 三、成长模型核对

| 项 | 规则 | 是否可控 |
|---|---|---|
| 经验 | 在岗 +1、代接 +1、炼制 +2、护卫事件 +2、培养 +10 | 是 |
| 等级 | 0 / 15 / 50 / 110 / 200 | 是 |
| 工资 | `base_wage × 1.0 / 1.1 / 1.22 / 1.38 / 1.55` | 是 |
| 属性上限 | 5 / 6 / 6 / 7 / 8 | 是 |
| 培养 | 每人每天 1 次，费用随属性与等级上升 | 是 |
| 护卫 | 等级防御 = 等级 − 1 | 是 |

- 培养只加主属性，不产生无效选项。
- 经验与费用都是确定数值，不依赖随机掉落。

## 四、测试与验证

- `node --check`：`game.mjs` / `ui.mjs` / `smoke_web.mjs` / `sim_full.mjs` 全部通过。
- Web 冒烟：`node code/tests/smoke_web.mjs` → 「冒烟测试通过」。新增覆盖：
  - 5 级等级表递增；
  - 培养扣费、加属性、加经验、每日一次、属性上限；
  - 60 经验升 Lv.3、工资 31、属性上限 6；
  - 日结在岗经验触发升级并重置培养标记；
  - 护卫等级防御 = 等级 − 1；
  - 存档保留等级/经验，旧档回到 Lv.1 / 0 经验。
- Godot：`GODOT TESTS PASS (482 checks)`，比 M9 增加 29 项。
- 100 天模拟（种子 777，无势力）：
  - Web：`storyStep 12 / storyCompleted 12 / marketShare 83 / revenue 1,006,277`。
  - Godot：`storyStep 12 / storyCompleted 12 / marketShare 83 / revenue 903,367`。
- 160 天模拟（种子 777，无势力）：
  - Web：`storyStep 18 / ending ending_merchant / endingUnlocked 3 / marketShare 82`，第 18 步第 150 天完成。
  - Godot：`storyStep 18 / ending ending_merchant / endingUnlocked 3 / marketShare 82`，第 18 步第 150 天完成。
- 存档：Web 升 v15（v1~v14 可读），Godot 升 v8（v1~v7 可读）。
- 打包：Web exe / Godot exe 重新构建，启动冒烟通过。

## 五、遗留与后续

- 培养每天一次、费用随属性线性上升，后期灵石充足时会变成“点按钮”；若要做更深策略，可加入培训排队、教官或课程。
- 雇员等级上限 5，属性上限 8；后续若要继续扩展，只需延长 `employee_levels.json`。
- Web 160 天第 18 步从 157 天提前到 150 天，余量改善；但仍建议在加新章节前重跑 160 天模拟。
- 护卫的成长只有等级防御，尚无独立战斗属性；如果后续做护院玩法，可再加 `guard` 属性。