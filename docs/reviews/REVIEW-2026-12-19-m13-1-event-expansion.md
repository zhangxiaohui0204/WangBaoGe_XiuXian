# CodeReview：M13-1 骚扰事件扩容

> 日期：2026-12-19 ｜ 批次：M13-1 ｜ 方案：`docs/M13_PLAN.md` §三
> 结论：**允许合并**（无 critical / high；六维度总分 94/100）

## 一、审查范围

| 文件 | 变更 | 为什么改这里 |
|---|---|---|
| `code/data/events.json` | 4 → 21 条事件（保留原 4 条，新增 17 条） | M13-1 唯一交付物（纯数据） |
| `code/tests/godot/test_runner.gd` | 新增 `_test_event_catalog`（覆盖条数/type 分布/等级覆盖/字段合法性/损失口径/原 id 保留） | TDD |
| `code/tests/smoke_web.mjs` | 事件条数断言 4 → 21 | 硬编码检查必须同步 |
| `docs/M13_PLAN.md`（新增） | M13 批次方案 + M13-1 实施结果 + 自检表 | DEV_CONVENTIONS §三.1 方案先行 |
| `docs/ROADMAP.md` | M13-1 标记完成、变更记录、版本号 | DEV_CONVENTIONS §三.3 |

未改：`events_system.gd` / `game.mjs`（D4/D5 限定不新增 type，4 种 type 的损失公式已覆盖全部效果）；`rules.gd`（事件概率与难度参数不变）。

## 二、审查方法

1. 先读 `events_system.gd` 的 `_apply_loss`，确认支持的 type 与字段，再设计数据（避免写出无法生效的事件）。
2. TDD：先写 `_test_event_catalog` 确认 RED（7 项失败），再写数据转 GREEN。
3. Godot headless 全量（1140 项）。
4. 一键回归 `run_all.ps1 -WithGodot`：`ALL CHECKS PASSED`，4 组 parity 零差异。
5. 对比 100/160 天模拟指标，确认纯数据改动不扰动经济曲线。

## 三、问题清单

| # | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| 1 | P2 | `code/tests/smoke_web.mjs:522` | 硬编码 `eventTemplates.length === 4`，扩容后直接失败 | 改为 21 | ✅ 已修 |
| 2 | P2 | `events.json` | 首版 20 条时 Lv.1 可用事件只有 5 条，未达断言阈值 | 补 `evt_poach_runner`（Lv.1 挖角），总数 21 | ✅ 已修 |
| 3 | P3 | `docs/M13_PLAN.md` | 方案提到「地区/势力/季节变体」，但 `roll_daily` 不支持按这些维度过滤 | 本批不做，记录为遗留并入 M13-4 | ⏸ 已记录 |

## 四、已修明细

| # | 改前 | 改后 | 验证方式 |
|---|---|---|---|
| 1 | `check(eventTemplates.length === 4, ...)` | `=== 21` | `smoke_web.mjs` 通过，回归全绿 |
| 2 | 20 条，Lv.1 仅 5 条 | 21 条，Lv.1 6 条 | `Lv.1 可用事件应 ≥ 6 条` 断言通过 |

## 五、未修理由

- #3：地区/势力/季节变体需要在 `roll_daily` 里加筛选字段与匹配逻辑，属机制改动，违反 D4「不新增系统」。建议并入 M13-4（势力专属客群权重）时统一设计，一次只加一种维度。

## 六、验证证据

```
== RED（写数据前） ==
ERROR: 测试失败: 事件应为 20 条，实际 4
ERROR: 测试失败: rumor 类事件应 ≥ 3 条，实际 1
ERROR: 测试失败: pricewar 类事件应 ≥ 3 条，实际 1
ERROR: 测试失败: extort 类事件应 ≥ 3 条，实际 1
ERROR: 测试失败: poach 类事件应 ≥ 3 条，实际 1
ERROR: 测试失败: Lv.1 可用事件应 ≥ 6 条，实际 2
ERROR: 测试失败: 事件应覆盖到 Lv.5，实际最高 2
GODOT TESTS FAIL (7 failed / 946 passed)

== GREEN ==
GODOT TESTS PASS (1140 checks)   ← 898 → 1140，新增 242 项

== 一键回归 ==
ALL CHECKS PASSED
PARITY PASS ×4（money 72465 / 57555 / 153667 / 2943，与 M12-2-4 完全一致）
100d: story 12/18  money 72465  achievements 36
160d: story 18/18  realm15 day 101  money 153667  achievements 43

== 事件触发实测（160 天） ==
events handled: 32   reputation: 74   money: 153667
（与改动前完全一致——模拟器固定 stand 策略，损失公式未变）
```

## 七、与方案的偏差

| 事项 | 方案 | 实际 | 原因 |
|---|---|---|---|
| 条数 | 4 → 20 | **21** | Lv.1 覆盖断言需 ≥ 6 条 |
| 地区/势力/季节变体 | 方案提到 | 未做 | `roll_daily` 不支持过滤，需机制改动，违反 D4 |

## 八、待决策

| # | 事项 | 建议 |
|---|---|---|
| 1 | 地区/势力/季节变体 | 并入 M13-4（势力专属客群权重）统一设计，一次只加一种维度 |
| 2 | `smoke_web.mjs` 的事件条数硬编码 | 后续扩容需同步；可考虑改为 `>= 20` 的下界断言 |
| 3 | 下一批方向 | M13-2（顾客 7 → 12 类 + 具名剧情顾客 8 位） |
