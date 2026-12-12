# CodeReview · Web 接入外部 PNG 美术

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-12 |
| 审查对象 | `web/art.mjs`、`web/ui.mjs`、`web/styles.css`、`tools/serve.mjs`、`web/host/Program.cs`、`tools/build_web_exe.ps1`、`docs/WEB_BUILD_PLAN.md` |
| 依据 | 用户「我希望 web 也可以看到新的立绘」；素材来自 Godot 侧 `code/assets/art/` |
| 结论 | 可交付；Web 开发态与单文件 exe 均已优先显示新 PNG 立绘/店铺/图标，缺失时逐张回退 SVG；无 P0/P1 |

---

## 一、审查范围

**改了**：

- `web/art.mjs`：新增 `portraitPng` / `shopPng` / `goodsIconPng`，URL 统一指向 `/assets/art/`。
- `web/ui.mjs`：新增 `artBox()`（`<img>` + `onerror` 回退 SVG）；立绘、客流头像、货架图标、店铺舞台改用 PNG；店铺 PNG 叠加「万宝阁」招牌。
- `web/styles.css`：新增 PNG 图片尺寸/裁切规则与招牌定位样式。
- `tools/serve.mjs`：新增 `/assets/` → `code/assets/` 路由，复用 `safeResolve` 防路径穿越。
- `web/host/Program.cs`：新增 `.png/.jpg/.svg/.ico` MIME；`/assets/art/...` 映射到扁平资源名 `art_<subdir>_<file>.png`。
- `tools/build_web_exe.ps1`：递归收集 `assets/art/**/*.png`，以扁平逻辑名嵌入 exe。
- `docs/WEB_BUILD_PLAN.md`：追加 §十一 方案。

**没改**：

- `web/game.mjs` 与 `code/data/*.json`：数值、存档字段、随机流零改动。
- Godot 脚本与素材：只读取，不修改。

## 二、审查方法

1. `node --check` 检查所有改动的 `.mjs`；
2. 启动 `node code/tools/serve.mjs --port=8091`，请求页面、数据与 PNG；
3. Edge headless + CDP 截图，检查店铺、店主、顾客与招牌；
4. 重新打包 `build\TobeGodShop.exe`，启动 `--no-browser`，请求内嵌 PNG 验证；
5. 用打包后的 exe 再跑一次 CDP 截图确认。

## 三、问题清单

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| W1 | **P1** | `serve.mjs` / `Program.cs` / 打包脚本 | Web 原本只服务/打包 `web/` 与 `data/`，`/assets/art/*` 会 404 | 增加开发态路由、exe 路由与递归嵌入 | ✅ 已修 |
| W2 | P2 | `ui.mjs` 店铺招牌 | PNG 背景的空白牌匾位置与旧 SVG 不同，固定百分比会偏 | 按 Godot `SIGN_ANCHORS` 的图像坐标换算 cover 偏移 | ✅ 已修 |
| W3 | P2 | `art.mjs` 表情 | 只有 `happy` 立绘有 PNG，其他表情仍回退 SVG，换心情会画风切换 | 与 Godot 保持一致；记录，后续补齐素材即可命中 | ✅ 记录 |
| W4 | P3 | `build_web_exe.ps1` | exe 从 250 KB 增至 6.5 MB（56 张 PNG） | 可接受；如要压缩可降采样或转 WebP | ✅ 记录 |
| W5 | P3 | 行商头像 | 行商/行商接待使用 `thinking`，没有 PNG，仍是旧 SVG | 与 W3 同源；暂不强行用 happy 冒充 thinking | ✅ 记录 |

## 四、已修明细

**W1（P1）PNG 资源未进入 Web 服务**

- 改前：`/assets/art/portraits/owner_happy.png` 在开发服务器和 exe 内均为 404。
- 改后：
  - 开发态 `serve.mjs` 新增 `/assets/` 路由，根目录 `code/assets`；
  - exe 侧 `build_web_exe.ps1` 递归收集 `assets/art/**/*.png`，逻辑名 `art_portraits_owner_happy.png`；
  - `Program.cs` 将 `/assets/art/portraits/owner_happy.png` 转为同名扁平逻辑资源。
- 验证：开发态与 exe 均返回 `200 image/png`，长度与源文件一致。

**W2（P2）店铺招牌错位**

- 改前：直接按固定百分比放「万宝阁」，PNG 各档牌匾位置不同。
- 改后：`ui.mjs` 用 `SHOP_SIGN_ANCHORS`（与 `counter_panel.gd` 相同）和 1440×600 图像尺寸计算 `object-fit: cover` 的缩放/偏移，窗口 resize 时重新定位。
- 验证：1 级店铺截图招牌落在空白木牌中央。

## 五、验证证据

```
node --check code/web/ui.mjs
node --check code/web/art.mjs
node --check code/tools/serve.mjs
node --check code/web/game.mjs
→ 全部通过

开发服务器（node code/tools/serve.mjs --port=8091）：
200 2085   text/html   /
200 12530  application/json /data/goods.json
200 265232 image/png   /assets/art/portraits/owner_happy.png
200 572850 image/png   /assets/art/shop/lv1.png
200 3596   image/png   /assets/art/icons/pill_common.png

打包：
compiling -> build\TobeGodShop.exe (assets: 73)
done: build\TobeGodShop.exe (6,545 KB)

exe 内置服务（--port=8092 --no-browser）：
200 2085   text/html   /
200 265232 image/png   /assets/art/portraits/owner_happy.png
200 572850 image/png   /assets/art/shop/lv1.png
200 3596   image/png   /assets/art/icons/pill_common.png
200 12530  application/json /data/goods.json

CDP 检查（exe）：
{"shopComplete":true,"shopSize":[1440,600],
 "guestSrc":"http://127.0.0.1:8092/assets/art/portraits/sword_happy.png",
 "guestComplete":true,"sign":"万宝阁"}

截图：
build/web_cdp.png         待开场：新店铺背景 + 店主立绘 + 客流头像 + 货架图标
build/web_guest.png       接待中：顾客 PNG 立绘在左、店主在右
build/web_exe_preview.png 打包后 exe 的接待中画面
```

## 六、未修与待观察

1. 立绘只有 `happy` 有 PNG；`thinking/angry/confused/ashamed` 仍回退 SVG。补齐同名文件即可自动命中，无需改代码。
2. 行商使用 `thinking`，因此行商卡仍是旧 SVG 画风。
3. exe 体积 6.5 MB，其中 PNG 约 6.1 MB；门店背景 5 张占 4.4 MB，必要时可压缩。
4. `serve.mjs` 与 exe 的资源路径采用两套映射（目录路由 / 扁平资源名），新增素材时需保持命名规则一致。

## 七、待决策

- 是否为其余 4 种表情生成 PNG（可消除画风切换，但素材量翻 5 倍）。
- 是否需要把 PNG 压成 WebP 或降采样，以减小 exe 体积。