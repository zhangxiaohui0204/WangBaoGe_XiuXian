# CodeReview · Godot G2（M2：多件篮子 / 补货规则提示）

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-06 |
| 审查对象 | `scripts/systems/trade.gd`、`core/game_state.gd`、`ui/counter_panel.gd`、`shelf_panel.gd`、`bottom_bar.gd`、`ui/main.gd`、`tests/godot/test_runner.gd` |
| 依据 | `docs/M2_PLAN.md`、`docs/GODOT_PORT_PLAN.md` |
| 结论 | 可交付；修复 1 个 P1；4 个 P3 记录；headless 82 项断言通过，含 UI 篮子流程 |

---

## 一、审查范围

**改了**：

- `trade.gd`：新增 `basket_value / basket_total_at_market / evaluate_basket`；预算兼容数字与异常值。
- `game_state.gd`：新增 `record_basket_deal`（按基础价权重摊总价）。
- `counter_panel.gd`：柜台篮子列表、逐件移除、按市价合计。
- `shelf_panel.gd`：货品显示「篮 N」、底部缺货数与自动补货提示。
- `bottom_bar.gd`：新增「清空篮子」。
- `main.gd`：营业流程从单件改为篮子；整单报价/还价/买不起/不要。
- `test_runner.gd`：整单议价、整单结算、UI 加篮/移除/送客用例。

**没改**：

- 行商、以物易物、手动进货（G3）。
- 时辰对接待次数的限制（G4）。
- 存档中的当前篮子（仍只在运行期）。

## 二、审查方法

1. `Godot --headless --editor --quit` 解析检查；
2. `test_scene.tscn` 82 项断言（含实例化主场景的 UI 流程）；
3. `sim_100.tscn` 100 天模拟；
4. 主场景 headless 启动。

## 三、问题清单

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| G2-1 | **P1** | `trade.value_to` / `basket_value` | 顾客预算若为数组（原始模板），`float(Array)` 触发运行时错误 | 新增 `_num()` 数值兜底；测试改用队列顾客实例 | ✅ 已修 |
| G2-2 | P3 | `main._on_goods_pressed` | 每次加货都把报价重置为按市价，覆盖玩家已调的整单价 | 与 Web 行为一致；加货后重算整单市价更直观 | ✅ 记录 |
| G2-3 | P3 | `main._on_quote` | `cannot_afford` 会清空篮子但不扣耐心 | 与 Web 一致：买家买不起不是玩家报价失礼 | ✅ 记录 |
| G2-4 | P3 | 存档 | 当天柜台客人/篮子不入档 | 沿用 G0 记录；G4 时辰存档时一起处理 | ✅ 记录 |
| G2-5 | P3 | `shelf_panel` | 未做锁定货品灰色预览 | 与 G1-2 同一事项，留到 G3 货架分页 | ✅ 记录 |

## 四、已修明细

**G2-1（P1）预算类型异常导致运行时错误**

- 改前：`var budget := float(customer.get("budget", 0))`，预算为数组时崩溃。
- 改后：`_num(value, fallback)` 只接受 int/float，否则回退 0。
- 验证：整单测试从 3 项失败恢复到 82 项全通过。

## 五、实现要点

- 篮子最多 `want_count` 件；同款可多件，但不超过库存。
- 整单心理价 = 各件心理价之和，且不超过预算；成本之和超过预算判「买不起」。
- 成交金额按基础价权重摊到每件，再逐件走 `record_deal`（库存、悟性、统计一致）。
- 柜台显示「篮子 n / limit 件」、逐件 ×、按市价合计；底栏可清空。
- 货架底部提示「缺货 N 件 · 自动补货：昨日销量 + 2」。

## 六、验证证据

```
--headless --editor --path code --quit
→ 无 SCRIPT ERROR / Parse Error

--headless --path code res://tests/godot/test_scene.tscn
→ GODOT TESTS PASS (82 checks)

新增断言：
- 1 灵石整单接受；远高于心理价拒绝；预算低于成本买不起；不要的品类拒绝
- 整单成交：灵石 +100、两件各扣 1、营业额 100、成交数 2
- UI：下一位客人 → 加 1 件 → 移除 → 送客

--headless --path code res://tests/godot/sim_100.tscn
→ 最终 Lv.5、681 单、现金 577,718（与 G1 相同，模拟仍走单件）
```

## 七、与方案的偏差

| 项 | 方案 | 实际 | 原因 |
|---|---|---|---|
| 进货规则提示 | 三类提示 | 先做缺货数 + 自动补货规则 | 手动进货在 G3，届时补全三类提示 |
| 锁定预览 | 灰色货品 | 未做 | 货架分页一起做 |
| 100 天模拟 | 用篮子 | 仍单件 | 数值结论不依赖成交粒度；G3 再扩模拟 |

## 八、未修与待观察

1. 篮子不入档。
2. 模拟未使用多件成交。
3. 货架无锁定预览/分页，45 件时依赖滚动。
4. 尚无行商与手动进货。

## 九、待决策

- G3 手动进货放在货架底部还是独立「进货」标签：建议独立标签，和 Web 版一致，避免货架过挤。