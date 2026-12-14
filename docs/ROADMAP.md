# 开发路线图（ROADMAP）

> 版本 v1.2 · 2026-12-14 · 状态：**M15 已完成；下一步 M12-1-1（新手引导）**
> 本文件是**后续任务的唯一排期来源**。新增需求先在这里登记（拿到 ID），再写 `Mx_PLAN.md` 详案，确认后才动代码。

## 一、已完成基线（M0 ~ M15）

| 阶段 | 内容 | 状态 |
|---|---|---|
| M0 ~ M4 | 交易闭环、进货/货架、顾客分层、时辰雇工、炼丹炼器、宗门税赋、事件、拍卖/委托/寄卖、三地区、突破 | ✅ |
| M5 | 多存档（3 手动 + 自动）、三势力、Godot M5-4 移植 | ✅ |
| M6 / M7 | 炼丹房/炼器房拆分、18 个配方与建筑 Lv.5 | ✅ |
| M8 | 主线 18 步、万通商会坊市份额、三结局与二周目 | ✅ |
| M9 / M10 | 雇员属性、培养 Lv.1~5、成就 50 项、装修 9 项 | ✅ |
| M11 | 主线/成就阶段奖励、每日 3 条任务 | ✅ |
| Godot | G0~G4 + M5-4~M11-B 全部移植；headless 748 项断言 | ✅ |
| **M15** | **双端实现归一**：一致性夹具（4 组 × 48 断言）、Godot Web 导出取代 Web 版、brotli 传输 13.3 MB | ✅ |

**结论**：机制完整、**单一实现**（浏览器与桌面同一份 Godot 代码）、150 天可通关；缺口在「引导 / 节奏 / 内容量 / 音频 / 发布工程」，见下。

## 二、改动前后必须对照的基线数据

| 指标 | 当前值 | M12 目标 | 取值命令 |
|---|---|---|---|
| 100 天主线步数 | 12 / 18 | ≥ 14 | `DAYS=100 node code/tests/sim_full.mjs` → `STORY_TIMELINE` |
| 元婴初期（realm15）达成日 | 第 139 天 | ≤ 第 125 天 | 同上 → `CURVE_MARKS.realm15` |
| 100 天终局现金 | 63,744（sim_full） | ≥ 90,000 | `FACTION_SUMMARY.money` |
| 160 天主线 / 成就 | 18 / 42 | 保持 18 / ≥ 42 | `DAYS=160` 同上 |
| 双端一致性 | 35 字段零差异（4 组夹具） | 保持零差异 | `node code/tests/parity_gen.mjs` + Godot `parity_check` |
| Godot headless | 748 断言通过 | 保持通过 | 见 §四 |
| Web 首屏传输 | 13.3 MB（wasm brotli 6.9 + pck 6.0） | ≤ 15 MB | 浏览器 `encodedBodySize` |
| Web exe | 56.1 MB 磁盘 | ≤ 60 MB | `code/tools/build_web_exe.ps1` |

## 三、待办任务清单（按顺序执行）

图例：⏳ 待开发 · 🚧 进行中 · ✅ 完成 · ⛔ 阻塞

### M15 双端实现归一（已完成，P0）

> 详案：`docs/M15_PLAN.md`。动机：两端为两套独立实现（逻辑 ~8.1k 行、断言 ~1.5k 行、UI 8.7k 行），同种子 100 天曾出现 money −24.5% 等漂移。

| ID | 任务 | 主要交付物 | 依赖 | 状态 |
|---|---|---|---|---|
| M15-A1 | 模拟机器人策略对齐（调用顺序 / 建造 reserve / 选品口径） | `tests/godot/sim_core.gd` | — | ✅ |
| M15-A2 | 一致性夹具：生成器 + Godot 断言 + run_all 接入 | `tests/parity_gen.mjs` / `fixtures/*.json` / `godot/parity_check` | A1 | ✅ |
| M15-C1 | 导出模板安装 + Web preset + 包体/首屏实测 | `export_presets.cfg` / 实测记录 | A2 | ✅ |
| M15-C2 | 宿主 COOP/COEP + 浏览器首日成交实测 | `web/host/Program.cs` | C1 | ✅ |
| M15-C3 | 下线 Web 独立 UI，`game.mjs` 降级为 oracle；README/回归链路改口径 | 删除 3,702 行 + 文档 | C2 | ✅ |
| M15-D12 | wasm/pck brotli 预压缩（首屏 48.9 → 13.3 MB） | `tools/compress_web.mjs` + 宿主协商 | C3 | ✅ |

### M12 可发布基线（当前批次）

| ID | 任务 | 主要交付物 | 依赖 | 状态 |
|---|---|---|---|---|
| M12-0-1 | 文档一致性：修正 6 处漂移（README 状态、`code/README` 未实现项、`index.html` 标题、`smoke_web.mjs` 头注释、文档索引、GDD 结尾） | 文档改动 | — | ✅ |
| M12-0-2 | 一键回归脚本 `code/tests/run_all.ps1`（node --check → smoke → sim 100/160 → 打包 exe） | 新脚本 + README 用法 | M12-0-1 | ✅ |
| M12-0-3 | Godot 环境固化：版本/模板安装步骤写进 README，脚本校验 `godot --headless --quit` | README + 校验脚本 | — | ✅（M15 已装 4.4 + 模板） |
| M12-1-1 | 新增 `code/data/tutorial.json`（6 步）与 `state.tutorial` 字段 | 数据表 + 状态 | M12-0-2 | ✅ |
| M12-1-2 | 引导逻辑：推进条件、跳过、旧档不触发（**仅 Godot 实现**） | `systems/tutorial.gd` + `game_state.gd` | M12-1-1 | ⏳ |
| M12-1-3 | 引导表现：老周对话框 + 高亮 + 非目标入口置灰 | UI 改动 | M12-1-2 | ⏳ |
| M12-1-4 | 存档迁移 Godot v12→v13 + 旧档默认已引导 | 迁移 + 用例 | M12-1-2 | ⏳ |
| M12-2-1 | 委托刷新与主线门槛解耦（`story_4` 委托收益 500 → 300，或 `commissionInterval` 30 → 15 天） | `story.json` / `rules` | M12-1-4 | ⏳ |
| M12-2-2 | 委托需求货品在进货页标记 + 「一键备货」 | 规则 + UI | M12-2-1 | ⏳ |
| M12-2-3 | 自动补货保留金（不低于当日房租 + 工资） | `game_state.gd` / `economy.gd`（+ oracle 同步） | M12-2-1 | ⏳ |
| M12-2-4 | 元婴金钱墙校准 + `sim_full` 曲线阈值断言化 | 数值 + 测试 | M12-2-3 | ⏳ |

### M13 内容厚度（P1，M12 完成后启动）

| ID | 任务 | 主要交付物 | 依赖 | 状态 |
|---|---|---|---|---|
| M13-1 | 骚扰/随机事件 4 → 20（地区/势力/季节变体） | `events.json` | M12 完成 | ⏳ |
| M13-2 | 顾客 7 → 12 类 + 具名剧情顾客 8 位（先小批验证） | `customers.json` + 具名表 | M13-1 | ⏳ |
| M13-3 | 货品 55 → 90、配方 18 → 26（纯数据，不动代码） | `goods.json` / `recipes.json` | M13-2 | ⏳ |
| M13-4 | 势力专属客群权重 / 配方 / 拍卖委托（M5-3 遗留） | `faction_goods.json` + 过滤 | M13-3 | ⏳ |

### M14 发布与长线（P2，按需插入）

| ID | 任务 | 主要交付物 | 依赖 | 状态 |
|---|---|---|---|---|
| M14-1 | 音频层：`EventBus` 接 BGM + 6 个交互音 + 稀有反馈 | 音频总线 + 素材 | M13-1 | ⏳ |
| M14-2 | 元婴中期之后的修为出口（天赋/无相/沙盒），解决 160 天 448k 修为溢出 | 新系统方案 | M12 完成 | ⏳ |
| M14-3 | 难度 / 沙盒 / 快进（GDD 风险 #7 的应对） | 新系统方案 | M14-2 | ⏳ |
| M14-4 | 发布工程：应用图标、版本信息、代码签名、导出排除 `tests/`、发布说明 | 打包链路 | M12-0-3 | ⏳ |

## 四、每批任务的固定六步

1. **方案**：在 `docs/M12_PLAN.md`（或对应 Mx_PLAN）写下该批范围、数据结构、验收；含**方案自检**表。
2. **实现**：数据驱动优先；数值进 `code/data/*.json`；逻辑与表现分离。
3. **自检**：`node --check`、`smoke_web.mjs`、`sim_full.mjs`（100 / 160 天）、`parity_gen` + `parity_check`、Web 导出与打包；Godot 侧 `test_scene.tscn`。一键入口：`run_all.ps1 -WithGodot`。
4. **CodeReview**：按 `DEV_CONVENTIONS` 出具 `docs/reviews/REVIEW-<日期>-<主题>.md`，P0/P1 必须修。
5. **回填**：计划文档补「实施记录」，偏差写明原因；README 与实现保持一致。
6. **提交**：`feat|fix|docs|chore: <说明>`，一批一个提交。

**禁止**：跳过方案直接写代码；一批里混两个不相关功能；旧档直接丢弃；把数值写进脚本常量。

## 五、横切约定（M15 后）

| 层 | 归宿 | 说明 |
|---|---|---|
| 规则 / 数值 / 数据表 | `code/data/*.json` + `code/scripts/core/rules.gd` | 唯一真源，双端共用 |
| 系统逻辑 | `code/scripts/systems/*.gd` | **唯一实现**；改完必须让 `parity_check` 继续通过 |
| 数值 oracle | `code/web/game.mjs` | 只服务 Node 模拟与一致性夹具，**不承载玩法 UI** |
| 表现 / 交互 / 引导 | `code/scripts/ui/*.gd` | 唯一产品形态 |
| 浏览器交付 | Godot Web 导出 + `host/Program.cs` | 与桌面同一份代码 |

**新功能只需写一份 GDScript**。若改动影响数值，必须同步 `game.mjs` 并重跑 `parity_gen` 更新夹具，否则 `run_all` 会在 parity 步骤失败。

## 六、决策记录

| # | 事项 | 结论 | 状态 |
|---|---|---|---|
| D1 | Web 是否冻结功能开发 | **已修订**：Web 独立 UI/逻辑双写已下线（M15-C3），浏览器端由 Godot Web 导出提供；`game.mjs` 保留为数值 oracle | 已生效 |
| D2 | 优先级 | **引导 > 前期节奏 > 内容量 > 音频 > 长线模式** | 执行中 |
| D3 | Godot 环境 | 已装 Godot 4.4 便携版 + 4.4.stable 导出模板；`run_all.ps1 -WithGodot` 可全绿 | 已解决 |
| D4 | 事件扩容方式 | 纯 JSON + 现有 `type` 枚举扩展，不新增系统 | 待 M13 方案确认 |
| D5 | 事件/顾客是否只做数据 | 是；新 `type` 只改 GDScript，并同步 oracle 与夹具 | 待 M13 方案确认 |
| D10 | 双端实现是否归一 | **A+C 已落地**：一致性夹具 + Godot Web 导出取代 Web 版；否决 Rust/QuickJS 共享核心 | 已完成 |
| D11 | Web 是否切线程导出 | **暂不启用**：回合制无实时压力，避免收窄兼容性与内存翻倍 | 可推翻，需 A/B |
| D12 | wasm/pck 是否 brotli 预压缩 | **已实施**：q9 生成 `.br`，wasm 41.7→6.9 MB，宿主按 `Accept-Encoding` 协商 | 已完成 |

## 七、变更记录

| 日期 | 变更 |
|---|---|
| 2026-12-14 | 创建；确定 M12/M13/M14 三批任务与执行规则 |
| 2026-12-14 | M12-0-1 / M12-0-2 完成（文档一致性 + `run_all.ps1`），评审见 `reviews/REVIEW-2026-12-14-m12-0-baseline.md` |
| 2026-12-14 | 插入 M15 双端归一（D10=A+C）；M12/M13/M14 顺延；Godot 4.4 便携版就位 |
| 2026-12-14 | M15 完成：模拟器策略对齐后 4 组夹具 48 项断言全过；Web 改由 Godot Web 导出（48.9 MB），下线独立 UI |
| 2026-12-14 | M15-D12 完成：brotli 预压缩，首屏传输 48.9 → 13.3 MB；D11 定为暂不启用线程导出；提交 `bd65b79` / `4fc274c` |
| 2026-12-14 | 文档更新：M12-0-3 标记完成（Godot 4.4 + 模板已装）、M12-1/-2 口径改为仅 GDScript、基线表换为归一后指标；下一步 M12-1-1 |
| 2026-12-14 | M12-1-1 完成：`tutorial.json`（6 步）+ `state.tutorial` 字段与清洗；Godot 断言 748 → 808；评审见 `reviews/REVIEW-2026-12-14-m12-1-1-tutorial-data.md` |
