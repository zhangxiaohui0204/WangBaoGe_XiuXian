# CodeReview · M10-C 成就系统

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-13 |
| 审查对象 | `data/achievements.json`、Web `web/achievements.mjs` / `game.mjs` / `ui.mjs` / `styles.css`、Godot `systems/achievements.gd` / `core/game_state.gd` / `core/data_loader.gd` / `core/save_manager.gd` / `ui/manage_panel.gd` / `ui/main.gd`、两端测试与模拟、文档 |
| 依据 | `docs/M10_C_PLAN.md` v1.0 |
| 结论 | 可交付。Web 冒烟通过，Godot headless `660 checks` 通过；100 / 160 天模拟正常解锁；两端 exe 重新打包并启动冒烟 |

---

## 一、审查范围

**新增**：

- `data/achievements.json`：41 项成就，5 个分类。
- `web/achievements.mjs`：解锁状态、进度计算、同步、清洗。
- `scripts/systems/achievements.gd`：与 Web 同规则的 Godot 实现。
- 成就类型：`crafted` / `consignment` / `auction_spend` / `employee_max_*` / `guards` / `alchemists` / `forges` / `story_completed` / `story_flags` / `ending_seen` / `regions_visited` / `event_handled`，其余复用主线目标类型。

**修改**：

- Web `game.mjs`：`achievements` 状态、存档 v16、日结同步与报告。
- Web `ui.mjs`：加载成就表、店铺管理「成就」标签、分组进度条、日结/刷新提示。
- Godot `game_state.gd`：成就字段、日结同步与报告、存档读写。
- Godot `manage_panel.gd`：成就标签与分组展示。
- Godot `main.gd`：界面刷新时同步成就并提示。
- `data_loader.gd` / `save_manager.gd`：成就表、存档 v9。
- 测试与模拟：`smoke_web.mjs`、`test_runner.gd`、`sim_full.mjs`、`sim_100.gd`。
- 文档：`docs/M10_C_PLAN.md`、两份 README。

**没改**：

- 经济公式、主线步骤、结局条件与雇员成长。

## 二、问题与修正

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| M10C-1 | **P0** | `ui/manage_panel.gd` | headless 无类缓存时 `Achievements` 全局类解析失败，`Main` 连带加载失败 | 改为 `preload("res://scripts/systems/achievements.gd")` | ✅ 已修 |
| M10C-2 | **P1** | `game_state.gd` | 日结先同步成就还是先同步主线会影响 `story_completed` 类成就 | 成就同步放在主线同步之前，日结当天进度先写入 | ✅ 已修 |
| M10C-3 | **P1** | `smoke_web.mjs` | 新增成就测试变量与既有存档变量重名 | 使用独立变量名，避免顶层 `const` 冲突 | ✅ 已修 |
| M10C-4 | **P2** | 成就进度 | 份额、声望等指标可能回落，已解锁成就不应重新锁上 | 解锁状态存 `state.achievements.unlocked`，进度只用于展示 | ✅ 已修 |
| M10C-5 | **P2** | 旧档 | 旧存档没有 `achievements` 字段 | 双端默认空成就；已解锁项按 id 去重、天数夹取 | ✅ 已修 |
| M10C-6 | **P3** | 文档 | 数据表数量、存档版本、断言数、Review 份数 | 同步为 20 张表、v16 / v9、660 checks、37 份 | ✅ 已修 |

## 三、成就类型核对

| 类型 | 读取字段 | 是否只读 |
|---|---|---|
| 主线目标类型 | `totals` / `shopLevel` / `realmIndex` / `reputation` / `sect` / `market` / `employees` / `region` / `story.flags` | 是 |
| `crafted` | `totals.crafted` | 是 |
| `consignment` | `totals.consignment` | 是 |
| `auction_spend` | `totals.auctionSpend` | 是 |
| `employee_max_*` | 雇员 `level` / `craft` / `sales` | 是 |
| `guards` / `alchemists` / `forges` | 雇员 `role` 计数 | 是 |
| `story_completed` / `story_flags` | `story.completed` / `story.flags` | 是 |
| `ending_seen` | `legacy.endings` | 是 |
| `regions_visited` | `region.unlocked` | 是 |
| `event_handled` | `events.history` | 是 |

- 成就只写 `achievements.unlocked`，不改灵石、库存、声望或主线。
- 无随机判定，全部是确定数值。

## 四、测试与验证

- `node --check`：`achievements.mjs` / `game.mjs` / `ui.mjs` / `smoke_web.mjs` 通过。
- Web 冒烟：41 项数据、类型合法、id 唯一；新档空成就；第一单 / 100 单解锁；重复同步幂等；日结报告包含解锁；存档往返；旧档空成就。
- Godot：`GODOT TESTS PASS (660 checks)`，包含成就数据、解锁、幂等、日结、存档与旧档。
- 100 天模拟：Web `achievements 31`、Godot `achievements 29`；主线仍 12/18。
- 160 天模拟：两端 `achievements 35`、`storyStep 18`、`ending ending_merchant`。
- 存档：Web 升 v16（v1~v15 可读），Godot 升 v9（v1~v8 可读）。
- 打包：两端 exe 重新构建并启动冒烟。

## 五、遗留与后续

- 41 项成就覆盖主要系统，但 GDD 目标是 50；后续加数据即可，无需改代码。
- `hidden` 字段已支持，当前未使用；可加彩蛋成就。
- 成就无经济奖励，纯记录；如果后续要做“成就点/称号”，需要另开奖励层，避免与经济重复。
- 日结提示会覆盖同一天的主线提示；目前可接受，若需要同时展示可改成多行提示。