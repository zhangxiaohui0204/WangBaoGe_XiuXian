# REVIEW-2026-12-14-m12-0-baseline

> 审查对象：M12-0 工程基线（文档一致性 + 一键回归脚本）
> 结论：**可交付**；修复 2 个 P1、2 个 P2、1 个 P3，3 项记录不修
> 范围：只动文档与测试脚本，不改游戏逻辑、数据表与存档

## 一、审查范围

| 文件 | 改动 |
|---|---|
| `README.md` | 状态从 M5 改为 M11；文档索引加 `ROADMAP.md` 与 M9~M12 |
| `code/README.md` | 标题 M5→M11；自检段加 `run_all.ps1`；「尚未实现」改为真实待办并指向排期 |
| `code/web/index.html` | `<title>` M4→M11 |
| `code/tests/smoke_web.mjs` | 头注释存档 v18→v19 + 装修 |
| `docs/GDD.md` | 结尾从「下一步 M0 灰盒」改为指向 README / ROADMAP |
| `docs/ROADMAP.md` | 新增：后续任务唯一排期来源（M12/M13/M14 + 执行规则 + 决策） |
| `docs/M12_PLAN.md` | 新增：M12 详案（工程基线 / 引导 / 节奏）含方案自检 |
| `code/tests/run_all.ps1` | 新增：一条命令跑完 Node 检查、冒烟、100/160 天模拟、打包、可选 Godot |

**不改其他文件**：本批定位是「让仓库状态自洽 + 回归可一条命令跑完」，不涉及玩法；数值与系统改动留给 M12-1 / M12-2。

## 二、审查方法

1. 人工通读全部 diff，核对文档描述与代码事实（存档版本、数据表数量、脚本参数）。
2. `run_all.ps1` 实跑三组：
   - 默认（含打包）
   - `-SkipBuild`
   - `-SkipBuild -WithGodot`（预期失败路径）
3. `node --check` 覆盖 `code/web/*.mjs` + `code/tests/*.mjs` 共 12 个文件。
4. 文档一致性用 grep 逐条核对 6 处漂移。
5. 失败路径注入：本机无 Godot 二进制，验证脚本「明确报错」而不是静默通过。

## 三、问题清单

| # | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| R1 | **P1** | `code/tests/run_all.ps1` `Invoke-Step` | `$LASTEXITCODE` 未在每步前重置；纯 PowerShell 步骤会沿用上一条原生命令的退出码，可能误判成功/失败 | 每步执行前置 `$global:LASTEXITCODE = 0`，再显式判定 | ✅ 已修 |
| R2 | **P1** | `code/tests/run_all.ps1` Godot 段 | 只看进程退出码；Godot 场景加载失败仍可能返回 0，等于假绿 | 改为匹配 `GODOT TESTS PASS` 与 `STORY_TIMELINE ` 输出，并保留退出码判定 | ✅ 已修 |
| R3 | **P2** | `code/tests/run_all.ps1` `Invoke-Sim` | 指标解析失败时静默打印空值，无法发现「模拟输出格式变了」 | 解析为 `$null` 时抛错并指出缺少哪一段 | ✅ 已修 |
| R4 | **P2** | `code/tests/run_all.ps1` Godot 缺失分支 | 输出 `SKIPPED` 却计入失败并退出 1，语义矛盾 | 改为 `FAILED: no Godot 4.4 binary...` + 安装指引，仍退出 1 | ✅ 已修 |
| R5 | **P3** | `code/tests/run_all.ps1` 头注释 | 未说明 `-SkipBuild` | 补用法行 | ✅ 已修 |
| R6 | **P3** | `README.md` 文档索引 | 写 `M1~M12_PLAN.md`，未单列 `M10_C_PLAN` / `M10_D_PLAN` | 记录，不修：命名可检索，逐条列出会让目录块过长 | 📌 不修 |
| R7 | **P3** | `docs/ROADMAP.md` 决策表 | D1/D2 标「默认执行，可推翻」，与 `DEV_CONVENTIONS` 的「待拍板」语义略混 | 记录，等 M12-1 启动前确认后改为「已定」 | 📌 不修 |
| R8 | **P3** | `docs/GDD.md` | 只改结尾，正文仍未回填 M1~M11 实现情况 | 记录：GDD 是设计文档，实现进度以 README / 各 P1 计划为准 | 📌 不修 |

## 四、已修明细

**R1（P1）退出码判定**
- 改前：`Invoke-Step` 直接读 `$LASTEXITCODE`，未重置；`Invoke-NodeCheck` 这类纯 PowerShell 步骤会继承上一步的值。
- 改后：进入步骤先 `$global:LASTEXITCODE = 0`，步骤内任何原生命令返回非 0 即抛错；异常与退出码都会写入失败列表。
- 验证：默认跑法 6 步全绿；`-WithGodot` 在缺二进制时停在 godot 段并 `exit 1`。

**R2（P1）Godot 假绿**
- 改前：`& $godot ...` 后只判断 `$LASTEXITCODE`。
- 改后：捕获输出，要求同时满足「退出码 0」和「输出含 `GODOT TESTS PASS`」（`sim_100` 用 `STORY_TIMELINE `）。
- 验证：本机无 Godot，无法正向验证；已用缺失分支确认报错路径生效。**Godot 正向验证待 D3 装环境后补跑**。

**R3（P2）指标解析失败**
- 改前：`Get-LastInt` 返回 `$null` 时照常打印。
- 改后：`Story` 或 `Money` 为 `$null` 即抛 `sim Nd output is missing ...`。
- 验证：当前模拟输出稳定，两段均能解析（见 §六）。

**R4（P2）Godot 缺失语义**
- 改前：`SKIPPED` + 计入 `failed`。
- 改后：`FAILED` + 安装说明 + 计入 `failed`，与「不静默跳过」的方案要求一致。

## 五、未修理由

- **R6**：文档索引是导航不是清单，`M10_C/M10_D` 可从 `M1~M12_PLAN` 与目录名直接找到；保持一块紧凑目录更重要。
- **R7**：D1/D2 是建议默认值，M12-1 开工前需要用户一句确认；此时改成「已定」会冒充拍板。
- **R8**：GDD 定位是设计意图，逐条回填实现会与 `ROADMAP.md` 重复维护，反而制造新的漂移源。

## 六、验证证据

```text
== node --check ==
checked 12 .mjs files

== smoke_web.mjs ==
冒烟测试通过

== sim 100 days ==
STORY_TIMELINE [{"day":1,"step":1},{"day":6,"step":3},{"day":60,"step":5},{"day":64,"step":9},{"day":90,"step":12}]
CURVE_MARKS {"realm15":0,...}
FACTION_SUMMARY money 63744 / achievements 35

== sim 160 days ==
STORY_TIMELINE [... {"day":150,"step":18}]
CURVE_MARKS {"realm15":139,...,"days150":150}
FACTION_SUMMARY money 91301 / achievements 42 / ending_merchant

== web exe build ==
done: build\TobeGodShop.exe (7,581 KB)

== metrics ==
100d: story 12/18  realm15 day -  money 63744  achievements 35
160d: story 18/18  realm15 day 139  money 91301  achievements 42

ALL CHECKS PASSED
```

失败路径：

```text
== godot ==
FAILED: no Godot 4.4 binary found (PATH or build\tools\godot\).
Install Godot 4.4 + export templates, see README 'Godot headless' section.
FAILED: godot
```

> 说明：Godot headless 748 项断言**本轮未执行**，不计入通过项。

## 七、六维度评分

| 维度 | 评分 | 说明 |
|---|---|---|
| 正确性 | 96 | 脚本三组实跑符合预期；Godot 正向未验证 |
| 设计 | 90 | 步骤函数化、指标集中解析；失败列表与退出码统一 |
| 可读性 | 92 | ASCII-only、分步标题、指标表与 ROADMAP 对齐 |
| 安全性 | 95 | 只调本地 node/powershell，无外部输入 |
| 性能 | 95 | 全量回归约 1~2 分钟，可接受 |
| 可测试性 | 88 | 自身即测试入口；失败路径已注入验证 |

**总分 92 · allow_merge = true**（无 critical / high 遗留）

## 八、待决策

| # | 事项 | 推荐 |
|---|---|---|
| D3 | 是否安装 Godot 4.4 + 导出模板（M12-0-3 前置） | 装；否则 Godot 侧改动只能标「待验收」 |
| D6 | 委托节奏：降 `story_4` 门槛 / 改刷新间隔 | 先降门槛到 300，间隔保持 30 天 |
| D7 | 元婴初期突破费 96,000 | 降到 72,000 后复测 160 天终局 |
| D8 | 补货保留金 | 房租 + 工资与 500 取较大值 |
| D9 | 引导是否加「永久关闭」设置 | 不加，只在引导内跳过 |
