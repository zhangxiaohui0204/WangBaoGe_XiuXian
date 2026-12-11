# CodeReview · Godot 正式 UI 与立绘接入（G4-UI）

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-11 |
| 审查对象 | 新增 `scripts/ui/art.gd`；`counter_panel.gd`、`queue_panel.gd`、`shelf_panel.gd`、`manage_panel.gd`、`theme.gd`、`main.gd`、`tests/godot/test_runner.gd` |
| 依据 | 用户「开始正式 UI 和立绘接入」；确认选项：运行时 SVG / 全套图标 / 柜台内嵌 235px 舞台 |
| 结论 | 立绘、店铺 5 档、45 类货品图标全部运行时渲染并缓存；修复 1 个 P2（客流列表溢出）；200 项断言通过，无 P0/P1 |

---

## 一、实现范围

1. `ui/art.gd`：把 Web `web/art.mjs` 移植为 GDScript，生成 SVG 字符串后用 `Image.load_svg_from_string`（Godot 4.4 内置 ThorVG）转 `ImageTexture`，按「类型|参数|倍率」缓存。
   - `portrait_svg/portrait_texture`：6 套角色 × 5 种表情（happy / thinking / angry / confused / ashamed）。
   - `shop_svg/shop_texture`：店铺 5 档（货架数、灯笼数、招牌与立柱配色、5 级金色描边）。
   - `goods_icon_svg/goods_icon_texture`：9 类 × 5 稀有度，未知值回退默认。
   - `cast_for_role`：护卫→剑修、炼丹师→丹师、炼器师→器修、其余→散修。
2. 柜台舞台（`counter_panel.gd`）：235px 高，店铺背景（等比裁切铺满）+ 店主立绘常驻右下 + 顾客立绘左下；行商时换散修 `thinking`。招牌文字改 Godot Label 叠加（ThorVG 对 `<text>` 支持不稳）。
3. 列表接图：客流每行 34×46 头像（列表改 ScrollContainer）；货架按钮 26px 图标；进货行 24px 图标；篮子行 26px 图标；管理面板雇员/候选人 34×46 头像。
4. 心情联动（`main.gd`）：成交 happy、还价 thinking、拒绝 angry、买不起 ashamed、赝品识破 confused；进客/送客/收店重置；店铺升级与迁店后舞台背景随等级刷新。
5. 测试：新增 10 项 art 断言（30 张立绘、5 档店铺、45 个图标尺寸、未知值回退、缓存复用、职业映射、SVG 闭合、5 级招牌色）。
6. 临时可视走查脚本与截图用完即删，不入库。

## 二、发现与处置

| ID | 级别 | 位置 | 现象 | 处置 | 状态 |
|---|---|---|---|---|---|
| U1 | P2 | 客流列表 | 头像使行高从单行变 46px，3 人 + 事件卡时第三位被面板裁掉且无法滚动 | `_list` 外包 `ScrollContainer`（纵向滚动、横向禁用） | ✅ 已修 |
| U2 | P3 | 店铺招牌 | ThorVG 对 SVG `<text>` 支持不稳定，中文可能不渲染 | 招牌文字移出 SVG，由舞台层 Label 叠加并加描边 | ✅ 已修 |
| U3 | P3 | 立绘纹理内存 | 高倍率纹理全量缓存可能偏大 | 界面只用实际出现过的「角色×表情」，测试用 1.0 倍率；最坏 6×5 张 480×600 可接受 | ✅ 已记录 |

## 三、验证证据

```
--headless --editor --path code --quit
→ 无 SCRIPT ERROR / Parse Error

--headless --path code res://tests/godot/test_scene.tscn
→ GODOT TESTS PASS (200 checks)

Image.load_svg_from_string(svg_str, scale) 经 --doctool 导出 4.4 类文档确认存在

可视走查（临时脚本截图，已删除）：
- 待开场：店铺舞台、店主立绘、客流小头像、货架 3 件带图标
- 待客中：顾客立绘在左、店主在右，散修/丹师换装正确，心情表情随报价变化
- 篮子：回灵丹行带图标，按市价合计正常
- 5 级店铺：金色招牌、4 只灯笼、双排货架、金色柜台描边
- 店员页：当前雇员与可招聘列表均带头像，行高与滚动正常
```

## 四、未修与待观察

1. 舞台高度固定 235px，1280×720 下三栏内容可容纳；更小分辨率需再压到 200px 左右。
2. 顾客立绘为 3/4 侧身剪影，站在店铺插画前会与货架/柜台重叠，属预期叠层；后续可加地面阴影强化站位。
3. 真机高 DPI 下 2.0 倍率纹理是否足够清晰，需在导出包验证。
4. Godot 导出预设（Windows exe）仍未建立。
