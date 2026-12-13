# CodeReview · M10-D 装修系统

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-13 |
| 审查对象 | `data/decorations.json`、Web `decorations.mjs` / `game.mjs` / `ui.mjs` / `art.mjs`、Godot `systems/decorations.gd` / `core/game_state.gd` / `core/data_loader.gd` / `core/save_manager.gd` / `systems/customer_ai.gd` / `ui/manage_panel.gd` / `ui/counter_panel.gd` / `ui/main.gd`、两端测试与模拟、文档 |
| 依据 | `docs/M10_D_PLAN.md` v1.0 |
| 结论 | 可交付。Web 冒烟通过，Godot headless `748 checks` 通过；100 / 160 天模拟正常；两端 exe 重新打包并启动冒烟 |

---

## 一、审查范围

**新增**：

- `data/decorations.json`：9 项装修，4 个分类，解锁等级 Lv.1~5。
- Web `decorations.mjs`：购置、效果汇总、风格、清洗。
- Godot `systems/decorations.gd`：同规则实现。
- `state.decorations = { owned, style }`。

**修改**：

- Web `game.mjs`：新档 / 存档 v19 / `buildQueue` 增加客流加成参数。
- Web `ui.mjs`：装修标签、雇员页加成提示、队列传入装修参数。
- Web `art.mjs`：`shopSceneSvg` 店面叠加层（灯笼 / 招牌 / 烟炉 / 地毯 / 字画 / 阵 / 窗棂 / 屏风 / 灵泉 + 风格色调）。
- Godot `game_state.gd` / `data_loader.gd` / `save_manager.gd`：字段、表、存档 v12。
- Godot `customer_ai.gd`：客流加成参数。
- Godot `manage_panel.gd` / `main.gd`：装修页、购置、风格。
- Godot `counter_panel.gd`：舞台叠加标记与风格色调。
- 测试与模拟：`smoke_web.mjs`、`test_runner.gd`、`sim_full.mjs`、`sim_100.gd`。
- 文档：`docs/M10_D_PLAN.md`、两份 README。

## 二、问题与修正

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| M10D-1 | **P0** | `systems/decorations.gd` | `var cost := max(...)` 返回 Variant，触发警告即错误，装修系统解析失败，autoload 连锁失败 | 改为 `var cost: int = ...` | ✅ 已修 |
| M10D-2 | **P1** | 模拟顺序 | 先买装修、后建炼丹/炼器房时，装修吃掉了建房预算，100 天只到第 9 步 | 模拟改为「先建房、再装修」；游戏规则不变 | ✅ 已修 |
| M10D-3 | **P1** | `sim_100.gd` | 编辑时误删 `_try_hire()` 调用，雇员不再招聘 | 恢复 `_try_hire()`，重跑 748 checks | ✅ 已修 |
| M10D-4 | **P2** | `smoke_web.mjs` | 新增测试变量与既有 `plainQueue` / `sumBudget` 重名 | 改名为 `plainDecorQueue` / `sumDecorBudget` | ✅ 已修 |
| M10D-5 | **P2** | Web 店面 | 只换 PNG 时装修叠加层不可见 | `renderStage` 以「等级 + 装修 + 风格」为缓存键，用 SVG 叠加层 | ✅ 已修 |
| M10D-6 | **P2** | 效果封顶 | 全买可能让预算加成过高 | 预算封顶 20%、客流封顶 2、耐心封顶 3、声望封顶 20 | ✅ 已修 |
| M10D-7 | **P3** | 文档 | 数据表、存档版本、断言数、模拟数据 | 同步为 23 张表、v19 / v12、748 checks | ✅ 已修 |

## 三、效果核对

| 项 | 规则 | 上限 |
|---|---|---|
| 预算 | 已购置装修求和 | 20% |
| 客流 | 已购置装修求和 | 2 人 |
| 耐心 | 已购置装修求和 | 3 |
| 声望 | 已购置装修求和 | 20 |

- 装修不改价格公式，只并入 `buildQueue` 的预算 / 客流 / 耐心参数。
- 全买约 11.6 万灵石，是中期一次性投入。

## 四、测试与验证

- Web 冒烟：9 项数据、等级门槛、灵石不足、购置扣费、重复购买拒绝、效果汇总、客流 +1、风格切换、存档往返、旧档空、店面叠加层。
- Godot：`GODOT TESTS PASS (748 checks)`，含装修购置、效果、客流、存档与旧档。
- 100 天模拟：两端 12/18 步；装修 Web 7 件、Godot 9 件。
- 160 天模拟：两端 18/18 步、三结局、择道 `ending_merchant`、装修 9 件。
- 存档：Web v19、Godot v12。
- 打包：两端 exe 重新构建，启动冒烟通过。

## 五、遗留与后续

- 客流 +1 会让排队变长、走客数上升（Web 160 天走客 337），这是装修吸引更多人的代价；如需缓解，可让装修同时 +1 时辰或提高伙计代接。
- 风格纯展示，不捆绑数值。
- Godot 舞台叠加使用色块标记而非新增美术；后续有素材时可替换为贴图。
- 装修目前没有套装/收藏加成，可作为后续扩展。