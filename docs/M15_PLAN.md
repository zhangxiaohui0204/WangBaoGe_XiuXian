# M15 方案：双端实现归一（一致性夹具 + Godot Web 导出）

> 版本 v1.1 · 2026-12-14 · 状态：**已完成（A+C + D12）**，评审 `reviews/REVIEW-2026-12-14-m15-normalize.md`
> 排期来源：`docs/ROADMAP.md` §三 M15；决策见 §六 D10、§八 D11/D12。

## 一、背景与问题

当前是**两套独立实现**，不是「共享后端 + 两种前端」：

| 层 | Web | Godot | 共享 |
|---|---|---|---|
| 数据表 | `code/data/*.json` | 同一份 | ✅ |
| 规则常数 | `game.mjs` RULES | `rules.gd` 手抄 | ❌ |
| 系统逻辑 | 3,639 行 | 4,451 行 | ❌ |
| 断言 | 599 条 | 748 条 | ❌ |
| 表现层 | 4,161 行 | 4,571 行 | ❌ |

同种子 777 跑 100 天的实测漂移：

| 指标 | Web | Godot | 偏差 |
|---|---|---|---|
| deals / storyStep | 534 / 12 | 534 / 12 | 0 |
| cultivation | 200,354 | 201,034 | +0.3% |
| money | 63,744 | 48,126 | **−24.5%** |
| crafted | 228 | 242 | +6.1% |
| consignment | 21,450 | 18,522 | −13.7% |
| decorations | 7 | 9 | +2 |

结论：核心链路尚对齐，收益侧已漂移；手工同步在 M11 后失效。

## 二、目标与不做

1. **A（止血）**：建立双端一致性夹具，把「漂移」变成可自动发现的回归；先对齐模拟机器人策略，再把残余差异归零或列为已知豁免。
2. **C（归一）**：Web 交付物改为 **Godot 的 Web 导出**，浏览器与桌面同一份实现，从根上消除重复。
3. **不做**：不重写第三套核心（Rust/QuickJS 方案否决，见 §六 D10）；不在本批扩容内容；不改玩法数值。

## 三、A 方案：一致性夹具

### 3.1 让两端模拟可比（前置）

两端模拟机器人策略不同，直接比数值等于拿策略差异当引擎差异。先统一：

| 决策点 | Web（基准） | 现状 Godot | 处置 |
|---|---|---|---|
| 日内调用顺序 | 招人 → 建造 → 装修 → 训练 → 事件 → 拍卖/委托 → 炼制 → 竞拍 → 寄卖 → 售卖 → 日结 → 升级 → 突破 | 事件/拍卖在前，招人/装修/训练在日结后 | Godot 改为与 Web 同序 |
| 建造门槛 | `cost + reserve`（1200/2000/5000/12000/25000） | `money > 固定阈值` | 改为 reserve 口径 |
| 售卖选品 | `isUnlocked && stock>0 && wants && price<=budget` | `is_available && stock>0 && wants && price<=budget` | 统一 `is_available` |
| 时辰初始化 | `sellDay` 显式 `timeSlotsFor` | 依赖状态内值 | 统一显式初始化 |

### 3.2 夹具结构

```
code/tests/fixtures/parity_100_seed777.json   # 由 Web 生成，入库
code/tests/parity_gen.mjs                     # 重新生成夹具
code/tests/godot/parity_check.tscn/.gd        # Godot 读夹具断言
```

夹具字段（只取稳定、可解释的量，不比对逐日现金流浮点）：

```json
{
  "meta": { "seed": 777, "days": 100, "generatedBy": "parity_gen.mjs" },
  "summary": { "deals": 0, "storyStep": 0, "cultivation": 0, "money": 0, "crafted": 0,
               "consignment": 0, "decorations": 0, "marketShare": 0, "achievements": 0 },
  "storyTimeline": [ ... ],
  "upgrades": [ ... ]
}
```

### 3.3 判定口径

| 指标 | 判定 |
|---|---|
| deals / storyStep / storyTimeline / upgrades / decorations | **严格相等** |
| money / revenue / restock / cultivation | 相对误差 ≤ 0.5% |
| crafted / consignment | 相对误差 ≤ 2% 或绝对值 ≤ 5 |

超出即失败，并在输出中打印两端值与差值。

### 3.4 验收

- `node code/tests/parity_gen.mjs` 生成夹具；
- Godot `parity_check` 通过；
- 纳入 `run_all.ps1`；
- 残余无法归零的差异逐条写入 Review「已知豁免」，附根因与后续处置。

## 四、C 方案：Godot Web 导出

### 4.1 技术前提（已核实）

- Godot 4.4 便携版已就位：`build/tools/godot/Godot_v4.4-stable_win64_console.exe`（headless 748 断言 + `sim_100` 实跑通过）。
- `JavaScriptBridge` 仅 Web 平台可用，桌面端无法复用 `game.mjs` —— 这是本次归一的技术动因。
- 导出模板目录 `%APPDATA%/Godot/export_templates/` **当前为空**，需下载 4.4.stable 模板（Windows + Web）。
- Web 导出为多线程构建时需 COOP/COEP 响应头（`Cross-Origin-Opener-Policy: same-origin`、`Cross-Origin-Embedder-Policy: require-corp`）。

### 4.2 步骤

| 步 | 内容 | 风险控制 |
|---|---|---|
| C1 | 下载并安装 4.4.stable 导出模板；`--export-release` 先导 Windows 复现基线 | 模板不入库，README 写位置 |
| C2 | `export_presets.cfg` 增加 `Web` preset（线程模式、gzip/brotli 关闭先跑通） | 保留 Windows preset 不动 |
| C3 | 导出到 `build/web/`，记录包体与首屏耗时 | 关闭线程模式对照；超阈值再评估 |
| C4 | `web/host/Program.cs` 增加 COOP/COEP 头 + 正确 MIME，托外地服务 `build/web/` | 保留托盘/单实例逻辑 |
| C5 | 浏览器实测：标题 → 新档 → 首日成交（Playwright 截图） | 失败即回退旧 Web 包 |
| C6 | 下线 `ui.mjs` / `art.mjs` / `styles.css` / `index.html`；`game.mjs` 仅保留为夹具 oracle 与 Node 模拟 | 删除前先打 tag 备份分支 |
| C7 | `run_all.ps1`：node 段保留 oracle，新增 web 导出与 parity；Godot 段成为主验收 | 分步开关 |

### 4.3 验收

| 检查 | 阈值 |
|---|---|
| Web 导出包体 | ≤ 60 MB（gzip 后 ≤ 25 MB） |
| 首屏可交互 | 本地 ≤ 8 秒 |
| 浏览器首日成交 | 通过（截图留证） |
| 存档 | IndexedDB 可读写、重载可恢复 |
| 桌面导出 | Windows exe 可启动 |

## 五、方案自检

| # | 自查项 | 发现 | 处置 |
|---|---|---|---|
| 1 | 逐日现金流是否可全等 | 浮点与顺序敏感，全等不现实 | 只比稳定汇总量与里程碑，金额用相对误差 |
| 2 | 机器人策略是否算「改玩法」 | 只改模拟器，不改游戏逻辑 | 明确标注 tests-only |
| 3 | 夹具会不会变成第二个真源 | 会，若手改 JSON | 只允许 `parity_gen` 生成，Review 校验 meta |
| 4 | 归一后是否丢失快速模拟 | 不会，Godot headless `sim_100` 实测 1.2s | Web 保留 oracle 作为对照 |
| 5 | 删除 8k 行是否不可逆 | 是 | 删除前建 tag `pre-m15-web-ui` + 分支 |
| 6 | Web 导出体积是否超预期 | 可能 40MB+ | 先实测，超 60MB 再裁剪资源 |
| 7 | 线程模式兼容性 | 需 COOP/COEP，部分浏览器/移动端受限 | 先非线程模式跑通，再评估线程 |
| 8 | 存档迁移 | Web 由 localStorage 变 IndexedDB | 旧 Web 档不迁移，README 明示；Godot 档不受影响 |
| 9 | exe 交付形态变化 | `TobeGodShop.exe` 从「Web 包」变「Godot Web 宿主」 | README 同步改口径 |
| 10 | 是否违反 DEV_CONVENTIONS | 需方案 + Review + 回填 | 本文件为方案；A/C 各出 Review |
| 11 | 夹具阈值的种子覆盖 | 单种子易过拟合 | 至少 777 + 一个异种子（如 4242） |
| 12 | 导出模板缺失如何复现 | 新机器无模板 | README + `run_all -WithGodot` 明确报错指引 |

## 六、决策记录

| # | 事项 | 结论 |
|---|---|---|
| D10 | 双端实现归一 | 采用 **A+C**：先夹具止血，再以 Godot Web 导出取代 Web 版；Rust/QuickJS 方案否决 |
| D1' | Web 定位 | 修订：Web 不再维护独立 UI/逻辑双写；`game.mjs` 降级为数值 oracle，浏览器端由 Godot Web 构建提供 |
## 七、实施记录（回填）

| 批次 | 结果 | 证据 |
|---|---|---|
| M15-A | ✅ 完成（2026-12-14） | 定位并修复 3 处模拟器移植缺陷：建造门槛口径、炼制候选排序方向、寄卖候选排序方向；抽出 `sim_core.gd` 供打印/断言复用；4 组夹具（100d×seed777、100d×seed4242、160d×seed777、100d×faction_immortal）各 48 项断言全过；100/160 天 Web 与 Godot 汇总 35 字段零差异（curve realm15/16 允许 ±1 天，见 Review 豁免） |
| M15-C | ✅ 完成（2026-12-14） | 导出模板 4.4.stable 安装；Web 导出 9 文件 48,912 KB（wasm 42,659 / pck 5,890）；宿主 COOP/COEP + wasm/pck MIME；Edge 实测标题 → 新游戏 → 选道途 → 首日铺面；CJK 字体缺失以 `NotoSansSC-subset.ttf`（1,330 字，704 KB）解决；删除 `ui.mjs`/`styles.css`/`index.html` 共 3,702 行，`art.mjs` 保留（冒烟依赖） |

### 与方案的偏差

| 项 | 方案 | 实际 | 原因 |
|---|---|---|---|
| Web 字体 | 未提及 | 新增子集字体 + `theme/custom_font` | Web 无系统字体，`SystemFont` 在 Web 导出不可用，中文全是方块 |
| art.mjs | 计划删除 | 保留 | `smoke_web.mjs` 断言 SVG，删除会破坏 oracle 测试；无 UI 引用 |
| Web 包体验收 | ≤60 MB | 56.1 MB 磁盘 / **13.3 MB 传输** | 见 D12 |
| curve marks | 严格相等 | realm15/16 允许 ±1 天 | 迁店日采样点差一天，汇总字段仍完全一致 |

## 八、D11 / D12 结论

| # | 事项 | 结论 |
|---|---|---|
| D11 | Web 线程导出 | **暂不启用**。回合制经营无实时渲染压力，单线程实测流畅；线程模式要求 SharedArrayBuffer（COOP/COEP 已具备）但会收窄兼容性并增加内存。待有实时表现需求或用户反馈卡顿时再 A/B |
| D12 | wasm/pck brotli 预压缩 | **已实施**。Godot 4.4 不再导出期压缩，改由 `compress_web.mjs` 生成 `.br`（q9，8 秒）；宿主与 Node 服务按 `Accept-Encoding` 协商返回 `Content-Encoding: br`。wasm 41.7 MB → 6.9 MB（83%），pck 收益 1.9% 跳过 |
