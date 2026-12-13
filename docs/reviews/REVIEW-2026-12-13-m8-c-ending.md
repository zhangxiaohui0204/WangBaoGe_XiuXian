# CodeReview · M8-C 第四~五章、三结局与二周目

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-13 |
| 审查对象 | `data/story.json` / `data/endings.json` / `data/rivals.json`、Web `endings.mjs` / `story.mjs` / `game.mjs` / `ui.mjs` / `styles.css`、Godot `systems/endings.gd` / `systems/story.gd` / `core/game_state.gd` / `core/data_loader.gd` / `core/rules.gd` / `core/save_manager.gd` / `ui/ending_panel.gd` / `ui/story_panel.gd` / `ui/top_bar.gd` / `ui/main.gd`、两端测试与模拟、文档 |
| 依据 | `docs/M8_PLAN.md` v1.3；用户确认的 1~6 条 M8-C 口径 |
| 结论 | 可交付。Web 冒烟通过，Godot headless `370 checks` 通过；100 天模拟第一~三章 12/18，160 天模拟 18/18、三结局解锁并择道；两端 exe 重新打包并启动冒烟 |

---

## 一、审查范围

**新增**：

- `data/endings.json`：飞升 / 万宝阁主 / 新九洲，各自 `requirements` 复用主线目标类型。
- `web/endings.mjs`：结局状态、条件进度、择道、二周目继承清洗。
- `scripts/systems/endings.gd`：与 Web 同规则的 Godot 实现。
- `scripts/ui/ending_panel.gd`：结局卡片、条件、选择按钮与二周目入口。

**修改**：

- `data/story.json`：追加第四~五章 6 步，共 18 步；新增 `cultivation` / `ending_ready` 目标。
- `data/rivals.json`：日营收基准 7600 → 5000、增长 12 → 4，让 80% 在 160 天内可达。
- `web/story.mjs`：目标值/进度/状态/推进接受 `endingsData`；新增 `cultivation` 与 `ending_ready`。
- `web/game.mjs`：`SAVE_VERSION` 12 → 13；新档接受 `legacy` 并给开局声望 +5；新档/反序列化接入 `ending` / `legacy`；`endDay` 增第 9 参 `endingData`。
- `web/ui.mjs`：加载 `endings.json`；顶栏结局入口；结局页、择道、二周目；主线页完成文案指向结局。
- `web/styles.css`：结局入口与卡片样式。
- `scripts/systems/story.gd`：同上新增两种类型；`status` / `sync` 接受 `endings`。
- `scripts/core/game_state.gd`：`ending` / `legacy` 字段、默认值、日结传入结局表、新档继承、存档读写。
- `scripts/core/data_loader.gd`：新增 `endings` 表；`save_manager.gd` 升 v6；`rules.gd` 新增 `legacyReputationBonus`。
- `scripts/ui/top_bar.gd`：结局入口与 `_refresh_ending`；`main.gd` 接入结局弹层、择道刷新与二周目重开；`story_panel.gd` 完成文案。
- 测试与模拟：`smoke_web.mjs`、`test_runner.gd`、`sim_full.mjs`、`sim_100.gd` 接入 18 步、三结局、二周目；模拟支持 `DAYS` / `--days` 与时间线输出。
- 文档：两份 README、`docs/M8_PLAN.md`。

**没改**：

- 经济公式、价格、客流、税赋、委托、迁店与拍卖结算逻辑；结局与二周目不写经济。
- 存档槽结构与迁移入口。
- 管理面板标签结构：结局是顶栏入口 + 独立弹层。

## 二、问题与修正

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| M8C-1 | **P0** | `systems/story.gd` | `var target := max(0, int(...))` 从 `Variant` 推断类型，工程把警告当错误，`story.gd` 解析失败，进而 `StorySystem.sync` 全部变成 Nonexistent function | 改为 `var target: int = ...`，重跑 headless 全绿 | ✅ 已修 |
| M8C-2 | **P0** | `systems/endings.gd` | 脏档里 `chosen` 是数字时，`String(数字)` 在 Godot 4 报 `Nonexistent 'String' constructor`，存档清洗失败 | 统一改用 `str(...)`；Web 端 `String()` 行为不同，但输出一致 | ✅ 已修 |
| M8C-3 | **P1** | `data/rivals.json` | 旧参数（7600 / 12）下 160 天份额峰值只有 76%，用户确认的 80% 门槛与「万宝阁主」结局不可达 | 基准下调为 5000、增长 4；两端 160 天份额 81%（峰值 84%），40/60/80 分别在约第 48 / 57 / 82 天达成 | ✅ 已修 |
| M8C-4 | **P1** | `story.json` / 模拟 | 第四~五章依赖元婴（96,000 灵石）与 150 天，最初只跑 100 天无法验证终局 | 模拟支持 `DAYS` 环境变量；100 天验证第一~三章，160 天验证终局；两端 160 天均 18/18 | ✅ 已修 |
| M8C-5 | **P2** | `story.mjs` / `story.gd` | 第 18 步 `ending_ready` 需要结局数据，若只传 story 会永远为 0 | `status` / `sync` 增加可选 `endings` 参数，所有调用点（UI、日结、测试、模拟）统一传入 | ✅ 已修 |
| M8C-6 | **P2** | `game.mjs` / `game_state.gd` | 新增 `ending` / `legacy` 后旧档缺失字段，若不处理会在 UI 读取时报错 | 两端 `sanitize` 默认 `{ chosen: "", day: 0 }` / `{ runs: 0, endings: [] }`；旧档按未通关处理 | ✅ 已修 |
| M8C-7 | **P2** | `endings.mjs` / `endings.gd` | 择道后重复选择、条件未达成选择、同局改选都应有明确失败 | `choose` 校验未知 id、已择道、条件未达成；测试覆盖三种失败 | ✅ 已修 |
| M8C-8 | **P3** | 文档 | README 数据表数量、存档版本、断言数、Review 份数、M8-B 份额记录与调参后不一致 | 全部同步，并在 M8-C 决策里注明 75% 是旧参数 | ✅ 已修 |

## 三、目标与结局核对

| 步 | 目标 | 读取字段 | 是否只读 | 是否可规划 |
|---|---|---|---|---|
| 13 元婴之资 | 修为 250,000 / 建筑 Lv.4 | `cultivation` / `production` | 是 | 是 |
| 14 万通的账本 | 委托 4,500 / 好感 20 | `totals.commissionReward` / `sect.favor` | 是 | 是 |
| 15 九洲货路 | 云海渡 / 赤砂城 / 100 天 | `region.unlocked` / `totals.days` | 是 | 是 |
| 16 元婴 | 元婴初期 / 修为 300,000 | `realmIndex` / `cultivation` | 是 | 是 |
| 17 万宝阁主 | 份额 80% / 营业额 2,000,000 | `market.share` / `totals.revenue` | 是 | 是 |
| 18 择道 | 任一结局 / 150 天 | 结局条件 / `totals.days` | 是 | 是 |

- 三结局分别对应修为、经营、商路三条线，条件全部可规划、无随机掉落。
- `ending_ready` 只读结局条件，不写状态；择道只写 `ending` / `legacy`，不改灵石、库存、声望。
- 二周目只改开局声望（+5），并把 `legacy` 带入新档；经营进度全部重置。

## 四、测试与验证

- `node --check`：`endings.mjs` / `story.mjs` / `game.mjs` / `ui.mjs` / `smoke_web.mjs` / `sim_full.mjs` 全部通过。
- Web 冒烟：`node code/tests/smoke_web.mjs` → 「冒烟测试通过」。新增覆盖：
  - 18 步数据、3 个结局数据、18 种目标类型；
  - 第四~五章连续推进与 `finished`；
  - 三结局解锁、择道、重复选择失败、条件未达成失败；
  - 存档往返保留 `ending` / `legacy`；v12 旧档默认未通关；
  - 二周目声望 15、继承结局图鉴、重置主线/份额/经济。
- Godot：`GODOT TESTS PASS (370 checks)`，比 M8-B 增加 36 项，新增 `_test_endings`。
- 100 天模拟（种子 777，无势力）：
  - Web：`storyStep 12 / storyCompleted 12 / marketShare 83 / auctionWins 6`。
  - Godot：`storyStep 12 / storyCompleted 12 / marketShare 83 / auctionWins 5`。
  - 第一~三章 12 步在两端 100 天内完成；第四~五章尚未开始，符合验收口径。
- 160 天模拟（种子 777，无势力）：
  - Web：`storyStep 18 / ending ending_merchant / endingUnlocked 3 / marketShare 81 / cultivation 392,696`。
  - Godot：`storyStep 18 / ending ending_merchant / endingUnlocked 3 / marketShare 81 / cultivation 394,055`。
  - 两端均在 160 天内走完 18 步、三结局全部解锁，并成功择道写入 `legacy`。
- 时间线：份额 40% / 60% / 80% 分别在约第 48 / 57 / 82 天；主线第 18 步 Web 第 156 天、Godot 第 150 天。
- 存档：Web 升 v13（v1~v12 可读）、Godot 升 v6（v1~v5 可读）。
- 打包：Web exe `7,517 KB / 85 assets`，`story.json` / `endings.json` 均 200；Godot exe `--headless --quit` 退出码 0。

## 五、遗留与后续

- Web 端第 18 步在第 156 天才完成，距离 160 天验收只有 4 天余量；若后续再加章节或提高元婴成本，需要重新校准或延长模拟。
- 元婴突破受现金流限制，模拟里 Web 到第 156 天才凑够 96,000；真实玩家会主动存钱，体感会更快。这是模拟策略问题，不是规则问题。
- 二周目目前只从结局页进入；标题界面还没有「二周目」入口，后续若要支持从标题直接开二周目，需要把 `legacy` 单独持久化。
- 三个结局的奖励目前只有称号与文案，未解锁专属货；若 M9 要做收藏系统，可在 `endings.json` 增加 `unlocks` 字段。