# M11 方案：任务奖励与后续玩法

> 版本 v1.1 · 2026-12-13 · 状态：M11-A / M11-B 已实施并验证

## 一、目标

给主线与成就加上可感知的一次性奖励，让玩家在完成目标后能继续经营；后续再接日常任务，形成长期循环。

## 二、M11-A 奖励层

### 主线每步奖励

`story.json` 每步 `reward` 增加 `money`，推进时自动发放；已完成旧档不追溯。

| 章节 | 每步灵石 | 小计 |
|---|---|---|
| 第一章（1~6） | 100 / 150 / 200 / 250 / 300 / 400 | 1,400 |
| 第二章（7~9） | 800 / 1,000 / 1,500 | 3,300 |
| 第三章（10~12） | 1,800 / 2,200 / 3,000 | 7,000 |
| 第四章（13~15） | 4,000 / 5,000 / 6,000 | 15,000 |
| 第五章（16~18） | 8,000 / 12,000 / 20,000 | 40,000 |

全流程约 66,700 灵石。奖励在 `syncStory` 推进时加入 `state.money`，同一存档不会重复发放。

### 成就阶段奖励

新增 `achievement_milestones.json`：

| 解锁数 | 灵石 |
|---|---|
| 10 | 1,000 |
| 20 | 3,000 |
| 30 | 6,000 |
| 40 | 10,000 |
| 50 | 20,000 |

- 状态：`state.achievements.milestones = [10, 20, ...]`，记录已领取档位。
- 达到解锁数时自动发放；旧档会补领已经跨过的阶段，避免老玩家吃亏。
- 成就页显示「阶段奖励：10 项已领 / 20 项可领 / 30 项未达」。
- 合计 40,000，长期目标奖励。

### 界面

- 主线弹窗奖励显示 `奖励：文本 · 灵石 +N`。
- 成就页顶部显示阶段奖励状态。
- 日结文本列出主线奖励以外的阶段奖励。

### 存档

- Web `SAVE_VERSION` 16 → 17；Godot 9 → 10。
- 旧档缺 `achievements.milestones` 时以空数组开始，首次同步会补领已跨档位。

## 三、M11-B 日常任务（已实施）

- 每天 3 条，按 `day + seed` 确定性生成，完成后手动领取。
- 任务池 8 条：成交 8/15 单、营业额 3,000/8,000、炼制 1 炉、处理 1 次事件、伙计代接 3 位、今日净利 1,000。
- 按铺子等级过滤任务池；奖励 100~600 灵石。
- 日结生成次日任务并重置领取；未领取的当日任务过期。
- 新增 `state.daily` 与「任务」管理标签。
- 存档 Web v18 / Godot v11。

## 四、验收（M11-A / M11-B）

- 主线每步奖励只发一次，重复同步不重复加钱。
- 成就阶段奖励按解锁数发放，重复同步不重复领取；旧档补领已跨档位。
- 每日任务同日同种子一致、3 条不重复；完成可领、重复领失败、未完成不可领。
- 日结生成次日任务并重置领取状态。
- 存档往返保留 `achievements.milestones` / `daily`；旧档默认空。
- Web 冒烟、Godot headless 通过；100 / 160 天模拟正常。
- 两端 exe 重新打包并启动冒烟。

## 五、实施记录（M11-A，2026-12-13）

| 项 | 结果 |
|---|---|
| 数据 | `story.json` 18 步增加 `reward.money`；新增 `achievement_milestones.json` 5 档 |
| Web | `story.mjs` 推进发奖；`achievements.mjs` 阶段奖励；`game.mjs` 日结 / 存档 v17；`ui.mjs` 奖励展示 |
| Godot | `story.gd` 发奖；`achievements.gd` 阶段奖励；`game_state.gd` 日结 / 存档 v10；`manage_panel.gd` / `story_panel.gd` 展示 |
| 存档 | Web v17、Godot v10；旧档补领已跨阶段 |
| Web 冒烟 | 通过（主线奖励、幂等、阶段奖励、补领、存档、旧档） |
| Godot headless | `GODOT TESTS PASS (713 checks)` |
| Web 100 天模拟 | `storyStep 12 / achievements 35 / milestones 3 / money 44,776` |
| Godot 100 天模拟 | `storyStep 12 / achievements 35 / milestones 3 / money 82,418` |
| Web 160 天模拟 | `storyStep 18 / achievements 41 / milestones 4 / money 98,124` |
| Godot 160 天模拟 | `storyStep 18 / achievements 41 / milestones 4 / money 239,964` |
| 打包 | 两端 exe 重新打包并做启动冒烟 |

## 六、实施记录（M11-B，2026-12-13）

| 项 | 结果 |
|---|---|
| 数据 | 新增 `daily_tasks.json` 8 条 |
| Web | `daily.mjs` 生成 / 进度 / 领取；`game.mjs` 今日统计、日结生成、存档 v18；`ui.mjs` 任务标签 |
| Godot | `daily_tasks.gd`；`game_state.gd` 今日统计 / 日结 / 存档 v11；`manage_panel.gd` 任务标签 |
| 存档 | Web v18、Godot v11；旧档空每日任务 |
| Web 冒烟 | 通过（生成、领取、重复/未完成拒绝、日结重置、存档、旧档） |
| Godot headless | `GODOT TESTS PASS (728 checks)` |
| Web 100 天模拟 | `storyStep 12 / achievements 35 / milestones 3 / money 34,640` |
| Godot 100 天模拟 | `storyStep 12 / achievements 35 / milestones 3 / money 65,352` |
| Web 160 天模拟 | `storyStep 18 / achievements 42 / milestones 4 / money 230,861` |
| Godot 160 天模拟 | `storyStep 18 / achievements 42 / milestones 4 / money 312,980` |
| 打包 | 两端 exe 重新打包并做启动冒烟 |

## 七、决策与后续

- 主线奖励只对后续推进生效，不追溯旧档，避免一次性注入大量灵石。
- 成就用阶段奖励而非每项发钱，避免 50 次小额奖励刷屏与通胀。
- 阶段奖励按已解锁数补领，老档不亏。
- M11-B 日常任务负责“无限循环”；M11-A 只解决“完成目标有回报”。
- 后续若奖励通胀，可调低 `achievement_milestones.json` 与 `story.json` 的 `money`，不改代码。