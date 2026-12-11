# CodeReview · 外部 PNG 立绘接入（G4-UI 素材替换）

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-11 |
| 审查对象 | `scripts/ui/art.gd`、`scripts/ui/counter_panel.gd`、`tests/godot/test_runner.gd`、新增 `assets/art/**`、`README.md`、`docs/GODOT_PORT_PLAN.md` |
| 依据 | 用户「先做外部 PNG 立绘替换」；确认选项：AI 生成初版 / 全套（立绘 + 店铺 + 图标）/ 按命名逐张回退 |
| 结论 | 56 张外部 PNG 全部接入并优先命中，缺失时逐张回退运行时 SVG；修复 2 个 P2（抠底残色、招牌错位）；headless 204 项断言通过 |

---

## 一、实现范围

1. `ui/art.gd` 增加外部素材优先管线：
   - `EXTERNAL_ROOT = res://assets/art/`，`portraits/<角色>_<表情>.png`、`shop/lv<1-5>.png`、`icons/<品类>_<稀有度>.png`。
   - `_load_external` → `ResourceLoader.exists/load`，命中返回导入纹理，否则回退原有 SVG 生成（表情、等级、品类都逐张回退）。
2. 素材生产：AI 生成品红底原图 → 脚本按「品红度 min(R,B)-G」抠底 → 按透明包围盒扩成目标比例 → 缩放入库。
   - 立绘：480×600（2 倍），6 套 happy 表情。
   - 店铺：1440×600（2.4:1），5 档，裁掉右下角平台水印。
   - 图标：40×40，9 类共用一张 glyph，按稀有度程序化套 5 种边框，共 45 张。
3. `counter_panel.gd` 招牌定位：PNG 背景里的空白牌匾位置与 SVG 不同，新增每档锚点表 `SIGN_ANCHORS` 与 `_place_sign()`，按 COVER 裁切偏移换算到舞台坐标；缺失外部图时用 SVG 锚点。
4. 测试：外部资源探测一致性、PNG 纹理与回退尺寸、素材完整性（6 立绘 happy / 5 档店铺 / 45 图标均存在）。

## 二、发现与处置

| ID | 级别 | 位置 | 现象 | 处置 | 状态 |
|---|---|---|---|---|---|
| A1 | P2 | 抠底 | 首版按「距纯品红距离」抠底，实测背景偏粉紫且带暗角，边缘残留品红描边 | 改用 `min(R,B)-G` 品红度判定并要求 R/B 下限，残留消失 | ✅ 已修 |
| A2 | P2 | 舞台招牌 | 换成 PNG 背景后「万宝阁」落在牌匾外（各档牌匾位置不同且背景被裁切） | 逐档量取牌匾中心，加锚点表 + `_place_sign()` 按 COVER 偏移换算 | ✅ 已修 |
| A3 | P3 | 表情一致性 | 只有 happy 有 PNG，其余 4 种表情回退 SVG，同一角色换心情会出现画风切换 | 按用户选择「逐张回退」保留；后续补齐 `<角色>_<表情>.png` 即自动生效，无需改代码 | ✅ 已记录 |
| A4 | P3 | 素材体积 | `assets/art` 共 56 张 / 6.14 MB，其中店铺 5 张占 4.4 MB | 当前体积可接受；若需压缩可改 Godot 导入为 VRAM 压缩或降采样 | ✅ 已记录 |
| A5 | P3 | 图标品类 | 图标 glyph 为 9 类各一张，稀有度仅靠边框区分 | 与 Web 版一致；后续可补 `<品类>_<稀有度>.png` 单独覆盖 | ✅ 已记录 |

## 三、验证证据

```
--headless --editor --path code --quit
→ 无 SCRIPT ERROR / Parse Error；assets/art 下 56 张 PNG 均生成 .import

--headless --path code res://tests/godot/test_scene.tscn
→ GODOT TESTS PASS (204 checks)

可视走查（临时脚本截图，已删除）：
- 1~5 级店铺舞台：全部命中外部 PNG，「万宝阁」落在各档空白牌匾中央
- 3 级待客画面：店主 / 丹师立绘为 PNG，客流小头像、货架与篮子图标正常
- 未覆盖的 4 种表情：回退 SVG 后可正常显示，不空图不报错
```

## 四、未修与待观察

1. 立绘只有 happy 表情是 PNG，补齐其余 4 种表情可消除画风切换。
2. AI 初版立绘与店铺背景的风格个体差异较大，若统一画风需重新生成并覆盖同名文件。
3. 店铺背景按 2.4:1 制作，窄舞台按 COVER 裁切左右，招牌锚点已适配；更极端的宽高比需复测。
4. Godot 导出预设（Windows exe）仍未建立。
