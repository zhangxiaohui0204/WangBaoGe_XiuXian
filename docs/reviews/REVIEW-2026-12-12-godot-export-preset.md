# CodeReview · Godot Windows 导出预设

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-12 |
| 审查对象 | 新增 `code/export_presets.cfg`；便携 Godot 4.4 与导出模板（均不入库） |
| 依据 | 用户「打包 Godot 版 exe（推荐）」；`docs/GODOT_PORT_PLAN.md` G5 收尾 |
| 结论 | 可交付；Windows exe 导出成功并可启动；修复 1 个 P2；1 个 P3 记录；无 P0/P1 |

---

## 一、审查范围

**新增**：

- `code/export_presets.cfg`：Windows Desktop / x86_64 / 内嵌 PCK / 包含 `*.json` 数据表。
- 便携工具链（不入库）：
  - `build/tools/godot/Godot_v4.4-stable_win64.exe`
  - `%APPDATA%\Godot\export_templates\4.4.stable\`（Windows 模板）

**没改**：

- 游戏脚本、数据表、Web 版与存档格式。

## 二、审查方法

1. `Godot_v4.4-stable_win64_console.exe --headless --path code --import`；
2. headless 测试 `res://tests/godot/test_scene.tscn`；
3. 100 天模拟 `res://tests/godot/sim_100.tscn`；
4. `--export-release "Windows Desktop" build\TobeGodShopGodot.exe`；
5. 检查导出日志资源清单，启动导出的 exe 做 headless 冒烟。

## 三、问题清单

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| E1 | P2 | 导出输出 | 首次导出在 PCK 内嵌阶段重命名临时文件失败 | 旧 exe 仍在运行锁定目标文件；关闭旧实例后重导成功 | ✅ 已修 |
| E2 | P3 | `export_presets.cfg` | 无 `rcedit` 时导出报「资源修改」警告，无法写入图标/版本信息 | 设 `application/modify_resources=false`；本轮不接应用图标 | ✅ 记录 |
| E3 | P3 | 工具链 | 导出模板 1.2 GB，无法随仓库提供 | 模板安装到 `%APPDATA%`，README/Review 记录安装位置 | ✅ 记录 |

## 四、已修明细

**E1（P2）导出失败：目标 exe 被占用**

- 改前：`build\TobeGodShopGodot.exe` 仍由上一轮启动的进程持有，导出末尾 `rename` 失败。
- 改后：导出前关闭旧实例，重新导出。
- 验证：`EXIT=0`，生成 `build\TobeGodShopGodot.exe`，大小 102,312,864 字节。

## 五、配置要点

- 预设名：`Windows Desktop`，架构 `x86_64`；
- `binary_format/embed_pck=true`：单文件 exe；
- `include_filter="*.json"`：12 张数据表通过 `FileAccess` 读取，必须显式包含；
- `export_filter="all_resources"`：56 张 PNG 以导入后的 `.ctex` 入包；
- `application/modify_resources=false`：当前环境无 `rcedit`，避免导出警告。

## 六、验证证据

```
--headless --path code --import
→ 无 Parse Error

--headless --path code res://tests/godot/test_scene.tscn
→ GODOT TESTS PASS (204 checks)

--headless --path code res://tests/godot/sim_100.tscn
→ day 101 / 元婴初期 / 成交 515 / 现金 90,050

--headless --path code --export-release "Windows Desktop" build\TobeGodShopGodot.exe
→ EXIT=0
→ build\TobeGodShopGodot.exe  102,312,864 bytes

导出日志资源：
- .godot/imported/*.ctex：56 个
- data/*.json：12 个（goods / customers / shop_levels / peddlers / employees /
  buildings / recipes / sects / events / auctions / commissions / regions）
- WARNING / ERROR：0

build\TobeGodShopGodot.exe --headless --quit-after 3
→ EXIT=0，日志仅有引擎版本行，无资源缺失/脚本错误
```

截图：`build/godot_preview.png`（项目运行画面，确认新 PNG 立绘与店铺背景）。

## 七、未修与待观察

1. 未设置应用图标、版本信息、公司名；需要 `rcedit` 或自定义图标后再开启 `modify_resources`。
2. 未做代码签名；首次运行可能出现 Windows SmartScreen 提示。
3. 导出模板不在仓库内；换机器需重新安装 Godot 4.4 + 模板，或复用 `build/tools/godot/`。
4. 导出包包含 `tests/` 场景与脚本；当前体积影响很小，正式发布可加 `exclude_filter="tests/*"`。

## 八、待决策

- 是否补应用图标/版本信息并接入 `rcedit`。
- 是否在 CI 或打包脚本中固定 Godot 版本与模板安装步骤。