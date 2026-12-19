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
