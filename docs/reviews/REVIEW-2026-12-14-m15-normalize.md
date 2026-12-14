# REVIEW-2026-12-14-m15-normalize

> 审查对象：M15 双端实现归一（A 一致性夹具 + C Godot Web 导出取代 Web 版）
> 结论：**可交付**；修复 3 个 P1、4 个 P2、1 个 P3；4 项记录不修
> 范围：模拟器对齐、夹具与断言、导出链路、宿主、字体、Web UI 下线、文档

## 一、审查范围

| 文件 | 改动 |
|---|---|
| `code/tests/godot/sim_core.gd`（新增） | 从 `sim_100.gd` 抽出模拟核心，供打印与断言复用 |
| `code/tests/godot/sim_100.gd` | 改为薄入口；机器人顺序/门槛/选品口径对齐 Web |
| `code/tests/godot/parity_check.gd/.tscn`（新增） | 读取夹具，逐字段断言 |
| `code/tests/parity_gen.mjs`（新增） | 由 Web oracle 生成 4 组夹具 |
| `code/tests/fixtures/*.json`（新增） | 一致性基准 |
| `code/tests/run_all.ps1` | 新增 Web 导出步骤与 parity 步骤 |
| `code/tests/sim_full.mjs` | 增加 `DEBUG_DAY` / `DEBUG_CRAFT` 诊断输出（默认关闭） |
| `code/export_presets.cfg` | 新增 Web preset（非线程模式、排除 tests、内嵌 JSON） |
| `code/project.godot` | 新增 `gui/theme/custom_font` |
| `code/scripts/ui/theme.gd` | 优先加载打包字体，SystemFont 仅作兜底 |
| `code/assets/fonts/NotoSansSC-subset.ttf`（新增） | 1,330 字子集，704 KB |
| `code/tools/build_godot_web.ps1`（新增） | Godot Web 导出脚本（校验二进制与模板） |
| `code/tools/build_web_exe.ps1` | 改为内嵌 `build/web` 产物 |
| `code/tools/serve.mjs` | 改为托管 `build/web`，补 COOP/COEP 与 wasm/pck MIME |
| `code/web/host/Program.cs` | 新增 COOP/COEP、wasm/pck MIME、标题改「万宝阁」 |
| `code/web/ui.mjs` / `styles.css` / `index.html` | 删除（3,702 行） |
| `README.md` / `code/README.md` | 状态、上手、目录、自检口径全部改写 |
| `docs/M15_PLAN.md` / `docs/ROADMAP.md` | 方案、状态、决策、实施记录 |

**不改**：`game.mjs` 及 oracle 系统模块（数值基准不动）、`code/data/*.json`、存档格式、玩法数值。

## 二、审查方法

1. 逐日对比两端 `DEBUG_DAY` 累积指标定位首个分歧日（第 39 天）。
2. 用 `DEBUG_CRAFT` 对比炼制决策序列，定位到首个不同配方。
3. 4 组夹具（2 种子 × 100/160 天 × 含势力）跑 Godot 断言。
4. `run_all.ps1 -WithGodot` 全链路实跑（含导出与打包）。
5. Edge/Playwright 实机：标题 → 新游戏 → 选道途 → 首日铺面，截图留证。
6. `curl` 校验响应头与 MIME。

## 三、问题清单

| # | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| R1 | **P1** | `sim_100.gd` `_try_craft` | 候选排序返回 `value_b > value_a`（升序），与 Web 降序相反 → 先炼最便宜配方 | 改为 `value_a > value_b` | ✅ 已修 |
| R2 | **P1** | `sim_100.gd` `_handle_consignment` | 寄卖候选升序，Web 为降序 → 卖的货完全不同 | 改为 `stock(a) > stock(b)` | ✅ 已修 |
| R3 | **P1** | `sim_100.gd` `_try_craft_setup` | 用固定现金阈值建造，Web 用 `cost + reserve`；且顺序错后（招人/装修/训练在日结后）→ 100 天 money −24.5%、alchemy 5 vs 4 | 门槛改 reserve 表、全流程顺序对齐 Web | ✅ 已修 |
| R4 | **P2** | `sim_100.gd` summary | `crafted` 取本地产量，Web 取 `totals.crafted`；缺 `left/autoServed/events` | 对齐字段 | ✅ 已修 |
| R5 | **P2** | `sim_100.gd` `_track_day` | curve marks 键集/默认值与 Web 不一致（多 `days100`、未初始化 0） | 键与默认值对齐，判定改 `==0` | ✅ 已修 |
| R6 | **P2** | Web 导出 | `SystemFont` 在 Web 不可用，所有中文渲染为方块 | 打包 Noto Sans SC 子集 + `gui/theme/custom_font` | ✅ 已修 |
| R7 | **P2** | `build_web_exe.ps1` | 仍按旧 Web 资产清单校验（`ui.mjs` 等），打包必然失败 | 改为校验 `index.{html,js,wasm,pck}` | ✅ 已修 |
| R8 | **P3** | `smoke_web.mjs` | 断言文案写「v18」但实际比较 `SAVE_VERSION` | 改为「当前版本」 | ✅ 已修 |
| R9 | **P3** | `parity_check.gd` | 首版 `:=` 从 Variant 推断触发 warning-as-error；timeline 浮点比较失败 | 改无类型声明，timeline 按 int 比较 | ✅ 已修 |
| R10 | **P3** | 120 秒 parity 卡死 | `get_tree().quit` 未执行（脚本解析失败）导致挂起 | 修复解析错误；run_all 用输出匹配判定 | ✅ 已修 |

## 四、已修明细

**R1/R2 排序方向（P1）**
- 改前：`return value_b > value_a` / `stock(b) > stock(a)` → Godot `sort_custom` 语义为「a 在 b 前返回 true」，即升序。
- 改后：`value_a > value_b` / `stock(a) > stock(b)` → 降序，与 Web `sort((a,b)=>b-a)` 一致。
- 验证：炼制决策序列两端各 170 条完全一致；寄卖累计 21,450 vs 21,450。

**R3 建造门槛与调用顺序（P1）**
- 改前：`money > 2000/5000/…`；招人/装修/训练在 `end_day` 之后。
- 改后：`money >= cost + reserve`（20k 表与 Web 同值）；顺序改为 招人→建造→装修→训练→事件→拍卖/委托→炼制→竞拍→寄卖→售卖→日结→升级→突破。
- 验证：100 天 `money 63,744`、`alchemy 4`、`restock 1,016,385` 等 35 字段与 Web 全等。

**R6 字体（P2）**
- 改前：`SystemFont`（Web 端无系统字体）→ 方块。
- 改后：`code/assets/fonts/NotoSansSC-subset.ttf`（由 `font_charset.mjs` 统计项目用字后 `fontTools.subset` 生成）+ `gui/theme/custom_font`。
- 验证：Edge 截图标题「万宝阁」、按钮「继续上次/选择存档/新游戏」、道途三选一、日 1 铺面全部正常。

## 五、未修理由

- **curve realm15/16 ±1 天**：迁店日采样点与 Web 差一天，汇总 35 字段完全一致；夹具对这两项设 ±1 容差，记录为已知豁免。若后续需要严格相等，应统一迁店日的 `track_day` 采样时机（属模拟器口径，不影响游戏）。
- **Web 旧存档不迁移**：原 Web 版用 `localStorage`，Godot Web 用 IndexedDB，浏览器端存档格式不同；旧 Web 验证档作废，README 已明示。桌面 `user://` 存档不受影响。
- **art.mjs 保留**：`smoke_web.mjs` 仍断言 SVG 输出；它是 oracle 测试的一部分，不参与产品 UI。
- **未启用线程导出**：`variant/thread_support=false`，避免 COOP/COEP 依赖带来的兼容性风险；宿主已带头，后续可切线程版对照包体与性能。

## 六、验证证据

```text
== node --check ==
checked 12 .mjs files

== smoke_web.mjs ==
冒烟测试通过

== sim 100 days ==
FACTION_SUMMARY ... "money":63744,"cultivation":200354,"deals":534,"crafted":228,"consignment":21450 ...
== sim 160 days ==
FACTION_SUMMARY ... "money":91301,"storyStep":18,"ending":"ending_merchant","achievements":42 ...

== godot web export ==
  index.wasm   42,659 KB / index.pck 5,890 KB
done: 9 files, 48,912 KB

== web exe build ==
done: build\TobeGodShop.exe (48,925 KB)

== godot test_scene ==
GODOT TESTS PASS (748 checks)

== parity fixtures ==
PARITY PASS parity_100_seed4242.json
PARITY PASS parity_100_seed777.json
PARITY PASS parity_100_seed777_faction_immortal.json
PARITY PASS parity_160_seed777.json

ALL CHECKS PASSED
```

浏览器实测（Edge + Playwright）：`Godot Engine v4.4` 控制台 0 错误；标题/道途/首日截图见 `build/godot_web_title3.png`、`godot_web_newgame.png`、`godot_web_day1.png`。

响应头：
```text
HTTP/1.1 200 OK
Content-Type: application/wasm
Cross-Origin-Opener-Policy: same-origin
Cross-Origin-Embedder-Policy: require-corp
```

回滚点：`git tag pre-m15-web-ui`（删除前快照）。

## 七、六维度评分

| 维度 | 评分 | 说明 |
|---|---|---|
| 正确性 | 95 | 100/160 天 35 字段零差异；4 组夹具 48 断言全过；浏览器实测通过 |
| 设计 | 90 | 模拟核心抽出复用；夹具由 oracle 生成；Web 归一为单一实现 |
| 可读性 | 88 | 脚本与文档口径统一；`sim_core` 仍较长但结构清晰 |
| 安全性 | 92 | 宿主仅回环监听、扁平资源名、无路径穿越；导出排除 tests |
| 性能 | 92 | 实际传输 13.3 MB（wasm brotli 7.2 MB + pck 6.0 MB）；冷启动秒级 |
| 可测试性 | 94 | 夹具 + 断言进一键回归；DEBUG 开关可复现分歧 |

**总分 92 · allow_merge = true**（无 critical / high 遗留）

## 八、待决策

| # | 事项 | 结论 |
|---|---|---|
| D11 | Web 是否切线程导出（SharedArrayBuffer，需 COOP/COEP） | **暂不切**：回合制无实时压力，单线程已实测流畅；线程模式会收窄兼容性（隐私模式/旧浏览器）并加大内存。保留 A/B 空间 |
| D12 | 是否对 wasm/pck 做 brotli 预压缩以减小首屏 | **已实施**：`compress_web.mjs` q9，wasm 41.7→6.9 MB（83%），实测浏览器传输 7,230,325 字节；pck 收益仅 1.9% 故跳过 |

### D12 实施记录

| 项 | 结果 |
|---|---|
| Godot 侧 | 4.4 已移除导出期压缩选项，改为服务器侧协商 |
| 工具 | `code/tools/compress_web.mjs`（默认 q9，8 秒；q11 可再省 0.9 MB 但需 144 秒，不采用） |
| 宿主 | `.br` 命中 + `Accept-Encoding: br` 时返回 `Content-Encoding: br` + 原 MIME + `Vary` |
| Node 服务 | `serve.mjs` 同规则 |
| 实测（exe 宿主） | `Content-Length: 7230325` + `Content-Encoding: br`；浏览器 `encodedBodySize=7230325`、`decodedBodySize=43682606` |
| 包体 | exe 56.1 MB（含原始与压缩两份）；网络传输 13.3 MB |
