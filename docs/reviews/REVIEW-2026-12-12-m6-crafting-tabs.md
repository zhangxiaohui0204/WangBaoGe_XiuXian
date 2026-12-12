# CodeReview · M6 炼丹房 / 炼器房标签拆分

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-12 |
| 审查对象 | `data/buildings.json`、`web/ui.mjs`、`web/game.mjs`（注释）、`scripts/ui/manage_panel.gd`、`scripts/systems/crafting.gd`（注释）、两端测试与文档 |
| 依据 | `docs/M6_PLAN.md` v1.0；`docs/DEV_CONVENTIONS.md` |
| 结论 | 可交付。Web 冒烟通过，Godot headless `267 checks` 通过，100 天模拟通过，两端重新打包并通过启动冒烟 |

---

## 一、审查范围

**修改**：

- `data/buildings.json`：`alchemy` / `forge` 显示名改为「炼丹房」「炼器房」。
- `web/ui.mjs`：面板标签同步改名；建筑页新增「下一级解锁」提示；配方行与 tooltip 带上建筑名；规则说明改名。
- `scripts/ui/manage_panel.gd`：管理面板由 6 个标签拆成 7 个，新增 `alchemy` / `forge`；`_build_crafting()` 重构为 `_build_building(building_id)`；未解锁配方由隐藏改为置灰展示；补升级条件提示。
- `scripts/systems/crafting.gd`、`web/game.mjs`：仅改注释文案。
- 测试：Web 冒烟与 Godot `test_runner.gd` 补等级门槛、升级条件、法器解锁、标签存在性用例。
- 文档：`docs/M6_PLAN.md`、根 `README.md`、`code/README.md`。

**没改**：

- 配方内容、建筑等级上限（仍 3 级）、经济数值、生产槽公式、存档结构。
- `main.gd` 的信号接口。

## 二、问题与修正

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| R1 | **P1** | `manage_panel.gd` | 原实现只在 `level > 0` 时渲染配方，未建建筑时看不到任何配方，也看不到升级能解锁什么 | 移出 `level > 0` 分支，按建筑全量渲染；未解锁置灰 | ✅ 已修 |
| R2 | **P1** | `manage_panel.gd` | 升级按钮禁用但不说明原因，玩家不知道差铺子等级还是灵石 | 按钮下补「需铺子 Lv.X」/「灵石不足：需 N，现有 M」 | ✅ 已修 |
| R3 | **P2** | `manage_panel.gd` | 6 个标签等分，改 7 个后中文标签可能挤压 | `SIZE_EXPAND_FILL` 等分 + 13px 字号；headless 无布局告警 | ✅ 已缓解 |
| R4 | **P2** | `smoke_web.mjs` | 新用例先升到 Lv.2 再断言「Lv.1 不能炼聚气散」，顺序错误导致 FAIL | 把等级门槛断言移到升级之前 | ✅ 已修 |
| R5 | **P2** | `test_runner.gd::_panel_text` | 首版只遍历 `_body` 直接子节点，配方行标签在 `HBoxContainer` 内，取不到文本 | 递归收集所有 `Label` | ✅ 已修 |
| R6 | **P3** | `web/game.mjs`、`crafting.gd` | 旧注释仍写「炼丹阁/炼器阁」 | 同步改名；M4 历史方案与旧 Review 不回改 | ✅ 已修 |

## 三、行为对照

| 场景 | Web | Godot |
|---|---|---|
| 标签 | 「炼丹房」「炼器房」 | 「炼丹房」「炼器房」 |
| 未解锁配方 | 显示，按钮置灰，标「需 X Lv.N」 | 显示「【需 Lv.N】」，按钮禁用 + tooltip |
| 升级条件 | 按钮禁用 + tooltip + 状态行 | 按钮禁用 + tooltip + 状态行 |
| 下一级解锁 | 「下一级解锁：聚气散」 | 同 |
| 满级 | 「已是最高等级」 | 「已是最高等级。」 |

## 四、测试与验证

- `node --check`：`ui.mjs` / `game.mjs` / `smoke_web.mjs` / `sim_full.mjs` 全部通过。
- Web：`node code/tests/smoke_web.mjs` → 「冒烟测试通过」。
- Godot：`--headless --path code res://tests/godot/test_scene.tscn` → `GODOT TESTS PASS (267 checks)`。
- 100 天模拟：Web 与 Godot 均正常完成，无异常。
- 打包：`build/TobeGodShop.exe` 7,470 KB（assets 79）；`build/TobeGodShopGodot.exe` 102,934,880 B；exe `--headless --quit-after 3` 退出码 0。

## 五、遗留与后续

- 法宝/法器内容仍偏少：可炼制法器仅「赤铜小钟」一件，炼器 Lv.3 解锁的是武器。作为内容项另行评估。
- 建筑等级仍为 3 级；是否扩到 5 级与铺子对齐，待产品确认。
- `M4_PLAN.md §4.7.1` 的「生产槽 = 1 + 建筑等级」与数据 1/2/3 不一致，已在 M6 方案中记录，未在本轮改数值。
