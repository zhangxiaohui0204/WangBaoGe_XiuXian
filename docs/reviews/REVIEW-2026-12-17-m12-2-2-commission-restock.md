# CodeReview：M12-2-2 委托备货与机器人接单策略

> 日期：2026-12-17 ｜ 批次：M12-2-2（含 M12-2-1 合并）｜ 方案：`docs/M12_PLAN.md` §4.2
> 结论：**允许合并**（无 critical / high；六维度总分 90/100）

## 一、审查范围

| 文件 | 变更 | 为什么改这里 |
|---|---|---|
| `code/scripts/systems/economy.gd` | 新增 `commission_needs` / `commission_restock_plan` / `can_fulfill_commission` | 委托备货的纯逻辑，双端同口径 |
| `code/web/game.mjs` | 新增 `commissionNeeds` / `commissionRestockPlan` / `canFulfillCommission` | 数值 oracle 必须与 GDScript 一致，否则 parity 失败 |
| `code/scripts/ui/shelf_panel.gd` | 进货页委托标记 `[委托 N]` + 「按委托备货」按钮 | M12-2-2 玩家侧交付物 |
| `code/tests/godot/sim_core.gd` | `_handle_commissions` 加可行性判断 + 按委托备货 | Godot 侧模拟器需与 oracle 同策略 |
| `code/tests/sim_full.mjs` | `handleCommissions` 同上 | Web 侧模拟器 |
| `code/tests/godot/test_runner.gd` | 新增 `_test_commission_restock`（14 项断言） | TDD |
| `code/tests/fixtures/parity_*.json` | 由 `parity_gen.mjs` 重新生成 | 数值变化后夹具必须重生成 |
| `docs/ROADMAP.md` / `docs/M12_PLAN.md` | 基线表更新、M12-2-1 实测结论、M12-2-2 实施说明 | DEV_CONVENTIONS §三.3 |

未改：`story.json`（M12-2-1 的降门槛改动经实测无效已回滚）；`rules.gd`（`commissionInterval` 保持 30 天）；`auction.gd`（委托刷新与交付逻辑不变）。

## 二、审查方法

1. **先诊断再实现**：用 `DEBUG_DAY` 逐日追踪第 6~65 天的 `sect.favor` / `commissionReward` / 进行中委托数，定位真实卡点。
2. **验证方案假设**：先按 D6 改 `story_4` 门槛 500→300 并实测，`STORY_TIMELINE` 一字未变，证伪后回滚。
3. TDD：写 `_test_commission_restock` 确认 RED（函数不存在）→ 实现 → GREEN。
4. Godot headless 全量测试（889 项）。
5. 一键回归 `run_all.ps1 -WithGodot`：`ALL CHECKS PASSED`，4 组 parity 零差异。
6. 人工走查 diff。

## 三、问题清单

| # | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| 1 | P1 | `game.mjs` `canFulfillCommission` | 首版误用 `Data.shopLevels`（mjs 无此全局），运行时会 `ReferenceError` | 改为显式传入 `shopLevels` 参数；`sim_full.mjs` 调用处同步 | ✅ 已修 |
| 2 | P1 | `sim_core.gd` `_handle_commissions` | 只改了 `sim_full.mjs`，Godot 侧模拟器仍无条件接单，导致 `godot sim_100` 时间线未变、parity 失败 | 同步加可行性判断 + 按委托备货 | ✅ 已修 |
| 3 | P2 | `run_all.ps1` 的 parity 步骤 | 首次运行失败：夹具在生成后未及时被 Godot 读取（缓存/时序），单独跑 `parity_check` 则通过 | 重跑一次即通过；属既有脚本时序问题，记录观察 | ⏸ 未修（既有问题） |
| 4 | P2 | `sim_full.mjs` `DEBUG_DAY` | 调试输出缺 `sectFavor` / `commissionReward` / 委托数，导致无法定位卡点 | 临时加入诊断后回滚（诊断完成后不需要） | ✅ 已回滚 |
| 5 | P3 | `commission_restock_plan` | 钱不够时的按比例补货 + 逐件补齐逻辑较复杂，但已有测试覆盖 | 保持现状，注释说明 | ⏸ 符合预期 |

## 四、已修明细

| # | 改前 | 改后 | 验证方式 |
|---|---|---|---|
| 1 | `capFor(state, Data.shopLevels ?? [])` | `canFulfillCommission(state, commission, goodsList, shopLevels)` 显式传参 | `run_all` 全绿，`commissionRestockPlan` 正常返回 |
| 2 | `sim_core.gd` 无条件 `accept_commission` | 加 `Economy.can_fulfill_commission` 判断 + `commission_restock_plan` 备货 | `godot sim_100` 时间线变为 `第 34 天 step 5`，与 Web oracle 完全一致，4 组 parity PASS |

## 五、未修理由

- #3：`run_all.ps1` 的 parity 时序问题在 M12-0 交付时即存在（夹具生成与读取的缓存时序），重跑即过；不属于本批范围，建议后续单独小批修复。
- #5：补货分配算法虽复杂但已被 14 项断言覆盖（空委托 / 单委托 / 已有库存 / 钱不够 / 多委托合并 / 可行性判断），保持现状。

## 六、验证证据

```
== M12-2-1 假设证伪 ==
改 story_4 门槛 500 → 300 后：
STORY_TIMELINE [{"day":1,"step":1},{"day":6,"step":3},{"day":60,"step":5},...]   ← 一字未变
已回滚。

== 根因诊断（DEBUG_DAY） ==
day 31: favor=5  commissionReward=0  active=2   ← 接单但交不出
day 38: favor=0  commissionReward=0  active=0   ← 全部逾期，好感扣光
day 60: favor=17 commissionReward=1800          ← 第二批才成功

== M12-2-2 修复后 ==
STORY_TIMELINE [{"day":1,"step":1},{"day":6,"step":3},{"day":30,"step":4},{"day":34,"step":5},
                {"day":50,"step":6},{"day":55,"step":9},{"day":60,"step":11},{"day":65,"step":12}]

== Godot headless ==
GODOT TESTS PASS (889 checks)   ← 875 → 889，新增 14 项

== 一键回归 ==
ALL CHECKS PASSED
PARITY PASS ×4（money 72465 / 57555 / 106313 / 74943，双端一致）
100d: story 12/18  realm15 day -  money 72465  achievements 36
160d: story 18/18  realm15 day 138  money 106313  achievements 43
```

## 七、与方案的偏差

1. **M12-2-1 未实施**：实测证伪后合并进 M12-2-2，`story.json` 与 `commissionInterval` 保持原值。
2. **机器人接单策略**：方案只说「模拟机器人同规则」，实际实现为「接单前判断可交付性」——这是解卡的关键，方案未预见。
3. **库存上限约束**：两个新函数都受 `cap_for` 限制，方案未提及。

## 八、待决策

| # | 事项 | 建议 |
|---|---|---|
| 1 | 100 天现金 72,465 仍低于目标 90,000 | M12-2-3（补货保留金）+ M12-2-4（元婴金钱墙）继续；本批已贡献 +14% |
| 2 | 100 天主线步数仍 12/18 | 第 65 天已达 12 步，后续卡在 `story_13` 起的元婴要求，属 M12-2-4 范围 |
| 3 | `run_all.ps1` parity 时序 | 建议单独小批修复（重跑一次即过的脆弱点） |
