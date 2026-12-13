# CodeReview · M8-A 主线目标骨架与序章 / 第一章

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-13 |
| 审查对象 | `data/story.json`、Web `story.mjs` / `game.mjs` / `ui.mjs` / `styles.css`、Godot `systems/story.gd` / `core/game_state.gd` / `core/data_loader.gd` / `core/save_manager.gd` / `ui/story_panel.gd` / `ui/top_bar.gd` / `ui/main.gd`、两端测试与模拟、文档 |
| 依据 | `docs/M8_PLAN.md` v1.1；`docs/DEV_CONVENTIONS.md` |
| 结论 | 可交付。Web 冒烟通过，Godot headless `306 checks` 通过，两端 100 天模拟第一章 6 步全通，两端 exe 重新打包并做启动冒烟 |

---

## 一、审查范围

**新增**：

- `data/story.json`：6 个连续目标，序章 + 第一章；每步含 `id` / `chapter` / `chapter_title` / `title` / `desc` / `objectives` / `reward`。
- `web/story.mjs`：`defaultStory` / `sanitizeStory` / `objectiveValue` / `objectiveProgress` / `storyStatus` / `syncStory`；只读状态，不写经济。
- `scripts/systems/story.gd`：与 Web 同名的目标判定与推进逻辑，13 种目标类型一一对应。
- `scripts/ui/story_panel.gd`：Godot 主线弹层，复用 `UITheme` 与全屏遮罩。

**修改**：

- `web/game.mjs`：`SAVE_VERSION` 10 → 11；新档写入 `story`；`endDay` 增参 `storyData` 并在日结后同步；`deserialize` 走 `sanitizeStory`。
- `web/ui.mjs`：启动加载 `story.json`；顶栏「主线」按钮（章节 · 标题 · 进度）；`openStoryModal` 展示目标、奖励、已完成；`render` 时同步主线并写提示。
- `web/styles.css`：主线按钮与弹层样式。
- `scripts/core/data_loader.gd`：新增 `story` 表。
- `scripts/core/game_state.gd`：`story` 字段、新档默认、`end_day` 同步、`to_dict` / `from_payload`。
- `scripts/core/save_manager.gd`：`SAVE_VERSION` 3 → 4。
- `scripts/ui/top_bar.gd`：`story_pressed` 信号、主线按钮、`_refresh_story`。
- `scripts/ui/main.gd`：创建并打开 `StoryPanel`，刷新时同步主线并输出推进提示。
- 测试与模拟：`smoke_web.mjs`、`test_runner.gd`、`sim_full.mjs`、`sim_100.gd` 全部接入主线。
- 文档：两份 README、`docs/M8_PLAN.md`。

**没改**：

- 店铺 / 客群 / 宗门 / 拍卖 / 委托 / 地区数值与经济公式。
- 存档槽结构、迁移入口与 `SaveStore` 键名。
- 管理面板标签结构：主线只做顶栏入口 + 独立弹层。

## 二、问题与修正

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| M8A-1 | **P0** | `systems/story.gd` → `game_state.gd` | 用全局 `class_name Story` 调用，headless 无编辑器类缓存时直接 `Parse Error: Identifier "Story" not declared`，autoload 加载失败，整个游戏起不来 | 改为 `const StorySystem = preload("res://scripts/systems/story.gd")`，自动加载不依赖全局类缓存 | ✅ 已修 |
| M8A-2 | **P1** | `game_state.gd` 等多个中文脚本 | 用 PowerShell `Set-Content` 做批量替换时按 ANSI 写回，中文注释与断言损坏（首行 `##` 行合并） | `git checkout` 恢复后逐处用编辑工具重做；批量替换一律禁用 `Set-Content` | ✅ 已修 |
| M8A-3 | **P1** | `smoke_web.mjs` | 断言「初始主线目标不应提前完成」按 `doneCount === 0` 写死，但新档 500 灵石已满足第 1 步的 450 灵石，测试误报 | 改为 `doneCount < objectiveCount`，语义是「第 1 步不能被整步跳过」；Godot 同名断言同步 | ✅ 已修 |
| M8A-4 | **P1** | `game.mjs` / `ui.mjs` | 主线只在 `endDay` 同步，玩家白天成交后顶栏进度不刷新，必须收店才前进 | `endDay` 日结同步 + Web `render()` / Godot `_refresh_all()` 刷新同步；`syncStory` 幂等，多次调用不会重复发奖励 | ✅ 已修 |
| M8A-5 | **P2** | `sim_full.mjs` | 两处 `Game.endDay` 只改了一处，另一处未传 `story`，模拟中主线推进不完整 | `Select-String` 定位两处后全部补参 | ✅ 已修 |
| M8A-6 | **P2** | `story.mjs` / `story.gd` | 旧档 / 脏档可能写入负数步数、重复旗标、空字符串 | 两端 `sanitize` 统一：步数夹到 ≥ 0、旗标与完成记录去重去空 | ✅ 已修 |
| M8A-7 | **P3** | 文档 | README 数据表数量、断言数、Review 份数与实际不一致 | 同步为 15 张表、306 checks、31 份报告 | ✅ 已修 |

## 三、目标设计核对

| 步 | 目标 | 读取字段 | 是否只读 | 是否可规划 |
|---|---|---|---|---|
| 1 开门第一单 | 成交 1 / 灵石 450 | `totals.deals` / `money` | 是 | 是 |
| 2 第一笔像样的买卖 | 营业额 1,500 / 成交 8 | `totals.revenue` / `totals.deals` | 是 | 是 |
| 3 一个人忙不过来 | 铺子 Lv.2 / 雇员 ≥ 1 | `shopLevel` / `employees` | 是 | 是 |
| 4 拜码头 | 好感 ≥ 5 / 委托收益 500 | `sect.favor` / `totals.commissionReward` | 是 | 是 |
| 5 开炉 | 任一生产建筑 Lv.1 / 营业额 8,000 | `production.*.level` / `totals.revenue` | 是 | 是 |
| 6 坊市新面孔 | Lv.3 / 营业额 20,000 / 灵石 10,000 | `shopLevel` / `totals.revenue` / `money` | 是 | 是 |

- 没有目标读取随机事件、随机掉落或未实现系统。
- 推进只写 `story.step` / `story.flags` / `story.completed`，不改灵石、库存、声望。
- 奖励全部是旗标 + 称号文案；不直接发钱，避免与平衡轮冲突。

## 四、测试与验证

- `node --check`：`story.mjs` / `game.mjs` / `ui.mjs` / `smoke_web.mjs` / `sim_full.mjs` 全部通过。
- Web 冒烟：`node code/tests/smoke_web.mjs` → 「冒烟测试通过」，新增主线断言覆盖数据、初始步、单步推进、连续跨 5 步、存档往返、旧档默认值、脏档清洗。
- Godot：`GODOT TESTS PASS (306 checks)`，比 M7 增加 19 项。
- 100 天模拟（种子 777，无势力）：
  - Web：`storyStep 6 / storyCompleted 6 / storyFlags 6`，营业额 1,120,802，铺子 Lv.5。
  - Godot：`storyStep 6 / storyCompleted 6 / storyFlags 6`，营业额 1,133,795，铺子 Lv.5。
  - 两端第一章 6 步均在 100 天内完成，第 5、6 步（开炉、Lv.3）未成为瓶颈。
- 存档：Web 升 v11、Godot 升 v4；v1~v10 / v1~v3 旧档读取后 `story.step = 0`，其余字段不受影响。
- 打包：Web / Godot exe 重新构建，headless 启动退出码 0。

## 五、遗留与后续

- 第 1 步的「450 灵石」在新档 500 灵石下天然满足，实际门槛是成交 1 单；保留该条是为了让面板显示「现金底线」，M8-B 可调整为更高数值或替换为净值条件。
- 顶栏按钮文案在长标题下会挤占空间；当前 6 步标题均为 5~7 字，实测未溢出，M8-B 需复核更长标题。
- `Story` 同时保留 `class_name` 与 `preload`；编辑器内可用全局名，运行时走 preload，二者指向同一脚本，不产生双实例（`RefCounted` 静态方法）。
- M8-B 的「坊市份额」尚未建模，`docs/M8_PLAN.md` 第十一节列出待确认项；本批不预埋半成品字段。
