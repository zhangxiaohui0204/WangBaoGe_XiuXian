# CodeReview：M12-2-3 补货保留金（实测否决）

> 日期：2026-12-17 ｜ 批次：M12-2-3 ｜ 方案：`docs/M12_PLAN.md` §4.2 / D8=A
> 结论：**允许合并**（无 critical / high；六维度总分 92/100）
> 重要：本批**否决了方案主体设计**，只保留其中的计算能力，并加断言锁死误用。

## 一、审查范围

| 文件 | 变更 | 为什么改这里 |
|---|---|---|
| `code/scripts/systems/economy.gd` | 新增 `restock_reserve`（纯计算）；`plan_auto_restock` / `plan_restock` **保持全额现金** | 保留金计算能力，但不介入补货预算 |
| `code/scripts/core/rules.gd` | 新增 `restockReserveFloor: 500` | 数值进规则表（DEV_CONVENTIONS §二.1） |
| `code/web/game.mjs` | 新增 `restockReserve`；`RULES.restockReserveFloor`；补货预算不变 | oracle 双端同口径 |
| `code/tests/godot/test_runner.gd` | 新增 `_test_restock_reserve`（9 项断言，含「不得介入补货预算」的锁死断言） | TDD + 防回归 |
| `docs/ROADMAP.md` / `docs/M12_PLAN.md` | M12-2-3 标记否决、实测数据、后续方向 | DEV_CONVENTIONS §三.3 |

未改：`game_state.gd`（`end_day` 的补货调用保持不变）；`shelf_panel.gd`（玩家手动补货不受影响）；模拟器（不涉及策略变更）。

## 二、审查方法

1. **先按方案实现并实测**：把保留金接入 `plan_auto_restock` / `plan_restock` 的预算分配。
2. **用模拟数据判定**：`DAYS=100 node code/tests/sim_full.mjs` 对比 M12-2-2 基线。
3. **发现恶化后立即回滚**，改为只保留计算能力。
4. **加锁死断言**：验证「现金 520 时补货仍能花钱」而非被保留金拦住。
5. Godot headless 全量（898 项）+ 一键回归 `run_all.ps1 -WithGodot`。
6. 人工走查 diff。

## 三、问题清单

| # | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| 1 | **P0** | `economy.gd` `plan_auto_restock` / `plan_restock` | 按方案把保留金作为补货预算上限后，100 天现金 72,465 → **17,474（-76%）**、成交 -40%、境界掉 2 档、主线第 3 步从第 6 天推迟到第 42 天 | **回滚方案主体**：保留金不介入补货预算，自动补货按全额现金分配 | ✅ 已修 |
| 2 | P2 | `test_runner.gd` `_test_restock_reserve` | 首版断言按「保留金应限制补货」编写，回滚后必须反向改写，否则测试会锁死错误行为 | 改为断言「保留金不限制补货」+ 保留计算正确性断言 | ✅ 已修 |
| 3 | P3 | `docs/M12_PLAN.md` §六 自检表第 11 项 | 方案自检已预警「保留金是否造成缺货」，但未做实测就列入实施计划 | 补 M12-2-3 实测结论章节，记录数据与后续方向 | ✅ 已修 |

## 四、已修明细

| # | 改前 | 改后 | 验证方式 |
|---|---|---|---|
| 1 | `allocate_plan(needs, _restock_budget(state))`，预算 = 现金 − 保留金 | `allocate_plan(needs, int(state.money))`，预算 = 全额现金 | 100 天现金恢复 72,465、成交 534、境界金丹后期、第 34 天 step 5，与 M12-2-2 基线逐项一致 |
| 2 | 断言「保留 500 后最多只能花 20」/「现金低于保留金时不应补货」 | 断言「现金 520 时自动补货应能花钱」/「花费不超过现金」 | 898 项全绿 |
| 3 | 方案无实测章节 | 补实测数据表 + 根因 + 后续方向 | 走查 |

## 五、未修理由

无遗留。方案主体设计已否决并记录原因，保留金计算能力保留供后续 UI 提示使用。

## 六、验证证据

```
== 按方案实现后（恶化） ==
STORY_TIMELINE [{"day":1,"step":1},{"day":42,"step":3},{"day":43,"step":4},{"day":67,"step":5},...]
money 17,474  deals 318  cultivation 67,240  realm 金丹初期  achievements 29  decorations 0

== 回滚后（恢复基线） ==
STORY_TIMELINE [{"day":1,"step":1},{"day":6,"step":3},{"day":30,"step":4},{"day":34,"step":5},
                {"day":50,"step":6},{"day":55,"step":9},{"day":60,"step":11},{"day":65,"step":12}]
money 72,465  deals 534  cultivation 207,164  realm 金丹后期  achievements 36

== Godot headless ==
GODOT TESTS PASS (898 checks)   ← 889 → 898，新增 9 项

== 一键回归 ==
ALL CHECKS PASSED
PARITY PASS ×4（money 72465 / 57555 / 106313 / 74943）
100d: story 12/18  money 72465  achievements 36
160d: story 18/18  realm15 day 138  money 106313  achievements 43
```

## 七、与方案的偏差

| 事项 | 方案 | 实际 |
|---|---|---|
| 保留金作用 | 作为补货预算上限 | **只提供计算能力，不介入预算** |
| 保留金数值 | 房租 + 工资，与 500 取较大 | 同方案（`restockReserveFloor: 500`） |
| 交付物 | 补货行为改变 | 补货行为**不变** + 断言锁死 |

## 八、待决策

| # | 事项 | 建议 |
|---|---|---|
| 1 | 100 天现金 72,465 仍低于 M12 目标 90,000 | M12-2-4（元婴金钱墙）是唯一剩余抓手；若仍不达标，需重新评估目标或调整经济参数（提高利润率而非压补货） |
| 2 | 保留金能力如何用 | 建议后续做成「现金低于房租 + 工资」的顶栏警示，而不是限制补货 |
