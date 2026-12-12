# CodeReview · M5-4 Godot 多存档与三势力

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-12 |
| 审查对象 | Godot 工程：`save_manager.gd`、`game_state.gd`、`data_loader.gd`、`economy.gd`、系统过滤、`ui/main.gd` 与三个新面板、`test_runner.gd`、`sim_100.gd` |
| 依据 | `docs/M5_PLAN.md` v0.8 §五~§十八；Web M5-1/M5-2 已验收行为；`docs/DEV_CONVENTIONS.md` |
| 结论 | 可交付。247 项 headless 断言通过，100 天 × 4 档 × 5 种子模拟通过，Web 冒烟与两端打包均通过 |

---

## 一、审查范围

**新增**：

- `scripts/ui/title_screen.gd`：继续上次 / 选择存档 / 新游戏。
- `scripts/ui/save_slot_panel.gd`：自动槽 + 3 手动槽的读取、覆盖、删除与摘要。
- `scripts/ui/faction_picker.gd`：玄清道 / 血河道 / 幽都道三卡，含店主立绘与专属货。
- `tests/godot`：势力、多槽、迁移、旧档补选 UI 流程用例；`sim_100.gd` 支持 `FACTION`/`SEED`。

**修改**：

- `core/save_manager.gd`：`SAVE_VERSION=3`，多槽、原子写、`.bak` 回退、旧单槽迁移。
- `core/game_state.gd`：`faction` 字段、`new_game(seed, faction_id, chosen)`、`owner_cast()`、v1~v3 读档。
- `core/data_loader.gd`：加载 `factions.json` / `faction_goods.json`，合并 9 件专属货。
- `systems/economy.gd`：`faction_allows` / `is_available` / `available_goods`，替换各系统的等级过滤。
- `systems/{employees,peddler,auction,sect,crafting}.gd`：候选池与产出按当前道途过滤。
- `ui/{main,counter_panel,manage_panel,top_bar}.gd`：标题/槽位/道途流程、店主立绘刷新、道途页、顶栏道途名。
- `tests/godot/test_runner.gd`：货品数 45→54、立绘 6→9 套、新增 43 项断言。

**没改**：

- Web 代码与 Web 数据表内容（仅文档）。
- 共享 45 件货、客群、宗门、配方、拍卖/委托模板的数值。
- 势力专属货仍不参与配方材料与客群品类权重。

## 二、问题与修正

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| G1 | **P0** | `game_state.gd::from_payload` | 旧逻辑只接受 `version == 1` 或 `== SAVE_VERSION`；存档升 v3 后 v2 旧档会整体拒绝 | 改为 `version >= 1 and version <= SAVE_VERSION` | ✅ 已修 |
| G2 | **P1** | `data_loader.gd` | 专属货合并后 `Data.goods` 从 45 变 54，原有断言与全量循环（货架、进货、寄卖、易物）会把别家专属货带出来 | 测试改 54；货架/进货/易物/寄卖/委托/炼制统一走 `Economy.is_available` | ✅ 已修 |
| G3 | **P1** | `save_manager.gd` | 直接覆盖写，断电/写坏会同时丢主档与旧档 | `.tmp` 写入 → 回读 JSON 校验 → 旧档转 `.bak` → 替换；读取失败回退 `.bak` | ✅ 已修 |
| G4 | **P1** | `sect.gd` | 七折供货改用 `is_available` 后，宗门支持货按 `unlock_level` 被过滤，回归用例「元婴中期应刷新宗门供货」失败 | 宗门供货只做 `faction_allows`，保留原等级策略 | ✅ 已修 |
| G5 | **P1** | `main.gd` | 自动存档若不看状态，会在接待中/标题页/道途选择时写入半截状态 | `_can_auto_save()` 要求会话已开始、标题/道途/槽位面板均关闭、柜台空闲 | ✅ 已修 |
| G6 | **P1** | `main.gd` | 旧档无 `faction` 时直接读入会永久停在「未择道途」 | 读档先检查 `faction.chosen`；缺失则挂起 payload，弹补选，补选后写入并保存自动档 | ✅ 已修 |
| G7 | **P2** | `save_manager.gd` | 主档损坏回退 `.bak` 时会先推一条解析错误，干扰测试与控制台 | `_read_payload(path, quiet)`，槽位读取走静默模式，真正写失败仍报错 | ✅ 已修 |
| G8 | **P2** | `ui/main.gd` | 标题层若独占流程，既有 `_test_ui_*` 直接实例化 main 后调用方法会拿不到状态 | `_ready` 先建一份无道途背景新档，再叠加标题；测试可直接调用面板方法 | ✅ 已修 |
| G9 | **P2** | `ui/counter_panel.gd` | 店主立绘写死 `owner`，道途不影响形象 | 新增 `set_owner_cast()`，`_refresh_all` 按 `GameState.owner_cast()` 刷新，缺图回退 `owner` | ✅ 已修 |
| G10 | P2 | `ui/save_slot_panel.gd` | 保存模式若允许写自动槽，会与系统自动存档互相覆盖 | 保存模式自动槽按钮置灰；自动槽只在读取模式可用 | ✅ 已修 |
| G11 | P2 | `ui/title_screen.gd` | 「继续上次」需要可预期地选择最近一档 | 汇总 4 槽，过滤空/损坏档，按 `saved_unix` 倒序取第一条 | ✅ 已修 |
| G12 | P2 | `ui/manage_panel.gd` | 管理面板没有地方确认当前道途与专属货 | 新增「道途」页；未选时提供「补选道途」，选择后只读展示 | ✅ 已修 |
| G13 | P3 | `ui/top_bar.gd` | 顶栏只显示地区，玩家看不出当前道途 | 增加道途名，未选显示「未择道途」 | ✅ 已修 |
| G14 | P3 | `tests/godot/sim_100.gd` | 只能跑无势力固定种子，无法验证移植后的势力差异 | 支持 `FACTION` / `SEED` 环境变量，摘要带 `faction` 与 `seed` | ✅ 已修 |
| G15 | P3 | 新 UI 脚本类名 | 新增 `class_name` 后未刷新类缓存，headless 报 `Could not find type "TitleScreen"` | 执行 `--import` 生成类缓存与 `.uid`；导出脚本已包含三个新面板 | ✅ 已修 |
| G16 | P3 | 平衡对齐 | Godot 势力收益（+20%~27%）高于 Web（+5%~19%），两端模拟策略与补货节奏不同 | 按方向性验收（三势力正收益、血河波动最大、玄清最稳），列入后续对齐项 | 📌 记录 |
| G17 | P3 | 专属货范围 | 专属货未进入顾客品类权重与配方材料 | 与 M5-2 范围一致，避免一次改动过大；后续可单独扩展 | 📌 记录 |
| G18 | P3 | 立绘资产 | 三势力立绘为本地重着色，非 AI 重绘 | 图片服务恢复后覆盖同名 PNG 即可，无需改代码 | 📌 记录 |

## 三、存档兼容矩阵

| 来源 | 版本 | 行为 |
|---|---|---|
| 旧单槽 `user://save_slot1.json` | v1/v2 | `migrate_legacy()` 迁到 `save_slot_1.json`；`slot_1` 已有新档时只备份为 `save_slot1.legacy.json` |
| `save_slot_1~3.json` / `save_auto.json` | v2 | 正常读取，`faction` 缺失 → 补选道途 |
| 上述文件 | v3 | 正常读取，含 `faction: {id, chosen}` |
| 主文件损坏 | 任意 | 回退 `.bak`；仍失败则槽位标记损坏，保存模式可覆盖 |
| 未来更高版本 | > 3 | 拒绝读取，避免把未知字段读成默认值 |

## 四、势力过滤清单

| 入口 | 过滤函数 | 说明 |
|---|---|---|
| 新档铺货 `GameState.new_game` | `Economy.is_available` | 只给本道途货铺初始库存 |
| 货架顺序 `main._rebuild_goods_order` | `Economy.is_available` | 货架不显示别家专属货 |
| 补货计划 / 手动补货 / 缺货 | `Economy.is_available` | 不会自动进别家货 |
| 行商货池 / 易物 | `Economy.is_available` | 候选池与交换清单 |
| 拍卖拍品 | `Economy.is_available` | 拍品对应的 goods 必须属于当前道途 |
| 委托需求 | `Economy.is_available` | 需求货必须可售 |
| 炼制产出 | `Economy.is_available` | 不能炼出别家专属货 |
| 寄卖 / 店员代接 | `Economy.is_available` | 库存来源统一 |
| 宗门七折供货 | `Economy.faction_allows` | 保留原「等级已解锁」策略 |

## 五、验证证据

**Godot headless**：

```
GODOT TESTS PASS (247 checks)
```

覆盖：数据 54 件 / 势力 3 个 / 专属货 9 件、新档势力库存、`owner_cast`、`is_available` 共享货与专属货、v2 无势力旧档、多槽读写删、`.bak` 回退、单槽迁移、UI 新游戏→道途→自动档→手动槽→旧档补选、9 套立绘 × 5 表情。

**Godot 100 天模拟**（5 种子 777~781）：

| 势力 | 现金均值 | 相对无势力 | 标准差 | 元婴初期 |
|---|---:|---:|---:|---:|
| 无势力 | 89,389 | — | 9,329 | 5 / 5 |
| 玄清道 | 107,660 | +20.4% | 7,684 | 5 / 5 |
| 血河道 | 113,365 | +26.8% | 17,448 | 5 / 5 |
| 幽都道 | 109,453 | +22.4% | 12,157 | 5 / 5 |

**Web 回归**：

```
node code/tests/smoke_web.mjs   -> 冒烟测试通过
node --check code/tests/sim_full.mjs -> OK
JSON 解析（goods/faction_goods/factions/customers） -> OK
git diff --check -> 无输出
```

**打包**：

| 产物 | 大小 | 验证 |
|---|---:|---|
| `build/TobeGodShopGodot.exe` | 102,930,480 B | `--headless --quit-after 3` 退出码 0；导出包含三个新面板 |
| `build/TobeGodShop.exe` | 7,470 KB（assets 79） | 重新打包成功，冒烟通过 |

## 六、未修与后续

1. 两端存档不互通，字段命名与版本独立；这是既定约束，不做双向转换。
2. Godot 势力收益高于 Web，属于策略差异而非规则不一致；后续如需严格对齐，应统一补货/进货策略后复跑两端。
3. 专属货未进顾客品类权重与配方材料；扩展时需同时补势力过滤与平衡回归。
4. 三势力立绘仍为本地重着色；AI 图片服务恢复后覆盖同名文件即可。
