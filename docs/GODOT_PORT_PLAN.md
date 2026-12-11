# Godot M1~M4 移植方案

> 版本 v1.2 · 2026-12-11 · 状态：G0~G4 与正式 UI/立绘已落地，headless 200 项断言与全系统 100 天模拟通过
> 依据：Web 版（`code/web/`）为规则基准；`docs/M1_PLAN.md` ~ `docs/M4_PLAN.md` 为需求来源。
> 约束：`docs/DEV_CONVENTIONS.md`；每阶段可玩 + 冒烟测试 + CodeReview。

---

## 一、现状与目标

| 项 | 现状（M0 灰盒） | 目标 |
|---|---|---|
| 数据 | 只加载 `goods.json` / `customers.json` | 加载全部 12 张表 |
| 状态 | 单日闭环，无等级/时辰/雇员/宗门等 | 对齐 Web 最终状态（存档字段） |
| 交易 | 单件、逐次报价 | 多件篮子 |
| 经营 | 无补货/升级/雇员/生产/税/事件/拍卖/地区 | M1~M4 全量 |
| 存档 | v1 | v2（兼容 v1 迁移） |
| UI | 单文件 `main.gd` | 拆分面板组件 |
| 立绘 | 色块灰盒 | 外部 PNG（缺失回退运行时 SVG） |

规则以 Web 最终实现为准（含 M4-8 手动突破、赤砂日租 150）。Godot 与 Web 存档不互通，版本号独立。

---

## 二、阶段划分

| 阶段 | 内容 | 验收标准 |
|---|---|---|
| **G0 基础** | 全表加载、`Rules` 常数、全量 `GameState`、存档 v2、事件总线、UI 组件拆分 | headless 启动无脚本错误；M0 流程可玩；旧档迁移；headless 测试通过 |
| **G1（M1）** | 预算上限、每日自动补货、库存上限、店铺 5 级与升级、货品阶梯解锁、境界扩到元婴中期 | 100 天机器人模拟：能升级、补货不亏死、货品逐级解锁 |
| **G2（M2）** | 多件篮子交易、整单报价/还价、按比例补货与缺货提示 | 篮子成交金额分配正确；补货按销量 +2 |
| **G3（M3）** | 手动进货、修为分层客群、行商与以物易物、45 货品/9 类需求 | 高等级客群权重生效；行商可买/砍价/换货；无死货 |
| **G4（M4）** | 时辰/等待/雇员/代接、炼丹炼器、宗门税/豁免/支持、骚扰事件/威慑、拍卖/委托/寄卖、三地区迁店、手动突破 | 全系统 100 天模拟与 Web 同量级；存档 v2 往返正确 |
| **G4-UI（正式界面）** | 运行时 SVG 渲染：6 套立绘 × 5 表情、店铺 5 档背景、9 类 × 5 稀有度货品图标；柜台舞台、客流头像、管理面板头像；外部 PNG 优先、逐张回退 | 立绘/背景/图标均可生成纹理并缓存；headless 断言覆盖 |
| **G5 收尾** | 全量回归、Review 汇总、README/方案回填、导出验证 | 每阶段 Review 落库；无 P0/P1 |

每阶段结束立即：`godot --headless --editor --quit` 结构检查 → headless 测试 → CodeReview → 文档回填 → 提交。

---

## 三、文件规划

### 3.1 核心

| 文件 | 职责 |
|---|---|
| `scripts/core/rules.gd`（新增） | `RULES`、`REALMS`（含突破费用）、分类标签、境界颜色 |
| `scripts/core/data_loader.gd`（重写） | 12 张表统一加载、按 id 查询 |
| `scripts/core/game_state.gd`（重写） | 日历/时辰/库存/雇员/宗门/生产/拍卖/委托/地区/事件；存读档 |
| `scripts/core/save_manager.gd` | `SAVE_VERSION = 2`，v1 迁移 |
| `scripts/core/event_bus.gd` | 补齐时辰、雇员、生产、事件、迁店等信号 |

### 3.2 系统（纯逻辑，不依赖 UI）

| 文件 | 职责 | 阶段 |
|---|---|---|
| `systems/economy.gd` | 行情、潮汐、库存上限、补货、升级 | G1 |
| `systems/customer_ai.gd` | 客流、客群分层、等待、代接 | G1/G3/G4 |
| `systems/trade.gd` | 单件与整单议价、预算 | G2 |
| `systems/employees.gd`（新增） | 招聘/解雇/工资/欠薪 | G4 |
| `systems/crafting.gd`（新增） | 建筑/配方/生产队列 | G4 |
| `systems/sect.gd`（新增） | 税收/豁免/支持/改投 | G4 |
| `systems/events_system.gd`（新增） | 日常事件/威慑/处理 | G4 |
| `systems/auction.gd`（新增） | 拍卖/委托/寄卖 | G4 |
| `systems/regions.gd`（新增） | 地区解锁/迁店/修正 | G4 |

### 3.3 UI 组件

| 文件 | 职责 |
|---|---|
| `ui/theme.gd`（新增） | 颜色、字体、面板/按钮/分隔线样式 |
| `ui/top_bar.gd`（新增） | 日期/灵石/修为/声望/时辰/地区/突破/升级 |
| `ui/queue_panel.gd`（新增） | 客流列表、事件卡 |
| `ui/counter_panel.gd`（新增） | 当前客人、对话、篮子、报价 |
| `ui/shelf_panel.gd`（新增） | 货架/进货双标签 |
| `ui/manage_panel.gd`（新增） | 雇员/建筑/宗门/拍卖/地图 |
| `ui/bottom_bar.gd`（新增） | 下一位/报价/送客/收店/存读档 |
| `ui/main.gd`（重写为编排层） | 组装面板、处理流程 |

### 3.4 测试与工具

| 文件 | 说明 |
|---|---|
| `tests/godot/test_runner.gd`（新增） | `SceneTree` 脚本，断言语数据/状态/存档/各系统 |
| `tests/godot/sim_100.gd`（新增） | headless 100 天模拟，输出关键指标 |
| `build/tools/godot/` | 便携 Godot 4.4（不进版本库） |

运行方式：

```
build\tools\godot\Godot_v4.4-stable_win64_console.exe --headless --path code --script res://tests/godot/test_runner.gd
```

---

## 四、关键决策

1. **规则对齐 Web 最终版**，不逐条重放 Web 的中间 bug；按 M1~M4 分阶段组织验收。
2. **状态字段对齐 Web v9**，但 Godot 存档版本号用 2，v1 旧档补默认值。
3. **随机可复现**：沿用 `hash("用途|天|种子")` 派生，Godot 侧统一封装 `Rules.rng_seed(text)`。
4. **UI 只做表现**：数值一律走 `systems/` 与 `GameState`，禁止 UI 内计算规则。
5. **立绘优先外部 PNG**：`assets/art/` 命中即用，缺失回退 `ui/art.gd` 运行时 SVG，素材可逐张替换。
6. **验证以 headless 为准**：每阶段至少一条命令可复现（测试脚本或 100 天模拟）。

---

## 五、风险与对策

| 风险 | 对策 |
|---|---|
| GDScript 类型推断报错 | 全部显式类型；每步 `--headless --editor --quit` 检查 |
| UI 拆分导致 M0 回归 | G0 先保持 M0 行为，用测试脚本锁住核心数值 |
| 状态字段多、存档迁移出错 | 集中 `from_dict` 补默认值；v1→v2 往返测试 |
| 移植范围过大 | 严格分阶段，每阶段可停；未完成项写进 Review「未修」 |
| 与 Web 数值漂移 | G5 用同一初始种子跑 100 天，与 Web 指标对照 |

---

## 六、方案自检

| 检查项 | 结论 |
|---|---|
| 是否符合 DEV_CONVENTIONS（方案先行/Review/数据驱动） | ✅ |
| 是否每阶段可玩 | ✅ |
| 是否复用现有数据表 | ✅ 12 张表全部复用 |
| 是否保留 v1 存档 | ✅ 迁移函数 |
| 是否引入不必要依赖 | ✅ 仅便携 Godot 用于验证，不进库 |
| 是否有明确验收命令 | ✅ headless 测试 + 100 天模拟 |