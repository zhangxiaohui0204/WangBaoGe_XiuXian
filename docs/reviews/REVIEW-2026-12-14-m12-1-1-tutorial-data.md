# CodeReview：M12-1-1 新手引导数据表与状态字段

> 日期：2026-12-14 ｜ 批次：M12-1-1 ｜ 方案：`docs/M12_PLAN.md` §三
> 结论：**允许合并**（无 critical / high；六维度总分 93/100）

## 一、审查范围

| 文件 | 变更 | 为什么只改这里 |
|---|---|---|
| `code/data/tutorial.json`（新增） | 6 步引导数据表 | 本批核心交付物 |
| `code/scripts/core/data_loader.gd` | 注册 `tutorial` 表（路径 / 变量 / reload） | 数据表必须经统一加载器 |
| `code/scripts/core/game_state.gd` | `tutorial` 状态字段：默认值、`to_dict`、`from_payload` 容错读取、`_sanitize_tutorial`、`_to_bool` | 「状态字段」本批范围 |
| `code/tests/godot/test_runner.gd` | 新增 `_test_tutorial`（60 项断言）并挂入 `_ready` | TDD 先行 |
| `README.md` / `code/README.md` | 数据表计数 23 → 24 | 文档一致性 |
| `docs/ROADMAP.md` / `docs/M12_PLAN.md` | 状态回填与实施差异说明 | DEV_CONVENTIONS §三 |

未改：`game.mjs` 等 Web oracle（M15 归一后引导仅 GDScript，方案 §三已取消 Web 侧）；`save_manager.gd` 版本号（v12→v13 属 M12-1-4）；Web 冒烟与 parity 夹具（无数值变化，复跑结果与基线一致）。

## 二、审查方法

1. TDD：先写 `_test_tutorial` 并实跑确认 RED（`Data.tutorial` 不存在导致断言失败），再实现转 GREEN。
2. Godot headless 全量测试（808 项断言）。
3. 一键回归 `run_all.ps1 -WithGodot`：node --check 12 文件、Web 冒烟、sim 100/160 天、Web 导出 + exe 打包、Godot 测试、4 组 parity——`ALL CHECKS PASSED`。
4. 人工走查 diff（对照 M12_PLAN §3.1~3.5 与 DEV_CONVENTIONS §二）。

## 三、问题清单

| # | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| 1 | P1 | `game_state.gd` `_sanitize_tutorial` | `bool(String)` 在 Godot 4 非法（`Nonexistent 'bool' constructor`），脏值清洗运行时报错 | 新增 `_to_bool` 按 bool / 非零数 / 非空串归一 | ✅ 已修 |
| 2 | P2 | `game_state.gd` `_sanitize_tutorial` | 步数上限硬编码 `6`，违反 DEV_CONVENTIONS §二.1（数值不写进脚本常量） | 改为从 `Data.tutorial.steps.size()` 派生（`Data` autoload 先于 `GameState`，运行时引用安全） | ✅ 已修 |
| 3 | P3 | `test_runner.gd` `_test_tutorial` | 数据表畸形时直接索引 `steps[5]` 会脚本报错并中断后续断言 | 加 `is_empty / size / is Dictionary` 守卫 | ✅ 已修 |
| 4 | P3 | `code/tests/run_all.ps1` | 本机 shell 带 `FORCE_COLOR` 时 node 在 stderr 打警告，PS 5.1 `ErrorActionPreference=Stop` 会误判步骤失败 | 与本批无关，记录为观察项（建议后续在脚本内清理 stderr 噪音） | ⏸ 未修 |

## 四、已修明细

| # | 改前 | 改后 | 验证方式 |
|---|---|---|---|
| 1 | `var done := bool(raw.get("done", false))` | `var done := _to_bool(raw.get("done", false))` + `_to_bool` 归一函数 | 脏数据用例 `{"step":99,"done":"yes","skipped":2}` 由 3 项失败转为通过；headless 808 项全绿 |
| 2 | `clampi(..., 0, 6)`、缺字段默认 `step:6` | `max_step := maxi(int(Data.tutorial.steps.size()), 1)` 派生 | 既有断言（夹取到 6）继续通过，行为不变 |
| 3 | `steps[5]` 无守卫直接索引 | `is_empty` / `size() >= 6` / `is Dictionary` 三重守卫 | 人造畸形数据场景不再中断（守卫逻辑走查） |

## 五、未修理由

- 问题 #4：`run_all.ps1` 属 M12-0 交付物，本批不该顺手改脚本（一次提交只做一件事）；且仅在带 `FORCE_COLOR` 的非常规环境下触发。建议 M12-1-2 前单独小批修复。

## 六、验证证据

```
== RED（实现前） ==
SCRIPT ERROR: Invalid access to property or key 'tutorial' on a base object of type 'Node (data_loader.gd)'.
GODOT TESTS PASS (748 checks)   ← 旧断言不受影响

== GREEN（实现后） ==
GODOT TESTS PASS (808 checks)

== 一键回归 run_all.ps1 -WithGodot ==
checked 12 .mjs files / 冒烟测试通过 / sim 100 & 160 通过
== godot test_scene == GODOT TESTS PASS (808 checks)
PARITY PASS ×4（parity_100_seed777 / parity_100_seed4242 / parity_100_seed777_faction_immortal / parity_160_seed777）
指标与基线一致：100d story 12/18 money 63744 achievements 35；160d story 18/18 realm15 day139 money 91301 achievements 42
ALL CHECKS PASSED
```

## 七、与方案的偏差（已回填 `M12_PLAN.md` §八）

1. `highlight` / `allow` 采用 Godot 控件名 / 动作键（`btn_next`、`next_customer`），弃用方案示例中的 Web 风格 id——M15-C3 后 Web UI 已下线。
2. 「旧档缺字段默认已引导」的序列化容错在本批落地，M12-1-4 剩 `SAVE_VERSION` 12→13 与迁移用例。
3. 「二周目新档默认跳过」留 M12-1-2（属触发逻辑，本批无测试可驱动，不做无测试的代码）。

## 八、待决策

无。`run_all.ps1` stderr 脆弱点（问题 #4）如需修复请示下。
