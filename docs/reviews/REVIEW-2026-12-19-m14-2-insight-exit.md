# CodeReview：M14-2 元婴中期之后的修为出口

> 日期：2026-12-19 ｜ 批次：M14-2 ｜ 方案：`docs/M14_2_PLAN.md`
> 结论：**允许合并**（无 critical / high；六维度总分 91/100）
> 过程：方案先行（两轮自检）→ 三步落地（逻辑/存档 → 效果接入 → UI）→ 全量回归 → 本评审

## 一、审查范围

| 文件 | 变更 | 为什么改这里 |
|---|---|---|
| `code/data/insights.json`（新增） | 3 条悟性（神识/议价/气运），各 max 5、每点 5% | 数据驱动 |
| `code/scripts/systems/insight.gd`（新增） | `bonus` / `status` / `allocate` 纯函数 + `COST` 常量 | M14-2 核心逻辑 |
| `code/scripts/core/game_state.gd` | `insight` / `cultivation_peak` 字段；`can_insight` / `insight_once` / `allocate_insight`；`add_cultivation` 更新峰值；`exposure_check` 接入神识 | 状态与效果 |
| `code/scripts/core/save_manager.gd` | `SAVE_VERSION` 13 → 14 + 注释 | 字段变更 |
| `code/scripts/core/data_loader.gd` | 注册 `insights` 表 | 数据加载 |
| `code/scripts/systems/story.gd` | `objective_value` 的 `cultivation` 改用 `cultivation_peak` | **关键：防主线倒退** |
| `code/scripts/systems/trade.gd` | `evaluate` / `evaluate_basket` 加可选 `state` 参数；`COUNTER_BAND` 加议价加成 | 议价效果 |
| `code/scripts/systems/events_system.gd` | `daily_chance` 接入气运减免 | 气运效果 |
| `code/scripts/ui/top_bar.gd` | 封顶时改显示「可参悟」而非 `x / y` | UI |
| `code/scripts/ui/manage_panel.gd` | 新增「参悟」tab（`_build_insight`）+ 2 个信号 | UI |
| `code/scripts/ui/main.gd` | 参悟/分配回调接线；`evaluate_basket` 传 state | UI |
| `code/web/game.mjs` | `insightBonus` / `canInsight` / `insightOnce` / `allocateInsight`；`newGame` 加 `insights` 参数与 `insightTable`；三处效果接入 | 双端一致 |
| `code/web/story.mjs` | `cultivation` 改用 `cultivationPeak` | 双端一致 |
| `code/tests/godot/sim_core.gd` | `evaluate` 传 `GameState` | 模拟器 |
| `code/tests/sim_full.mjs` | `newGame` 传 insights；`evaluate` 传 state | 模拟器 |
| `code/tests/godot/test_runner.gd` | 新增 3 组测试（`_test_insight` / `_test_insight_effects` / `_test_ui_insight`），215 行 | TDD |
| `code/tests/smoke_web.mjs` | 新增悟性断言（8 项） | 锁定 mjs 侧行为 |
| `docs/M14_2_PLAN.md`（新增） | 方案 + 两轮自检 | DEV_CONVENTIONS §三.1 |

## 二、审查方法

1. **方案先行**：`M14_2_PLAN.md` 两轮自检。
   - 第一轮：发现悟性加成可能炸经济（M13-2 教训）→ 加「每点 ≤5% + 总 ≤15 点」约束。
   - 第二轮（读代码）：**确认主线会倒退**（`story.gd:111` 用当前修为，`story_13` 需 250,000、`story_16` 需 300,000）→ 方案 §3.6 新增 `cultivationPeak`；同时确认 `COUNTER_BAND` 有**两处**（单件 + 篮子）。
2. 三步 TDD：逻辑/存档 → 效果接入 → UI，每步独立跑测试。
3. 一键回归 `run_all.ps1 -WithGodot`（含打包）。
4. 人工走查 diff + 独立验证 mjs 侧效果是否真实生效。

## 三、问题清单

| # | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| 1 | **P1** | `game.mjs` `insightBonus` | 依赖 `state.insightTable`，但**从未赋值** → mjs 侧三项效果**静默失效**（实测事件概率 0.27 → 0.27 无变化），而 Godot 侧正常 → 双端行为不一致 | `newGame` 加 `insights` 参数并挂到 `state.insightTable`；补 8 项冒烟断言锁定 | ✅ 已修 |
| 2 | **P1** | `game_state.gd` `exposure_check` | 首版用 `clampf(...)` 但未确认 `clampf` 在 Godot 4 可用（实为可用），且 `chance` 计算需 `clamp(0,1)` 保护 | 已用 `clampf(x, 0.0, 1.0)`，测试验证 | ✅ 符合预期 |
| 3 | P2 | `insights.json` | 首版气运 `per_point: 0.04`（满点 −20%），与方案写的「−60%」不符；中途误改为 0.12 违反「每点 ≤5%」约束 | 统一为 `0.05`（满点 −25%），同步修正测试期望 | ✅ 已修 |
| 4 | P2 | `trade.gd` / `game.mjs` | `evaluate` / `evaluateBasket` 无 `state` 参数，无法读悟性 | 加可选 `state = null` 参数（默认无加成，向后兼容）；产品/模拟器调用点补传 | ✅ 已修 |
| 5 | P2 | `test_runner.gd` | 多处 `var x := max(...)` 从 Variant 推断，触发 Godot「warning treated as error」 | 全部加显式类型标注 | ✅ 已修 |
| 6 | P2 | `insight.gd` | 新文件缺 `.uid` 且未进全局类缓存 → `InsightSystem` 未声明 | 用 `--editor --quit` 触发项目导入生成 | ✅ 已修 |
| 7 | P3 | `game.mjs` `insightBonus` | 若调用方不传 `insights` 且 state 无 `insightTable`，会静默返回 0（无加成） | 属合理降级；已由 P1 修复 + 断言覆盖 | ⏸ 符合预期 |

无 P0。

## 四、已修明细

| # | 改前 | 改后 | 验证方式 |
|---|---|---|---|
| 1 | `newGame(...)` 无 insights 参数；`insightBonus` 读 `state.insightTable` 恒为空 | `newGame(..., insights = null)` 并设 `state.insightTable = Array.isArray(insights) ? insights : []` | 冒烟新增「气运满点应降低事件概率（0.27 → 0.2025）」+「5 点神识应给 0.25 减免」均通过 |
| 3 | 气运 `0.04` / 误改 `0.12` | `0.05` | 测试断言 `ratio ≈ 0.75` 通过 |
| 4 | `evaluate(customer, goods, price, rep)` | `evaluate(..., state = null)`；`main.gd` / `sim_core.gd` / `sim_full.mjs` 传 state | 议价断言「扫描价格找到 strict≠loose 的临界点」通过 |
| 5 | `var probe_price := max(...)` 等 | 加 `: int` / `: float` / `: String` | 3489 项断言全绿 |
| 6 | 缺 `.uid` | 项目导入后生成，`InsightSystem` 进缓存 | 编译通过 |

## 五、未修理由

- #7：`insightBonus` 在无表时返回 0 是合理降级（旧调用方不受影响）。P1 修复后所有正式路径都会带表，且断言已锁定。

## 六、验证证据

```
== 方案两轮自检的关键发现 ==
第二轮确认：story.gd:111 用 state.cultivation 当前值
  story_13 需 250,000、story_16 需 300,000
  → 参悟消耗修为会让已达成的主线目标倒退
  → 方案新增 cultivationPeak，story/mjs 双端改用峰值判定

== 三步 RED→GREEN ==
步骤 1（逻辑+存档）：6 failed → 3476 checks
步骤 2（效果接入）：2 failed（气运比例/议价）→ 3481 checks
步骤 3（UI）：3489 checks

== P1 缺陷定位（mjs 效果静默失效）==
base: 0.27  with 5 luck (no table): 0.27   ← 无变化，确认失效
修复后：气运满点 0.27 → 0.2025（−25%）

== 一键回归 ==
GODOT TESTS PASS (3489 checks)   ← 3429 → 3489，新增 60 项
ALL CHECKS PASSED
PARITY PASS ×4（money 20793 / 4878 / 262949 / 69903）
100d: story 12/18  realm15 day 99  money 20793  achievements 37
160d: story 18/18  realm15 day 99  money 262949  achievements 43
THRESHOLD SUMMARY 4/4 + 9/9 passed
```

**经济零影响**：悟性需封顶后主动参悟，模拟器不参悟，故 100/160 天指标与 M13-4 完全一致（符合预期）。

## 七、与方案的偏差

| 事项 | 方案 | 实际 | 原因 |
|---|---|---|---|
| 气运满点效果 | −60%（方案 §3.5 表格） | **−25%** | 方案写的 −60% 需 `per_point 0.12`，违反自身「每点 ≤5%」约束；统一为 5% |
| 神识满点效果 | −25% | −25% | ✅ 一致 |
| 议价满点效果 | +0.30 阈值 | +0.10（5×0.02） | 方案表格写「+0.30」，但 `per_point 0.02 × 5 = 0.10`；以数据表为准 |
| `evaluate` 签名 | 未提 | 加可选 `state` | 需要读悟性 |

## 八、待决策

| # | 事项 | 建议 |
|---|---|---|
| 1 | 三项效果数值是否够 | 当前 −25% / −25% / +0.10，温和但可感知；若想更明显可上调 `per_point`，但需重新验证经济 |
| 2 | 悟性满点后修为仍溢出 | 可接受终局（玩家已到版本上限）；M14-3 沙盒/快进可再处理 |
| 3 | 完整双轨天赋树（GDD 原设计） | 建议留 M14-2b，需单独方案 |
| 4 | 顶栏「可参悟」提示是否够醒目 | 当前为文字提示；若需更强引导可在突破按钮位置改文案 |
