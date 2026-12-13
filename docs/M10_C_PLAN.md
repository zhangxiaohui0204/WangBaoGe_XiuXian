# M10-C 方案：成就系统

> 版本 v1.1 · 2026-12-13 · 状态：M10-C / M10-C.1 已实施并验证

## 一、目标

给长线玩家 50 个跨系统目标，覆盖经营、雇员、商会、主线、探索与隐藏彩蛋；只读状态、不改经济，解锁后长期记录。

## 二、数据模型

新增 `code/data/achievements.json`：

```json
{
  "id": "ach_revenue_100k",
  "name": "十万流水",
  "desc": "累计营业额达到 100,000",
  "category": "经营",
  "type": "total_revenue",
  "value": 100000
}
```

- 目标类型优先复用主线判定；成就额外支持：
  - `crafted` / `consignment` / `auction_spend`
  - `employee_max_level` / `employee_max_craft` / `employee_max_sales`
  - `guards` / `alchemists` / `forges`
  - `story_completed` / `story_flags`
  - `ending_seen` / `regions_visited` / `event_handled`
  - 彩蛋：`broke` / `all_roles` / `unique_traits` / `stock_total`
- 状态：`state.achievements = { unlocked: [{ id, day }] }`。
- 进度实时计算，不单独存进度；解锁后即使指标回落也保持已解锁。

## 三、成就清单（50 个）

| 分类 | 数量 | 代表目标 |
|---|---|---|
| 经营 | 21 | 第一单、100/500/1000 单、1 万/10 万/100 万/500 万流水、现金 5 万、Lv.3/5、30/100/200 天、10/100/500 炉、寄卖 5 千、委托 3 千/1 万、声望 50 |
| 雇员 | 8 | 第 1 名、5 名、任意 Lv.5、炼制 8、售卖 8、护卫 / 炼丹师 / 炼器师 |
| 商会 | 7 | 首次拍卖、10 胜、40/60/80% 份额、拍卖支出 1 万/3 万 |
| 主线 | 6 | 第 1/3/5 章、18 旗标、1/3 结局 |
| 探索 | 3 | 三地通商、10 次事件、宗门好感 20 |
| 彩蛋 | 5 | 身无分文、各司其职、奇人异士、仓廪充实、元婴老怪 |

隐藏彩蛋规则：

| id | 名称 | 条件 |
|---|---|---|
| `ach_hidden_broke` | 身无分文 | 灵石 ≤ 100 |
| `ach_hidden_all_roles` | 各司其职 | 同时拥有伙计 / 护卫 / 炼丹师 / 炼器师 |
| `ach_hidden_trait_collector` | 奇人异士 | 雇员特性种类达到 6 |
| `ach_hidden_stock_full` | 仓廪充实 | 库存总数达到 60 件 |
| `ach_hidden_realm_max` | 元婴老怪 | 境界达到元婴中期 |

## 四、界面

- 店铺管理新增「成就」标签。
- 顶部显示 `成就 X/50`，按分类分组。
- 每项显示名称、描述、当前 / 目标、进度条；已解锁显示 `已解锁 · 第 N 天`。
- 支持 `hidden` 字段：未解锁时显示「？？？ / 达成后揭晓」。
- 日结与界面刷新时自动检查；新解锁写入提示与日结文本。

## 五、存档与迁移

- Web `SAVE_VERSION` 15 → 16；Godot 8 → 9。
- 旧档缺 `achievements` 时以空成就开始；已解锁项按 id 去重，天数夹到 ≥ 0。

## 六、验收

- 成就数据 50 个、id 唯一、类型合法；隐藏彩蛋 5 个。
- 新档空成就；达标解锁；重复同步幂等；日结报告包含新解锁。
- 存档往返保留成就；旧档默认空。
- Web 冒烟、Godot headless 通过；100 / 160 天模拟正常解锁。
- 两端 exe 重新打包并启动冒烟。

## 七、实施记录（2026-12-13）

| 项 | 结果 |
|---|---|
| 数据 | `achievements.json` 50 个，6 个分类（含 5 个隐藏彩蛋） |
| Web | 新增 `web/achievements.mjs`；`game.mjs` 状态 / 存档 v16 / 日结；`ui.mjs` 成就标签与提示 |
| Godot | 新增 `systems/achievements.gd`；`game_state.gd` / `data_loader.gd` / `save_manager.gd`（v9）接入；`manage_panel.gd` 成就标签 |
| 存档 | Web v16、Godot v9；旧档空成就 |
| Web 冒烟 | 通过（数据、解锁、幂等、日结、存档、旧档、隐藏彩蛋） |
| Godot headless | `GODOT TESTS PASS (702 checks)` |
| Web 100 天模拟 | `storyStep 12 / achievements 34` |
| Godot 100 天模拟 | `storyStep 12 / achievements 33` |
| Web 160 天模拟 | `storyStep 18 / ending ending_merchant / achievements 39` |
| Godot 160 天模拟 | `storyStep 18 / ending ending_merchant / achievements 40` |
| 打包 | 两端 exe 重新打包并做启动冒烟 |

## 八、决策与后续

- 成就不发经济奖励，避免与主线、份额的平衡互相干扰；只做长期记录与展示。
- 进度实时算，存档只存已解锁项，减少存档体积与脏数据。
- 隐藏成就使用同一套判定，只把名称/描述在未解锁时替换为「？？？」；已解锁后正常显示。
- GDD 的 50 项目标已达成；后续新增只需加数据，不需要改代码与存档结构。