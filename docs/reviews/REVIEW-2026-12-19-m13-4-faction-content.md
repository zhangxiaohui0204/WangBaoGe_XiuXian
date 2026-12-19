# CodeReview：M13-4 势力专属客群、配方与拍卖委托

> 日期：2026-12-19 ｜ 批次：M13-4 ｜ 方案：`docs/M13_4_PLAN.md`
> 结论：**允许合并**（无 critical / high；六维度总分 90/100）
> 过程：方案先行（两轮自检）→ 四个子项 TDD 落地 → 全量回归 → 本评审

## 一、审查范围

| 文件 | 变更 | 为什么改这里 |
|---|---|---|
| `code/scripts/systems/customer_ai.gd` | `weight_at` / `crowd_mix` 加 `faction_id`；`build_queue` 加 `faction_id` 参数（两处 `weight_at` 同参数） | M13-4-1 顾客势力权重 |
| `code/scripts/systems/economy.gd` | 新增 `recipe_allowed` | M13-4-2 配方势力过滤 |
| `code/scripts/ui/manage_panel.gd` | `_recipes_for` 加 `recipe_allowed` 过滤 | M13-4-2 只在展示处过滤 |
| `code/scripts/systems/events_system.gd` | `roll_daily` 池筛选加 `faction_allows` + 空池兜底 | M13-4-4 事件势力变体 |
| `code/scripts/ui/main.gd` | 两处 `build_queue` 调用传 `GameState.faction_id()` | M13-4-1 接线 |
| `code/web/game.mjs` | `weightAt` / `factionMultiplier` / `buildQueue` / `crowdMix` / `recipeAllowed` 同步；**`refreshCommissions` 补货品可用性过滤** | 双端一致 + 修缺陷 |
| `code/tests/godot/sim_core.gd` | `build_queue` 传道途；炼制候选加 `recipe_allowed` | 模拟器对齐 |
| `code/tests/sim_full.mjs` | `buildQueue` 传道途；炼制候选加 `recipeAllowed`；`refreshCommissions` 传货品 | 同上 |
| `code/data/customers.json` | 9 条加 `faction_weights`（乘数 0.6~1.9） | M13-4-1 |
| `code/data/recipes.json` | 26 → 32（每条道途 +2 专属，输入只用共享货） | M13-4-2 |
| `code/data/auctions.json` | 8 → 11（每条道途 +1，`goodsId` 指向专属货） | M13-4-3 纯数据 |
| `code/data/commissions.json` | 5 → 8（每条道途 +1，`need` 含专属货；专属权重 1） | M13-4-3 纯数据 |
| `code/data/events.json` | 21 → 24（每条道途 +1，权重 2） | M13-4-4 |
| `code/tests/godot/test_runner.gd` | 新增 3 组测试（顾客权重 / 配方 / 拍品委托 / 事件），共 254 行 | TDD |
| `code/tests/smoke_web.mjs` | 3 处硬编码同步（配方 32 / 事件 24 / `refreshCommissions` 传参） | 硬编码检查 |
| `docs/M13_4_PLAN.md`（新增） | 方案 + 两轮自检 | DEV_CONVENTIONS §三.1 |

## 二、审查方法

1. **方案先行**：写 `M13_4_PLAN.md`，第一轮自检发现「势力权重可能炸经济」（M13-2 教训）。
2. **第二轮自检（读代码验证假设）**：
   - 发现 `refresh_auctions` / `refresh_commissions` 已调用 `Economy.is_available`（含 `faction_allows`）→ M13-4-3 降级为纯数据，代码量从 ~70 行降到 ~49 行。
   - 发现 `build_queue` 里 `total_weight` 与循环内 `weight_at` 是**两处调用**，必须传同一 `faction_id`，否则轮盘赌偏移 → 写入方案并在实现时遵守。
   - 发现配方若在 `advance_production` 处过滤会导致老存档炼制中断 → 只在展示处过滤。
3. 四个子项各自 TDD（RED → GREEN）。
4. 多 seed 模拟验证（777 / 4242 / 999）。
5. 一键回归 `run_all.ps1 -WithGodot`（含打包）。
6. 人工走查 diff。

## 三、问题清单

| # | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| 1 | **P1** | `game.mjs` `refreshCommissions` | **双端不一致（既有缺陷被本批暴露）**：GDScript 侧按 `is_available` 过滤委托所需货品，mjs 侧只按 `min_shop_level` 过滤 → 无势力时会抽到血河道专属委托，导致委托收益从 6200 掉到 2100、主线只到 9 步 | mjs 补货品可用性过滤（新增可选 `goodsList` 参数），两处调用点传 `goods` | ✅ 已修 |
| 2 | **P1** | `commissions.json` | 专属委托权重 2 稀释了通用委托，导致委托收益不足（3500 < 4000 阈值） | 专属委托权重降到 1（通用保持原值） | ✅ 已修 |
| 3 | P2 | `build_queue` | 首版误用不存在的 `state_faction_id()`；`build_queue` 没有 `state` 参数 | 改为新增可选参数 `faction_id: String = ""`，由调用方传 `GameState.faction_id()` | ✅ 已修 |
| 4 | P2 | `test_runner.gd` | 首版测试调 `build_queue` 没传 `faction_id`，导致「客群构成应不同」断言失败 | 测试改为传道途参数 | ✅ 已修 |
| 5 | P2 | `smoke_web.mjs` | 3 处硬编码（配方 26 / 事件 21 / `refreshCommissions` 三参调用） | 全部同步 | ✅ 已修 |
| 6 | P3 | `customer_ai.gd` `crowd_mix` / `game.mjs` `crowdMix` | 加了 `faction_id` 参数，但**产品 UI 无调用点**（M15 归一后遗留死代码） | 参数无害；删除属独立清理批次，本批不动 | ⏸ 已记录 |

无 P0。

## 四、已修明细

| # | 改前 | 改后 | 验证方式 |
|---|---|---|---|
| 1 | mjs `refreshCommissions` 只按等级过滤 | 加 `goodsList` 参数 + `isAvailable` 过滤；`sim_full.mjs` / `smoke_web.mjs` 传 `goods` | 委托收益 2100 → 6200（seed 777）；三 seed 均 ≥ 4100；100 天阈值 4/4 |
| 2 | 专属委托 `weight: 2` | `weight: 1` | 委托收益达标 |
| 3 | `var faction_id := String(state_faction_id())`（未定义函数） | `build_queue(..., faction_id: String = "")` 可选参数 | 编译通过；3231 项断言绿 |
| 4 | 测试 `build_queue(day, seed, 1, levels)` | `build_queue(day, seed, 1, levels, 0, {}, 0.0, 0, faction_id)` | 「客群构成应不同」等 5 项断言转绿 |
| 5 | 配方 26 / 事件 21 | 32 / 24 | smoke 通过 |

## 五、未修理由

- #6：`crowd_mix` / `crowdMix` 在产品代码中无调用点（`code/scripts/ui/` 全目录搜索无 `crowd`）。加参数不引入风险，但清理死代码应单独立项（避免与功能批次混在一起）。

## 六、验证证据

```
== 四个子项 RED ==
M13-4-1: 应至少 6 条顾客带势力权重，实际 0 / 三道途客群构成应不同（6 failed）
M13-4-2: Static function "recipe_allowed()" not found（Parse Error）
M13-4-3: faction_immortal 应有 ≥1 个专属拍品，实际 0（6 failed）
M13-4-4: 事件应为 24 条，实际 21（4 failed）

== P1 缺陷定位过程 ==
无势力时抽到 comm_demon_material（血河道专属）：
  offers: comm_talisman,comm_demon_material
移除专属委托后委托收益恢复 6200 → 确认根因是 mjs 缺货品可用性过滤
修复后：commissionReward 2100 → 6200

== GREEN ==
GODOT TESTS PASS (3429 checks)   ← 3038 → 3429，新增 391 项
ALL CHECKS PASSED
PARITY PASS ×4（money 20793 / 4878 / 262949 / 69903）
100d: story 12/18  realm15 day 99  money 20793  achievements 37
160d: story 18/18  realm15 day 99  money 262949  achievements 43
THRESHOLD SUMMARY 4/4 + 9/9 passed

== 势力差异实测（玄清道 100 天） ==
parity_100_seed777_faction_immortal: money 2943 → 69903（+2276%）
（专属委托/拍品/配方带来实质收益差异）
```

## 七、与方案的偏差

| 事项 | 方案 | 实际 | 原因 |
|---|---|---|---|
| 拍品/委托实现 | 加 `factions` 字段 + 改代码 | **纯数据**（指向专属货即自动过滤） | 第二轮自检发现 `is_available` 已含势力过滤 |
| 代码量 | GDScript ~35 + mjs ~35 | GDScript ~24 + mjs ~61（含缺陷修复） | 拍品委托省了，但补了 mjs 缺陷 |
| 顾客权重调用 | 未明确 | 新增可选参数 `faction_id` | `build_queue` 无 `state` 参数 |

## 八、待决策

| # | 事项 | 建议 |
|---|---|---|
| 1 | `crowd_mix` / `crowdMix` 死代码 | 单独立清理批次删除（含其他 M15 遗留） |
| 2 | 具名剧情顾客 8 位（M13-2 遗留） | 单列 M13-2b，需触发机制方案 |
| 3 | M13 全部完成后的下一步 | 按 ROADMAP D2：M14-1 音频 / M14-2 修为出口 / M14-4 发布工程 |
