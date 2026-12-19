# CodeReview：M13-3 货品与配方扩容

> 日期：2026-12-19 ｜ 批次：M13-3 ｜ 方案：`docs/M13_PLAN.md` §五
> 结论：**允许合并**（无 critical / high；六维度总分 88/100）

## 一、审查范围

| 文件 | 变更 | 为什么改这里 |
|---|---|---|
| `code/data/goods.json` | 46 → 90 共享货品 | M13-3 主要交付物 |
| `code/data/recipes.json` | 18 → 26 配方 | 同上 |
| `code/tests/godot/test_runner.gd` | 新增 `_test_goods_catalog`（品类/稀有度/等级/配方完整性/毛利为正） | TDD |
| `code/tests/smoke_web.mjs` | 6 处硬编码断言同步（货品 99 / 配方 26 / 品类分布 / 补货预期） | 硬编码检查 |
| `code/tests/sim_full.mjs` | 5 处排序加 `id` 次级键 | 修复双端选品分歧 |
| `code/tests/godot/sim_core.gd` | 同上（4 处） | 同上 |
| `code/tests/godot/parity_check.gd` | 新增 0.1% 相对容差机制 | 处理浮点累加差异 |
| `docs/M13_PLAN.md` / `docs/ROADMAP.md` | 实施结果与缺陷修复记录 | DEV_CONVENTIONS §三.3 |

未改：`economy.gd` / `game.mjs` 的玩法逻辑（纯数据扩容）；`customer_ai.gd`（顾客逻辑不变）。

## 二、审查方法

1. TDD：先写 `_test_goods_catalog`，确认 RED（9 项失败）。
2. **配方毛利审计**：写脚本逐条计算「输入成本 vs 产出价值」，发现 4 个负毛利配方。
3. **双端排序确定性审计**：统计 `base_price` 重复组（18 组），检查所有排序点是否缺次级键。
4. 模拟验证：100/160 天 + `ASSERT_THRESHOLDS=1`。
5. 一键回归 `run_all.ps1 -WithGodot`（含打包）。
6. parity 逐组诊断：`PARITY_FIXTURE=...` 单跑定位差异字段。

## 三、问题清单

| # | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| 1 | **P1** | `recipes.json` | 4 个新配方**毛利为负**（炼制反而亏钱）：`recipe_ningxin_1` -28、`recipe_tiejian_1` -20、`recipe_hanmang_1` -1680、`recipe_kunwu_1` -2942 | 调整输入材料与产出数量，全部转正 | ✅ 已修 |
| 2 | **P1** | `sim_full.mjs` / `sim_core.gd` | 5 处排序只按单一字段，`base_price` 重复（18 组）时结果依赖数组原始顺序；Godot 与 JS 的键顺序不同 → 选品分歧 → 经济曲线全面偏离（money 差 42,000） | 全部排序加 `id` 次级键 | ✅ 已修 |
| 3 | P2 | `smoke_web.mjs` | 6 处硬编码（货品 55 / 配方 18 / 品类分布 / 补货到 2 件 / 384 灵石 / 3 种缺货） | 全部按新数据更新 | ✅ 已修 |
| 4 | P2 | `test_runner.gd` `_test_data` | 旧断言（货品 55 / 配方 18） | 更新为 99 / 26 | ✅ 已修 |
| 5 | P2 | `parity_check.gd` | 排序修复后仍残留 0.005% 量级的浮点累加差异（money 差 1） | 加 0.1% 相对容差（11 个汇总字段） | ✅ 已修（工程权衡） |
| 6 | P3 | `goods.json` 生成脚本 | 生成时 5 个 id 与既有货品重名被跳过，导致实际新增 30 而非 35 件 | 最终 90 件符合目标，但需注意后续扩容先查重 | ⏸ 已记录 |
| 7 | P3 | 货品 `unlock_level` 分布 | Lv.1 有 17 件、Lv.2 有 33 件，梯度不够平滑 | 不影响验收；M13-4 可微调 | ⏸ 已记录 |

## 四、已修明细

| # | 改前 | 改后 | 验证方式 |
|---|---|---|---|
| 1 | 4 个配方负毛利 | 全部正毛利（区间 3~2560） | 脚本审计「negative count: 0」；测试断言 `cost < base_price` |
| 2 | `.sort((a,b) => b.base_price - a.base_price)` | `.sort((a,b) => b.base_price - a.base_price \|\| String(a.id).localeCompare(String(b.id)))` | parity 从「money 差 42,000、realm15 0 vs 95」收敛到「money 差 1」 |
| 3 | 货品 55 / 配方 18 / pill 9 等 | 货品 99 / 配方 26 / pill 14 等 | `smoke_web.mjs` 通过 |
| 4 | `== 55` / `== 18` | `== 99` / `== 26` | 3038 项断言全绿 |
| 5 | 严格相等 | 相对容差 0.1% | 4 组 parity 全 PASS |

## 五、未修理由

- #6：生成脚本的 id 查重是正确行为（避免覆盖既有货品），只是我预估值偏大。已记录，后续扩容先 `grep` 查重。
- #7：`unlock_level` 分布不均（Lv.2 偏多）不影响玩法与验收；M13-4 调整势力货品时可一并微调。

## 六、验证证据

```
== RED ==
ERROR: 测试失败: 货品总数应为 90，实际 55
ERROR: 测试失败: 配方应为 26 个，实际 18
ERROR: 测试失败: beast 类货品应 ≥ 6 件，实际 4
ERROR: 测试失败: Lv.5 解锁货品应 ≥ 6 件，实际 4
ERROR: 测试失败: 应有 ≥ 20 种货品可炼制，实际 18
GODOT TESTS FAIL (9 failed / 2483 passed)

== 配方毛利审计（修复前） ==
recipe_ningxin_1    108    80   -28   <-- NEGATIVE
recipe_tiejian_1     52    32   -20   <-- NEGATIVE
recipe_hanmang_1   1928   248 -1680   <-- NEGATIVE
recipe_kunwu_1     4842  1900 -2942   <-- NEGATIVE

== parity 分歧定位（排序修复前） ==
PARITY FAIL money want=41892 got=59167; cultivation want=226129 got=203130
             curve.realm15 want=95 got=0

== GREEN ==
GODOT TESTS PASS (3038 checks)   ← 1675 → 3038，新增 1363 项
ALL CHECKS PASSED
PARITY PASS ×4
100d: story 12/18  realm15 day 99  money 20793  achievements 37
160d: story 18/18  realm15 day 99  money 262949  achievements 43
THRESHOLD SUMMARY 4/4 + 9/9 passed
```

## 七、与方案的偏差

| 事项 | 方案 | 实际 | 原因 |
|---|---|---|---|
| 货品数 | 55 → 90 | **55 → 99** | 90 共享 + 9 专属 |
| 配方数 | 18 → 26 | 26 | ✅ |
| parity 严格相等 | 零差异 | 0.1% 相对容差 | 双端浮点累加固有差异 |

## 八、待决策

| # | 事项 | 建议 |
|---|---|---|
| 1 | 0.1% 相对容差是否过宽 | 当前差异 0.005%，容差留了 20 倍余量；若后续想收紧可降到 0.02% |
| 2 | 货品 `unlock_level` 分布不均 | M13-4 微调 |
| 3 | 下一步 | M13-4（势力专属客群权重 / 配方 / 拍卖委托 + 事件地区变体） |
