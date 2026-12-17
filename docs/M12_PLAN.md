# M12 方案：可发布基线（工程自洽 + 新手引导 + 前期节奏）

> 版本 v1.1 · 2026-12-14 · 状态：**M12-0 已完成；M12-1 / M12-2 待实施（口径已按 M15 归一调整）**
> 排期来源：`docs/ROADMAP.md` §三 M12；本文件只覆盖 M12 三批。

## 一、目标

把「机制完整」变成「新人能上手、前中期不空转、仓库状态自洽」：

1. **M12-0**：文档与回归链路自洽，任何人一条命令就能验证两端。
2. **M12-1**：新档 6 步强制引导（老周），老档/二周目不被打扰。
3. **M12-2**：修掉前 60 天的主线停滞与第 100~139 天的金钱墙，并把模拟指标变成可判定阈值。

**不做**：不新增经济系统、不扩内容量（留给 M13）、不做音频（M14）。

## 二、M12-0 工程基线

### M12-0-1 文档一致性（6 处）

| 位置 | 现状 | 应改为 |
|---|---|---|
| `README.md:6` | 「Web 验证版 M5 全功能可玩」 | M11 已全部落地，并指向 `docs/ROADMAP.md` |
| `README.md:37` | 文档索引只到 `M1~M8_PLAN` | 补 M9 / M10 / M10_C / M10_D / M11 / M12 与 `ROADMAP.md` |
| `code/README.md:1` | 「万宝阁 · M5 验证版」 | M11 验证版 |
| `code/README.md:142` | 「尚未实现：装修系统…」 | 装修已实现，改为真实待办（引导/音频/内容量/沙盒） |
| `code/web/index.html:5` | `<title>万宝阁 · M4 Web 验证版</title>` | M11 |
| `code/tests/smoke_web.mjs:9` | 「存档 v18」 | v19（M12-1 后为 v20） |
| `docs/GDD.md:768` | 「下一步进入 M0 灰盒」 | 指向 ROADMAP |

### M12-0-2 一键回归 `code/tests/run_all.ps1`

```powershell
# 顺序执行，任一步失败即退出
1. node --check  code/web/*.mjs, code/tests/*.mjs
2. node code/tests/smoke_web.mjs
3. DAYS=100 node code/tests/sim_full.mjs   # 打印关键指标
4. DAYS=160 node code/tests/sim_full.mjs
5. powershell -File code/tools/build_web_exe.ps1
```

- 只依赖已装的 Node 24 + Windows 自带 `csc.exe`（已实测可用）。
- Godot 段用参数开关 `-WithGodot`，未安装时跳过并打印原因。
- 输出「指标表」：主线步数 / 元婴日 / 终局现金 / 成就 / 装修，便于对照 §五 阈值。

### M12-0-3 Godot 环境固化

- README 写明：Godot 4.4 stable + 导出模板安装位置；`build/tools/godot/` 为可选便携路径。
- `run_all.ps1 -WithGodot` 调 `--headless --quit` 与两个测试场景，缺二进制时明确报错而不是静默跳过。
- **已完成**（M15 期间）：便携版 Godot 4.4 + 4.4.stable 导出模板已就位，`run_all.ps1 -WithGodot` 全绿（748 断言 + 4 组 parity）。

## 三、M12-1 新手引导

> **口径修订（M15 后）**：Web 不再有独立实现。引导只写 GDScript（`systems/tutorial.gd` + `game_state.gd`），浏览器端由 Godot Web 导出自动获得。若引导影响数值（本方案不送数值，故无影响），需同步 `game.mjs` oracle 并重跑 `parity_gen`。原方案中的 `web/tutorial.mjs`、Web v19→v20 迁移、`#hint` 提示条**已取消**。

### 3.1 数据表 `code/data/tutorial.json`

```json
{
  "version": 1,
  "npc": "老周",
  "steps": [
    {
      "id": "tut_greet",
      "title": "招呼客人",
      "text": "掌柜的，门口有客人探头，先请他进来。",
      "highlight": "btn-next-customer",
      "allow": ["nextCustomer"],
      "advance": "customer_at_counter"
    }
  ]
}
```

`advance` 为判定键，逻辑层映射（不写表达式，便于双端一致）：

| 判定键 | 含义 |
|---|---|
| `customer_at_counter` | 柜台有客人 |
| `basket_not_empty` | 篮子 ≥ 1 件 |
| `deal_done_today` | 今日成交 ≥ 1 单 |
| `day_advanced` | 已收店（day +1） |
| `story_panel_opened` | 打开过主线弹窗 |
| `realm_ge_1` | 境界 ≥ 练气二层 |

### 3.2 六步

| # | 步骤 | 目标 | 引导动作 | 判定 |
|---|---|---|---|---|
| 1 | 招呼客人 | 点「下一位客人」 | 高亮按钮，其余入口置灰 | `customer_at_counter` |
| 2 | 挑货 | 把顾客要的货加进篮子 | 高亮可售货架条目 | `basket_not_empty` |
| 3 | 报价成交 | 按市价报价并成交 | 高亮「报价整单」 | `deal_done_today` |
| 4 | 收店 | 结账收店，看日结 | 高亮「结账收店」 | `day_advanced` |
| 5 | 看目标 | 打开主线弹窗 | 高亮顶栏「主线」 | `story_panel_opened` |
| 6 | 突破 | 修为够时突破一次 | 高亮顶栏突破按钮 | `realm_ge_1` |

- 第 6 步若修为不足（练气二层需 100），提示「再卖一单就来」，不强制等待。
- 引导消耗正常时辰（不额外送时辰）；首日 4 时辰足够走完前 4 步。
- 每步一次只亮一个目标，文案 ≤ 30 字。

### 3.3 触发与退出

| 场景 | 行为 |
|---|---|
| 新档（`state.day === 1` 且 `totals.deals === 0` 且无 `tutorial`） | 从第 1 步开始 |
| 旧档（v19 及以前） | `tutorial = { step: 6, done: true, skipped: false }`，不触发 |
| 二周目新档 | 默认跳过（`legacyRuns >= 1` 时 `done: true`） |
| 点「跳过引导」 | `skipped: true, done: true`，不再出现 |
| 6 步完成 | `done: true`，写 `totals` 不动 |

### 3.4 表现

- 柜台区底部对话框（老周头像用 `scattered_happy`）+ 目标控件描边 + 非目标按钮置灰并显示原因；不做遮罩弹窗，避免打断节奏。
- 引导与主线弹窗冲突时，引导优先，主线弹窗延后到引导结束。
- 浏览器端与桌面同一份 UI（Godot Web 导出），无需单独实现。

### 3.5 存档

- Godot `SaveManager.SAVE_VERSION` 12 → 13（Web 侧无独立存档，已由 Godot Web 导出统一）。
- `state.tutorial = { step, done, skipped }`；字段缺失即旧档，默认 `done: true`。
- 迁移用例：v12 存档载入 → 不触发；新档 → `step: 0`；跳过 → 重载后仍不触发。

## 四、M12-2 前期节奏校准

### 4.1 已定位的证据（本轮实测）

| # | 现象 | 根因 | 证据 |
|---|---|---|---|
| 1 | 主线第 3→5 步卡在第 6~60 天 | `story_4` 要「委托累计收益 500 + 宗门好感 5」，而 `RULES.commissionInterval = 30` 天，首批在第 30 天，错过等第 60 天 | `code/web/game.mjs:74`、`code/scripts/core/rules.gd:52`、`code/data/story.json` story_4；`STORY_TIMELINE` 第 6 天 step3 → 第 60 天 step5 |
| 2 | 第 30 天模拟现金仅 91，买不起 2 件护身符（200） | 「按昨日需求 +2」全量补货吃光现金，委托货品没有预算 | 打点输出 `money 91 → cost 200` |
| 3 | 元婴初期（realm15）拖到第 139 天 | 100 天现金 63,744 < 突破费 96,000，109~139 天纯刷钱 | `REALMS` 元婴初期 `cost: 96000`（`code/web/game.mjs`）、`CURVE_MARKS.realm15=139` |
| 4 | 160 天修为 448,470，上限 250,000 | 元婴中期后无出口 | `DAYS=160` 输出 `cultivation 448470` |

> 注：第 1 条的「卡 60 天」部分来自模拟机器人只按昨日销量补货；M12-2-2 的「一键备货」同时修机器人策略与玩家体验。修完必须复跑，确认不是只改了模拟。

### 4.2 候选改动（按推荐顺序）

| ID | 改动 | 具体 | 风险控制 |
|---|---|---|---|
| M12-2-1 | 主线门槛解耦 | `story_4` 委托收益 500 → 300，宗门好感 5 保留 | 只改 JSON，复跑 100/160 天 |
| M12-2-2 | 委托备货 | 进货页对「进行中委托」所需货品加标记 + 「按委托备货」按钮；模拟机器人同规则 | 不改经济公式 |
| M12-2-3 | 补货保留金 | 自动补货后可支配现金 ≥ 当日房租 + 工资；不足则按比例少补 | 观察 `deals` / `left` 是否恶化 |
| M12-2-4 | 元婴金钱墙 | 元婴初期 `cost` 96,000 → 72,000；`sim_full` 把 `CURVE_MARKS` 改成阈值断言 | 160 天终局与 3 结局复测 |

> `commissionInterval` 30 → 15 天作为备选：会更早给到委托，但会让「委托收益」总量翻倍，需先跑对照再定（见 §七 待拍板 D6）。

### 4.3 验收阈值（写进 `sim_full` 断言）

| 检查 | 阈值 |
|---|---|
| 100 天主线步数 | ≥ 14 |
| realm15（元婴初期）达成 | ≤ 第 125 天 |
| 100 天终局现金 | ≥ 90,000 |
| 160 天主线 / 结局 | 18 步、≥ 1 个结局可选 |
| 160 天成就 | ≥ 42 |
| 首日成交 | 引导走完必 ≥ 1 单 |

## 五、测试与验收

```powershell
powershell -ExecutionPolicy Bypass -File code/tests/run_all.ps1 -WithGodot   # 全链路（含导出/打包/parity）
node code/tests/smoke_web.mjs            # 数值 oracle 冒烟
DAYS=100 node code/tests/sim_full.mjs    # 100 天基线
DAYS=160 node code/tests/sim_full.mjs    # 160 天终局
```

- Godot headless 新增：引导 6 步推进、跳过幂等、旧档不触发、存档往返、委托备货、保留金下限（748 → 约 790）。
- 若改动影响数值：同步 `game.mjs` oracle → 重跑 `parity_gen.mjs` 更新夹具 → `parity_check` 必须继续通过。
- 打包：`build_godot_web.ps1` + `build_web_exe.ps1` 重新构建并启动冒烟。

## 六、方案自检

| # | 自查项 | 发现 | 处置 |
|---|---|---|---|
| 1 | 引导会不会烦到老玩家 | 会，如果每次新档都强制 | 仅「day 1 + 0 成交」触发；一键跳过；二周目默认跳过 |
| 2 | 引导是否送数值 | 会破坏平衡 | 只提示与置灰，不送钱/货/时辰 |
| 3 | 双端成本是否可控 | 引导 UI 双写最贵 | 数据同源，Web 只做提示条，Godot 做完整表现 |
| 4 | 与主线弹窗抢焦点 | 会 | 引导优先，主线弹窗延后 |
| 5 | 旧档是否被强制引导 | 会，如果没有版本判定 | 字段缺失即 `done: true`，并写迁移用例 |
| 6 | 引导期间时辰是否够 | 首日 4 时辰刚好够前 4 步 | 第 6 步不做硬等待，给「再卖一单」文案 |
| 7 | 引导是否可测 | 需要纯函数 | `tutorial.mjs` 只做 `advance/step` 计算，无 DOM |
| 8 | 布局是否放得下 | 三栏已满 | 用底部提示条 + 控件描边，不新增面板 |
| 9 | 委托门槛下调是否通胀 | 300 与 500 差 200 灵石 | 只影响推进速度，不改奖励总量；复跑对照 |
| 10 | 委托间隔改 15 天是否通胀 | 会翻倍委托收益 | 暂不改，作为备选先跑对照（D6） |
| 11 | 保留金是否造成缺货 | 有可能，补货变少 | 只在「现金 < 房租+工资」时按比例少补，并观察 `left` |
| 12 | 元婴 cost 下调是否破坏长线 | 可能提前到元婴，少 30 天 | 160 天终局与三结局必须仍可达；否则回退 |
| 13 | 阈值断言会不会误报 | 种子固定，波动小 | 用固定种子 777 + 三势力各跑一遍再定阈值 |
| 14 | Godot 侧无法验收怎么办 | 本机无 Godot | **已解决**（M15）：Godot 4.4 + 导出模板已装，`run_all -WithGodot` 全绿 |
| 15 | 是否违反 DEV_CONVENTIONS | 需要方案 + Review + 回填 | 本文件为方案；每批出 `docs/reviews/REVIEW-*.md` 并回填 §八 |

**自检结论**：M12 三批可落地，最大风险是「引导双端双写」与「本机无法验证 Godot」；前者用数据同源 + Web 最小实现压成本，后者必须先解决环境，否则 Godot 侧改动只能算「待验收」。节奏改动用同一固定种子对照，避免拿机器人缺陷当设计问题。

## 七、已拍板

| # | 事项 | 结论 | 来源 |
|---|---|---|---|
| D3 | 是否安装 Godot 4.4 + 导出模板 | **已装**（便携版 + 4.4.stable 模板） | 用户确认，M15 落地 |
| D6 | 委托节奏 | **A 先行**：只把 `story_4` 委托收益 500 → 300，`commissionInterval` 保持 30 天 | 用户「按推荐」 |
| D7 | 元婴初期突破费 | **B**：96,000 → 72,000，以 160 天终局不塌为准 | 用户「按推荐」 |
| D8 | 补货保留金 | **A**：房租 + 工资，与固定 500 取较大值 | 用户「按推荐」 |
| D9 | 引导是否可永久关闭 | **A**：只在引导内跳过，不加设置项 | 用户「按推荐」 |

> `commissionInterval` 30 → 15 天（原 B 项）保留为备选：若 D6-A 跑完主线仍卡在 60 天，再对照。

## 八、实施记录

| 批次 | 结果 | 证据 |
|---|---|---|
| M12-0 | ✅ 已完成（2026-12-14） | 6 处文档漂移已修；新增 `code/tests/run_all.ps1`，三组跑法验证：默认 `ALL CHECKS PASSED`、`-SkipBuild` 通过、`-WithGodot` 缺二进制时明确失败；评审 `docs/reviews/REVIEW-2026-12-14-m12-0-baseline.md` |
| M12-0-3 | ✅ 已完成（2026-12-14，随 M15） | Godot 4.4 便携版 `build/tools/godot/`；导出模板 `%APPDATA%/Godot/export_templates/4.4.stable/`；`run_all -WithGodot` 748 断言 + 4 组 parity 全绿 |
| M12-1 | ✅ 已完成（2026-12-17） | M12-1-1 / M12-1-2 / M12-1-3 / M12-1-4 全部落地 |
| M12-2 | ⏳ 待实施 | 数值同步 `game.mjs` + 重跑 `parity_gen` |

### M12-1-4 实施说明

| 事项 | 方案原文 | 实际落地 | 原因 |
|---|---|---|---|
| 版本号 | `SAVE_VERSION` 12 → 13 | 已升 13，版本注释补 v13 条目 | 方案 §3.5 |
| 旧档默认已引导 | 「字段缺失即旧档，默认 `done: true`」 | M12-1-1 已在 `_sanitize_tutorial` 落地；本批补 v12 存档端到端用例 | 序列化容错先于版本号到位，本批补验收 |
| 迁移用例 | v12 载入 → 不触发；新档 → `step: 0`；跳过 → 重载后仍不触发 | 三条全覆盖，另加「高于当前版本拒绝读取」与 v13 往返 | 防未来版本字段被旧代码误读 |

> 引导状态字段自 v13 起写入；v12 及更早存档读入后 `tutorial = {step: 6, done: true, skipped: false, marks: {}}`，不会弹教学。

### M12-1-2 / M12-1-3 实施说明（与方案差异）

| 事项 | 方案原文 | 实际落地 | 原因 |
|---|---|---|---|
| 判定键来源 | 逻辑层映射「不写表达式」 | `tutorial.gd` 的 `advance_met` 按 `advance` 键匹配；UI 侧状态（篮子 / 主线弹窗）走 `note_action` 上报写入 `state.tutorial.marks` | 篮子与弹窗是 UI 运行时状态，不进存档也无法从 `GameState` 反推；用一次性标记既满足「双端一致」又不污染经济 |
| 步数推导 | 逐条按顺序推进 | 取「已达成判定键的最高步骤 + 1」 | 判定键之间不要求同时成立（招呼完客人队列就空，但篮子里的货还在），严格顺序会倒退 |
| 门控粒度 | 「其余入口置灰」 | 底栏按钮按 `allow` 列表门控；顶栏主线/突破、货架保持可用 | 第 5、6 步目标在顶栏，若全置灰会卡死流程 |
| 表现位置 | 柜台区底部对话框 | 底栏上方提示条（`bottom_bar.tutorial_hint`）+「跳过引导」按钮 | 不新增面板，符合 §3.4「不新增面板」；三栏已满 |
| 数据表版本 | — | `tutorial.json` v1 → v2（补 `allow` 动作键） | 门控需要完整动作清单 |

### 遗留（M12-1-4 承接）

- `SAVE_VERSION` 12 → 13 尚未升版：`state.tutorial` 已有缺字段容错（缺字段即 `done: true`），旧档读入安全；升版与迁移用例按计划留到 M12-1-4。
- 顶栏高亮描边（第 5、6 步）未做视觉描边，仅保持按钮可用 + 提示条文案；描边属纯视觉，留 M12-1-3 视觉细化或 M16 换肤一并处理。

### M12-1-1 实施说明（与方案差异）

| 事项 | 方案原文 | 实际落地 | 原因 |
|---|---|---|---|
| `highlight` / `allow` 取值 | `btn-next-customer`、`nextCustomer` 等 Web 风格 id | `btn_next`、`next_customer` 等 Godot 控件名 / 动作键 | M15-C3 后 Web 独立 UI 已下线，仅 GDScript 消费；`btn_next` 等与 `bottom_bar.gd` / `top_bar.gd` 现有成员名一致，M12-1-3 可直接绑定 |
| 旧档缺 `tutorial` 字段 | 属 M12-1-4 迁移用例 | `_sanitize_tutorial` 对缺失字段默认 `step:6, done:true` 在本批落地 | 序列化容错属于「状态字段」批次；M12-1-4 剩余工作为 `SAVE_VERSION` 12→13 与迁移用例补充 |
| 二周目新档默认跳过 | §3.3 `legacyRuns >= 1` 时 `done: true` | 本批未实现，留 M12-1-2 | 属触发逻辑；本批尚无引导逻辑，提前实现无测试可驱动 |

### 与 M15 归一的差异（影响本方案）

| 原方案 | 现行口径 | 原因 |
|---|---|---|
| `web/tutorial.mjs` + `systems/tutorial.gd` 双写 | 只写 `systems/tutorial.gd` | Web 独立 UI 已下线（M15-C3） |
| Web `SAVE_VERSION` 19 → 20 | 不需要 | 浏览器端存档改由 Godot Web 导出（IndexedDB） |
| Web 用 `#hint` 提示条 | 不需要 | 同上一份 UI |
| 冒烟新增引导断言 | 改到 Godot `test_runner.gd` | oracle 不承载引导 |

## 九、后续接口

- M13 内容扩容直接往 `events.json` / `customers.json` / `goods.json` 加数据，不新增系统（除非新增 `type`，一次只加一种）。
- M14-2 的「元婴后修为出口」会复用到 M12-2 的修为曲线，先不要动 `REALMS` 上限。
- 若 M12 的阈值断言稳定，M13 起每次扩容都必须跑同一套阈值，防止内容膨胀破坏节奏。
