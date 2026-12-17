# CodeReview：M12-1-2 / M12-1-3 新手引导逻辑与表现

> 日期：2026-12-17 ｜ 批次：M12-1-2 + M12-1-3 ｜ 方案：`docs/M12_PLAN.md` §三
> 结论：**允许合并**（无 critical / high；六维度总分 89/100）

## 一、审查范围

| 文件 | 变更 | 为什么改这里 |
|---|---|---|
| `code/scripts/systems/tutorial.gd`（新增） | 引导纯逻辑：触发判定、进度推导、门控、跳过、判定键、UI 动作上报 | M12-1-2 核心交付物 |
| `code/data/tutorial.json` | v1 → v2：`allow` 补全动作键 | 门控需要完整放行清单 |
| `code/scripts/core/game_state.gd` | `tutorial.marks` 字段 + 清洗；二周目新档默认跳过 | 状态字段与触发规则 |
| `code/scripts/ui/bottom_bar.gd` | 新增提示条 + 「跳过引导」按钮 + 信号 | M12-1-3 表现 |
| `code/scripts/ui/main.gd` | 挂接：引导同步、动作上报、门控、跳过回调 | M12-1-3 表现 |
| `code/tests/godot/test_runner.gd` | 新增 `_test_tutorial_flow`（44 项）与 `_test_ui_tutorial`（10 项） | TDD |
| `docs/ROADMAP.md` / `docs/M12_PLAN.md` | 状态回填与实施差异 | DEV_CONVENTIONS §三 |

未改：`game.mjs` / `parity_gen`（引导不碰数值，夹具零差异已复测）；`save_manager.gd` 版本号（v12→v13 属 M12-1-4）；`top_bar.gd`（顶栏高亮描边留后续）。

## 二、审查方法

1. TDD：先写 `_test_tutorial_flow` 并实跑确认 RED（`tutorial.gd` 缺失导致场景加载失败），逐步实现转 GREEN。
2. Godot headless 全量测试（862 项断言）。
3. 一键回归 `run_all.ps1 -WithGodot`：`ALL CHECKS PASSED`，4 组 parity 零差异，100/160 天指标与基线逐项一致。
4. 人工走查 diff（对照 M12_PLAN §3.2~3.5 与 DEV_CONVENTIONS §二）。

## 三、问题清单

| # | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| 1 | P1 | `tutorial.gd` `status` | 首版把判定键当「顺序蕴含」链式推导，导致招呼完客人（队列清空）后进度倒退 | 改为取「已达成判定键的最高步骤 + 1」 | ✅ 已修 |
| 2 | P1 | `tutorial.gd` `_state` | `_state` 未保留 `marks`，`status` 写回状态时会把已上报的 UI 标记抹掉 | `_state` 补 `marks` 默认值与类型守卫；新增回归断言 | ✅ 已修 |
| 3 | P1 | `tutorial.gd` `advance_met` | `basket_not_empty` / `story_panel_opened` 属 UI 运行时状态，无法从 `GameState` 反推（首版用 `byCategory` 近似，语义错误） | 引入 `note_action` 上报 + `state.tutorial.marks` 持久化 | ✅ 已修 |
| 4 | P2 | `main.gd` `_apply_tutorial_gate` | 首版用 `button_node.name` 比对高亮控件，Godot 内部节点名不可靠 | 改为显式三元组 `[控件, 动作, 高亮键]` 映射 | ✅ 已修 |
| 5 | P2 | `tutorial.gd` 注释 | 注释写「顺序蕴含」，与实现不符（DEV_CONVENTIONS §三.4 要求文档与实现一致） | 注释改为「取已达成键的最高步骤」 | ✅ 已修 |
| 6 | P2 | `main.gd` `_apply_tutorial_gate` | 首版全量置灰会卡死第 5、6 步（目标在顶栏，底栏全灰） | `allow` 列表补 `open_story` / `manage` 等必要动作；顶栏不门控 | ✅ 已修 |
| 7 | P3 | `tutorial.json` | `allow` 缺 `peddler` / `save` / `load` 等入口，引导期间行商与存读档被置灰 | 保留现状：行商非首日流程，存读档不在 `allow` 也不在门控清单内（不会被置灰） | ⏸ 符合预期 |
| 8 | P3 | `top_bar.gd` | 第 5、6 步的目标按钮无视觉描边，仅提示条文案 | 属纯视觉；留 M16 换肤或后续细化 | ⏸ 未修 |

## 四、已修明细

| # | 改前 | 改后 | 验证方式 |
|---|---|---|---|
| 1 | `_first_unmet_index` 顺序链式推导 | `_derived_step` 取已达成最高步骤 | 推进链 6 步断言全过；`柜台有客人应推进到挑货` 等 14 项由失败转通过 |
| 2 | `_state` 只保留 step/done/skipped | 补 `marks` 默认值与 `is Dictionary` 守卫 | 新增断言「status 不应清掉已上报的引导标记」通过 |
| 3 | `basket_not_empty` 用 `byCategory` 近似 | `note_action` 写入 `marks`，`advance_met` 优先读标记 | 存档往返断言（2 项）+ 推进链断言通过 |
| 4 | `highlight == String(button_node.name)` | 显式 `[控件, 动作, 高亮键]` 三元组 | UI 断言「第 1 步应置灰结账收店 / 应保持下一位客人可用」通过 |
| 5 | 注释「顺序蕴含」 | 注释「取已达成键的最高步骤」 | 走查 |
| 6 | 底栏全量置灰 | `allow` 补动作键，顶栏不门控 | 门控断言（4 项）+ UI 断言通过 |

## 五、未修理由

- #7：`save` / `load` 从未进入门控清单，引导期间仍可用，符合「不阻断老玩家操作」；`peddler` 置灰是有意为之（行商不属于首日 6 步流程）。
- #8：顶栏描边属纯视觉增强，M12-1-3 的验收只要求「高亮 + 置灰」，当前用提示条文案 + 按钮可用性满足；描边与 M16 换肤一并做更省事。

## 六、验证证据

```
== RED（实现前） ==
SCRIPT ERROR: Failed to load script "res://tests/godot/test_runner.gd"
（preload res://scripts/systems/tutorial.gd 不存在，场景无法加载）

== 过程 ==
GODOT TESTS FAIL (14 failed / 834 passed)   ← 顺序蕴含推导错误
GODOT TESTS FAIL (12 failed / 836 passed)   ← 改为取最高步骤
GODOT TESTS FAIL (2 failed / 849 passed)    ← marks 往返测试顺序错误

== GREEN ==
GODOT TESTS PASS (851 checks)   ← 逻辑完成
GODOT TESTS PASS (861 checks)   ← 接入 UI
GODOT TESTS PASS (862 checks)   ← 评审修正后

== 一键回归 run_all.ps1 -WithGodot ==
ALL CHECKS PASSED
PARITY PASS ×4（money 63744 / 63069 / 91301 / 64577，与 M12-1-1 基线完全一致）
100d: story 12/18  money 63744  achievements 35
160d: story 18/18  realm15 day 139  money 91301  achievements 42
```

> 引导不送数值，因此 parity 与模拟指标必须零变化——实测确认。

## 七、与方案的偏差（已回填 `M12_PLAN.md` §八）

1. **判定键来源**：UI 侧状态（篮子 / 主线弹窗）改用 `note_action` 上报写入 `state.tutorial.marks`，而非从状态反推。
2. **步数推导**：取「已达成判定键的最高步骤 + 1」，不是顺序蕴含链。
3. **门控粒度**：底栏按 `allow` 门控，顶栏与货架不门控（否则第 5、6 步卡死）。
4. **表现位置**：底栏上方提示条 + 跳过按钮，不新增面板。
5. **数据表版本**：`tutorial.json` v1 → v2（补 `allow` 动作键）。

## 八、待决策

| # | 事项 | 建议 |
|---|---|---|
| 1 | 顶栏高亮描边（第 5、6 步）是否现在补 | 建议并入 M16 换肤，避免二次改 UI |
| 2 | `SAVE_VERSION` 是否随本批升到 13 | 建议留 M12-1-4：缺字段容错已就位，旧档读入安全，无需紧急升版 |
