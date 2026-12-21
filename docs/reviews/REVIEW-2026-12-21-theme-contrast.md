# CodeReview：UI 配色对比度修复

> 日期：2026-12-21 ｜ 批次：主题层对比度 ｜ 方案：`docs/THEME_CONTRAST_PLAN.md`
> 结论：**允许合并**（无 critical / high；六维度总分 93/100）
> 触发：用户反馈「字体颜色和背景颜色很难看清」→ 实测确认 28/69 处按钮不达 WCAG AA

## 一、审查范围

| 文件 | 变更 | 为什么改这里 |
|---|---|---|
| `code/scripts/ui/theme.gd` | 新增 `C_TEXT_ON_LIGHT` / `C_RED_BTN` / `relative_luminance` / `contrast_ratio` / `contrast_text`；`button()` 改自适应字色 + 禁用态跟随；`C_MUTED` 提亮 | 根因所在：字色硬编码 |
| `code/scripts/ui/bottom_bar.gd` | 「结账收店」按钮 `C_RED` → `C_RED_BTN` | 朱红作背景对比度不足 |
| `code/scripts/ui/manage_panel.gd` | 「解雇」按钮同上 | 同上 |
| `code/scripts/ui/save_slot_panel.gd` | 「删除」按钮同上 | 同上 |
| `code/tests/godot/test_runner.gd` | 新增 `_test_theme_contrast`（25 项断言） | TDD |
| `docs/THEME_CONTRAST_PLAN.md`（新增） | 方案 + 自检 | DEV_CONVENTIONS §三.1 |

**未改**：任何面板布局、字号、业务逻辑、数据表、存档、`C_RED` 作为**文字色**的用法（警示文字仍用它）。

## 二、审查方法

1. **先量化再动手**：用 WCAG 2.1 公式算出全部配色组合的对比度，定位到 `button()` 硬编码字色。
2. **统计影响面**：`grep` 统计各颜色作按钮背景的使用次数（金黄 12 / 青绿 13 / 朱红 3）。
3. **方案自检 + 数值预演**：实施前用 Python 预演方案，**发现两个设计缺陷并修正**：
   - `C_RED` 无论配深字（3.04）还是浅字（4.05）都不到 4.5 → 新增 `C_RED_BTN`（`#A83226`，5.43）
   - 禁用态原计划 `lerp(0.35)` 导致金黄只有 2.80 → 改 `lerp(0.15)`（3.84）
4. TDD：先写 25 项断言确认 RED，再实现。
5. 一键回归 `run_all.ps1 -WithGodot`。
6. 实现后再跑一次诊断脚本，打印实际运行时数值核对。

## 三、问题清单

| # | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| 1 | **P1** | `theme.gd:67` `button()` | 字色硬编码 `C_TEXT`（米白），金黄底对比度仅 **1.56**、青绿 **2.05**，28/69 处按钮不可读 | 新增 `contrast_text()` 按背景择优；金黄/青绿自动改深字（7.88 / 6.01） | ✅ 已修 |
| 2 | **P1** | `theme.gd` 禁用态 | 禁用字色固定 `#999490`，金黄底仅 **1.90** | 字色跟随 `darkened(0.45)` 背景择优并 `lerp(0.15)`，金黄提到 3.84 | ✅ 已修 |
| 3 | P2 | `C_RED` 作按钮背景 | 朱红 `#C8402F` 配深字 3.04 / 配浅字 4.05，两色都不达标 | 新增 `C_RED_BTN #A83226`（5.43），3 处按钮改用它 | ✅ 已修 |
| 4 | P2 | `C_MUTED` on `C_PANEL_2` | 4.34，低于 AA 4.5 | 提亮 `#9C8F82` → `#A89B8D`（5.04） | ✅ 已修 |
| 5 | P3 | 无自动化视觉基线 | 只有数值断言，没有截图回归 | 记录；数值断言已能覆盖「对比度是否达标」这个本质 | ⏸ 已记录 |

无 P0。

## 四、已修明细

| # | 改前 | 改后 | 验证方式 |
|---|---|---|---|
| 1 | `font_color = C_TEXT` | `font_color = contrast_text(color)`（+ hover/pressed 各自择优） | 金黄 1.56 → **7.88**；青绿 2.05 → **6.01**；6 种按钮色全部 ≥ 5.43 |
| 2 | `font_disabled_color = Color(0.6,0.58,0.55)` | `contrast_text(darkened(0.45)).lerp(darkened(0.45), 0.15)` | 禁用态最低 3.84（金黄），全部 ≥ 3.0 |
| 3 | `C_RED` 作 3 处按钮背景 | `C_RED_BTN #A83226` | 5.43 ≥ 4.5 |
| 4 | `C_MUTED #9C8F82` | `C_MUTED #A89B8D` | on PANEL_2：4.34 → **5.04** |

## 五、未修理由

- #5：截图回归需要渲染环境（headless 无法截图，实测 `exit 2`）。当前用 WCAG 数值断言已能锁定「对比度是否达标」这一本质；视觉美观属主观，留人工走查。

## 六、验证证据

```
== 修复前实测（WCAG 2.1）==
C_GOLD  bg=#E8B33D  fg=#EFE7DA  ratio=1.56  ❌（12 处按钮）
C_JADE  bg=#4FB3A8  fg=#EFE7DA  ratio=2.05  ❌（13 处按钮）
C_RED   bg=#C8402F  fg=#EFE7DA  ratio=4.05  ⚠️（3 处按钮）
C_MUTED on C_PANEL_2 = 4.34 ⚠️（39 处辅助文字）

== 修复后实测（运行时打印）==
正常态：
C_GOLD     fg=2b2521  ratio=7.88  OK
C_JADE     fg=2b2521  ratio=6.01  OK
C_RED_BTN  fg=efe7da  ratio=5.43  OK
C_PANEL_2  fg=efe7da  ratio=11.14 OK
C_PANEL    fg=efe7da  ratio=12.32 OK
C_LINE     fg=efe7da  ratio=6.81  OK
禁用态：
C_GOLD     ratio=3.84  OK
C_JADE     ratio=4.59  OK
C_RED_BTN  ratio=7.96  OK
C_PANEL_2  ratio=10.59 OK
C_PANEL    ratio=10.94 OK
C_LINE     ratio=8.80  OK
C_MUTED on PANEL_2 = 5.04 OK

== 断言 ==
GODOT TESTS PASS (3516 checks)   ← 3491 → 3516，新增 25 项对比度断言

== 一键回归 ==
ALL CHECKS PASSED
PARITY PASS ×4
100d: story 12/18  realm15 day 99  money 20793  achievements 37
160d: story 18/18  realm15 day 99  money 262949  achievements 43
```

## 七、与方案的偏差

| 事项 | 方案初稿 | 实际 | 原因 |
|---|---|---|---|
| `C_RED` 按钮 | 靠择优字色解决 | **新增 `C_RED_BTN`** | 预演发现两色都不达标 |
| 禁用态 `lerp` | 0.35 | **0.15** | 预演发现 0.35 时金黄仅 2.80 |
| 改动文件 | 仅 `theme.gd` | +3 个 UI 文件的按钮色 | 朱红背景需换深色 |

## 八、待决策

| # | 事项 | 建议 |
|---|---|---|
| 1 | 是否要视觉回归基线 | 当前数值断言足够；若引入需解决 headless 渲染（可考虑 `--headless` + 离屏 viewport） |
| 2 | `C_RED` 作文字色（on PANEL 3.04）是否也要修 | 它是警示文字，3.04 对 18px+ 字可接受；若追求严格 AA 可再提亮 |
| 3 | 是否升版本号 | 属可用性修复，建议随下一个功能批次一起发（或单独 v0.14.1） |
