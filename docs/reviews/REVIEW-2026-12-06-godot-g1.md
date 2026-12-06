# CodeReview · Godot G1（M1：预算 / 补货 / 店铺升级 / 货品阶梯）

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-06 |
| 审查对象 | `scripts/systems/economy.gd`、`customer_ai.gd`、`game_state.gd`、`ui/top_bar.gd`、`ui/main.gd`、`tests/godot/*` |
| 依据 | `docs/M1_PLAN.md`、`docs/GODOT_PORT_PLAN.md` |
| 结论 | 可交付；无 P0/P1；4 个 P2 记录；headless 66 项断言通过，100 天模拟可跑 |

---

## 一、审查范围

**改了**：

- `economy.gd`：补货需求/报价/全补满/按昨日销量/执行补货/手动进货/缺货列表/店铺升级。
- `customer_ai.gd`：按 `weight_by_level` 抽客、按店级 `customers_per_day` 生成、预算 × `budget_scale`、`want_count`、等待值。
- `game_state.gd`：日结记录 `last_sales`、重置时辰、自动补货。
- `top_bar.gd`：升级按钮（显示条件、费用、修为）。
- `main.gd`：升级流程、货架按等级重建、日结报告补货金额。
- `tests/godot/test_runner.gd`：新增补货/升级/客流/报价用例；新增 `sim_100` 模拟场景。

**没改**：

- 交易仍为单件（G2 做多件篮子）。
- 未接时辰/等待上限（G4）。
- 未接雇员、宗门、事件、拍卖、地区（G4）。

## 二、审查方法

1. `Godot --headless --editor --quit` 检查 GDScript 解析/编译；
2. `Godot --headless --path code res://tests/godot/test_scene.tscn` 跑 66 项断言；
3. `Godot --headless --path code res://tests/godot/sim_100.tscn` 跑 100 天经营模拟；
4. `Godot --headless --path code --quit` 启动主场景，检查 UI 构建。

## 三、问题清单

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| G1-1 | P2 | 100 天模拟 | 现金 577,718、Lv.5 第 47 天，远高于 Web 当前基线 148,698 | 因为 G1 还没有时辰/工资/税/租金等 sink；G4 接入后复测 | ✅ 记录 |
| G1-2 | P2 | `shelf_panel.gd` | 只列出已解锁货品，没有 M1 方案里的「锁定预览」灰色条目 | 45 件全列会让 Lv.1 货架过长；留到 G3 视货架分页一起处理 | ✅ 记录 |
| G1-3 | P3 | `economy.restock` | 直接改 `state.money`，不发 `money_changed` | UI 在日结后统一刷新，暂不额外广播 | ✅ 记录 |
| G1-4 | P3 | `GameState.end_day` | `time_left` 已重置但顶栏未显示 | G4 接入时辰显示与消耗 | ✅ 记录 |

## 四、实现要点

- 补货：`plan_auto_restock` 每类目标 = 昨日该类成交 + 2，摊到该类已解锁货品，每种至少 1；预算不足按比例 + 便宜优先补 1。
- 全补满与自动补货共用 `allocate_plan`，避免两套分配算法。
- 升级：灵石 + 修为达标后扣费，自动补货一次；货架按新等级重建。
- 客流：Lv.1 只出练气客；店级越高，`customers_per_day`、`budget_scale`、高修为客权重上升。
- 顶栏升级按钮实时显示「升级到 Lv.X（费用）」或「升级需 X 灵石 / 修为 Y」。

## 五、验证证据

```
--headless --editor --path code --quit
→ 无 SCRIPT ERROR / Parse Error

--headless --path code res://tests/godot/test_scene.tscn
→ GODOT TESTS PASS (66 checks)

新增断言：
- 日结按昨日销量补货、扣灵石、记录 lastSales
- 升级扣 800、到 Lv.2、库存上限 5
- Lv.1 只出练气客；Lv.5 至少 8 位客人；客群占比 ≈100
- 预算不足时补货报价不超过现金

--headless --path code res://tests/godot/sim_100.tscn
→ GODOT SIM 100D:
  { day: 101, money: 577718, level: 5, realm: 练气一层,
    cultivation: 262030, deals: 681, walked: 0,
    revenue: 1781821, cost: 1129723, restock: 1168803,
    upgrades: [[6,2],[25,3],[37,4],[47,5]] }

--headless --path code --quit
→ 主场景构建无错误
```

## 六、与方案的偏差

| 项 | 方案 | 实际 | 原因 |
|---|---|---|---|
| 锁定预览 | 灰色列出未解锁货品 | 未做 | 45 件全列过长，等货架分页 |
| M1 平衡基线 | 354 单 / 3394 灵石 / Lv.4 | 681 单 / 577,718 / Lv.5 | Web 基线是 15 货品且无后续 sink；Godot 直接用最终 45 货品数据，需 G4 时辰与支出校准 |
| 境界 | Web 已扩到元婴 | G0 已扩到元婴，G1 仅验证可读 | 手动突破在 G4 接 UI |

## 七、未修与待观察

1. G1 经济偏富，等 G4 时辰/工资/税/租/事件后复测。
2. 货架没有锁定预览与分页。
3. `time_left` 尚未参与营业流程。
4. Godot 侧仍无窗口截图走查，只有 headless 构建。

## 八、待决策

- G2 多件篮子：是否同时把「整单还价/买不起」提示接入柜台？建议是，与 Web 行为一致。