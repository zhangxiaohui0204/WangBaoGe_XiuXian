# CodeReview · Godot G0（基础设施 + UI 拆分）

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-06 |
| 审查对象 | `scripts/core/rules.gd`、`data_loader.gd`、`game_state.gd`、`save_manager.gd`、`event_bus.gd`、`scripts/systems/economy.gd`、`scripts/ui/*`、`tests/godot/*`、`README.md`、`docs/GODOT_PORT_PLAN.md` |
| 依据 | `docs/GODOT_PORT_PLAN.md`、`docs/DEV_CONVENTIONS.md §1` |
| 结论 | 可交付；修复 1 个 P1、2 个 P2；3 个 P3 记录；headless 测试 48 项通过，主场景无运行时错误 |

---

## 一、审查范围

**改了**：

- 新增 `rules.gd`：`RULES` / `REALMS`（含突破费用）/ 分类标签 / 境界颜色 / 随机封装。
- 重写 `data_loader.gd`：加载 12 张 JSON 表，提供按 id 查询。
- 重写 `game_state.gd`：对齐 Web 最终状态（日历、时辰、雇员、生产、宗门、事件、拍卖、委托、地区），存档 v2。
- `save_manager.gd`：`SAVE_VERSION = 2`，`load_game()` 返回完整 payload。
- `event_bus.gd`：补齐时辰/雇员/生产/宗门/地区/事件/拍卖信号。
- `economy.gd`：新增等级、库存上限、解锁判定。
- 新增 `ui/theme.gd` 与 5 个面板组件；`main.gd` 改为编排层。
- 新增 `tests/godot/test_scene.tscn` + `test_runner.gd`。
- `README.md`、`docs/GODOT_PORT_PLAN.md`。

**没改**：

- 货品/顾客等数据表内容（继续与 Web 共用）。
- Web 版任何文件。
- 立绘与美术资源（按决策保持灰盒）。

## 二、审查方法

1. `Godot --headless --editor --quit` 全项目导入，检查 GDScript 解析/编译错误；
2. `Godot --headless --path code res://tests/godot/test_scene.tscn` 跑 48 项断言；
3. `Godot --headless --path code --quit` 启动主场景，检查 `_ready` 与组件构建；
4. 人工走查状态字段与 Web `newGame` / `serialize` 的对应关系。

## 三、问题清单

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| G0-1 | **P1** | `game_state.gd:254` | `var insight := max(...)` 从 Variant 推断，Godot 将警告视为错误，导致 GameState 无法编译 | 改为显式 `var insight: int = ...` | ✅ 已修 |
| G0-2 | P2 | `main.gd` 读档 | 存档写了 `queue`，读档却无条件重建，队列状态不一致 | 有保存队列时恢复；否则按当天重建 | ✅ 已修 |
| G0-3 | P2 | 存档版本 | `Rules.SAVE_VERSION` 与 `SaveManager.SAVE_VERSION` 重复 | 只保留 `SaveManager` 单一来源 | ✅ 已修 |
| G0-4 | P3 | `main.gd` 读档 | 当天柜台上的 `current` 客人没有入档，读档会丢当前客人 | 记录；G4 引入时辰时统一处理队列/柜台存档 | ✅ 记录 |
| G0-5 | P3 | 面板刷新 | 列表用 `queue_free()` 延迟释放，同一帧重复刷新可能残留一帧旧节点 | 观察；交互频率低，暂不引入对象池 | ✅ 记录 |
| G0-6 | P3 | `customer_ai.gd` | 仍是 M0 的 3~5 人固定客流，未接等级/地区修正 | 属 G1/G3 范围 | ✅ 记录 |

## 四、已修明细

**G0-1（P1）Variant 推断导致编译失败**

- 改前：`var insight := max(1, int(round(...)))`
- 改后：`var insight: int = max(1, int(round(...)))`
- 验证：导入后无 `Parse Error`，GameState 自动加载成功，测试通过。

**G0-2（P2）读档队列不一致**

- 改前：读档后总是 `queue = CustomerAI.build_queue(...)`。
- 改后：`GameState.queue` 非空时恢复，否则重建。
- 验证：v2 存档往返与主场景启动测试通过。

**G0-3（P2）存档版本重复**

- 改前：`Rules.SAVE_VERSION` / `SaveManager.SAVE_VERSION` 各写一份。
- 改后：`GameState.from_payload` 使用 `SaveManager.SAVE_VERSION`。
- 验证：v2 存档可读、v1 迁移可读。

## 五、实现要点

- 状态字段与 Web 对齐：`shop_level / time_left / employees / production / sect / events / auction / consignments / commissions / region / suspect / stolen_heat / last_sales`。
- 存档 v2 使用 snake_case；`from_payload` 同时兼容 v1 的 `rng_seed` 与缺省字段。
- `time_slots_for = 4 + 伙计数`，为 G4 时辰系统预留。
- 境界表扩到元婴中期，`add_cultivation` 不再自动升境，`can_breakthrough / breakthrough` 已就绪。
- UI 拆分：`theme` + `top_bar` + `queue_panel` + `counter_panel` + `shelf_panel` + `bottom_bar`，`main` 只做流程编排。
- 便携 Godot 4.4 放在 `build/tools/godot/`（`build/` 不进版本库）。

## 六、验证证据

```
Godot_v4.4-stable_win64_console.exe --version
→ 4.4.stable.official.4c311cbee

--headless --editor --path code --quit
→ 无 SCRIPT ERROR / Parse Error（仅编辑器自身进度条告警）

--headless --path code res://tests/godot/test_scene.tscn
→ GODOT TESTS PASS (48 checks)

--headless --path code --quit
→ Godot Engine v4.4.stable.official.4c311cbee（无运行时错误）
```

测试覆盖：

```
数据表：45 货品 / 7 顾客 / 5 等级 / 10 雇员 / 3 地区 / 6 配方 / 3 宗门
新档：500 灵石、Lv.1、库存 3、一级货铺满、五级货为 0、默认落霞、4 时辰
交易：灵石增加、库存 -1、今日成交 +1、修为增加
境界：筑基后期消耗 6000、突破后 index +1、灵石 94000、不自动升境、修为不足禁止
日结：天数 +1、打坐 +12、今日清零、时辰重置
存档：v2 往返（天数/灵石/境界/地区/建筑/宗门）；v1 迁移（旧键 rng_seed）
行情：同日同种子价格一致
```

## 七、与方案的偏差

| 项 | 方案 | 实际 | 原因 |
|---|---|---|---|
| 存档版本号 | 与 Web v9 对齐 | Godot 独立 v2 | Godot 与 Web 存档不互通，避免版本号混淆 |
| 手动突破 | G4 | G0 已实现核心与测试 | 逻辑简单且被境界表依赖，提前落地 |
| 立绘 | 暂不接入 | 保持灰盒 | 按确认决策 |

## 八、未修与待观察

1. 当前柜台客人不入档（G0-4）。
2. 客流仍是 M0 固定生成（G0-6），G1 接店铺等级。
3. 主场景只做了 headless 构建验证，未做窗口截图走查。
4. 还没有 100 天 Godot 模拟（G1 起补）。

## 九、待决策

- G1 是否同时接入「每日自动补货 + 店铺升级」与 100 天 headless 模拟：建议是，二者一起才能验收经济闭环。