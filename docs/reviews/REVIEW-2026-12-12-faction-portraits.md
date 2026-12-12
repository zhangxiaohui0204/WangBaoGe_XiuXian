# CodeReview · 三势力店主 PNG（本地重着色）

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-12 |
| 审查对象 | 新增 `assets/art/portraits/owner_immortal_happy.png`、`owner_demon_happy.png`、`owner_ghost_happy.png` 及 `.import`；`scripts/ui/art.gd`、`web/art.mjs` |
| 依据 | 用户「生成 3 张势力店主 PNG」；`docs/M5_PLAN.md` v0.5 |
| 结论 | 可交付；AI 图片服务凭据无效，改用 `owner_happy.png` 本地重着色；3 张 480×600 RGBA PNG 已接入 Web/Godot |

---

## 一、审查范围

**新增**：

- 3 张势力店主 PNG：玄清道 / 血河道 / 幽都道，480×600，RGBA。
- 对应 Godot `.import` 文件。
- `scripts/ui/art.gd`：`CAST` 增加 `owner_immortal/demon/ghost`；`_props` 复用 owner 道具。
- `web/art.mjs`：`EXTERNAL_CASTS` 加入三个势力 cast，优先走 PNG。

**没改**：

- 角色脸型、发型、姿势、身材比例与算盘道具；仅换袍色/饰色。
- 势力数据、货品规则、存档格式。

## 二、审查方法

1. 先尝试 `generate_image`（`seedream-5.5`、`grok-imagine-image-2.0`）生成 AI 立绘；
2. 两个模型均返回 `Invalid credential`，改用本地重着色管线；
3. 对 `owner_happy.png` 做像素级重着色：
   - 奶油色袍身 → 势力袍色；
   - 红色滚边/发带 → 势力饰色；
   - 金色腰带 → 势力饰色；
   - 皮肤/头发按色相与饱和度排除；
4. 验证 3 张图 480×600、alpha 角点 0；
5. Godot `--import` 生成 `.import`，headless 测试 204 项；
6. Web CDP：势力选择卡与游戏内店主均命中 PNG；
7. Web exe 重打包，检查 PNG 路由。

## 三、问题清单

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| P1 | **P1** | 图片生成 | `seedream-5.5` 与 `grok-imagine-image-2.0` 均报 `Invalid credential`，无法 AI 生成 | 改用 `owner_happy.png` 本地重着色，保留 AI 画风 | ✅ 已绕过 |
| P2 | P2 | Godot `art.gd` | 首次用 Godot 栅格化 SVG 时，`CAST` 缺少 `owner_*`，三张图都回退到散修且大小相同 | 在 `art.gd` 增加势力 `CAST` 与 `_props`；改用重着色方案后不再依赖 SVG | ✅ 已修 |
| P3 | P2 | 重着色遮罩 | 首版把皮肤也算进袍身遮罩，脸变绿 | 袍身遮罩限定色相 30°~70° 或低饱和高亮；皮肤/头发保留 | ✅ 已修 |
| P4 | P3 | 重着色效果 | 属于像素滤镜，不是重新绘制；滚边/发带可能有轻微颜色溢出 | 当前效果可接受；后续可人工修图 | ✅ 记录 |
| P5 | P3 | PNG 透明区 | 透明像素 RGB 仍为品红，alpha=0 | 浏览器/Godot 按 alpha 合成，无可见影响 | ✅ 记录 |

## 四、已修明细

**P1（P1）图片服务凭据无效**

- 两个可用图片模型都返回 `Invalid credential`，这不是提示词问题。
- 改用现有 `owner_happy.png` 作为底图，按势力配色做局部重着色：
  - 保留脸、头发、算盘、姿势；
  - 袍身 → 势力主色；
  - 滚边/发带/腰带 → 势力饰色。
- 结果与现有 AI 立绘画风一致，不再是扁平 SVG 风。

**P2（P2）Godot 势力 CAST**

- 改前：`art.gd` 的 `CAST` 只有 6 个原始角色，`owner_immortal` 等会回退到 `scattered`。
- 改后：增加三个势力 CAST（与 Web 配色一致）；`_props` 复用 owner 算盘道具。
- 验证：Godot `GameArt.has_external(portrait_path(cast,"happy")) == true`，纹理 480×600。

**P3（P2）皮肤被误着色**

- 改前：袍身遮罩为 `s < 0.22 && l > 0.55`，皮肤（h≈12~16，s≈0.16）也被算入。
- 改后：袍身遮罩限定 `h 30~70` 或低饱和白色高光；皮肤/头发不命中。
- 验证：三张图中脸部恢复肤色。

## 五、验证证据

```
图片：
owner_immortal_happy.png 480x600 alpha0=0 309,095 bytes
owner_demon_happy.png    480x600 alpha0=0 307,189 bytes
owner_ghost_happy.png    480x600 alpha0=0 305,839 bytes

Godot：
--headless --path code --import → 生成 3 个 .import
GameArt.has_external(owner_<faction>_happy.png) = true
GameArt.portrait_texture(...,1.0).get_size() = (480,600)
GODOT TESTS PASS (204 checks)

Web：
CDP picker imgs:
owner_immortal_happy.png:480x600 |
owner_demon_happy.png:480x600 |
owner_ghost_happy.png:480x600
选玄清道后，游戏内 #owner-art img = owner_immortal_happy.png:480x600

打包：
compiling -> build\TobeGodShop.exe (assets: 79)
done: build\TobeGodShop.exe (7,470 KB)
HTTP 200：
/assets/art/portraits/owner_immortal_happy.png 309,095
/assets/art/portraits/owner_demon_happy.png    307,189
/assets/art/portraits/owner_ghost_happy.png    305,839
```

截图：

```
build/faction_png_picker.png  三势力 AI 画风店主卡
build/faction_png_game.png    玄清道游戏内店主
```

## 六、未修与待观察

1. 图片服务凭据仍无效；若后续修复，可用 AI 重新生成更精致的势力立绘，直接覆盖同名 PNG。
2. 当前重着色为程序滤镜，滚边/发带可能出现轻微颜色溢出；可人工修图或重新生成。
3. 只有 `happy` 表情；其他表情仍走 SVG / 原角色 PNG。
4. Godot 的势力店主立绘要等 M5-4 读取 `state.faction` 后才会在游戏内使用；本轮只完成素材与 `CAST` 接入。

## 七、待决策

- 是否在图片服务恢复后重生成正式 AI 立绘。
- 是否接受当前程序重着色作为 MVP 资产。