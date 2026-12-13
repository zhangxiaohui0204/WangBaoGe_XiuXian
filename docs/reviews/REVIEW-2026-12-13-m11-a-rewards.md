# CodeReview · M11-A 主线奖励与成就阶段奖励

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-13 |
| 审查对象 | `data/story.json` / `data/achievement_milestones.json`、Web `story.mjs` / `achievements.mjs` / `game.mjs` / `ui.mjs`、Godot `systems/story.gd` / `systems/achievements.gd` / `core/game_state.gd` / `core/data_loader.gd` / `core/save_manager.gd` / `ui/manage_panel.gd` / `ui/story_panel.gd`、两端测试与模拟、文档 |
| 依据 | `docs/M11_PLAN.md` v1.0 |
| 结论 | 可交付。Web 冒烟通过，Godot headless `713 checks` 通过；100 / 160 天模拟正常；两端 exe 重新打包并启动冒烟 |

---

## 一、审查范围

**新增**：

- `story.json` 每步 `reward.money`：合计约 66,700。
- `achievement_milestones.json`：10/20/30/40/50 项 → 1,000 / 3,000 / 6,000 / 10,000 / 20,000。
- `state.achievements.milestones`：记录已领取档位。

**修改**：

- Web `story.mjs`：推进时发放灵石，`advanced` 带 `money`。
- Web `achievements.mjs`：阶段奖励状态、发放、补领。
- Web `game.mjs`：日结发放、存档 v17、日报字段。
- Web `ui.mjs`：主线奖励显示、成就页阶段奖励、日结提示。
- Godot `story.gd`：同步发奖；`achievements.gd`：阶段奖励；`game_state.gd`：日结 / 存档 v10。
- Godot `manage_panel.gd` / `story_panel.gd`：奖励展示。
- 测试与模拟：`smoke_web.mjs`、`test_runner.gd`、`sim_full.mjs`、`sim_100.gd`。
- 文档：`docs/M11_PLAN.md`、两份 README。

## 二、问题与修正

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| M11A-1 | **P1** | `story.mjs` / `story.gd` | 主线奖励必须只在推进时发一次，否则每次 `syncStory` 都会加钱 | 奖励写在步推进的分支内，推进后 `step` 已改变；测试覆盖重复同步 | ✅ 已修 |
| M11A-2 | **P1** | 阶段奖励 | 旧档已解锁成就但没有 `milestones`，不补领会少拿奖励 | 首次 `grant` 按当前解锁数补领所有已跨档位 | ✅ 已修 |
| M11A-3 | **P2** | 存档 | 新增 `milestones` 字段需要兼容旧档 | 双端 `sanitize` 默认空数组；Web v17 / Godot v10 | ✅ 已修 |
| M11A-4 | **P2** | 界面 | 主线奖励只显示文本，玩家看不到灵石 | 主线弹窗拼出 `文本 · 灵石 +N`；成就页显示阶段状态 | ✅ 已修 |
| M11A-5 | **P2** | 日结 | 阶段奖励不写日结文本 | `report.achievementMilestones` 加入日结提示 | ✅ 已修 |
| M11A-6 | **P3** | 文档 | 数据表数量、存档版本、断言数、模拟数据 | 同步为 21 张表、v17 / v10、713 checks | ✅ 已修 |

## 三、奖励核对

| 项 | 规则 | 一次性 |
|---|---|---|
| 主线 1~18 步 | 100 ~ 20,000 灵石 | 是（按 step 推进） |
| 成就阶段 | 10/20/30/40/50 项 → 1,000/3,000/6,000/10,000/20,000 | 是（按 milestones 记录） |
| 旧档 | 主线不追溯；成就阶段补领 | — |

- 总奖励约 106,700，相对于 160 天 260 万流水是温和补贴。
- 没有新增货币，也没有随机奖励。

## 四、测试与验证

- Web 冒烟：第一单 +100 且重复同步不重复；阶段奖励 10/20 档发放与幂等；存档保留 `milestones`；旧档空。
- Godot：`GODOT TESTS PASS (713 checks)`，含主线奖励与阶段奖励断言。
- Web 100 天：`storyStep 12 / achievements 35 / milestones 3 / money 44,776`。
- Godot 100 天：`storyStep 12 / achievements 35 / milestones 3 / money 82,418`。
- Web 160 天：`storyStep 18 / achievements 41 / milestones 4 / money 98,124`。
- Godot 160 天：`storyStep 18 / achievements 41 / milestones 4 / money 239,964`。
- 存档：Web v17、Godot v10。
- 打包：两端 exe 重新构建，启动冒烟通过。

## 五、遗留与后续

- 主线奖励只对后续推进生效；旧档已经完成的步骤不会补发，避免一次性注资。
- 成就阶段奖励只到 50 项；继续扩成就时需要追加档位或延长表。
- 阶段奖励总额 40,000，对后期玩家偏低，但避免与经营收入竞争；如需要可后续调高。
- **M11-B 日常任务**负责长线循环：每天 3 条、领取奖励、日结重置。