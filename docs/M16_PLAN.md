# M16-1 方案：角色立绘「赛博朋克修仙」换肤

> 版本 v1.3 · 2026-12-20 · 状态：**已完成（S1~S6）**
> 排期来源：`docs/ROADMAP.md` §三 M16-1
> 用户决策（2026-12-19）：表情策略 = **B**（换 9 张 + 允许少量代码）；范围 = **仅立绘 + 同步修订 GDD 风格章节**；规格 = **480×600 / 单张 ≤400 KB**
> 画风决策（2026-12-19，S3 走查后确认）：**AI 重绘 Q 版**——2.5~3 头身 + 美式卡通粗黑描边平涂 + 暗黑科技配色；程序化重着色路线作废

## 一、目标与范围

把 9 套角色立绘从「Q 版国风」换成「赛博朋克修仙」，同时消掉「换图后 4/5 表情闪回线条画」的风格断层。

### 本批做

| # | 内容 | 类型 |
|---|---|---|
| M16-1-1 | 9 张 `portraits/*_happy.png` 同名同尺寸替换为赛博朋克修仙风 | 素材 |
| M16-1-2 | `art.gd` 立绘回退链：`<cast>_<mood>` → `<cast>_happy` → SVG | 代码（约 15 行） |
| M16-1-3 | `GODOT` 断言按「实际来源」校验，并补非 happy 回退断言 | 测试 |
| M16-1-4 | GDD §二 风格章节、ROADMAP 约束与变更记录同步 | 文档 |

### 本批不做

- **店铺背景 `shop/lv1~5.png`、货品图标 `icons/*.png`**：任务卡明确排除，属 M16-2（待登记）。
- **45 张全表情素材**：体积约 13 MB，必然突破首屏 15 MB / exe 60 MB，否决。
- **UI 布局、舞台尺寸、动画（呼吸/眨眼）**：只换图，不动表现层代码。
- **逻辑与数值**：美术不进模拟，`game.mjs` / 存档 / parity 均不受影响。

## 二、现状基线（2026-12-19 实测）

| 项 | 实测值 | 出处 |
|---|---|---|
| 立绘文件 | 9 张，480×600、8-bit RGBA、无损导入（`compress/mode=0`） | `assets/art/portraits/` |
| 素材体积 | portraits 2.65 MB（icons 0.20 / shop 4.56） | `du -b` |
| 构图 | Q 版全身、约 2.5~3 头身、居中、深色描边 + 赛璐璐平涂 | 目视 owner / yao |
| 角色键 | owner、scattered、alchemist、sword、artificer、yao、owner_immortal、owner_demon、owner_ghost | `GameArt.CAST` |
| 表情 | `MOODS` 5 种（happy / thinking / angry / confused / ashamed），**PNG 只有 happy** | `art.gd:11` |
| 回退 | 外部 PNG 缺失 → 程序生成 SVG（240×300 线条画） | `art.gd:124` |
| 使用点 | 柜台舞台 132×172、势力选择 150×188、雇员详情 96×120、缩略图 34×46 | `counter_panel` / `faction_picker` / `manage_panel` / `queue_panel` |
| mood 触发 | 行商登场固定 `thinking`；反价 `thinking`、压价失败 `angry`、买不起 `ashamed`、缺货 `confused` | `main.gd:1146`、`trade.gd:62~134` |
| 首屏 / 阈值 | 13.3 MB（wasm 6.9 + pck 6.0）/ ≤15 MB | ROADMAP §二 |
| exe / 阈值 | 56.1 MB / ≤60 MB | ROADMAP §二 |
| Godot 断言 | 3489 | ROADMAP 变更记录 |

**结论**：现有 PNG 只覆盖 happy，而 `thinking / angry / confused / ashamed` 全部落在游戏主路径上。只换 9 张图不动回退逻辑，会立刻出现「赛博脸 → 线条画」的闪跳，所以 M16-1-2 是本批的必选项。

## 三、素材规格

### 3.1 文件与命名

| 项 | 规格 |
|---|---|
| 文件名 | 严格同名覆盖：`<cast>_happy.png`（9 个，不新增、不改名） |
| 尺寸 | **480×600**（4:5），色彩 **RGBA 8-bit** |
| 背景 | 全透明；四角 alpha = 0，边缘不得留白底/灰底 |
| 体积 | **单张 ≤400 KB**（合计 ≤3.6 MB），推荐平均 ≤350 KB |
| 导入 | 沿用现有 `.import`（`compress/mode=0` 无损）；替换后必须重建 ctex |

### 3.2 构图与安全区

沿用现有构图，只换材质与配饰，**不改比例**：

| 约束 | 取值 | 原因 |
|---|---|---|
| 头身比 | 2.5~3 头身 | GDD §2.2；与现有素材一致 |
| 头顶留白 | 画布高度 **1%~3%**（实测 1.7%~1.8%） | S1/S3 实测；34×46 缩略图上下会裁约 2 px |
| 脚底留白 | 画布高度 **1%~3%**（实测 1.7%~1.8%） | S1/S3 实测；舞台 132×172 底部贴边 |
| 人物宽度 | 画布宽度 **45%~98%** | Q 版实测 55.4%~78.8%；重绘后宽袍摆可达 96.3% |
| 关键信息区 | 中央 70% 区域 | 小尺寸下只保留脸 + 主道具 |
| 描边 | 深色 4~6 px（480 宽下） | 粗黑描边是美式卡通风的核心特征，缩到 34×46 不糊 |

> 区间由实测基线反推并留容差，作用是「拦住构图被改坏」，不是要求所有角色同一宽度。
> 2026-12-19 更新：改为 AI 重绘后袍摆会铺开，宽度上限由 82% 放宽到 98%（`check_art.mjs` 已同步）。

### 3.3 九角色视觉设定（AI 重绘 Q 版 · 暗黑科技）

| cast | 定位 | 重绘设定 | 主色 |
|---|---|---|---|
| owner | 主角店主 | 炭蓝黑科技道袍 + 品红滚边与发带 + 青色电路纹 + 全息算盘 | 炭蓝 #2C3648 / 品红 #FF2BD6 / 全息青 #19E6FF（**已定稿**） |
| scattered | 散修伙计 / 行脚商 | 粗布工装 + 义体前臂 + 数据背篓 | 土褐 + 琥珀霓虹 |
| alchemist | 炼丹师 | 白大褂式道袍 + 悬浮丹炉 + 义眼 | 墨绿 + 荧光绿 |
| sword | 剑修护卫 | 战术道袍 + 发光剑脊 + 神经接口 | 月白 + 冰蓝 |
| artificer | 炼器师 | 工装 + 机械臂 + 焊接面罩 | 棕 + 橙金 |
| yao | 妖族 | 兽耳狐尾 + 全息耳环 + 霓虹纹身 | 白 + 品紫 |
| owner_immortal | 玄清道店主 | 冰青黑道袍 + 金色滚边/发带 + 冰青电路纹与算盘 | 冰青 `#1B2E3A` / 金 `#FFD166` / 冰青 `#7DF9FF`（**已定稿**） |
| owner_demon | 血河道店主 | 暗赤黑道袍 + 霓虹赤滚边/发带 + 橙红电路纹与算盘 | 暗赤 `#2A1418` / 赤 `#FF2D2D` / 橙红 `#FF6B35`（**已定稿**） |
| owner_ghost | 幽都道店主 | 暗紫黑道袍 + 幽紫滚边/发带 + 鬼火青绿电路纹与算盘 | 暗紫 `#241A33` / 幽紫 `#B388FF` / 青绿 `#00F5D4`（**已定稿**） |

> 三势力店主在 `faction_picker` 里 150×188 三选一并排，**主色必须可辨**，否则玩家分不清道途；配色方案确认后再生成。

### 3.4 产出流程

**本批采用 AI 重绘（2026-12-19 确认）**。程序化重着色（`build/art_preview/recolor.py`、`dark.py`）在 S3 走查后作废。

1. **生成**：统一 prompt 骨架 + 角色设定，输出 1920×2400（4:5）；纯白背景、禁轮廓外光晕、禁地面阴影、禁文字水印
2. **抠图**：`build/art_preview/cutout.py` —— 四角背景色估计 → 归一化 → floodfill 连通背景 → 边缘 alpha 估算与去污染 → 预乘 LANCZOS 缩放到 480×600 → 反预乘
3. **校验**：`node code/tools/check_art.mjs`（§3.1 硬规格 + §3.2 构图区间）
4. **落地**：覆盖 `code/assets/art/portraits/<cast>_happy.png` → `godot --headless --path code --import` → 跑 test_scene

prompt 骨架（owner 已验证）：

```
Game character portrait asset for a 2D shopkeeper simulation game UI: full-body chibi character,
2.5 to 3 heads tall, bold clean black outlines, flat cel shading with simple hard shadows,
cute rounded proportions. <角色设定>. Cyberpunk xianxia fusion, dark tech aesthetic with neon
accents. Character centered, wide flowing robe, entire body visible from head to feet with
minimal margin above and below, plain solid pure white background, no glow or halo outside the
character silhouette, no background elements, no ground shadow, no text, no watermark.
```

> 风险：9 张连续生成易画风漂移，需统一骨架 + 逐张目视，不合格重生成。

## 四、代码改动点

### 4.1 `art.gd` 回退链（唯一逻辑改动）

```gdscript
## 外部素材优先：<cast>_<mood> → <cast>_happy → SVG（按原 mood 生成）。
static func portrait_resolved_mood(cast_key: String, mood: String) -> String:
    if ResourceLoader.exists(portrait_path(cast_key, mood)):
        return mood
    if mood != "happy" and ResourceLoader.exists(portrait_path(cast_key, "happy")):
        return "happy"
    return mood

static func portrait_texture(cast_key: String, mood: String = "happy", scale: float = 2.0) -> Texture2D:
    var resolved := portrait_resolved_mood(cast_key, mood)
    var key := "portrait|%s|%s|%.1f" % [cast_key, resolved, scale]
    # 后续逻辑不变
```

要点：

- **两段式**而非「直接固定 happy」：将来某角色补了 `thinking.png` 会自动生效，不用再改代码。
- **缓存键用 resolved**：5 种情绪命中同一 key，不会出现 5 个 key 指向同一纹理的语义混乱。
- 回退到 SVG 时 resolved 保持原 mood，SVG 表情仍按 mood 生成，行为与现在一致。
- 不新增表情叠加图形：表情差异由既有 `MOOD_TEXT` 对话文案承担（`main.gd`），如需强化另开小批。

### 4.2 测试改动（`test_runner.gd:2670~2730`）

**陷阱**：现有判定用 `has_external(portrait_path(cast, mood))` 区分来源，非 happy 会得到 `false`，于是断言要求 240×300，回退生效后实际是 480×600，**必挂**。必须改成按「实际来源」分支：

| 改动 | 内容 |
|---|---|
| 新增 `GameArt.portrait_source(cast, mood)` | 返回 `"mood"` / `"happy"` / `"svg"`，供断言与调试使用 |
| 改 2673~2685 | `source == "mood" 或 "happy"` → 只校验宽高 >0；`source == "svg"` → 校验 240×300 |
| 新增断言 | 9 套 × 4 种非 happy 情绪，`portrait_source == "happy"` |
| 新增断言 | `portrait_texture(cast, "angry") == portrait_texture(cast, "happy")`（缓存归一，同一实例） |
| 修 2730 文案 | 「6 套立绘」→「9 套立绘」（既有文案瑕疵，顺手修） |

### 4.3 `web/art.mjs` 不改

`portraitPng()` 自 M15-C3 下线 Web UI 后**已无消费者**（`smoke_web.mjs` 只用 `portraitSvg` / `shopSvg` / `goodsIconSvg`）。本批不动它，避免无意义改动；可在评审里记一条「待后续清理死代码」。

## 五、文档改动

| 文件 | 改动 |
|---|---|
| `docs/ROADMAP.md` | M16-1 约束由「不改代码」改为「仅允许立绘回退逻辑，不改 UI/布局」；状态 ⏳ → 🚧/✅；变更记录加一行 |
| `docs/GDD.md` | §二 标题与 §2.1 增补「赛博朋克修仙」定调（保留 Q 版比例）；§2.8 立绘规格 1024×1024 → **480×600**、数量 12 → 9；§2.9 记录风格转向 |
| `docs/M16_PLAN.md` | 本文档；实施后补「实施记录」与偏差 |
| `docs/reviews/REVIEW-<日期>-m16-1-portraits.md` | 按 `DEV_CONVENTIONS` 出评审 |

## 六、实施顺序（每步可独立回退）

| 步 | 内容 | 验证 |
|---|---|---|
| S1 | 素材规格文档 + 校验脚本（尺寸/体积/alpha 角点） | 对现有 9 张跑通，输出基线表 |
| S2 | `art.gd` 回退链 + `portrait_source` + 断言改动 | `run_all.ps1 -SkipBuild` 全绿，断言数增加 |
| S3 | 先替换 **1 张**（owner）做走查 | 舞台/势力卡/缩略图三处尺寸目视 |
| S4 | 剩余 8 张替换 + `godot --headless --import` | 9/9 命中新素材、无 SVG 串台 |
| S5 | 包体与首屏实测 | 首屏 ≤15 MB、exe ≤60 MB |
| S6 | GDD / ROADMAP / 评审 / 回填 | 文档一致性检查 |

> S3 单张走查是刻意安排：构图安全区问题在 1 张上暴露，比换完 9 张再返工便宜得多。

## 七、验收标准

| # | 检查 | 阈值 | 方法 |
|---|---|---|---|
| 1 | 素材规格 | 9 张 480×600 RGBA、四角 alpha=0、单张 ≤400 KB | S1 校验脚本 |
| 2 | 素材就位 | 9/9 `has_external(portrait_path(cast,"happy"))` | Godot 断言 |
| 3 | 表情回退 | 9 套 × 5 表情全部命中 PNG（来源 mood 或 happy） | 新增断言 |
| 4 | 无串台 | 5 种情绪截图均为赛博风，无 240×300 线条画 | 目视 + 截图归档 |
| 5 | 三势力可辨 | 150×188 并排能一眼区分玄清/血河/幽都 | 目视截图 |
| 6 | 回归 | `run_all.ps1 -WithGodot`：sim 100 天 4/4、160 天 9/9、parity 4 组 PASS、Godot 断言全绿 | 一键脚本 |
| 7 | 首屏 | ≤15 MB（预期 ~14.2 MB） | `compress_web.mjs` 后 `.br` 合计 / 浏览器 `encodedBodySize` |
| 8 | exe | ≤60 MB（预期 ~57 MB） | `build_web_exe.ps1` 输出 |
| 9 | 文档一致 | GDD / ROADMAP / PLAN / 评审四处口径一致 | 人工比对 |

## 八、风险与对策

| # | 风险 | 影响 | 对策 |
|---|---|---|---|
| 1 | 断言按 `has_external` 判来源，回退生效后误判 240×300 | 回归必挂 | 改 `portrait_source` 三分支，已在 §4.2 列明 |
| 2 | 9 张体积超预算，首屏破 15 MB | 发布指标 FAIL | 单张 400 KB 硬门槛；超标降采样/调色板 |
| 3 | AI 出图 9 张风格漂移 | 同屏角色不像一个世界 | 统一 prompt + 固定 seed + 同一参考图 + 后处理统一描边 |
| 4 | 去背不干净（灰底/白边） | 深色舞台上出现白边 | 纯色底生成 + alpha 边缘检查（S1 脚本含角点与边缘抽样） |
| 5 | 三势力店主主色趋同 | 道途选择辨识度下降 | 保留势力主色 + 并排比对验收 |
| 6 | 立绘赛博、背景国风 | 画面割裂 | 本批接受并写入 GDD「过渡态」；登记 M16-2 换背景与图标 |
| 7 | 忘记重建导入缓存 | 跑的是旧纹理 | S4 固定执行 `godot --headless --import` 并核对 mtime |
| 8 | 误改 UI 尺寸/布局 | 违反任务卡 | 代码改动限定 `art.gd` + `test_runner.gd` 两个文件 |
| 9 | 图片服务不可用 | 无法 AI 生成 | 走 §3.4 路径 B 程序化重着色兜底 |

## 九、方案自检

| # | 自查项 | 发现 | 处置 |
|---|---|---|---|
| 1 | 是否违反「一批一个功能」 | 否：换图 + 为换图服务的回退逻辑 + 断言 + 文档，同一主题 | ✅ |
| 2 | 是否需要改存档版本 | 否：美术不进存档 | ✅ |
| 3 | 是否影响 parity / 经济曲线 | 否：纯表现层 | 仍跑全量回归确认 |
| 4 | 是否违反 D4「不新增系统」 | 否：无新系统、无新数据表 | ✅ |
| 5 | 回退逻辑是否会破坏 SVG 行为 | 不会：无 PNG 时 resolved 保持原 mood | 断言覆盖 |
| 6 | 缓存归一是否真有必要 | 有必要：否则 5 个 key 指向同一纹理，语义混乱且断言难写 | ✅ |
| 7 | `art.mjs` 是否必须同步 | 不必须：`portraitPng` 已无消费者 | 本批不动，记待清理 |
| 8 | 只换 9 张 happy 是否够 | 不够，会串台；已改为回退到 happy PNG | 本批必做 M16-1-2 |
| 9 | 45 张全表情是否可行 | 不可行：约 13 MB，双阈值必破 | 否决，记入 §一本批不做 |
| 10 | 现有断言会不会直接挂 | 会（240×300 分支） | §4.2 已列明修法 |
| 11 | 尺寸变化是否安全 | 不变尺寸，仅换内容 | 保持 480×600 |
| 12 | 是否需要改 UI 代码 | 不需要：`art_box` 用 KEEP_ASPECT，比例一致即无影响 | ✅ |
| 13 | 文档冲突是否已识别 | GDD §2.8 写 1024×1024 / Q 版国风，与 480×600 赛博冲突 | 已列入 §五 同步修订 |
| 14 | 验收是否可判定 | 是：尺寸/体积/来源/首屏/exe 全部有数字 | ✅ |
| 15 | 工作量是否可控 | 素材 9 张 + GDScript ~15 行 + 测试 ~20 行 + 文档 4 处 | 分 S1~S6 六步提交 |
| 16 | 是否有单点返工风险 | 构图安全区若只在大图验证会漏 | S3 先换 1 张做三尺寸走查 |

**自检结论**：方案可落地。识别出两个必须提前处理的实施陷阱：
1. **测试按 `has_external` 判来源会误判**，需引入 `portrait_source` 三分支；
2. **体积是硬约束**，单张 400 KB 不达标就不能进包，否则首屏/exe 双阈值失守。

## 十、待确认事项

| # | 事项 | 选项 |
|---|---|---|
| 1 | 素材产出方式 | ✅ **已确认：AI 重绘 Q 版**（S3 走查后由程序化重着色改为重绘，§3.4 已重写） |
| 2 | 是否保留 Q 版比例 | ✅ **已确认：保留 Q 版 2.5~3 头身**（美式卡通 3~4 头身方案已否决） |
| 3 | 是否允许先换 1 张走查 | ✅ **已确认：owner 走查通过并定稿**（S3），随后批量 |
| 4 | M16-2（背景 + 图标）是否登记 | 本批不做，但建议在 ROADMAP 先占位，避免风格长期割裂 |

## 十一、实施记录

### S1 素材规格 + 校验脚本（2026-12-19 完成）

**交付**：`code/tools/check_art.mjs`（新增）。零依赖（Node 内置 `zlib`），自实现 PNG 解析与 8-bit RGBA 非隔行解码。

```
node --check code/tools/check_art.mjs && node code/tools/check_art.mjs
```

**校验项与级别**

| 项 | 判定 | 说明 |
|---|---|---|
| 9 套 `<cast>_happy.png` 齐备 | FAIL | 缺文件即失败 |
| 尺寸 480×600 | FAIL | — |
| RGBA 8-bit、非隔行 | FAIL | 其他格式跳过像素分析 |
| 单张 ≤400 KB | FAIL | — |
| 合计 ≤3.6 MB | FAIL | 首屏 / exe 硬约束 |
| 四角 alpha = 0 | FAIL | — |
| 边缘残留（最外一圈 alpha>0） | WARN | 深色舞台上会露白边 |
| 构图安全区（§3.2） | WARN | 可见像素包围盒，按 alpha ≥16 统计 |
| 清单外 PNG | WARN | 新增表情或多余文件 |

**基线结果：9/9 通过，无 WARN，合计 2.52 MB（上限 3.6 MB）**

| 文件 | 体积 | 人物宽度 | 头顶留白 | 脚底留白 |
|---|---|---|---|---|
| owner_happy | 259 KB | 55.4% | 1.8% | 1.8% |
| scattered_happy | 266 KB | 63.1% | 1.8% | 1.8% |
| alchemist_happy | 233 KB | 62.1% | 1.8% | 1.8% |
| sword_happy | 297 KB | 64.8% | 1.8% | 1.8% |
| artificer_happy | 317 KB | 78.8% | 1.8% | 1.8% |
| yao_happy | 304 KB | 75.0% | 1.8% | 1.8% |
| owner_immortal_happy | 302 KB | 55.4% | 1.8% | 1.8% |
| owner_demon_happy | 300 KB | 55.4% | 1.8% | 1.8% |
| owner_ghost_happy | 299 KB | 55.4% | 1.8% | 1.8% |

**与方案的偏差（2 处，均已回填）**

| # | 偏差 | 处置 |
|---|---|---|
| 1 | §3.2 原写「头顶留白 4%~8%、脚底 2%~6%、宽度 70%~80%」，是方案阶段拍的数，实测现状是上下各 1.8%、宽度 55.4%~78.8% | §3.2 已改为实测区间（上下 1%~3%、宽 50%~82%），并注明用途是拦住构图被改坏 |
| 2 | 包围盒最初按 `alpha > 0` 统计，9 张都得到「上下各 1.5%」，疑似噪点撑满 | 增加 `VISIBLE_ALPHA = 16` 阈值后为 1.8%，确认是真实构图（发髻贴顶、脚下阴影贴底）而非噪点；边缘残留仍按 `alpha > 0` 严格统计，实测 0 |

**结论**：现有 9 张完全满足 §3.1 硬规格，体积余量 1.08 MB（3.6 − 2.52）。重着色只要不改 alpha，构图校验会继续全绿；一旦哪张的包围盒或四角 alpha 变化，脚本会立刻报出来。

### S2 回退链 + 断言改造（2026-12-19 完成）

**交付**

| 文件 | 改动 |
|---|---|
| `code/scripts/ui/art.gd` | 新增 `portrait_resolved_mood()`（`<cast>_<mood>` → `<cast>_happy` → 原 mood）与 `portrait_source()`（`mood` / `happy` / `svg`）；`portrait_texture()` 缓存键改用 resolved mood；头部注释补回退链说明 |
| `code/tests/godot/test_runner.gd` | 来源判定由 `has_external` 改为 `portrait_source` 三分支；新增 2 条断言（非 happy 必须回退 happy、回退后共用同一纹理实例）；「6 套立绘」文案改 9 套 |

**验证证据**

```
build/tools/godot/Godot_v4.4-stable_win64_console.exe --headless --path code res://tests/godot/test_scene.tscn
→ GODOT TESTS PASS (3491 checks)          # 3489 + 2，与方案预期一致

node code/tests/smoke_web.mjs             → 冒烟测试通过
DAYS=100 ASSERT_THRESHOLDS=1 node code/tests/sim_full.mjs
→ THRESHOLD SUMMARY 4/4 passed            # 表现层改动不影响数值
```

**环境记录（首次在本机落地）**

- 本机原无 Godot 可执行文件（`build/tools/godot/` 为空）。已下载 4.4 stable 便携版到 `build/tools/godot/`（`build/` 已 gitignore，不入库）。
- `--import` 与 headless 运行需在沙箱外执行：Godot 要写 `AppData\Roaming\Godot\editor_settings-4.4.tres`，沙箱内会被拒。
- **未安装导出模板**：S5 的 Web 导出与首屏实测需要 4.4 导出模板（`Godot_v4.4-stable_export_templates.tpz`，约 1 GB），届时再装。

**与方案的偏差**：无。补充一条实现细节——`portrait_texture()` 现在每次调用会多 1~2 次 `ResourceLoader.exists` 探测（方案 §4.1 已预见），未加额外缓存，因为解析发生在纹理缓存命中之前，但刷新是事件驱动而非逐帧，开销可忽略。

**未跑**：Godot `sim_100` 与 4 组 parity 夹具。S2 只动表现层与断言，不进逻辑；留到 S5 全量回归（`run_all.ps1 -WithGodot`）统一验证。

### S3 owner 单张落地（2026-12-19 完成）

**风格探索过程（3 条路线，2 条否决）**

| 路线 | 结论 | 原因 |
|---|---|---|
| 程序化重着色（`recolor.py`） | 否决 | 霓虹轮廓 + 冷色袍身可行，但颜色可改、比例与线条改不了，观感弱于重绘 |
| 程序化暗黑科技（`dark.py`） | 否决 | 深色袍身 + 内缘光 + 扫描线成立，但受 alpha 约束做不了外发光，深色背景分离度不足 |
| AI 重绘 · 美式卡通 3~4 头身 | 否决 | 画风与质感好，但 34×46 下脸过小、构图偏窄（宽 44.7%）、轮廓外光晕抠图后成白斑 |
| **AI 重绘 · Q 版 2.5~3 头身** | **定稿** | 比例与现有素材一致，赛博修仙元素齐全，抠图干净，小尺寸可读 |

**落地结果**

| 项 | 值 |
|---|---|
| 生成 | `GenerateImage` 1920×2400 → `build/art_preview/owner_q.jpg` |
| 抠图 | `build/art_preview/cutout.py` → 480×600 RGBA，248 KB |
| 规格 | 四角 alpha=0、边缘 0/2156 残留、宽 96.3%、上下留白 1.7% |
| 落地 | 覆盖 `code/assets/art/portraits/owner_happy.png` → `--import` → `GODOT TESTS PASS (3491 checks)` |
| 校验 | `check_art.mjs` 9/9 通过、无 WARN（宽度区间已放宽到 45%~98%） |

**工具**：`build/art_preview/` 下的 `cutout.py`（抠图）、`compare.py`（原图 vs 新图 + 4 处 UI 尺寸对照）、`grid.py`（坐标网格）、`analyze.py`（主色统计）、`recolor.py` / `dark.py`（已作废，保留备查）。`build/` 已 gitignore，不入库。

**与方案的偏差（3 处，均已回填）**

| # | 偏差 | 处置 |
|---|---|---|
| 1 | 产出方式由「程序化重着色」改为「AI 重绘」 | §3.3 设定表、§3.4 流程已整体重写 |
| 2 | 构图宽度区间 50%~82% 不适用重绘后的宽袍摆 | 放宽到 45%~98%，`check_art.mjs` 同步 |
| 3 | 表情为半睁眼冷淡脸，happy 语义偏弱 | 记入待办：批量时用 `smiling with closed happy eyes` 强化笑眼 |

### S4 三势力店主批量生成（2026-12-19 完成）

**产出**

| cast | 原图 | 成品 | 体积 | 主色 | 留白 / 宽度 |
|---|---|---|---|---|---|
| owner_immortal | `owner_immortal_gen.jpg` | `owner_immortal_happy.png` | 222 KB | 冰青黑 + 金 + 冰青 | T2.0% B2.0% W65.6% |
| owner_demon | `owner_demon_gen2.jpg`（第 2 次生成） | `owner_demon_happy.png` | 201 KB | 暗赤黑 + 霓虹赤 + 橙红 | T2.0% B2.0% W78.5% |
| owner_ghost | `owner_ghost_gen.jpg` | `owner_ghost_happy.png` | 200 KB | 暗紫黑 + 幽紫 + 青绿 | T2.0% B2.0% W70.8% |

**过程与偏差**

| # | 问题 | 处置 |
|---|---|---|
| 1 | 第 1 版 demon 带轮廓外红色辉光，抠图后成粉色描边（浅色底明显） | prompt 强调 `crisp bold black outline directly against pure white background, absolutely no outer glow / no aura / no halo / no smoke`，重新生成 gen2，光晕消除 |
| 2 | 原始生成图上下留白超出 §3.2 区间（immortal 顶 4.0%；ghost 顶 4.3%、底 3.3%） | `cutout.py` 增加构图归一：在源分辨率按不透明 bbox 裁切，等比缩放使上下留白统一 2%、水平居中（`MARGIN = 0.02`） |
| 3 | owner_q 留白为 1.7% | 与 2.0% 差 0.3%，在区间内，不回炉 |

**校验**

```
node code/tools/check_art.mjs                    → ART SPEC OK（9/9，2.24 MB，零 WARN）
godot --headless --path code --import            → 三张 ctex 重建
godot ... res://tests/godot/test_scene.tscn      → GODOT TESTS PASS (3491 checks)
```

**对照图**：`build/art_preview/faction_compare.png`（三张并排 + 150×188 深/浅底 + 34×46 缩略图），三种主色可一眼区分。

**未决**：三张表情仍是半睁眼冷淡脸（与 owner 同批），S3 的「笑眼」待办留到 5 个配角生成时统一决定。

### S4b 5 张配角立绘（2026-12-20 完成）

**产出方式偏差（重要）**：ImageGen 服务不可用（多次重试均返回 `fetch failed`），按 §八 风险 #9 走**程序化重着色**兜底。脚本 `build/art_preview/recolor_cyber.py`（`build/` 已 gitignore，不入库）：以 `build/art_preview/orig/` 的旧图为源，按角色色系做 HSV 映射（袍身压暗到暗黑科技色、强调色映射霓虹色），再叠 PCB 走线风格电路纹与 12px 内缘霓虹光；**只改 RGB，不动 alpha / 构图 / 尺寸**。

| cast | 主色 | 体积 | 校验 |
|---|---|---|---|
| scattered | 土褐 + 琥珀霓虹 | 234 KB | ok |
| alchemist | 墨绿 + 荧光绿 | 199 KB | ok |
| sword | 月白 + 冰蓝 | 262 KB | ok |
| artificer | 棕 + 橙金 | 278 KB | ok |
| yao | 白 + 品紫 | 272 KB | ok |

**校验**

```
node code/tools/check_art.mjs                    → ART SPEC OK（9/9，2.07 MB，零 WARN）
godot --headless --path code --import            → 5 张 ctex 重建（14:28）
godot ... res://tests/godot/test_scene.tscn      → GODOT TESTS PASS (3491 checks)
```

**偏差与说明**

| # | 项 | 处置 |
|---|---|---|
| 1 | 5 张配角用程序化重着色而非 AI 重绘 | ImageGen 服务不可用；旧图 + 换色 + 电路纹，观感弱于 AI 重绘。待服务恢复后可重生成替换，替换后只需重跑 `check_art.mjs` + `--import` + test_scene |
| 2 | 5 张旧图本身是闭眼笑（happy 语义完整） | S3 记录的「半睁眼冷淡脸」P3 只针对 4 张 AI 重绘；本批 5 张不涉及 |

### S5 包体与首屏实测（2026-12-20 完成）

`run_all.ps1 -WithGodot` 全绿（node --check / smoke / sim 100·160 / Web 导出 / exe / Godot test_scene / sim_100 / parity 4 组）。

| 指标 | 实测 | 阈值 | 结果 |
|---|---|---|---|
| 首屏传输 | **~12.7 MB**（wasm.br 7,061 KB + pck 5,806 KB 原样 + js.br 73 KB + 小文件） | ≤ 15 MB | ✅ |
| Web 导出 raw / brotli payload | 48,828 KB / 7,139 KB（`index.pck` 收益 2.6% 未达 5% 门槛，不生成 `.br`） | — | — |
| exe | **55,982 KB（54.67 MB）**，嵌入 14 个资产（含 5 个 `.br`） | ≤ 60 MB | ✅ |
| 回归 | 100d：主线 12/18 · realm15 第 99 天 · 现金 20,793 · 成就 37；160d：18/18 · 第 99 天 · 262,949 · 43 | 阈值断言全过 | ✅ |
| Godot 断言 | 3491 checks PASS | 保持通过 | ✅ |

> 备注：首次跑 `run_all.ps1` 时 `build_godot_web.ps1` 内的 brotli 步骤出现 payload 0 KB；复现后定位为**脚本内中文注释违反文件头 ASCII-only 约定**（PowerShell 5.1 按 ANSI 读无 BOM 脚本，注释把下一行 `& node ... compress_web.mjs` 吞掉），已改为 ASCII 注释并从零重跑确认生成 5 个 `.br`（见评审 M16-1-5）。

### S6 文档回填（2026-12-20 完成）

| 文件 | 改动 |
|---|---|
| `docs/GDD.md` | 页头 / 核心卖点 / §二 标题与 §2.1 改为「赛博朋克修仙（Q 版）」；§2.8 立绘规格 1024×1024·12 → 480×600·9（仅 happy + 回退链）；§2.9 记录风格转向与过渡态 |
| `docs/ROADMAP.md` | 页头状态与版本 v2.5；§二 基线更新（Godot 断言 3491、首屏 ~12.7 MB、exe 54.67 MB）；M16-1 标 ✅ 并补 M16-2 占位；变更记录加一行 |
| `docs/reviews/REVIEW-2026-12-19-m16-1-portraits.md` | 追加 S4b~S6 复审记录（程序化重着色兜底 + 包体实测） |
| `docs/M16_PLAN.md` | 本文档 v1.3，补 S4b / S5 / S6 实施记录 |
