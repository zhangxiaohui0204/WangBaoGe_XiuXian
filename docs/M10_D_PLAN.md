# M10-D 方案：装修系统

> 版本 v1.0 · 2026-12-13 · 状态：已实施并验证

## 一、目标

给店铺加一层**可规划、一次性投入、永久生效**的装修，影响客群预算、客流、等待耐心与声望；只做数值与表现，不改价格公式、不加随机。

## 二、数据模型

新增 `code/data/decorations.json`，9 项装修：

| id | 名称 | 分类 | 价格 | 解锁 | 效果 |
|---|---|---|---|---|---|
| `deco_lantern` | 红灯笼 | 灯饰 | 600 | Lv.1 | 预算 +2% · 客流 +1 |
| `deco_sign` | 烫金招牌 | 招牌 | 1,800 | Lv.2 | 预算 +3% · 声望 +3 |
| `deco_incense` | 檀香烟炉 | 陈设 | 2,600 | Lv.2 | 预算 +3% · 耐心 +1 |
| `deco_carpet` | 织锦地毯 | 陈设 | 3,200 | Lv.3 | 预算 +3% · 耐心 +1 |
| `deco_scroll` | 名家字画 | 陈设 | 6,000 | Lv.3 | 预算 +4% · 声望 +5 |
| `deco_arrays` | 聚灵小阵 | 阵法 | 12,000 | Lv.4 | 预算 +5% · 客流 +1 |
| `deco_lattice` | 雕花窗棂 | 陈设 | 15,000 | Lv.4 | 预算 +4% · 声望 +6 |
| `deco_jade_screen` | 玉屏风 | 陈设 | 30,000 | Lv.5 | 预算 +6% · 声望 +10 |
| `deco_spirit_spring` | 灵泉小池 | 阵法 | 45,000 | Lv.5 | 预算 +6% · 客流 +1 · 耐心 +1 |

存档：`state.decorations = { owned: [id], style }`。

## 三、效果与上限

```text
预算加成  = min(20%, Σ budget_bonus)
客流加成  = min(2 人, Σ customer_bonus)
耐心加成  = min(3, Σ wait_bonus)
声望加成  = min(20, Σ reputation)
```

- 预算加成并入 `buildQueue` 的外部加成参数，不直接改 `valueTo`。
- 客流加成只提高每日队列人数，不改变客群权重。
- 装修全买约 11.6 万灵石，作为中期一次性投入。

## 四、店面风格

1. 古木（默认）
2. 朱漆
3. 青玉

风格不影响数值，只改柜台舞台的色调与 Web 店面叠加层。

## 五、界面与表现

- 店铺管理新增「装修」标签：累计效果、风格切换、逐项购置与「已购置」。
- Web 店面 SVG 增加叠加层：灯笼、招牌描金、烟炉、地毯、字画、聚灵阵、窗棂、玉屏风、灵泉，按已购置项与风格绘制。
- Godot 柜台舞台叠加色块标记与风格色调，避免依赖新增美术资源。
- 雇员页顶部显示装修累计加成。

## 六、存档与迁移

- Web `SAVE_VERSION` 18 → 19；Godot 11 → 12。
- 旧档缺 `decorations` 时以空装修、古木风格开始。
- 已购置 id 去重，未知风格回落到古木。

## 七、验收

- 数据 9 项、id 唯一、价格与解锁等级合法。
- 购置扣费、重复购买拒绝、等级不足拒绝、灵石不足拒绝。
- 预算 / 客流 / 耐心加成生效且封顶；客流加成使队列多 1 人。
- 风格可切换，未知风格拒绝。
- 存档往返保留装修与风格；旧档为空。
- Web 店面叠加层在无装修时与基础一致、有装修时变化。
- Web 冒烟、Godot headless 通过；100 / 160 天模拟正常。
- 两端 exe 重新打包并启动冒烟。

## 八、实施记录（2026-12-13）

| 项 | 结果 |
|---|---|
| 数据 | `decorations.json` 9 项，4 个分类 |
| Web | 新增 `web/decorations.mjs`；`game.mjs` 存档 v19；`ui.mjs` 装修标签；`art.mjs` 店面叠加层 |
| Godot | 新增 `systems/decorations.gd`；`game_state.gd` / `data_loader.gd` / `save_manager.gd`（v12）；`manage_panel.gd` 装修页；`counter_panel.gd` 叠加标记 |
| 存档 | Web v19、Godot v12；旧档空装修 |
| Web 冒烟 | 通过（数据、购置、上限、风格、存档、叠加层） |
| Godot headless | `GODOT TESTS PASS (748 checks)` |
| Web 100 天模拟 | `storyStep 12 / decorations 7 / money 63,744` |
| Godot 100 天模拟 | `storyStep 12 / decorations 9 / money 48,126` |
| Web 160 天模拟 | `storyStep 18 / decorations 9 / money 91,301` |
| Godot 160 天模拟 | `storyStep 18 / decorations 9 / money 220,080` |
| 打包 | 两端 exe 重新打包并做启动冒烟 |

## 九、决策与后续

- 装修只影响预算 / 客流 / 耐心 / 声望，不改价格公式，避免与议价平衡冲突。
- 客流 +1 会让模拟里走客数上升（排队变长），这是“装修吸引更多人”的代价，不是 bug。
- 风格纯展示，不捆绑数值，避免玩家为数值被迫选风格。
- 后续可扩展：装修套装加成、声望门槛解锁、装修与主线称号联动。