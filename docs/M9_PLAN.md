# M9 方案：雇员属性、修为门槛与炼制 / 售卖加成

> 版本 v1.1 · 2026-12-13 · 状态：M9-A / M9-B 已实施并验证

## 一、目标

把现有「只影响时辰和代接」的雇员扩展成一套可规划的属性体系：

- 雇员有修为、炼制、售卖、特性、工资等完整属性；
- 炼制影响炼丹 / 炼器的成功率与额外产出；
- 售卖影响客群预算、等待耐心与伙计代接；
- 不同铺子等级限制**雇员数量**与**可招修为上限**；
- 界面能看到每条属性与加成，旧档可迁移，经济不失控。

## 二、属性模型

雇员模板（`code/data/employees.json`）：

```json
{
  "id": "emp_clerk_02",
  "name": "小满",
  "role": "clerk",
  "realm_index": 6,
  "craft": 0,
  "sales": 3,
  "wage": 50,
  "hire_cost": 140,
  "unlock_shop_level": 2,
  "auto_serve_limit": 1,
  "traits": ["sweet_tongue"]
}
```

| 属性 | 范围 | 作用 |
|---|---|---|
| `realm_index` | 0~14 | 修为展示、招聘门槛、工资定价；不直接加数值 |
| `craft` | 0~5 | 炼制成功率 +2.5%/点；额外产出概率 +3.5%/点 |
| `sales` | 0~5 | 客群预算、代接售价与等待耐心 |
| `traits` | 0~2 | 特性 id，从 `employee_traits.json` 解析为效果 |
| `wage` / `hire_cost` | 数值 | 高修为 / 高属性对应更高成本 |

特性表（新增 `code/data/employee_traits.json`）：

| id | 名称 | 效果 |
|---|---|---|
| `sweet_tongue` | 嘴甜 | 售卖 +1 |
| `steady_hand` | 手稳 | 炼制成功率 +5% |
| `sharp_eye` | 眼尖 | 代接售价 +2% |
| `tough` | 皮糙肉厚 | 护卫防御 +3 |
| `herb_sense` | 识药 | 炼丹成功率 +5% |
| `forge_eye` | 眼光毒 | 炼器成功率 +5% |

`traits` 在招聘时解析为对象数组（id / name / desc / effect / value）写入雇员实例，逻辑与界面都直接读实例，避免把特性表传进每个计算函数。

## 三、铺子等级门槛

`code/data/shop_levels.json` 每级新增 `employee_realm_cap`：

| 铺子等级 | 雇员槽（已有） | 可招最高修为 | realm_index |
|---|---|---|---|
| Lv.1 | 1 | 练气七层 | 6 |
| Lv.2 | 2 | 练气九层 | 8 |
| Lv.3 | 3 | 筑基中期 | 10 |
| Lv.4 | 4 | 金丹初期 | 12 |
| Lv.5 | 5 | 金丹后期 | 14 |

招聘同时校验：`unlock_shop_level`、`realm_index <= employee_realm_cap`、槽位、灵石。

## 四、加成公式

**售卖（只对伙计）**

```text
salesTotal = Σ clerk.sales
客群预算加成 = min(0.15, salesTotal × 1%)
等待耐心加成 = 伙计数 + floor(salesTotal / 5)
代接售价 = min(1.00, 0.95 + 单人最高 sales × 1% + 眼尖特性)
代接预算 = 800 + salesTotal × 30
```

**炼制（只对分配进建筑的雇员）**

```text
成功率 = clamp(配方基础 + craft × 2.5% + 通用/对应建筑特性, 0, 0.98)
额外产出概率 = min(0.20, craft × 3.5%)
```

**护卫**

```text
防御 = 元婴/境界基础 + 护卫数 × 3 + 皮糙肉厚 × 3
```

## 五、界面

- 雇员页顶部：`雇员 2/3 · 可招修为 ≤ 筑基中期 · 日薪合计 145`。
- 已雇卡片：姓名 · 岗位 · 修为 · 炼制 · 售卖 · 日薪 · 特性（名称 + 说明）· 当日代接。
- 招聘卡片：修为是否超上限、craft / sales、特性说明、招聘费；不满足时按钮禁用并显示原因。
- 炼制页：显示分配雇员的炼制值与成功率预览。
- 不新增管理标签。

## 六、存档与迁移

- Web `SAVE_VERSION` 13 → 14；Godot 6 → 7。
- 旧档雇员：`craft = clamp(旧 skill, 0, 5)`、`sales = 同上`、`realm_index = clamp((旧 level − 1) × 2 + 2, 0, 14)`、`traits = []`。
- 新档只写新字段；旧字段读取时兼容，不再用于计算。

## 七、验收

- 数据：雇员模板均含新字段且修为不超过自身解锁等级的 cap；Lv.1 有可招人选。
- 招聘：修为超上限、槽位满、灵石不足、重复招聘均被拒绝。
- 加成：售卖预算 / 耐心 / 代接售价 / 代接预算、炼制成功率 / 额外产出、护卫特性均有断言。
- 存档往返保留新字段；旧档迁移后雇员可用。
- Web 冒烟、Godot headless 通过；100 / 160 天模拟正常结束，经济不失控。
- 两端 exe 重新打包并做启动冒烟。

## 八、实施批次

| 批次 | 内容 |
|---|---|
| M9-A | 数据表、修为门槛、招聘 / 存档迁移、雇员页与炼制页展示 |
| M9-B | 售卖 / 炼制 / 护卫加成、特性接入、测试与模拟校准 |

## 九、实施记录（2026-12-13）

| 项 | 结果 |
|---|---|
| 数据 | `employees.json` 10 → 13 名（补 Lv.1 伙计/护院）；新增 `employee_traits.json` 6 条；`shop_levels.json` 增加 `employee_realm_cap`（6 / 8 / 10 / 12 / 14） |
| Web | `game.mjs` 招聘校验修为、特性解析、售卖预算/耐心/代接、炼制成功率/额外产出、护卫特性；`ui.mjs` 雇员页与炼制页展示；`styles.css` 沿用现有卡片 |
| Godot | `employees.gd` 招聘/特性/售卖/代接；`crafting.gd` 炼制加成；`events_system.gd` 护卫特性；`customer_ai.gd` 预算加成；`manage_panel.gd` 雇员页与配方成功率 |
| 存档 | Web `SAVE_VERSION` 13 → 14；Godot 6 → 7；旧档 `skill` 折算 craft/sales、`level` 折算 realm、特性留空 |
| Web 冒烟 | 通过（雇员数据、修为门槛、售卖/炼制/护卫加成、旧档雇员迁移、存档往返） |
| Godot headless | `GODOT TESTS PASS (453 checks)` |
| Web 100 天模拟 | `storyStep 12 / storyCompleted 12 / marketShare 83 / revenue 1,028,303` |
| Godot 100 天模拟 | `storyStep 12 / storyCompleted 12 / marketShare 83 / revenue 952,649` |
| Web 160 天模拟 | `storyStep 18 / ending ending_merchant / endingUnlocked 3 / marketShare 82 / revenue 2,639,632` |
| Godot 160 天模拟 | `storyStep 18 / ending ending_merchant / endingUnlocked 3 / marketShare 82 / revenue 2,564,964` |
| 打包 | 两端 exe 重新打包并做启动冒烟 |

## 十、决策与后续

- 雇员属性采用 `realm_index + craft + sales + traits`，旧档自动迁移，不保留 `level` / `skill` 的运行时依赖。
- 售卖加成只走客群预算、等待耐心、代接售价/预算，不改议价公式；总预算加封顶 15%。
- 炼制成功率封顶 98%，但保留配方自带的高基础值（测试用 100% 配方仍为 100%）。
- 护卫特性直接加防御值；不为护卫新增独立战斗属性。
- 雇员修为只做招聘门槛与工资定价，不直接叠加数值，避免与 craft / sales 重复。
- 后续若要扩展「雇员升级/培养」，可在此属性模型上加经验与成长，不需要再改存档结构。