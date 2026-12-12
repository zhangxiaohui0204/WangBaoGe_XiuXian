# CodeReview · Web 势力（道途）核心（M5-2）

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-12 |
| 审查对象 | 新增 `data/factions.json`、`data/faction_goods.json`；`web/game.mjs`、`web/art.mjs`、`web/ui.mjs`、`web/styles.css`、`web/index.html`、`tests/smoke_web.mjs`、`README.md`、`docs/M5_PLAN.md` |
| 依据 | 用户选定「玄清道 / 血河道 / 幽都道」与推荐 9 件专属货；`docs/M5_PLAN.md` v0.2 §五 |
| 结论 | 可交付；发现 1 个 P1、3 个 P2、3 个 P3；1 个 P1 已修，其余已修/记录 |

---

## 一、审查范围

**新增**：

- `data/factions.json`：3 个势力（玄清道 / 血河道 / 幽都道）与店主 cast。
- `data/faction_goods.json`：9 件专属货（每势力 3 件，至少 1 件 Lv.1）。
- Web 新游戏势力选择、旧档补选、店主配色、势力页、货品过滤。

**没改**：

- 共享 `data/goods.json` 保持 45 件。
- Godot 工程与存档（M5-4）。
- 交易/补货/宗门/拍卖的数值规则。

## 二、审查方法

1. `node --check` 改动的 `.mjs`；
2. `node code/tests/smoke_web.mjs`（新增势力/专属货用例）；
3. `node code/tests/sim_full.mjs` 全系统回归；
4. Edge headless + CDP：
   - 新游戏 → 三势力选择；
   - 玄清道 / 血河道各开一档，检查顶栏、店主配色、货架；
   - 势力页专属货；
   - 旧档（faction 为空）读取后的补选提示；
   - 存档/读档保留 faction；
5. Web exe 重打包并检查 `factions.json` / `faction_goods.json` 路由。

## 三、问题清单

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| F1 | **P1** | `data/goods.json` | 直接把 9 件专属货写进共享表，Godot 在 G6 前会读到 54 件，破坏现有 45 件平衡 | 拆出 `faction_goods.json`；Web 启动合并，Godot 仍只读 `goods.json` | ✅ 已修 |
| F2 | P2 | `art.mjs` | 未知势力 cast 会按 `CAST` 缺失回退到 `scattered` PNG，店主变成散修 | 增加 `owner_immortal/demon/ghost` 配色；`EXTERNAL_CASTS` 只对已知 PNG 返回路径 | ✅ 已修 |
| F3 | P2 | `ui.mjs` 店主缓存 | `ownerNode` 只判断连接状态，换势力/读档不刷新 | 新增 `ownerFaction`，cast 变化时重建 | ✅ 已修 |
| F4 | P2 | 货品过滤 | 货架、自动补货、手动进货、缺货、代接、行商、拍卖各自判断，容易漏 | 统一 `factionAllows/isAvailable/availableGoods`；上述路径全部接入 | ✅ 已修 |
| F5 | P2 | 旧存档 | 旧档没有 `faction`，直接进入会显示「未择道途」且无专属货 | 读取后弹出「补选道途」，可稍后；选择后保存 auto | ✅ 已修 |
| F6 | P3 | 势力立绘 | 只有 SVG 配色，没有势力 PNG | 先保证形象变化；3 张 PNG 后补，补图后加入 `EXTERNAL_CASTS` | ✅ 记录 |
| F7 | P3 | 委托/宗门供货/配方 | 这些数据当前不引用专属货，未加过滤 | 记录；后续加入专属配方/委托时必须同时过滤 | ✅ 记录 |
| F8 | P3 | 势力切换 | 当前不可切换 | 按方案 MVP 保持不可切换 | ✅ 记录 |

## 四、已修明细

**F1（P1）专属货拆分，避免破坏 Godot**

- 改前：9 件专属货直接追加到 `goods.json`，Godot `Data` 读同一张表，会看到 54 件货。
- 改后：
  - 共享 `goods.json` 保持 45 件；
  - 新增 `faction_goods.json`；
  - Web `boot()` 合并两张表：`goodsList = goods.json + faction_goods.json`；
  - Godot 继续只读 `goods.json`，在 M5-4 再接入势力表。
- 验证：Web 货品 54；Godot 数据仍 45；smoke 通过。

**F2（P2）势力店主 cast**

- 改前：`portraitPng("owner_immortal")` 因 `CAST` 无该 key 回退到 `scattered`。
- 改后：
  - `CAST.owner_immortal/demon/ghost` 克隆 `owner` 并替换袍色；
  - `EXTERNAL_CASTS` 只包含已有 PNG 的 6 个角色，势力店主暂时直接走 SVG 配色，避免 404。
- 验证：CDP `#owner-art svg` 存在，玄清道包含 `E7F0E4`，血河道包含 `3B2323`。

**F3（P2）店主缓存**

- 改前：`ensureOwnerNode` 只判断 `isConnected`。
- 改后：记录 `ownerFaction`，与当前势力 cast 不同则重建；读档/新游戏重置。
- 验证：玄清道→血河道切换/读档后立绘颜色更新。

**F4（P2）过滤入口统一**

- 新增 `factionAllows`、`isAvailable`、`availableGoods`；
- `isUnlocked` 保持只判等级，避免 8+ 调用点改签名；
- 接入：
  - `newGame` 初始库存；
  - `unlockedGoods/lockedGoods`；
  - `planAutoRestock`、`restockNeeds`、`restockManual`、`shortageIds`；
  - `autoServeCustomer`、`rollPeddler`、`refreshAuctions`；
  - UI 货架/进货/缺货/手动加篮。
- 验证：血河道货架出现断骨刀、不出现玄清丹；玄清道反之。

**F5（P2）旧档补选**

- 改前：旧档 `faction` 为空，界面只显示「未择道途」。
- 改后：`loadFromSlot` 后若 `!state.faction.chosen`，弹出「补选道途」；选择后更新形象/货架并写 auto。
- 验证：CDP 读取 faction 为空的 slot 2，弹出「补选道途」。

## 五、验证证据

```
node --check code/web/ui.mjs
node --check code/web/art.mjs
node --check code/web/game.mjs
node --check code/tests/smoke_web.mjs
→ 通过

node code/tests/smoke_web.mjs
→ 冒烟测试通过
新增用例：
- 3 势力；每势力 3 件专属货；至少 1 件 Lv.1
- 玄清道新档：玄清丹有库存、断骨刀 0 库存
- 其他势力专属货：不在货架/补货/缺货/手动进货
- 势力 cast 立绘可生成

node code/tests/sim_full.mjs
→ EXIT=0，全系统 100 天正常（默认未择道途，仍用 45 件共享货）

Edge CDP：
factions: 玄清道:专属货品：玄清丹、净尘符、玉清铃 ||
          血河道:专属货品：断骨刀、血食散、煞血砂 ||
          幽都道:专属货品：引魂符、纸人替身、鬼面枭
玄清道：top=true，owner svg=1，palette=true，势力页=true
血河道：groups=丹药 1 / 符箓 1 / 武器 2，
        weapon shelf: 断骨刀=true、青锋剑胚=true、玄清丹=false
        店主 palette 命中 3B2323
旧档：读取 faction 为空的 slot 2 → modal title=补选道途
存档：slot1 faction=faction_immortal|true；刷新继续后恢复

打包：
compiling -> build\TobeGodShop.exe (assets: 76)
done: build\TobeGodShop.exe (6,569 KB)
HTTP：
200 /data/factions.json
200 /data/faction_goods.json
200 /save_store.mjs
```

截图：

```
build/faction_picker.png   三势力选择
build/faction_game.png     玄清道开局
build/faction_tab.png      势力页
build/faction_demon.png    血河道开局（武器 2 种）
build/faction_old_save.png 旧档补选道途
```

## 六、未修与待观察

1. 3 张势力店主 PNG 未生成；当前用 SVG 配色，补图后加入 `EXTERNAL_CASTS` 即自动优先。
2. 势力专属客群权重、专属配方、专属拍卖/委托未做；当前 9 件只进货架/进货/补货。
3. 势力不可中途切换；库存清理/折价规则未设计。
4. 三势力 100 天平衡模拟未跑（M5-3）。
5. Godot 势力/多存档未移植（M5-4）；`factions.json` 与 `faction_goods.json` 目前不被 Godot 读取。
6. `refreshCommissions` 没有 goodsList 参数，当前数据不引用专属货；后续接入时需改签名。

## 七、待决策

- 是否现在生成 3 张势力店主 PNG，还是继续保持 SVG 配色。
- 是否在 M5-3 给每个势力加专属客群权重/配方。
- 势力切换是否作为后续付费功能。