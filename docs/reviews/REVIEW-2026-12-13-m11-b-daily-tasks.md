# CodeReview · M11-B 每日任务

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-13 |
| 审查对象 | `data/daily_tasks.json`、Web `daily.mjs` / `game.mjs` / `ui.mjs`、Godot `systems/daily_tasks.gd` / `core/game_state.gd` / `core/data_loader.gd` / `core/save_manager.gd` / `systems/crafting.gd` / `systems/events_system.gd` / `ui/manage_panel.gd` / `ui/main.gd`、两端测试与模拟、文档 |
| 依据 | `docs/M11_PLAN.md` v1.1 |
| 结论 | 可交付。Web 冒烟通过，Godot headless `728 checks` 通过；100 / 160 天模拟正常；两端 exe 重新打包并启动冒烟 |

---

## 一、审查范围

**新增**：

- `data/daily_tasks.json`：8 条任务模板（成交 / 营业额 / 炼制 / 事件 / 代接 / 净利）。
- Web `daily.mjs`：生成、进度、领取、清洗。
- Godot `systems/daily_tasks.gd`：同规则实现。
- `state.daily = { day, tasks: [{ id, claimed }] }`。

**修改**：

- Web `game.mjs`：今日 `crafted` / `eventsHandled` 统计；`endDay` 第 13 参 `dailyData` 并生成次日任务；存档 v18。
- Web `ui.mjs`：加载任务表、每日任务标签、领取按钮、刷新生成。
- Godot `game_state.gd`：今日统计、日结生成、存档 v11。
- Godot `crafting.gd` / `events_system.gd`：今日炼制 / 事件计数。
- Godot `manage_panel.gd` / `main.gd`：任务标签与领取。
- 测试与模拟：`smoke_web.mjs`、`test_runner.gd`、`sim_full.mjs`、`sim_100.gd`。
- 文档：`docs/M11_PLAN.md`、两份 README。

## 二、问题与修正

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| M11B-1 | **P1** | 模拟策略 | 主线/成就奖励让现金变多后，模拟从「站住」改为「付钱了事」，声望下降，主线第 8 步（声望 20）被卡住，100/160 天只到 7/18 | 模拟改为「防御足够时站住，其次护卫，再付钱」；这是模拟策略修正，不改游戏规则 | ✅ 已修 |
| M11B-2 | **P1** | `daily.mjs` / `daily_tasks.gd` | 每日任务生成必须同日同种子稳定，否则刷新界面会换任务 | 用 `daily|day|seed` 固定随机流；测试覆盖两次生成一致 | ✅ 已修 |
| M11B-3 | **P1** | 领取 | 未完成、已领取、任务不存在都需要明确失败 | `claim` 分别返回「尚未完成 / 已领取 / 今日没有」 | ✅ 已修 |
| M11B-4 | **P2** | 今日统计 | `crafted_today` / `events_today` 需要今日计数，否则只能读累计 | `today.crafted` / `today.eventsHandled` 在炼制与事件处理时累加，日结清零 | ✅ 已修 |
| M11B-5 | **P2** | 存档 | 新增 `daily` 字段 | 双端 sanitize 默认空；Web v18 / Godot v11 | ✅ 已修 |
| M11B-6 | **P3** | 文档 | 数据表、存档版本、断言数、模拟数据 | 同步为 22 张表、v18 / v11、728 checks | ✅ 已修 |

## 三、每日任务规则

| 项 | 规则 |
|---|---|
| 数量 | 每天 3 条 |
| 生成 | `day + seed` 固定；按铺子等级过滤 |
| 条件 | 成交 8/15、营业额 3,000/8,000、炼制 1 炉、事件 1 次、代接 3 位、净利 1,000 |
| 奖励 | 100 ~ 600 灵石 |
| 领取 | 手动，一次；未完成不可领 |
| 重置 | 日结生成次日任务，当日未领过期 |

- 任务只读今日统计，不改经营；领取只加灵石。
- 每日任务与主线/成就奖励合计构成持续经营的正反馈。

## 四、测试与验证

- Web 冒烟：8 条数据；3 条不重复；同日同种子一致；完成领取 +200；重复领取失败；未完成领取失败；日结重置；存档往返；旧档空任务。
- Godot：`GODOT TESTS PASS (728 checks)`，含每日任务生成、领取、重置、存档。
- 100 天模拟：两端 `storyStep 12 / achievements 35 / milestones 3`；Web 金钱 34,640、Godot 65,352。
- 160 天模拟：两端 `storyStep 18 / achievements 42 / milestones 4`；Web 金钱 230,861、Godot 312,980。
- 存档：Web v18、Godot v11。
- 打包：两端 exe 重新构建，启动冒烟通过。

## 五、遗留与后续

- 每日任务固定 3 条，池子 8 条；后期可能重复，可扩模板或按地区加变体。
- 奖励偏小额，主要提供日常正反馈；若要让玩家长期留存，可加「连续完成」或周常。
- 任务领取目前只在任务页；可后续加顶栏红点提示。
- 模拟改为「安全时站住」后声望更稳定；真实玩家仍需自己权衡花钱消灾与站住涨声望。