# CodeReview · M10-B 收尾包：标题二周目、结局图鉴与代接上限

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-13 |
| 审查对象 | Web `save_store.mjs` / `endings.mjs` / `ui.mjs` / `styles.css`、Godot `core/save_manager.gd` / `systems/endings.gd` / `ui/title_screen.gd` / `ui/ending_panel.gd` / `ui/main.gd`、`rules` 与两端测试/模拟、文档 |
| 依据 | `docs/M10_PLAN.md` v1.1 第九节 |
| 结论 | 可交付。Web 冒烟通过，Godot headless `484 checks` 通过；100 / 160 天模拟正常，两端 exe 重新打包并启动冒烟 |

---

## 一、审查范围

**新增**：

- Web 全局结局图鉴：`tobegod_shop_legacy_v1` 存储键；`readLegacy` / `writeLegacy` / `recordLegacy` / `clearLegacy`。
- Godot 全局结局图鉴：`user://legacy.json`；`load_legacy` / `save_legacy` / `record_legacy`。
- `Endings.mergeLegacy` / `Endings.merge_legacy`：次数取较大值，结局取并集。

**修改**：

- Web 标题界面新增「二周目」按钮与继承记录；二周目进入道途选择。
- Godot `TitleScreen` 新增「二周目」按钮与继承记录；`main.gd` 用 `_pending_legacy` 把图鉴传入新周目。
- 结局页每张卡片增加「图鉴：已见 / 未收录」。
- 择道时写入全局图鉴；读档时把全局图鉴合并回存档。
- `autoServeBudgetCap` 800 → 1000，售卖总额附加 30 → 40。
- 主线和存档版本不变（Web v15 / Godot v8）。

**没改**：

- 结局条件、主线步骤、经济公式与存档槽结构。

## 二、问题与修正

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| M10B-1 | **P1** | `smoke_web.mjs` | 新图鉴测试变量 `legacyMem` 与存档测试同名，脚本语法错误 | 改名 `galleryMem` | ✅ 已修 |
| M10B-2 | **P1** | `save_store.mjs` | 只从当前存档读 legacy 会导致标题界面看不到历史结局 | 增加独立图鉴存储键，读档时合并回状态 | ✅ 已修 |
| M10B-3 | **P1** | `main.gd` | 二周目从标题进入时需要把图鉴带到新周目，但道途选择回调没有上下文 | 增加 `_pending_legacy`，在新游戏创建时传入，取消时清空 | ✅ 已修 |
| M10B-4 | **P2** | 代接上限 | 提高上限后 Godot 模拟的 `clerkServed` 仍为 1：伙计等待耐心让客人不易超时，代接主要是收店兜底 | 保留上限调整；在文档记录“代接不是主路径”，不继续加码 | ✅ 已记录 |
| M10B-5 | **P2** | `save_manager.gd` | 每次读档都会写一次全局图鉴，产生 `.bak` | 合并结果只在变化时也有写入；当前实现简单可靠，接受额外写入 | ✅ 可接受 |
| M10B-6 | **P3** | 文档 | Review 份数、断言数、模拟数据 | 同步为 36 份、484 checks、150 天完成 | ✅ 已修 |

## 三、行为核对

| 场景 | 期望 | 结果 |
|---|---|---|
| 新环境打开标题 | 不显示二周目 | ✅ |
| 已择道后回标题 | 显示二周目 + 已见结局数 | ✅ |
| 标题二周目 | 选择道途后以图鉴开局，声望 +5 | ✅ |
| 读旧档 | 存档图鉴与全局图鉴合并 | ✅ |
| 结局页 | 三张卡分别显示已见 / 未收录 | ✅ |
| 择道 | 当前存档与全局图鉴同时更新 | ✅ |

## 四、测试与验证

- `node --check`：`ui.mjs` / `save_store.mjs` / `endings.mjs` / `smoke_web.mjs` 通过。
- Web 冒烟：图鉴读、写、合并、清空；二周目继承；全部通过。
- Godot：`GODOT TESTS PASS (484 checks)`，新增图鉴合并断言。
- 100 天模拟：两端 `storyStep 12 / storyCompleted 12 / marketShare 83`；Web `autoServed 6`、Godot `clerkServed 1`。
- 160 天模拟：两端 `storyStep 18 / ending ending_merchant / endingUnlocked 3 / marketShare 82`，第 18 步第 150 天完成，留 10 天余量；Web `autoServed 15`。
- 打包：两端 exe 重新构建，Web 静态资源与新 JSON 正常返回，Godot 启动退出码 0。

## 五、遗留与后续

- 标题二周目仍进入道途选择；若要做“一键沿用上局势力”，需要额外持久化最近势力。
- 全局图鉴与平台绑定（Web localStorage / Godot user 文件），不跨端同步。
- 代接上限提高后 Web 代接单数增加，Godot 因耐心机制仍以手动接待为主；如果后续希望伙计承担更多客流，需要单独调整等待/代接触发规则，而不是继续抬高预算上限。
- 160 天余量 10 天，短期足够；加新章节前仍需重跑模拟。