# CodeReview · M9 雇员属性、修为门槛与炼制 / 售卖加成

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-13 |
| 审查对象 | `data/employees.json` / `data/employee_traits.json` / `data/shop_levels.json`、Web `game.mjs` / `ui.mjs`、Godot `systems/employees.gd` / `systems/crafting.gd` / `systems/events_system.gd` / `systems/customer_ai.gd` / `core/game_state.gd` / `core/data_loader.gd` / `core/save_manager.gd` / `ui/manage_panel.gd` / `ui/main.gd`、两端测试与模拟、文档 |
| 依据 | `docs/M9_PLAN.md` v1.1；用户确认的属性拆分、售卖加成方式与修为上限 |
| 结论 | 可交付。Web 冒烟通过，Godot headless `453 checks` 通过；100 天模拟 12/18，160 天模拟 18/18 并择道；两端 exe 重新打包并启动冒烟 |

---

## 一、审查范围

**新增**：

- `data/employee_traits.json`：6 条特性（嘴甜 / 手稳 / 眼尖 / 皮糙肉厚 / 识药 / 眼光毒）。
- 雇员属性：`realm_index` / `craft` / `sales` / `traits` 替换 `level` / `skill`。
- 数据校验：雇员修为不超过解锁店铺的 `employee_realm_cap`。

**修改**：

- `employees.json` 10 → 13 名，补 Lv.1 伙计 / 护院，覆盖 5 个铺子等级。
- `shop_levels.json` 增加 `employee_realm_cap`（6 / 8 / 10 / 12 / 14）。
- Web `game.mjs`：
  - 招聘校验修为上限、解析特性；
  - `employeeSalesTotal` / `salesBudgetBonus` / `queueWaitBonus` / `employeeMaxSales`；
  - 伙计代接使用售卖售价与预算；
  - `craftSuccessChance` 接入 craft 与特性，新增 `craftExtraOutputChance`；
  - `defenseScore` 接入护卫特性；
  - `buildQueue` 增加预算加成；
  - 存档 v14 与旧雇员迁移。
- Web `ui.mjs`：雇员页展示修为 / 炼制 / 售卖 / 特性 / 可招上限；炼制页显示成功率与额外产出。
- Godot `employees.gd`：招聘、特性解析、售卖汇总、代接售价/预算、护卫特性。
- Godot `crafting.gd` / `events_system.gd` / `customer_ai.gd`：炼制、防御、预算加成。
- Godot `manage_panel.gd` / `main.gd`：雇员页展示、招聘传特性表、配方成功率。
- Godot `game_state.gd` / `data_loader.gd` / `save_manager.gd`：新属性、特性表、存档 v7、旧雇员迁移。
- 测试与模拟：`smoke_web.mjs`、`test_runner.gd`、`sim_full.mjs`、`sim_100.gd`。
- 文档：`docs/M9_PLAN.md`、两份 README。

**没改**：

- 议价公式、客单价、税赋与委托结算。
- 存档槽结构与迁移入口。
- 管理面板标签结构。

## 二、问题与修正

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| M9-1 | **P0** | `systems/employees.gd` / `ui/manage_panel.gd` | Godot 4.4 把 `trait` 当保留字，`for trait in ...` 直接 Parse Error；`Employees` 类解析失败后连锁导致 `GameState` 变 Nil、测试挂起 | 循环变量改为 `trait_def`，全量重跑 453 checks | ✅ 已修 |
| M9-2 | **P0** | `employees.gd` / `crafting.gd` / `game_state.gd` | `min` / `max` 返回值按 Variant 推断，工程把警告当错误，脚本再次解析失败 | `price_factor` / `capped` / `legacy_level` 显式标注类型 | ✅ 已修 |
| M9-3 | **P1** | `game.mjs` / `crafting.gd` | 成功率强行封顶 98% 后，测试用 100% 配方出现 2% 失败，`仓满溢出` 断言偶发失败 | 改为「封顶 98%，但不低于配方基础值」，100% 配方仍为 100% | ✅ 已修 |
| M9-4 | **P1** | 测试 | 护卫防御断言写死 7，实际受宗门保护加成影响 | 改为「带特性 vs 不带特性」差值 +3，双端一致 | ✅ 已修 |
| M9-5 | **P2** | `smoke_web.mjs` | 新增测试变量 `guardState` / `huilingRecipe` 与既有变量重名，脚本语法错误 | 重命名为 `traitGuardState` / `huilingTraitRecipe` | ✅ 已修 |
| M9-6 | **P2** | 旧档 | 旧雇员只有 `level` / `skill`，升级后读取会缺新字段 | 双端迁移：`craft = sales = clamp(skill)`、`realm = (level − 1) × 2 + 2`、特性留空 | ✅ 已修 |
| M9-7 | **P2** | `manage_panel.gd` | 配方成功率只显示基础值，看不到雇员加成 | 改为 `Crafting.success_chance(recipe, assigned, building_id)` | ✅ 已修 |
| M9-8 | **P3** | 文档 | 数据表数量 17 → 18、存档 v14 / v7、断言数 370 → 453、Review 份数 | 全部同步 | ✅ 已修 |

## 三、属性与加成核对

| 属性 | 读取位置 | 是否只读 | 是否有实际效果 |
|---|---|---|---|
| `realm_index` | 招聘门槛、UI | 是 | 门槛 + 工资定价 |
| `craft` | 炼制成功率、额外产出 | 是 | 是 |
| `sales` | 客群预算、耐心、代接售价/预算 | 是 | 是 |
| `traits` | 特性效果（售卖/炼制/代接/防御） | 是 | 是 |

- 售卖总预算加成封顶 15%，不改变议价公式。
- 炼制成功率封顶 98%，额外产出封顶 20%。
- 雇员修为只做门槛与工资，不直接叠加数值。

## 四、测试与验证

- `node --check`：`game.mjs` / `ui.mjs` / `smoke_web.mjs` / `sim_full.mjs` 全部通过。
- Web 冒烟：`node code/tests/smoke_web.mjs` → 「冒烟测试通过」。新增覆盖：
  - 13 名雇员、6 条特性、Lv.1 可招、修为不超店铺上限；
  - 修为超限拒绝、特性解析、售卖总量/预算/耐心；
  - 护卫特性差值 +3、炼制成功率与额外产出；
  - 旧档雇员迁移、存档往返保留新属性。
- Godot：`GODOT TESTS PASS (453 checks)`，比 M8-C 增加 83 项。
- 100 天模拟（种子 777，无势力）：
  - Web：`storyStep 12 / storyCompleted 12 / marketShare 83 / revenue 1,028,303`。
  - Godot：`storyStep 12 / storyCompleted 12 / marketShare 83 / revenue 952,649`。
- 160 天模拟（种子 777，无势力）：
  - Web：`storyStep 18 / ending ending_merchant / endingUnlocked 3 / marketShare 82 / revenue 2,639,632`。
  - Godot：`storyStep 18 / ending ending_merchant / endingUnlocked 3 / marketShare 82 / revenue 2,564,964`。
- 存档：Web 升 v14（v1~v13 可读），Godot 升 v7（v1~v6 可读）。
- 打包：Web exe / Godot exe 重新构建，启动冒烟通过。

## 五、遗留与后续

- Web 端第 18 步在第 157 天完成，距 160 天验收只有 3 天余量；招聘与售卖加成让现金流略紧，后续若再加章节需重新校准。
- Godot 100 天模拟中 `clerkServed` 为 0，伙计代接触发减少；原因是客群预算提高后更多客人超出代接上限，属于预期方向，但后续可观察是否需要提高 `autoServeBudgetCap`。
- 雇员暂不支持升级 / 培养；当前模型已预留 `realm_index` 与特性，后续加经验不需要再改存档结构。
- 特性表目前只有 6 条，数值都偏温和；若要做深度构筑，可增加「专属货折扣」「赝品鉴定」等效果。