# CodeReview · M8-B 第二~三章与万通商会坊市份额

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-13 |
| 审查对象 | `data/story.json` / `data/rivals.json`、Web `market.mjs` / `story.mjs` / `game.mjs` / `ui.mjs` / `styles.css`、Godot `systems/market.gd` / `systems/story.gd` / `systems/auction.gd` / `core/game_state.gd` / `core/data_loader.gd` / `core/rules.gd` / `core/save_manager.gd` / `ui/top_bar.gd` / `ui/story_panel.gd`、两端测试与模拟、文档 |
| 依据 | `docs/M8_PLAN.md` v1.2；`docs/DEV_CONVENTIONS.md` |
| 结论 | 可交付。Web 冒烟通过，Godot headless `334 checks` 通过，两端 100 天模拟第一~三章 12 步全通、份额 75%，两端 exe 重新打包并做启动冒烟 |

---

## 一、审查范围

**新增**：

- `data/rivals.json`：万通商会营收模型（`daily_base` / `daily_growth` / `region_modifier` / `milestones`）。
- `web/market.mjs`：`emptyMarket` / `ensureMarket` / `sanitizeMarket` / `rivalConfig` / `rivalDailyRevenue` / `recordMarketDay` / `marketSummary`。
- `scripts/systems/market.gd`：与 Web 同规则的 Godot 实现，跨脚本统一走 `preload`。

**修改**：

- `data/story.json`：追加第二~三章 6 步，共 12 步；新目标类型 `auction_wins` / `region_visited` / `market_share`。
- `web/story.mjs`：新增三种目标类型；`region_visited` 读取 `region.unlocked`，`market_share` 读取 `market.share`。
- `web/game.mjs`：`SAVE_VERSION` 11 → 12；新档与反序列化接入 `market`；`endDay` 增第 8 参 `marketData` 并在收店后记账；拍卖获胜累加 `totals.auctionWins`。
- `web/ui.mjs`：加载 `rivals.json`；顶栏新增份额入口；主线弹层新增份额记分板；日结传入 `marketData`。
- `web/styles.css`：份额入口与记分板样式。
- `scripts/systems/story.gd`：三种新目标类型，与 Web 判定一致。
- `scripts/systems/auction.gd`：拍得时 `totals.auctionWins + 1`。
- `scripts/core/game_state.gd`：`market` 字段、新档默认、`end_day` 记账（重置 `today` 之前）、`to_dict` / `from_payload`。
- `scripts/core/data_loader.gd`：新增 `rivals` 表；`scripts/core/save_manager.gd`：`SAVE_VERSION` 4 → 5。
- `scripts/core/rules.gd` / `web/game.mjs`：拍卖出价步长 0.05 → 0.15、对手上限浮动 0.35 → 0.25，使正常经营能在拍卖中胜出。
- `scripts/ui/top_bar.gd`：份额入口与 `_refresh_share`；`scripts/ui/story_panel.gd`：份额记分板与完成文案。
- 测试与模拟：`smoke_web.mjs`、`test_runner.gd`、`sim_full.mjs`、`sim_100.gd` 接入新目标、份额与胜场。
- 文档：两份 README、`docs/M8_PLAN.md`。

**没改**：

- 存钱、库存、价格、客流、税赋、委托与迁店公式；份额不写入任何经济字段。
- 存档槽结构与迁移入口。
- 管理面板标签结构：份额仍是顶栏入口 + 独立弹层。

## 二、问题与修正

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| M8B-1 | **P0** | `ui/story_panel.gd` | 插入 `_populate_market` 时把 `_objective_row` 的函数签名与首行合并，Godot 报 `Unexpected "Indent" in class body`，`StoryPanel` 解析失败，主界面连带加载失败 | 拆回独立行后重跑，headless 全绿 | ✅ 已修 |
| M8B-2 | **P0** | `systems/market.gd` | `var day := max(1, ...)` 等从 `Variant` 推断类型，工程把警告当错误，脚本解析失败 | 显式标注 `int` / `float`，仅保留可从上下文确定的 `:=` | ✅ 已修 |
| M8B-3 | **P1** | `data/story.json` | 云海渡声望闸门原定 30：两端 100 天模拟声望只有 26 / 30，Godot 端主线卡在第 8 步，无法验证第一~三章全通 | 按模拟校准降为 20，两端均留出余量；文档同步记录理由 | ✅ 已修 |
| M8B-4 | **P1** | `web/game.mjs` / `rules.gd` | 100 天模拟拍卖支出为 0，说明出价永远打不过对手上限，`auction_wins` 目标实际不可达 | 两端同步调参：出价步长 0.15、对手上限浮动 0.25；模拟中 Web 胜 6 场、Godot 胜 5 场 | ✅ 已修 |
| M8B-5 | **P2** | `smoke_web.mjs` | 存档往返用例只写 `market.share = 61` 而历史为空，反序列化按历史重算为 0，断言误报 | 用例补一条 `day/revenue/rival` 与份额自洽的历史，断言改为同时校验份额与历史长度 | ✅ 已修 |
| M8B-6 | **P2** | `smoke_web.mjs` / `sim_full.mjs` | 新增第 8 参 `marketData` 后，模拟里两处 `endDay` 只有一处传参，份额历史缺失 | 全量搜出 `Game.endDay` 调用点并补参 | ✅ 已修 |
| M8B-7 | **P2** | `market.mjs` / `market.gd` | 旧档或脏档可能出现重复日期、负数流水、越界份额、超长历史 | 两端 `sanitize` 统一：按天去重排序、流水夹到 ≥ 0、份额夹到 0~100、历史保留最近 60 条 | ✅ 已修 |
| M8B-8 | **P3** | 文档 | README 数据表数量 15 → 16、存档版本 v12 / v5、断言数 306 → 334、Review 份数 | 全部同步 | ✅ 已修 |

## 三、目标与份额设计核对

| 步 | 目标 | 读取字段 | 是否只读 | 是否可规划 |
|---|---|---|---|---|
| 7 拍卖会的位子 | Lv.4 / 拍卖胜场 1 | `shopLevel` / `totals.auctionWins` | 是 | 是（拍卖每月一次） |
| 8 云海渡的请帖 | 到访云海渡 / 声望 20 | `region.unlocked` / `reputation` | 是 | 是 |
| 9 四成 | 份额 ≥ 40% / 营业额 80,000 | `market.share` / `totals.revenue` | 是 | 是（靠流水） |
| 10 难单也有人接 | 委托收益 3,000 / 好感 8 | `totals.commissionReward` / `sect.favor` | 是 | 是 |
| 11 赤砂城的门路 | 到访赤砂城 / 第 50 天 | `region.unlocked` / `day` | 是 | 是 |
| 12 六成 | 份额 ≥ 60% / Lv.5 | `market.share` / `shopLevel` | 是 | 是（靠流水） |

- 份额 = 近 7 日玩家营业额 /（玩家 + 万通），万通营收完全确定、无随机；不读取未实现系统。
- 推进一步只写 `story.step` / `flags` / `completed`；日结只追加 `market.history`，不扣灵石、不改库存。
- 同一天重复收店不会重复记账；旧档缺 `market` 时从 0 开始，不影响继续经营。
- 80% 里程碑已建模但未做主线闸门，留给 M8-C。

## 四、测试与验证

- `node --check`：`market.mjs` / `story.mjs` / `game.mjs` / `ui.mjs` / `smoke_web.mjs` / `sim_full.mjs` 全部通过。
- Web 冒烟：`node code/tests/smoke_web.mjs` → 「冒烟测试通过」。新增断言覆盖：
  - 12 步数据、章节单调、16 种目标类型；
  - 第一~三章连续推进与 `finished` 状态；
  - 新档 / 存档往返 / 旧档默认值 / 脏档清洗；
  - 份额首日 12%、两日 15212、9 天窗口只计 7 天、同日幂等、脏历史去重排序。
- Godot：`GODOT TESTS PASS (334 checks)`，比 M8-A 增加 28 项，新增 `_test_market`。
- 100 天模拟（种子 777，无势力）：
  - Web：`storyStep 12 / storyCompleted 12 / storyFlags 12 / auctionWins 6 / marketShare 75 / sectFavor 25`。
  - Godot：`storyStep 12 / storyCompleted 12 / storyFlags 12 / auctionWins 5 / marketShare 75 / sectFavor 25`。
  - 两端第一~三章 12 步均在 100 天内完成；份额闸门 40% / 60% 未成为死锁点。
- 存档：Web 升 v12（v1~v11 可读）、Godot 升 v5（v1~v4 可读）；缺 `market` 时 `share = 0`。
- 打包：Web exe `7,501 KB / 83 assets`，`/data/story.json` 与 `/data/rivals.json` 均返回 200；Godot exe 以 `--headless --quit` 启动退出码 0。

## 五、遗留与后续

- 份额曲线按当前参数在 100 天末到 75%；若 M8-C 的 80% 里程碑要成为终局闸门，需在 M8-C 前用更长模拟复核，必要时调 `daily_base` / `daily_growth`。
- 顶栏同时存在「主线」与「份额」两个入口，窄屏会换行；已用 `flex-wrap` 兜底，M8-C 若再加终局入口需重排顶栏。
- 声望目前主要来自事件成功处理，20 的闸门对「只花钱消灾」的玩家仍可能偏慢；M8-C 若继续用声望做闸门，应先补一条可控的声望来源。
- 拍卖调参降低了对手上限浮动，属于全局平衡改动；已同步两端并写入方案，后续若要恢复难度需同时提高 `auction_wins` 的可达性。