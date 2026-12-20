# CodeReview · M16-1 立绘换肤（S1~S4）

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-19 |
| 审查对象 | `code/scripts/ui/art.gd`、`code/tests/godot/test_runner.gd`、`code/tools/check_art.mjs`（新增）、`code/assets/art/portraits/owner*_happy.png`（4 张）、`docs/M16_PLAN.md`（新增） |
| 依据 | `docs/M16_PLAN.md` §3.1~§3.4、`docs/DEV_CONVENTIONS.md` |
| 结论 | **可合并**（allow_merge = true）：无 critical / high；3 条 P3 记录 |

---

## 一、审查范围

**改了**

- `art.gd`：新增 `portrait_resolved_mood()`、`portrait_source()`；`portrait_texture()` 按 resolved mood 查找并做缓存键归一（`<cast>_<mood>` → `<cast>_happy` → SVG）。
- `test_runner.gd`：来源判定由 `has_external` 改为 `portrait_source` 三分支；新增「非 happy 回退 happy PNG」「回退后共用同一纹理实例」2 条断言；「6 套」文案改「9 套」。
- `check_art.mjs`：新增零依赖 PNG 规格校验工具（命名 / 尺寸 / 格式 / 体积 / 四角 alpha / 边缘残留 / 构图区间）。
- 立绘 PNG：owner、owner_immortal、owner_demon、owner_ghost 换为 AI 重绘 Q 版赛博修仙风。
- `docs/M16_PLAN.md`：方案与实施记录（v1.2）。

**没改**

- 其余 5 张配角立绘、背景 / 图标（M16-2）、UI 布局与业务逻辑、`web/art.mjs`。

## 二、审查方法

1. 逐行阅读 `art.gd` / `test_runner.gd` / `check_art.mjs` diff；
2. `godot --headless --path code --import` 重建 ctex 并核对 mtime；
3. `godot --headless --path code res://tests/godot/test_scene.tscn` → `GODOT TESTS PASS (3491 checks)`；
4. `node code/tools/check_art.mjs` → `ART SPEC OK`（9/9，2.24 MB，零 WARN）；
5. 目视 `build/art_preview/faction_compare.png`（150×188 深/浅底、34×46 缩略图）。

## 三、六维度评分

| 维度 | 分 | 说明 |
|---|---|---|
| correctness | 5/5 | 回退链三段清晰；非 happy 不落回 SVG；3491 项断言通过 |
| design | 5/5 | 解析逻辑收敛到 `portrait_resolved_mood`，来源判定独立成 `portrait_source`，调用方不重复拼路径 |
| readability | 4.5/5 | 函数带「为什么」注释；`check_art.mjs` 头部说明判定级别与规格来源 |
| security | 5/5 | 仅读本地素材文件；无输入拼接外部路径 |
| performance | 4.5/5 | 缓存键按 resolved mood 归一，5 种情绪共用 1 张纹理；每次调用多 1~2 次 `ResourceLoader.exists`，非逐帧 |
| testability | 5/5 | 回退与缓存复用均有断言；素材规格可脚本化校验 |
| **总分** | **4.8/5** | |

## 四、问题清单

**critical**：无　**high**：无

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| M16-1-1 | P3 | `code/tools/check_art.mjs` | 未接入 `run_all.ps1` 回归链路，需手动执行 | 由用户决定是否挂入 | 记录 |
| M16-1-2 | P3 | `test_runner.gd` 回退断言 | 用硬编码 `"angry"` 抽样 mood，未覆盖全部非 happy 情绪 | 已另有全量循环断言覆盖 `GameArt.MOODS`，此处仅验证实例复用，可接受 | 记录 |
| M16-1-3 | P3 | 4 张新立绘 | 表情均为半睁眼冷淡脸，happy 语义偏弱；另 5 张仍为旧 Q 版，风格暂不一致 | 已记入 `M16_PLAN.md` 待办，批量 5 张时统一决定 | 记录 |

## 五、验证证据

```
node code/tools/check_art.mjs                         ART SPEC OK  (9/9, 2.24MB, 0 WARN)
godot --headless --path code --import                 4 张新立绘 ctex 已重建
godot --headless --path code res://tests/godot/test_scene.tscn   GODOT TESTS PASS (3491 checks)
```

---

## 六、补充复审（S4b~S6，2026-12-20）

| 项 | 内容 |
|---|---|
| 复审日期 | 2026-12-20 |
| 复审范围 | `code/assets/art/portraits/{scattered,alchemist,sword,artificer,yao}_happy.png`（5 张，程序化重着色）、`docs/GDD.md`、`docs/ROADMAP.md`、`docs/M16_PLAN.md`（v1.3） |
| 结论 | **可合并**：无 critical / high；1 条 P3 记录（ImageGen 不可用，配角重着色观感弱于 AI 重绘） |

### 6.1 审查范围

**改了**

- 5 张配角立绘：ImageGen 服务多次 `fetch failed`，按 `M16_PLAN.md` §八 风险 #9 走程序化重着色兜底。脚本 `build/art_preview/recolor_cyber.py`（gitignored）：HSV 色系映射压暗袍身、强调色映射霓虹，叠加 PCB 走线电路纹 + 12px 内缘霓虹光；只改 RGB，alpha/构图/尺寸不变。
- 文档：GDD §二 风格章节、ROADMAP §二 基线与 M16 状态、M16_PLAN 实施记录 v1.3。

**没改**

- `art.gd` / `test_runner.gd` / `check_art.mjs` / 其余 4 张立绘 / 任何逻辑与数值。

### 6.2 审查方法

1. `node code/tools/check_art.mjs` → `ART SPEC OK`（9/9，2.07 MB，0 WARN，四角 alpha=0，边缘残留 0）；
2. `godot --headless --path code --import` 重建 5 张 ctex（14:28）；
3. `godot ... res://tests/godot/test_scene.tscn` → `GODOT TESTS PASS (3491 checks)`；
4. `run_all.ps1 -WithGodot` 连续两轮全绿（node --check / smoke / sim 100·160 / Web 导出 / brotli / exe / test_scene / sim_100 / parity 4 组）；
5. 逐张目视 5 张新立绘（配色与电路纹是否成立、皮肤是否误伤）。

### 6.3 问题清单

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| M16-1-4 | P3 | 5 张配角立绘 | ImageGen 服务不可用，程序化重着色观感弱于 AI 重绘（旧线条 + 换色 + 电路纹） | 按 §八 风险 #9 兜底；服务恢复后可重生成替换 | 记录 |
| M16-1-5 | P2 | `code/tools/build_godot_web.ps1` | 脚本内一行中文注释违反文件头「ASCII-only」约定；Windows PowerShell 5.1 按 ANSI 读无 BOM 脚本，注释的 UTF-8 字节把下一行 `& node ... compress_web.mjs` 吞进注释，brotli 步骤实际从未执行（仅当目录残留旧 `.br` 时才看似生效） | 注释改为 ASCII；清空 `build/web` 从零重跑确认生成 5 个 `.br`（payload 7,139 KB） | ✅ 已修 |

### 6.4 验证证据

```
node code/tools/check_art.mjs                  ART SPEC OK (9/9, 2.07MB, 0 WARN)
godot --headless --path code --import          5 张配角 ctex 重建
godot ... res://tests/godot/test_scene.tscn    GODOT TESTS PASS (3491 checks)
run_all.ps1 -WithGodot                         ALL CHECKS PASSED
  sim 100d: story 12/18  realm15 day 99  money 20,793  achievements 37
  sim 160d: story 18/18  realm15 day 99  money 262,949  achievements 43
  parity: 4/4 PASS
  web: raw 48,828 KB / brotli payload 7,139 KB
  exe: 55,982 KB (54.67 MB), 14 assets
```
