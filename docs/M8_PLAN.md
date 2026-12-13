# M8 方案：主线、目标与结局骨架

> 版本 v1.2 · 2026-12-13 · 状态：分批实施中（M8-A / M8-B 已实施并验证，M8-C 待开）

## 一、目标

给现有沙盒一条**可完成、但不锁死玩法**的主线：

- 用「当前目标」把卖货、升级、雇员、宗门、建造、迁店串成一条线；
- 每个目标都对应现有系统，不新增战斗、大地图或第 4 种货币；
- 主线可延后，不阻止继续经营；完成给称号、旗标与章节推进；
- Web 与 Godot 双端同数据、同判定、同进度显示；
- 先跑通一套闭环，再逐批扩中段与结局。

## 二、设计原则

1. **包装现有动作**：目标只读取 `totals`、铺子等级、建筑等级、雇员、宗门好感、委托收益等已有状态。
2. **不锁沙盒**：目标未完成时照常经营；主线面板可随时关闭。
3. **奖励给解锁与叙事**：称号、旗标、章节推进；不直接发大额灵石，避免破坏经济。
4. **目标可规划**：全部是确定数值，不依赖随机掉落；随机事件只做调味。
5. **双端一致**：`story.json` 是唯一内容源，Web / Godot 各自实现同一套目标判定。

## 三、分批范围

### M8-A：目标骨架 + 序章 / 第一章（本批）

- 新增 `code/data/story.json`，6 个连续目标。
- 新增 `state.story = { step, flags, completed }`，存档兼容旧档。
- 新增 Web `web/story.mjs` 与 Godot `systems/story.gd`：
  - 目标进度计算；
  - 全部达成后自动推进；
  - 旗标与已完成章节记录。
- 顶栏新增「主线」入口，显示当前章节 / 目标 / 进度。
- 新增主线弹窗：当前目标、逐条进度、奖励、已完成记录。
- 日结与界面刷新时自动同步；Web / Godot 100 天模拟输出主线进度。
- 测试覆盖：数据、初始状态、目标判定、自动推进、存档往返、旧档默认值。

**第一章目标草案**

| 步 | 标题 | 目标 | 奖励旗标 |
|---|---|---|---|
| 1 | 开门第一单 | 累计成交 1 单；持有 450 灵石 | `opened` |
| 2 | 第一笔像样的买卖 | 累计营业额 1,500；累计成交 8 单 | `steady` |
| 3 | 一个人忙不过来 | 铺子 Lv.2；雇员 ≥ 1 | `staffed` |
| 4 | 拜码头 | 宗门好感 ≥ 5；委托收益 ≥ 500 | `sect_contact` |
| 5 | 开炉 | 任一炼丹/炼器房 Lv.1；累计营业额 8,000 | `crafted` |
| 6 | 坊市新面孔 | 铺子 Lv.3；累计营业额 20,000；持有 10,000 | `chapter1_done` |

### M8-B：中段与竞争（本批，已实施）

- 第二~三章共 6 步，全部复用现有系统：拍卖、迁店、委托、宗门好感、铺子等级。
- 万通商会「坊市份额」记分板：
  - 每日收店按当日营业额记账，滚动取最近 7 日；
  - 份额 = 玩家 7 日营业额 /（玩家 7 日 + 万通 7 日），取整百分比；
  - 万通营收由 `code/data/rivals.json` 的 `daily_base`、`daily_growth`、`region_modifier` 决定，完全确定、无随机；
  - 40% / 60% / 80% 三个里程碑；M8-B 用前两个做主线闸门，80% 留给 M8-C；
  - 只影响剧情、称号与解锁，**不扣钱、不锁玩法**。
- 主线目标新增 `auction_wins`、`region_visited`、`market_share` 三种类型。

**第二~三章目标（已落地）**

| 步 | 章 | 标题 | 目标 | 奖励旗标 |
|---|---|---|---|---|
| 7 | 2 | 拍卖会的位子 | 铺子 Lv.4；拍卖胜场 ≥ 1 | `auctioneer` |
| 8 | 2 | 云海渡的请帖 | 到访云海渡；声望 ≥ 20 | `yunhai_guest` |
| 9 | 2 | 四成 | 坊市份额 ≥ 40%；累计营业额 80,000 | `share_40` |
| 10 | 3 | 难单也有人接 | 委托累计收益 3,000；宗门好感 ≥ 8 | `commission_veteran` |
| 11 | 3 | 赤砂城的门路 | 到访赤砂城；经营到第 50 天 | `chisha_visited` |
| 12 | 3 | 六成 | 坊市份额 ≥ 60%；铺子 Lv.5 | `chapter3_done` |

**万通营收模型（`code/data/rivals.json`）**

```json
{
  "id": "wantong",
  "name": "万通商会",
  "daily_base": 7600,
  "daily_growth": 12,
  "region_modifier": { "region_luoxia": 1.0, "region_yunhai": 1.3, "region_chisha": 1.15 },
  "milestones": [40, 60, 80]
}
```

万通当日营收 = `round((daily_base + daily_growth × (day − 1)) × region_modifier[当前地区])`。

### M8-C：终局与重复游玩（后续批次）

- 第四~五章与三结局：飞升 / 万宝阁主 / 新九洲。
- 终局任务复用现有资源与旗标，不新增货币。
- 通关页、章节回顾、二周目继承。
- 结局条件可规划，不依赖随机掉落。

## 四、数据模型

```json
{
  "id": "story_1_open",
  "chapter": 1,
  "chapter_title": "序章 · 开张",
  "title": "开门第一单",
  "desc": "……",
  "objectives": [
    { "id": "deals", "type": "total_deals", "value": 1, "label": "累计成交 1 单" }
  ],
  "reward": {
    "text": "……",
    "flags": ["opened"],
    "title": "新招牌"
  }
}
```

存档字段：

```json
"story": { "step": 0, "flags": [], "completed": [] },
"market": { "history": [], "player7": 0, "rival7": 0, "share": 0, "best": 0 }
```

旧档没有 `story` / `market` 字段时默认第 1 步、份额 0，不影响经营。
`market.history` 每天一条 `{ day, revenue, rival }`，最多保留 60 条。

## 五、目标类型（M8-A）

| 类型 | 读取 | 额外字段 |
|---|---|---|
| `money` | 当前灵石 | — |
| `reputation` | 声望 | — |
| `shop_level` | 铺子等级 | — |
| `realm_index` | 境界索引 | — |
| `day` | 当前天数 | — |
| `total_revenue` | 累计营业额 | — |
| `total_deals` | 累计成交 | — |
| `total_days` | 经营天数 | — |
| `commission_reward` | 委托累计收益 | — |
| `employees` | 雇员人数 | — |
| `building_level` | 建筑等级 | `building`: id 或 `any` |
| `sect_favor` | 宗门好感 | — |
| `flag` | 主线旗标 | `flag` |
| `auction_wins` | 拍卖胜场 `totals.auctionWins` | — |
| `region_visited` | 该地区是否已解锁 | `region`: 地区 id |
| `market_share` | 当前坊市份额百分比 | — |

目标全部满足才推进；推进可连续跨步。

## 六、界面

- 顶栏「主线」按钮：`第 1 章 · 开门第一单 0/2`；点击打开主线弹窗。
- 收店记账后，顶栏额外显示「万通商会 · 份额 42%」；点击同样打开主线弹窗。
- 弹窗内容：
  - 章节 / 标题 / 叙事；
  - 每条目标的当前值 / 目标值 / 达成状态；
  - 奖励说明；
  - 坊市份额记分板：近 7 日双方流水、份额进度条、40/60/80 里程碑刻度、历史最高；
  - 已完成目标列表；
  - 全部完成时显示「当前主线已全部完成」。
- 不新增管理标签；主线是独立弹层。
- Web 与 Godot 布局各自沿用现有弹层风格。

## 七、验收

- Web 冒烟、Godot headless 测试通过。
- 两端 100 天模拟正常结束，并输出主线进度、拍卖胜场、坊市份额。
- 存档往返保留 `story` / `market`；旧档读取后 `step = 0`、`share = 0`。
- 第一~三章 12 个目标在两端 100 天模拟中可全部完成。
- `git diff --check` 通过，重新打包两端 exe 并做启动冒烟。

## 八、风险与对策

| 风险 | 对策 |
|---|---|
| 目标变成跑腿清单 | 每个目标都推动经营决策；不要求刷随机物 |
| 主线卡住沙盒 | 目标只读状态，不锁按钮、不锁地区 |
| 双端判定漂移 | 共用 `story.json`，目标类型表两端一一对应 |
| 存档旧档异常 | 缺失字段默认第 1 步；`step` 越界自动夹取 |
| 目标数值过高 | 先按 100 天模拟校准，保留 `M8-B` 调整空间 |

## 九、实施顺序

1. `story.json` + 数据加载。
2. Web `story.mjs` + 状态/存档/日结接入。
3. Godot `Story` 系统 + 状态/存档/日结接入。
4. 两端顶栏入口与主线弹窗。
5. 测试、100 天模拟、文档、Review、打包。

## 十、M8-A 实施记录（2026-12-13）

| 项 | 结果 |
|---|---|
| 内容源 | `code/data/story.json`，6 步；Web / Godot 共用 |
| Web | `web/story.mjs`；`game.mjs` 新档 / 存档 / 日结接入；`ui.mjs` 顶栏主线按钮 + 弹层 |
| Godot | `systems/story.gd`；`game_state.gd` 接入；`ui/story_panel.gd` + `top_bar.gd` 主线按钮 |
| 存档 | Web `SAVE_VERSION` 10 → 11；Godot `SAVE_VERSION` 3 → 4；旧档缺 `story` 从第 1 步开始 |
| Web 冒烟 | 通过（含主线数据校验、目标推进、连续跨步、存档往返、旧档默认值） |
| Godot headless | `GODOT TESTS PASS (306 checks)` |
| Web 100 天模拟 | `storyStep: 6 / storyCompleted: 6 / storyFlags: 6` |
| Godot 100 天模拟 | `storyStep: 6 / storyCompleted: 6 / storyFlags: 6` |
| 打包 | 两端 exe 重新打包并做启动冒烟 |

第一章 6 步在两端 100 天模拟中均全部完成；目标只读状态，未新增货币或锁定玩法。

## 十一、M8-B 实施记录（2026-12-13）

| 项 | 结果 |
|---|---|
| 内容源 | `story.json` 扩到 12 步；新增 `rivals.json`；Web / Godot 共用 |
| Web | 新增 `web/market.mjs`；`game.mjs` 存档 v12、日结接入 `market`、拍卖胜场；`story.mjs` 三种新目标；`ui.mjs` 份额入口 + 记分板 |
| Godot | 新增 `systems/market.gd`；`game_state.gd` / `data_loader.gd` / `auction.gd` 接入；`top_bar.gd` 份额入口；`story_panel.gd` 记分板 |
| 存档 | Web `SAVE_VERSION` 11 → 12；Godot 4 → 5；旧档缺 `market` 从 0 开始 |
| 份额口径 | 滚动最近 7 日；每日收店记账、同日幂等；只影响剧情与解锁，不扣钱 |
| Web 冒烟 | 通过（含新目标类型、份额记账/窗口/去重/存档、旧档默认值） |
| Godot headless | `GODOT TESTS PASS (334 checks)` |
| Web 100 天模拟 | `storyStep: 12 / storyCompleted: 12 / storyFlags: 12 / auctionWins: 6 / marketShare: 75 / sectFavor: 25` |
| Godot 100 天模拟 | `storyStep: 12 / storyCompleted: 12 / storyFlags: 12 / auctionWins: 5 / marketShare: 75 / sectFavor: 25` |
| 打包 | 两端 exe 重新打包并做启动冒烟 |

## 十二、M8-B 决策与待办

- 份额改为**每日滚动 7 日**，而非每 7 天一次结算：曲线更平滑，玩家每天都能看到目标推进。
- 份额只做剧情闸门与称号，不扣钱、不锁玩法；避免变成第二种货币。
- 云海渡声望闸门定为 **20**（原草案 30）：两端 100 天模拟中声望分别只有 26 / 30，30 过于贴边且受随机事件处理方式影响。
- 拍卖胜场依赖 `totals.auctionWins`，模拟中出价步长调到 0.15、对手上限浮动 0.25，确保正常经营能赢。
- 80% 里程碑、第四~五章、三结局与二周目留给 M8-C。
