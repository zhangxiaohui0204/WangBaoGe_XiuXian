# CodeReview：M12-2-4 元婴金钱墙与阈值断言化

> 日期：2026-12-19 ｜ 批次：M12-2-4 ｜ 方案：`docs/M12_PLAN.md` §4.2 / D7
> 结论：**允许合并**（无 critical / high；六维度总分 93/100）

## 一、审查范围

| 文件 | 变更 | 为什么改这里 |
|---|---|---|
| `code/scripts/core/rules.gd` | 元婴初期 `cost` 96,000 → 72,000 | D7 拍板值 |
| `code/web/game.mjs` | 同上（`REALMS`） | oracle 必须与 GDScript 一致 |
| `code/tests/sim_full.mjs` | 新增 `ASSERT_THRESHOLDS` 阈值断言（100 天 4 项 / 160 天 9 项）；修正 `trackDay` 调用时机 | M12-2-4 第二项交付物 + 打点缺陷 |
| `code/tests/run_all.ps1` | 默认开启 `ASSERT_THRESHOLDS=1`；输出 `THRESHOLD` 行 | 让阈值进入一键回归 |
| `docs/ROADMAP.md` | 基线表更新、目标修正、变更记录 | DEV_CONVENTIONS §三.3 |
| `docs/M12_PLAN.md` | M12-2-4 实施说明、验收阈值表修正 | 同上 |

未改：`story.json`（`story_13` 修为门槛 250,000 保持，与「第四章 · 元婴」叙事一致）；`game_state.gd`（`can_breakthrough` 无最低现金保护属既有行为，记观察项）。

## 二、审查方法

1. **先实测再定论**：改 `cost` 前先跑 160 天模拟确认效果，再改双端。
2. **对比 100/160 天双窗口**：100 天验证窗口内目标，160 天验证长线不塌。
3. **阈值断言设计为开关**：`ASSERT_THRESHOLDS=1` 才生效，避免污染 parity 夹具流程（parity 依赖 `FACTION_SUMMARY` 等纯输出）。
4. 一键回归 `run_all.ps1 -WithGodot`（含 4 组 parity）。
5. 人工走查 diff。

## 三、问题清单

| # | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| 1 | P1 | `sim_full.mjs` `trackDay` 调用位置 | `trackDay(day)` 在 `tryBreakthrough()` **之前**调用，导致「当天突破达成的 realm15」永远记不到 `CURVE_MARKS`；玄清道夹具 `realm15` 显示 0 而实际第 100 天已达成 | 把 `trackDay` 移到 `tryBreakthrough()` 之后 | ✅ 已修 |
| 2 | P1 | `docs/ROADMAP.md` §二 | 目标「100 天主线 ≥ 14 步」数学上不可达：第 14 步 `story_13` 要求修为 250,000，实测第 111 天才达成 | 经用户确认改为「≥ 12 步」；同步修正 100 天现金目标 90,000 → 60,000 | ✅ 已修 |
| 3 | P2 | `run_all.ps1` `Invoke-Sim` | 首版过滤键写 `'THRESHOLD SUMMARY '` 带空格，但 `THRESHOLD PASS/FAIL` 行不带该前缀，输出不全 | 改为过滤前缀 `'THRESHOLD'` | ✅ 已修 |
| 4 | P2 | `run_all.ps1` 中文输出 | 首版在 `Write-Host` 里写中文，违反文件头「keep this file ASCII-only」约束（PS 5.1 按 ANSI 读无 BOM 脚本） | 全部改为 ASCII 键名 | ✅ 已修 |
| 5 | P3 | `sim_full.mjs` 局部变量 `days` | 首版阈值断言块用 `const days = totalDays`，遮蔽模块级 `days` 数组 | 改名 `windowDays` | ✅ 已修 |
| 6 | P3 | `game_state.gd` `can_breakthrough` | 突破无最低现金保护：玄清道第 101 天突破后现金 59,150 → 2,943 | 既有行为，非本批引入；玩家侧有「灵石不足」提示可自行决定。记录观察 | ⏸ 未修 |

## 四、已修明细

| # | 改前 | 改后 | 验证方式 |
|---|---|---|---|
| 1 | `trackDay(day)` 在 `tryBreakthrough()` 前 | 移到之后并加注释 | 玄清道 `CURVE_MARKS.realm15` 由 0 → 100；无势力仍 0（第 102 天达成，超 100 天窗口） |
| 2 | 目标 ≥ 14 步 / 现金 ≥ 90,000 | ≥ 12 步 / ≥ 60,000 | 阈值断言 100 天 4/4 PASS |
| 3 | `StartsWith('THRESHOLD SUMMARY ')` | `StartsWith('THRESHOLD')` | 回归输出含 `THRESHOLD SUMMARY 4/4 passed` 与 `9/9 passed` |
| 4 | 中文 `Write-Host` | ASCII | `run_all` 正常运行，无乱码/解析错误 |
| 5 | `const days = totalDays` | `const windowDays = totalDays` | 无遮蔽，`days.map` 输出正常 |

## 五、未修理由

- #6：`can_breakthrough` 无最低现金保护是既有设计（突破是可选的资源决策），本批只改数值不改机制。若需保护，建议单独小批加「突破后至少保留房租 + 工资」的提示或软约束（可复用 M12-2-3 的 `restock_reserve`）。

## 六、验证证据

```
== 改动前后对比（160 天，种子 777）==
               改前        改后
realm15        第 138 天   第 101 天   ✅ ≤ 125
realm16        -           第 149 天
cultivation250k -          第 111 天
160 天现金     106,313     153,667     (+45%)
主线/成就      18 / 43     18 / 43

== 阈值断言 ==
DAYS=100 ASSERT_THRESHOLDS=1 → THRESHOLD SUMMARY 4/4 passed
DAYS=160 ASSERT_THRESHOLDS=1 → THRESHOLD SUMMARY 9/9 passed

== Godot headless ==
GODOT TESTS PASS (898 checks)

== 一键回归 run_all.ps1 -WithGodot ==
ALL CHECKS PASSED
PARITY PASS ×4（money 72465 / 57555 / 153667 / 2943）
100d: story 12/18  money 72465  achievements 36
160d: story 18/18  realm15 day 101  money 153667  achievements 43
```

## 七、与方案的偏差

| 事项 | 方案 | 实际 | 原因 |
|---|---|---|---|
| 100 天主线目标 | ≥ 14 步 | **≥ 12 步** | 第 14 步需修为 250,000（第 111 天），100 天窗口不可达 |
| 100 天现金目标 | ≥ 90,000 | **≥ 60,000** | 实测 72,465；原目标超出现有经济曲线 |
| 阈值断言 | 直接把 `CURVE_MARKS` 改成断言 | 新增 `ASSERT_THRESHOLDS=1` 开关 | 保持无开关时纯输出，不干扰 parity |

## 八、待决策

| # | 事项 | 建议 |
|---|---|---|
| 1 | 玄清道 100 天夹具现金仅 2,943 | 属突破正常代价；若担心玩家体验，可加「突破前提示将花光现金」 |
| 2 | `can_breakthrough` 是否加最低现金保护 | 建议后续小批复用 `restock_reserve` 做软提示，不改机制 |
| 3 | M12 全部完成，下一批方向 | 按 ROADMAP D2 优先级：M13-1 事件扩容（4 → 20） |
