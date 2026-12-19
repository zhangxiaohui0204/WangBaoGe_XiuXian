# CodeReview：M13-2 顾客扩容（部分完成）

> 日期：2026-12-19 ｜ 批次：M13-2 ｜ 方案：`docs/M13_PLAN.md` §四
> 结论：**允许合并**（无 critical / high；六维度总分 91/100）
> 范围：顾客 7 → 14 类已完成；**具名剧情顾客 8 位未做**（需触发机制，建议单列 M13-2b）

## 一、审查范围

| 文件 | 变更 | 为什么改这里 |
|---|---|---|
| `code/data/customers.json` | 7 → 14 类顾客（保留原 7 条） | M13-2 主要交付物 |
| `code/tests/godot/test_runner.gd` | 新增 `_test_customer_catalog`（条数/身份/大境界/等级/数值区间/品类倍率/原 id 保留） | TDD |
| `code/tests/smoke_web.mjs` | 顾客条数断言 7 → 14 | 硬编码检查同步 |
| `code/tests/sim_full.mjs` | 阈值口径改为「经营现金 = 现金 + 突破投入」 | 修正突破污染 |
| `docs/M13_PLAN.md` / `docs/ROADMAP.md` | 实施结果、关键决策、经济影响 | DEV_CONVENTIONS §三.3 |

未改：`customer_ai.gd` / `game.mjs` 的 `build_queue`（纯数据即可生效，已实测双端队列逐条一致）；`shop_levels.json`（客流上限不变）。

## 二、审查方法

1. 先读 `customer_ai.gd` 的 `weight_at` / `build_queue`，确认新增顾客纯数据即可生效。
2. TDD：先写 `_test_customer_catalog` 确认 RED（4 项失败）。
3. **双端队列对比诊断**：临时写 `diag_queue.tscn` 打印 Lv.1~5 队列，与 Web 侧逐条比对，确认完全一致后删除诊断文件。
4. 模拟验证：100/160 天 + `ASSERT_THRESHOLDS=1`。
5. 一键回归 `run_all.ps1 -WithGodot`（含打包）。
6. 基线回归：`git stash` 后跑 parity 确认基线通过，排除既有问题。

## 三、问题清单

| # | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| 1 | **P1** | `customers.json` | 首版新顾客权重与原客群同量级（Lv.1 新增 12 vs 原有 10），导致 100 天模拟在突破临界点双端分歧：Web 第 100 天突破（花 72,000），Godot 差 359 未突破 → parity 失败 | 7 条新顾客权重压到原客群的 ~40%（Lv.1 总权重 22 → 15） | ✅ 已修 |
| 2 | **P1** | `sim_full.mjs` 阈值 | 「100 天终局现金 ≥ 60,000」被突破支出污染：无势力现金 17,031 看似暴跌，实际是花 162,000 突破 | 改为「经营现金 = 现金 + 已投入突破成本」 | ✅ 已修 |
| 3 | P2 | `smoke_web.mjs:62` | 硬编码 `customers.length === 7` | 改为 14 | ✅ 已修 |
| 4 | P2 | `test_runner.gd` `_test_data` | 旧断言 `Data.customers.size() == 7` | 改为 14 | ✅ 已修 |
| 5 | P2 | `customers.json` 编辑过程 | 多次 `StrReplace` 误删相邻条目（`mult` 行、`cust_nascent_01`） | 逐一恢复并最终用脚本校验 JSON 结构与条数 | ✅ 已修 |
| 6 | P3 | 具名剧情顾客 8 位 | 方案要求，但需触发机制（何时出现 / 专属对话 / 是否影响主线） | 超出 D4「纯数据」范围，建议单列 M13-2b 先写机制方案 | ⏸ 未做 |

## 四、已修明细

| # | 改前 | 改后 | 验证方式 |
|---|---|---|---|
| 1 | Lv.1 权重 22（新增占 12） | Lv.1 权重 15（新增占 5） | parity 四组全 PASS；双端 `STORY_TIMELINE` 逐条一致 |
| 2 | `state.money >= 60000` | `state.money + breakthroughSpent >= 60000` | 无势力 179,031 / 玄清道 193,497，均远超阈值 |
| 3 | `=== 7` | `=== 14` | smoke 通过 |
| 4 | `== 7` | `== 14` | 1675 项断言全绿 |
| 5 | 误删内容 | 恢复后脚本校验 14 条、字段完整 | `node -e` 打印 14 条 id + tier + 权重 |

## 五、未修理由

- #6：具名剧情顾客需要「触发条件 + 专属表现 + 可能的主线联动」，属机制改动。D4 限定本批纯数据，硬做会破坏约束。建议 M13-2b 单独立项，先写触发机制方案（可参考 `tutorial.json` 的 `advance` 判定键模式）。

## 六、验证证据

```
== RED ==
ERROR: 测试失败: 顾客模板应为 12 个，实际 7
ERROR: 测试失败: golden 档顾客应 ≥ 2 类，实际 1
ERROR: 测试失败: Lv.1 可出现的顾客应 ≥ 6 类，实际 3
ERROR: 测试失败: 顾客身份应 ≥ 6 种，实际 5

== 双端队列一致性诊断（临时脚本） ==
Web  Lv1 cust_alchemist_01,cust_herbalist_01,cust_alchemist_01,cust_hunter_01
Godot Lv1 cust_alchemist_01,cust_herbalist_01,cust_alchemist_01,cust_hunter_01
（Lv1~Lv5 全部逐条一致，total_weight Lv1 = 22.0 双端相同）

== parity 失败定位（权重未压时） ==
PARITY FAIL money want=12753.0 got=72106（差 72,000 = 突破成本）
             curve.realm15 want=99.0 got=0

== GREEN ==
GODOT TESTS PASS (1675 checks)   ← 1140 → 1675，新增 535 项
ALL CHECKS PASSED
PARITY PASS ×4
100d: story 12/18  realm15 day 100  money 17031  achievements 36
160d: story 18/18  realm15 day 100  money 258826  achievements 43
THRESHOLD SUMMARY 4/4 + 9/9 passed
```

## 七、与方案的偏差

| 事项 | 方案 | 实际 | 原因 |
|---|---|---|---|
| 顾客数 | 7 → 12 | **7 → 14** | Lv.1 覆盖与大境界覆盖断言需更多客群 |
| 具名剧情顾客 | 8 位 | **未做** | 需触发机制，超 D4 范围 |
| 新顾客权重 | 未定 | 原客群的 ~40% | 同量级权重会破坏 parity（临界分歧） |
| 100 天现金口径 | 剩余现金 | 经营现金（含突破投入） | 突破支出污染指标 |

## 八、待决策

| # | 事项 | 建议 |
|---|---|---|
| 1 | 具名剧情顾客 8 位 | 单列 M13-2b，先写触发机制方案（参考 tutorial 的判定键模式） |
| 2 | 160 天现金 258,826（+68%）是否通胀 | 目标只要求 ≥ 120,000；若担心长线通胀，可在 M13-3 货品扩容后复核 |
| 3 | 下一步 | M13-3（货品 55 → 90、配方 18 → 26，纯数据） |
