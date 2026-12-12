# M5 方案：多存档槽与势力（道途）系统

> 版本 v0.8 · 2026-12-12 · 状态：M5-1（多存档）、M5-2（势力核心）、M5-3（正式平衡与势力 PNG）、M5-4（Godot 移植）已实现并 Review
> 需求来源：用户「用户可以选择存档/势力功能；势力可以更改玩家角色形象和售卖的商品；暂时定位修仙、修魔、修鬼宗门势力，名称未定」
> 约束：`docs/DEV_CONVENTIONS.md`；Web 先行验证，规则冻结后移植 Godot。

---

## 一、需求拆解

| # | 需求 | 落地解读 | 验收标准 |
|---|---|---|---|
| 1 | 用户可以选择存档 | 多个手动存档槽 + 槽位列表（天数/等级/境界/势力/时间） | 可保存、读取、覆盖、删除 3 个手动槽 |
| 2 | 默认一段时间后主动存档 | 独立自动存档槽；日结必存 + 每 N 分钟/关键操作补存 | 忘记手动存档也不会丢整天进度 |
| 3 | 势力更改角色形象 | 玩家（店主）立绘按势力切换 | 三个势力至少各有一套可见的店主形象 |
| 4 | 势力更改售卖商品 | 势力专属货品/配方/供货；共享货品保留 | 不同势力货架清单明显不同，且 9 类需求都不出现死货 |
| 5 | 修仙 / 修魔 / 修鬼 | 先用占位 ID 与暂名，后续只改数据表 | `factions.json` 可替换名称、描述、配色，不改代码 |

**建议拆成两个相对独立的模块**：`SaveSlots` 与 `Faction/Path`。两者可以分别验收，避免一次改动过大。

---

## 二、现状体检

### 2.1 存档

| 端 | 现状 | 关键文件 |
|---|---|---|
| Web | 单槽 `localStorage`，键 `tobegod_shop_save_v1`；日结自动存；底栏手动存/读 | `web/ui.mjs`、`web/game.mjs` |
| Godot | 单文件 `user://save_slot1.json`；收店（日结）自动存；底栏手动存/读 | `core/save_manager.gd`、`ui/main.gd` |

- Web 存档版本 `SAVE_VERSION = 9`，`deserialize` 接受 v1~v9。
- Godot 存档版本 `SAVE_VERSION = 2`，`from_payload` 接受 v1~v2。
- 两端存档结构相近，但**不互通**，字段命名不同（Web 驼峰 / Godot 蛇形）。

### 2.2 势力/宗门

| 项 | 现状 |
|---|---|
| `sect` | 已有 3 家宗门：太虚宗 / 散修盟 / 万通商会；提供税赋、豁免、七折供货、护卫 |
| 玩家形象 | 固定 `owner` 立绘；Godot `counter_panel` 固定 cast_key |
| 货品 | 45 件共享货品 / 9 类；所有店铺等级共用同一清单 |
| 客群 | 7 个模板，按店级权重出场；与宗门无关联 |
| 配方/拍卖/委托 | 引用共享货品 ID，没有势力过滤 |

**结论**：现有 `sect` 是「税赋/供货归属」，不是「玩家道途」。直接把它改造成仙/魔/鬼会破坏既有税收平衡与旧存档；建议**新增 `faction`，与 `sect` 分离**。

---

## 三、方案总览

```
state (存档)
├─ save meta: slot / savedAt / day / shopLevel / realm / faction / money / playMinutes
├─ faction:   { id, ... }        ← 新增：道途（仙/魔/鬼）
├─ sect:      { id, favor, ... } ← 保留：具体宗门税赋/支持
├─ inventory / goods filter      ← 新增：按 faction 过滤
└─ 其余字段保持不变

factions.json (新增)
├─ id / name / desc
├─ owner_cast / owner_palette     ← 玩家形象
├─ exclusive_goods[]              ← 势力专属货品
├─ customer_weight{}              ← 可选：客群偏好
└─ sect_ids[]                     ← 可选：可加入的宗门
```

**推荐路线**：Web 先做（验证交互与数值）→ 规则冻结 → Godot G6 移植。理由：两端数据表已共用、Web 改 UI 快、100 天模拟脚本成熟。

---

## 四、存档槽设计

### 4.1 槽位

| 槽 | 用途 | 写入方式 |
|---|---|---|
| `auto` | 自动存档，防遗忘 | 日结 / 每 5 分钟 / 关键操作 |
| `1`~`3` | 玩家手动存档 | 玩家选择覆盖 |

- 手动槽固定 3 个；后续可在设置中扩到 5 个。
- 自动槽**不允许手动覆盖**，但可读取。
- 每个槽独立版本号与 `savedAt`，读取时按槽校验。

### 4.2 存储键

Web：

```
tobegod_shop_save_v2_auto
tobegod_shop_save_v2_slot_1
tobegod_shop_save_v2_slot_2
tobegod_shop_save_v2_slot_3
tobegod_shop_save_v1        ← 旧档，保留用于一次性迁移
```

Godot：

```
user://save_auto.json
user://save_slot_1.json
user://save_slot_2.json
user://save_slot_3.json
user://save_slot1.json      ← 旧档，迁移后保留为 .bak
```

### 4.3 槽位元数据

不单独维护索引，直接读每个槽的 payload 即可（最多 4 个文件，成本可忽略）：

```json
{
  "version": 10,
  "slot": "manual_1",
  "savedAt": "2026-12-12T11:00:00.000Z",
  "meta": {
    "day": 37,
    "shopLevel": 3,
    "realm": "筑基中期",
    "faction": "faction_immortal",
    "money": 12345,
    "playMinutes": 86
  },
  "state": { "...": "现有 state" }
}
```

### 4.4 自动存档触发

1. 日结完成（现有行为，改为写 `auto` 槽）；
2. 每 5 分钟真实时间，且状态有变化（dirty 标记）；
3. 关键操作后：店铺升级、迁店、突破、势力/宗门切换、拍卖成交；
4. 页面关闭前尽力保存（Web `beforeunload`；不保证一定执行）。

写入使用「临时文件 + 重命名」（Godot）或单键覆盖（Web），避免半写坏档；自动槽保留上一份 `.bak`。

### 4.5 启动流程

```
有存档？
├─ 是 → 标题/继续面板
│   ├─ 继续上次（auto 槽）
│   ├─ 选择存档（3 个手动槽列表）
│   └─ 新游戏
└─ 否 → 新游戏 → 选择势力
```

不再静默读取 auto 槽；玩家明确选择，避免误覆盖当前进度。

### 4.6 迁移

- Web：首次启动发现 `tobegod_shop_save_v1` 且没有 v2 槽 → 迁移到 `slot_1`，`faction` 补默认值，提示「旧档已迁移」。
- Godot：首次启动发现 `user://save_slot1.json` → 迁移到 `save_slot_1.json`，原文件改名 `.bak`。
- 版本：Web `9 → 10`，Godot `2 → 3`；读取端接受旧版本并补默认字段。

---

## 五、势力（道途）设计

### 5.1 与宗门的关系

| 概念 | 作用 | 是否可换 |
|---|---|---|
| **势力 / 道途** `faction` | 玩家身份：仙/魔/鬼；决定立绘、专属货品、客群偏好 | 新游戏选择；MVP 暂不可换 |
| **宗门** `sect` | 税赋、豁免、七折供货、护卫 | 现有规则：一次改投，500 灵石 |

**建议**：MVP 先分离，避免破坏现有税收与旧档。后续可让 `factions.json.sect_ids` 限制可加入宗门，形成「道途 → 宗门」两层结构。

### 5.2 数据表 `factions.json`（新增）

```json
[
  {
    "id": "faction_immortal",
    "name": "仙道（暂名）",
    "desc": "正统吐纳，丹药符箓见长；客群偏丹师、剑修。",
    "owner_cast": "owner_immortal",
    "owner_palette": { "robe": "#6B8E6B", "accent": "#E8B33D" },
    "exclusive_goods": ["pill_taiyi_1", "manual_budong_1", "artifact_linghe_1"],
    "customer_weight": { "alchemist": 1.2, "sword": 1.1 },
    "sect_ids": ["sect_taixu"],
    "start_goods": []
  },
  {
    "id": "faction_demon",
    "name": "魔道（暂名）",
    "desc": "以战养战，武器傀儡见长；客群偏剑修、散修。",
    "owner_cast": "owner_demon",
    "owner_palette": { "robe": "#7A2E2E", "accent": "#D9A441" },
    "exclusive_goods": ["weapon_zhanyue_1", "puppet_...", "material_..."],
    "customer_weight": { "sword": 1.25, "scattered": 1.1 },
    "sect_ids": ["sect_wantong"],
    "start_goods": []
  },
  {
    "id": "faction_ghost",
    "name": "鬼道（暂名）",
    "desc": "御魂养鬼，符箓傀儡见长；客群偏妖修、器师。",
    "owner_cast": "owner_ghost",
    "owner_palette": { "robe": "#4B3A63", "accent": "#9C8F82" },
    "exclusive_goods": ["talisman_...", "puppet_...", "beast_..."],
    "customer_weight": { "yao": 1.2, "artificer": 1.1 },
    "sect_ids": ["sect_sanxiu"],
    "start_goods": []
  }
]
```

> 名称、配色、专属货品 ID 均为占位，后续只改 JSON。

### 5.3 玩家形象

- 优先级：
  1. `assets/art/portraits/<owner_cast>_happy.png`（势力专属 PNG）；
  2. `owner_happy.png`（现有通用 PNG）；
  3. `portraitSvg("owner_<faction>")` 的势力配色 SVG。
- Web：`art.mjs` 增加 `factionOwnerCast(factionId)` 与 palette；`ui.mjs` 的 `ensureOwnerNode` 读取 `state.faction`。
- Godot：`art.gd` 的 `portrait_texture` 用 `state.faction` 对应的 cast_key；`counter_panel` 传入。
- 素材计划：先做 3 张 480×600 的 `owner_immortal/demon/ghost_happy.png`；未就绪时用 palette 重着色，保证可玩。

### 5.4 售卖商品

**推荐 MVP：共享 45 件 + 势力专属 3~9 件**，不直接拆分现有 45 件。

原因：

- 现有 45 件已被配方、拍卖、委托、宗门供货引用；直接拆分会产生大量悬空引用与死货。
- 共享货品保证 9 类需求始终有货；专属货品制造差异。
- 新增内容可控：每个势力先 3 件（共 9 件），验证后再扩到 9 件/势力。

数据标记：

```json
// goods.json
"pill_taiyi_1": {
  "...": "...",
  "factions": ["faction_immortal"]   // 缺省 = 所有势力可用
}
```

过滤点（必须全部覆盖）：

| 位置 | 处理 |
|---|---|
| `newGame` / `GameState.reset` | 只给可用货品初始库存；不可用货品库存 0 |
| 货架 / 进货 UI | 过滤可用货品 |
| 自动补货 / 手动进货 | 过滤可用货品 |
| 行商 / 拍卖 / 委托 / 宗门供货 | 过滤或替换为势力可用货品 |
| 配方产出 | 只显示产出可用的配方，或按势力替换配方 |
| 客群需求 | 数据校验：每个势力 × 店级至少 1 件可满足的品类；不足则回退共享货 |
| 存档迁移 | 不可用货品保留库存但隐藏；切换势力时按 50% 成本折现或保留待售 |

**切换势力（非 MVP）**：

- 一次性，花费 5,000 灵石 + 境界要求；
- 势力专属库存折价回收/保留隐藏；
- 宗门归属重置或限制；
- 声望 -10，旧势力好感清零；
- 需要二次确认与存档槽提示。

### 5.5 客群偏好（可选）

`factions.json.customer_weight` 乘到 `CustomerAI` 的出场权重上，让不同势力遇到不同客群。先做数据字段，MVP 可只接仙/魔/鬼各 1~2 个权重，不影响平衡。

---

## 六、代码改动清单

### 6.1 Web

| 文件 | 改动 |
|---|---|
| `web/game.mjs` | `SAVE_VERSION 9→10`；`newGame` 增加 `faction`；`isUnlocked/unlockedGoods` 按势力过滤；`serialize/deserialize` 补 `faction` 与槽位 meta；新增 `listSaves/readSave/writeSave/deleteSave` 或抽到 `save.mjs` |
| `web/art.mjs` | `factionOwnerCast` / palette；PNG 路径优先 |
| `web/ui.mjs` | 存档槽面板；自动存档定时器与 dirty 标记；新游戏势力选择；管理面板新增「势力」页；货架/进货按势力过滤 |
| `web/index.html` / `styles.css` | 存档槽弹层、势力选择卡、势力标签 |
| `code/tests/smoke_web.mjs` | 多槽保存/读取/删除、旧档迁移、三势力货品过滤与无死货校验 |
| `code/data/factions.json` | 新增 |
| `code/data/goods.json` | 专属货品加 `factions` 字段（或新增 9 件专属货） |
| `code/data/customers.json` | 可选：势力客群权重 |
| `code/data/recipes.json` / `auctions.json` / `commissions.json` | 校验并补势力专属条目（可选） |

### 6.2 Godot

| 文件 | 改动 |
|---|---|
| `core/game_state.gd` | `faction` 字段；`to_dict/from_dict`；`_apply_defaults`；货品过滤入口 |
| `core/save_manager.gd` | 多槽路径；`list_saves/load_slot/save_slot/delete_slot`；原子写入；旧档迁移 |
| `systems/economy.gd` / `customer_ai.gd` / `trade.gd` / `crafting.gd` / `auction.gd` / `sect.gd` | 按 `GameState.faction` 过滤货品/配方/拍品/委托/供货 |
| `ui/main.gd` / `bottom_bar.gd` / `manage_panel.gd` / `counter_panel.gd` / `art.gd` | 存档槽 UI、势力选择/信息页、店主立绘切换 |
| `tests/godot/test_runner.gd` / `sim_100.gd` | 多槽、迁移、三势力过滤与模拟 |
| `code/data/*.json` | 与 Web 共用，不复制 |

### 6.3 版本

| 端 | 旧版本 | 新版本 | 迁移 |
|---|---|---|---|
| Web | 9 | 10 | v9 单槽 → v10 `slot_1`；`faction` 默认 |
| Godot | 2 | 3 | `save_slot1.json` → `save_slot_1.json`；`faction` 默认 |

---

## 七、实施阶段与估算

| 阶段 | 内容 | 产出 | 估算 |
|---|---|---|---|
| **M5-0** | 方案拍板、数据 schema、占位名称 | `M5_PLAN.md`、`factions.json` 草案 | 0.5 天 |
| **M5-1** | Web 多存档 + 自动存档 + 迁移 | 可存/读/删 3 槽 + auto | 1 天 |
| **M5-2** | Web 势力核心：选择、立绘、货品过滤 | 三势力可玩；货架不同 | 1.5 天 |
| **M5-3** | 内容与平衡：专属货品、配方、客群、100 天模拟 | 三势力均无死货 | 1.5~2 天 |
| **M5-4** | Godot G6 移植：状态/存档/UI/过滤/立绘 | Godot 三势力可玩 | 2 天 |
| **M5-5** | 回归、Review、导出验证 | 测试 + Review + exe | 0.5 天 |

**合计**：约 **7~8 人天**（不含 3 张势力立绘的 AI 生成/修图时间）。内容量越大，M5-3 越长。

---

## 八、验收标准

1. 3 个手动槽 + 1 个自动槽可保存、读取、覆盖、删除；槽位显示天数/等级/境界/势力/时间。
2. 日结与每 5 分钟自动存档生效；关闭/刷新后能继续。
3. 旧 v9（Web）/ v2（Godot）存档可迁移，不丢字段。
4. 新游戏可选择仙/魔/鬼；店主立绘随势力变化。
5. 每个势力货架至少 1 件/9 类可售货品；专属货品只在对应势力出现。
6. 自动补货/行商/拍卖/委托/配方/宗门供货不出现势力不可用货品。
7. `smoke_web.mjs`、Godot 204+ 断言、三势力 100 天模拟全部通过。
8. Web 与 Godot 的势力/货品规则一致（共用 JSON，同一套过滤语义）。

---

## 九、风险与对策

| 风险 | 影响 | 对策 |
|---|---|---|
| 货品被配方/拍卖/委托/供货引用 | 过滤后出现悬空引用 | 统一 `availableGoods(state)` 入口；加数据校验脚本 |
| 某势力某店级缺品类 | 客人无货可买、死货 | 校验「势力 × 店级 × 9 类」覆盖；不足回退共享货 |
| 旧存档字段缺失 | 读档崩溃 | 版本迁移 + 默认 `faction` + 单测 |
| 自动存档写坏 | 丢档 | 原子写入 + `.bak` + 迁移前备份 |
| 势力切换库存清理 | 玩家资产损失/复制 | MVP 不做切换；后续折价回收并二次确认 |
| 立绘素材未就绪 | 形象没变化 | 先用 palette 重着色 SVG，PNG 后补 |
| Web/Godot 规则漂移 | 两端不一致 | Web 先行；共用 JSON；Godot 端用同一过滤语义 + 对照模拟 |
| 范围膨胀（新客群/新宗门/新地区） | 工期失控 | 本轮只做「形象 + 货品」；客群权重设为可选 |

---

## 十、待拍板

| # | 决策 | 推荐 |
|---|---|---|
| 1 | 势力名称与设定 | 先用占位「仙道/魔道/鬼道」，名称确定后只改 JSON |
| 2 | `faction` 与 `sect` 是否合并 | **分开**：势力=道途，宗门=税赋/供货 |
| 3 | 势力是否可中途切换 | **MVP 不可切换**；后续一次性付费切换 |
| 4 | 货品模型 | **共享 45 + 势力专属 3~9 件**；不直接拆分现有 45 件 |
| 5 | 存档槽数量与自动间隔 | **3 手动 + 1 自动；日结 + 每 5 分钟** |
| 6 | 立绘先行方案 | 先用 palette 重着色；PNG 三张后补 |
| 7 | 实施顺序 | **Web 先行 → Godot 移植** |

---

## 十一、方案自检

| 检查项 | 结论 |
|---|---|
| 是否符合 DEV_CONVENTIONS（方案先行/Review/数据驱动） | ✅ 本文件为方案；实现后补 Review |
| 是否每阶段可玩 | ✅ M5-1 存档独立可验收；M5-2 势力可玩 |
| 是否复用现有数据表 | ✅ 45 件货品、7 客群、3 宗门全部复用；新增 `factions.json` |
| 是否保留旧存档 | ✅ Web v1~v9、Godot v1~v2 迁移 |
| 是否引入不必要依赖 | ✅ 零新依赖；PNG 仍走现有 `/assets/` |
| 是否有明确验收命令 | ✅ `smoke_web.mjs`、Godot headless、三势力 100 天模拟 |
| 是否有明确待拍板项 | ✅ 见 §十 |

---

## 十二、执行前自检与修正（v0.2）

| 发现 | 修正 |
|---|---|
| 接待中自动存档会丢当前客人/篮子 | 改为空闲安全点自动存档；接待中禁手动存档 |
| 槽位 meta 重复存容易漂移 | payload 只存 state；列表字段读取时派生 |
| 旧档迁移可能重复/覆盖新档 | 迁移后删除旧键；slot 1 已存在时旧档只备份 |
| `factions.json` 与 `goods.json` 双份专属货清单 | 以数据表为唯一口径，派生势力特色 |
| 未知势力 cast 会回退到散修 PNG | Web/Godot art 层都加 `owner_*` 配色 |
| 店主节点缓存不随势力刷新 | Web `ownerFaction`；Godot `refresh_owner` |
| 货品过滤散落在 8+ 调用点 | 统一 `availableGoods/is_available`，`isUnlocked` 只判等级 |
| 专属货同时接入配方/拍卖/委托/供货 | MVP 专属货只进货架/进货/补货；其余系统不引用 |
| 旧档没有 faction | 读取后弹出「补选道途」，可稍后 |
| boot 立即开局 | 改为标题 → 继续/选档/新游戏 → 选势力 |
| PR #1 合并后本地方案分叉 | 实现前同步 `main`（`4e54884`） |

**结论**：按 v0.2 执行可行，无 P0/P1 设计阻塞。

---

## 十三、实现结果（M5-1 · Web 多存档）

- 新增 `web/save_store.mjs`：auto + slot_1..3 读写/删除/列表/最近存档/旧档迁移。
- `web/game.mjs`：`SAVE_VERSION 9 → 10`；`faction: { id, chosen }`；读取接受 v1~v10。
- `web/ui.mjs`：标题面板、槽位面板、5 分钟空闲自动存档、日结自动存档、关闭前保存、接待中禁存档。
- 验证：`node --check`、`smoke_web.mjs`、`sim_full.mjs` 通过；Edge CDP 走查标题→新游戏→存档→刷新→继续→接待拦截。
- Review：`docs/reviews/REVIEW-2026-12-12-web-save-slots.md`
- 提交：`4fff708 feat(web): 多存档槽与空闲自动存档`

---

## 十四、实现结果（M5-2 · Web 势力核心）

**已落地**：

- 名称采用：**玄清道 / 血河道 / 幽都道**（内部 ID `faction_immortal/demon/ghost`）。
- 新增 `data/factions.json`；新增 `data/faction_goods.json`（9 件专属货）。
- **数据拆分偏差**：专属货不写入共享 `goods.json`，避免 Godot 在 G6 前直接读到 54 件货；Web 启动时合并 `goods.json + faction_goods.json`，Godot 仍只读 45 件共享货。
- `game.mjs`：
  - 新增 `factionAllows / isAvailable / availableGoods`；
  - `newGame` 按势力初始化库存；
  - `unlockedGoods / lockedGoods / planAutoRestock / restockNeeds / restockManual / shortageIds / autoServeCustomer / rollPeddler / refreshAuctions` 全部接入势力过滤。
- `art.mjs`：新增 `owner_immortal / owner_demon / owner_ghost` 配色 cast；`EXTERNAL_CASTS` 保证没有 PNG 时直接走 SVG 配色，不产生 404。
- `ui.mjs`：
  - 新游戏先选道途；旧档无道途时弹出「补选道途」；
  - 顶栏显示势力名；
  - 店主立绘按势力切换；
  - 管理面板新增「势力」页（介绍 + 3 件专属货）；
  - 货架/进货/缺货清单按势力过滤。
- `index.html` / `styles.css`：势力选择卡、势力页样式。

**验证**：

```
node --check（ui/art/game/smoke）→ 通过
node code/tests/smoke_web.mjs → 通过
新增用例：
- 3 势力 / 每势力 3 件专属 / 至少 1 件 Lv.1
- 玄清道新档含玄清丹、无断骨刀
- 其他势力专属货不进货架/补货/缺货/手动进货

Edge CDP：
- 选择道途：玄清道/血河道/幽都道三卡正常
- 玄清道：顶栏玄清道、店主绿白配色、丹药 2 种
- 血河道：店主暗红配色、武器 2 种（青锋剑胚 + 断骨刀），无玄清丹
- 势力页：显示势力介绍与 3 件专属货
- 旧档（faction 为空）读取后弹出「补选道途」

Web exe：assets 76，6,569 KB；/data/factions.json、/data/faction_goods.json 均 200
（M5-3 加入 3 张势力 PNG 后为 assets 79，7,470 KB）
截图：build/faction_picker.png、faction_game.png、faction_tab.png、
      faction_demon.png、faction_old_save.png
```

**未落地/后续**：

- 势力专属客群权重、专属配方/拍卖/委托（M5-3 可选，未做）。
- 势力中途切换（MVP 不可切换）。
- Godot 势力与多存档移植（M5-4）。

**Review**：`docs/reviews/REVIEW-2026-12-12-web-factions.md`

---

## 十五、M5-3 首轮平衡观察

`sim_full.mjs` 支持 `FACTION` 环境变量，默认不选势力时仍跑 45 件共享货：

```
$env:FACTION='faction_immortal'; node code/tests/sim_full.mjs
$env:FACTION='faction_demon';    node code/tests/sim_full.mjs
$env:FACTION='faction_ghost';    node code/tests/sim_full.mjs
```

同一初始种子 `777`、100 天结果：

| 指标 | 无势力 | 玄清道 | 血河道 | 幽都道 |
|---|---:|---:|---:|---:|
| 最终灵石 | 73,636 | 103,210 | 99,039 | 74,771 |
| 修为 | 170,230 | 183,530 | 181,740 | 170,600 |
| 境界 | 元婴初期 | 元婴初期 | 元婴初期 | 元婴初期 |
| 成交 | 515 | 523 | 525 | 516 |
| 营业额 | 1,161,221 | 1,252,173 | 1,236,628 | 1,164,483 |
| 备货 | 788,753 | 847,432 | 836,025 | 792,226 |
| 税 | 42,297 | 47,112 | 46,263 | 42,489 |
| 租金 | 5,520 | 6,090 | 5,970 | 5,520 |
| 炼制 | 114 | 114 | 117 | 112 |

**观察**：

- 三家都能到 Lv.5 / 元婴初期，无崩坏。
- 玄清道与血河道现金约 +34%~40%，高于无势力；成交只多 8~10 单，差异主要来自专属货毛利与备货结构。
- 幽都道与无势力几乎持平，专属货（引魂符/纸人/鬼面枭）带来的增量偏弱。
- 参考 Web 旧种子区间（778→66,797、779→91,017、780→78,814），当前差异仍在可接受范围，但幽都道需要下一轮内容/定价调优。

**建议**：

1. 幽都道 Lv.1 可换成更常买的丹药或低价符，提升开局差异；
2. 或提高纸人替身/鬼面枭的需求权重（需要客群偏好字段，M5-3 后续）；
3. 暂不调整玄清/血河，先保持三势力可达同一境界。

**状态**：首轮观察保留作历史记录；正式调优见 §十七，Review 见 `docs/reviews/REVIEW-2026-12-12-m5-3-balance.md`。

---

## 十六、势力店主 PNG（M5-3 资产）

- AI 图片服务 `seedream-5.5` 与 `grok-imagine-image-2.0` 均返回 `Invalid credential`，无法直接生成。
- 改用 `owner_happy.png` 本地重着色：保留脸型/头发/姿势/算盘，替换袍色、滚边、发带与腰带。
- 产出：
  - `assets/art/portraits/owner_immortal_happy.png` 480×600 RGBA（309,095 B）
  - `assets/art/portraits/owner_demon_happy.png` 480×600 RGBA（307,189 B）
  - `assets/art/portraits/owner_ghost_happy.png` 480×600 RGBA（305,839 B）
- Web `EXTERNAL_CASTS` 已加入三个 cast；Godot `CAST` 与 `_props` 已加入，`.import` 已生成。
- 验证：Godot 204 项断言通过；Web CDP 店主/选择卡均命中 PNG；Web exe assets 79，7,470 KB。
- Review：`docs/reviews/REVIEW-2026-12-12-faction-portraits.md`
- 限制：程序重着色，不是重新绘制；图片服务恢复后可覆盖同名 PNG 升级为正式 AI 立绘。

---

## 十七、M5-3 正式平衡（20 种子）

**方法**：`sim_full.mjs` 新增 `SEED` 与 `GOODS_STATS` 环境变量；4 档 × 20 种子（777~796）共 80 次 100 天模拟。777~788 调参，789~796 留出验证。

**专属货调价**：

| 势力 | 货品 | 旧价/成本 | 新价/成本 |
|---|---|---:|---:|
| 玄清道 | 玄清丹 | 42 / 24 | **48 / 26** |
| 玄清道 | 净尘符 | 190 / 120 | **220 / 135** |
| 玄清道 | 玉清铃 | 620 / 390 | **700 / 430** |
| 血河道 | 3 件 | 不变 | 不变 |
| 幽都道 | 引魂符 | 58 / 34 | **83 / 45** |
| 幽都道 | 纸人替身 | 300 / 190 | **430 / 255** |
| 幽都道 | 鬼面枭 | 980 / 620 | **1,400 / 850** |

**20 种子结果**：

| 势力 | 现金均值 | 相对无势力 | 最低 | 最高 | 修为均值 | 元婴初期 |
|---|---:|---:|---:|---:|---:|---:|
| 无势力 | 93,088 | — | 61,057 | 142,515 | 163,809 | 13 / 20 |
| 玄清道 | 97,978 | +5.3% | 55,584 | 185,883 | 179,374 | 19 / 20 |
| 血河道 | 110,815 | +19.0% | 70,553 | 192,099 | 185,248 | 19 / 20 |
| 幽都道 | 108,125 | +16.2% | 71,030 | 193,585 | 181,827 | 18 / 20 |

**结论**：

- 幽都道从首轮单种子「接近无势力」修正为 20 种子 **+16.2%**，最低现金从 43,987 提升到 71,030。
- 三势力全部达到 Lv.5，绝大多数达到元婴初期；无死货、无崩坏。
- 定位：玄清道稳健（+5.3%，波动最小），血河道/幽都道高收益高波动（+16%~19%）。
- 现金标准差 27k~34k，势力差异约 1~2 个标准误，按方向性平衡验收，不继续过度拟合。

**Review**：`docs/reviews/REVIEW-2026-12-12-m5-3-balance.md`

---

## 十八、M5-4 Godot 移植（多存档 + 三势力）

**目标**：把 Web 已验收的 M5-1/M5-2 规则移植到 Godot，规则与数据结构保持一致，存档互不通用。

### 18.1 存档 v3

| 项 | 实现 |
|---|---|
| 槽位 | `auto` + `slot_1` / `slot_2` / `slot_3`，文件 `user://save_auto.json`、`user://save_slot_N.json` |
| 写入 | 先写 `.tmp` → 回读解析校验 → 旧档改名 `.bak` → 替换正式文件（原子写） |
| 读取 | 主档解析失败时自动回退 `.bak`；坏档在槽位面板标记「损坏」 |
| 迁移 | 旧单槽 `user://save_slot1.json` → `slot_1`；`slot_1` 已存在时只备份为 `save_slot1.legacy.json`，不覆盖 |
| 兼容 | `has_save/save_game/load_game/delete_save` 保留为自动槽包装；`GameState.from_payload` 接受 v1~v3 |
| 自动存档 | 日结必存 + 空闲 5 分钟 Timer + 关窗保存；标题/道途/槽位面板打开时不写 |
| 手动存档 | 底栏「存档」打开槽位面板，只能写 1~3 号手动槽；自动槽只读 |

### 18.2 势力（道途）

- `data_loader.gd` 新增 `factions.json`、`faction_goods.json`，启动时把 9 件专属货合并进 `Data.goods`（共享 45 + 专属 9 = 54）。
- `GameState` 新增 `faction: {id, chosen}`；`new_game(seed, faction_id, chosen)`、`faction_id()`、`has_faction()`、`owner_cast()`。
- `Economy` 新增 `faction_id_of / faction_allows / is_available / available_goods / locked_goods`；共享货无 `factions` 字段，任何道途可用。
- 统一过滤点：新档铺货、货架顺序、补货计划/手动补货/缺货、行商货池与易物、拍卖拍品、委托需求、炼制产出、寄卖、店员自动代接。
- 宗门七折供货保持「等级已解锁即可」，只做 `faction_allows`，避免旧宗门支持货因等级判定被误过滤。
- 店主立绘：`CounterPanel.set_owner_cast` 按 `owner_cast` 切换 `owner_immortal / owner_demon / owner_ghost`，回退 `owner`。
- 势力选择后不可改投；旧档 `faction` 缺失时读档流程先弹「补选道途」，补选后写自动档。

### 18.3 UI

- 新增 `title_screen.gd`（继续上次 / 选择存档 / 新游戏）、`save_slot_panel.gd`（4 槽读写删 + 摘要）、`faction_picker.gd`（三张道途卡 + 专属货清单）。
- 管理面板新增「道途」页：店主立绘、描述、专属货；未选道途时显示「补选道途」。
- 顶栏新增道途名；`main.gd` 增加 `_session_active`、标题/槽位/道途流程与自动存档 Timer。
- 标题层叠加显示，不阻断既有 `_test_ui_*` 直接调用；后台先构建一份无道途新档作背景。

### 18.4 验证

- Godot headless：**247 项断言通过**（新增势力、v2/v3 读档、多槽读写删、`.bak` 回退、单槽迁移、UI 新游戏→道途→手动存档→旧档补选流程）。
- Godot 100 天模拟（5 种子 777~781，`FACTION`/`SEED`）：

| 势力 | 现金均值 | 相对无势力 | 标准差 | 元婴初期 |
|---|---:|---:|---:|---:|
| 无势力 | 89,389 | — | 9,329 | 5 / 5 |
| 玄清道 | 107,660 | +20.4% | 7,684 | 5 / 5 |
| 血河道 | 113,365 | +26.8% | 17,448 | 5 / 5 |
| 幽都道 | 109,453 | +22.4% | 12,157 | 5 / 5 |

- 方向与 Web 一致（三势力均正收益、血河波动最大、玄清最稳）；绝对值高于 Web（Godot 模拟策略与补货节奏不同），按方向性验收，不在 M5-4 调数值。
- Web 冒烟、`node --check`、JSON 解析、`git diff --check` 全部通过；Web exe 与 Godot exe 重新打包验证。

### 18.5 已知限制

- 两端存档结构不同、版本号独立，不互通。
- 专属货已进货架/补货/行商/拍卖/委托/炼制/寄卖，但尚未进入顾客品类权重与配方材料，后续可单独扩展。
- 势力立绘仍为本地重着色 PNG，图片服务恢复后可覆盖同名文件升级。
- Godot 势力收益高于 Web，若要严格对齐需复跑两端同策略模拟，列为后续平衡项。

**Review**：`docs/reviews/REVIEW-2026-12-12-m5-4-godot.md`