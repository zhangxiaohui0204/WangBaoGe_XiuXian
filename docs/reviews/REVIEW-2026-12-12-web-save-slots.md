# CodeReview · Web 多存档槽与自动存档（M5-1）

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-12 |
| 审查对象 | `web/save_store.mjs`（新增）、`web/game.mjs`、`web/ui.mjs`、`web/index.html`、`web/styles.css`、`tests/smoke_web.mjs`、`README.md`、`docs/M5_PLAN.md` |
| 依据 | `docs/M5_PLAN.md` v0.2 §四（存档槽）与 §十一（执行前自检） |
| 结论 | 可交付；发现 2 个 P1、2 个 P2、1 个 P3，均已修/记录；存档 v10，旧 v9 自动迁移 |

---

## 一、审查范围

**新增**：

- `web/save_store.mjs`：槽位读写/删除/列表/最近存档/旧档迁移；storage 可注入。
- `web/index.html`：`#modal-layer` 标题与槽位面板容器。
- `web/styles.css`：标题/槽位弹层样式。
- 自动存档：日结 + 空闲时每 5 分钟 + 关闭前；接待中跳过。
- 标题流程：继续上次 / 选择存档 / 新游戏。
- 存档 v10：`faction: { id, chosen }` 占位（M5-2 再启用）。

**没改**：

- 货品规则、势力数据、Godot 工程（M5-2/M5-4）。
- 现有交易、补货、宗门、拍卖等游戏逻辑。

## 二、审查方法

1. `node --check` 所有改动的 `.mjs`；
2. `node code/tests/smoke_web.mjs`（含新增槽位/迁移用例）；
3. `node code/tests/sim_full.mjs` 全系统回归；
4. Edge headless + CDP 走查：标题 → 新游戏 → 存档 → 刷新 → 继续 → 接待中存档拦截；
5. 重新打包 Web exe，检查 `/save_store.mjs` 与页面资源。

## 三、问题清单

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| S1 | **P1** | 自动存档 | 存档不含柜台当前客人/篮子/报价；接待中自动存档会让读档丢客人 | 自动存档改为**空闲安全点**（`!current && phase === "idle"`）；接待中手动存档禁用并提示 | ✅ 已修 |
| S2 | **P1** | 存档键 | 单槽 `tobegod_shop_save_v1` 无法选档；旧档无迁移 | 新增 3 手动 + 1 自动槽；v9 旧档迁移到 slot 1；迁移后删除旧键 | ✅ 已修 |
| S3 | P2 | 旧档迁移 | slot 1 已有新档时若直接迁移会覆盖 | 检测到 slot 1 已存在时，旧档改存 `..._v1_backup`，不覆盖 | ✅ 已修 |
| S4 | P2 | 槽位元数据 | 若把 day/level 另存一份 meta，容易与 state 漂移 | payload 只存 `state`；列表字段读取时派生 | ✅ 已修 |
| S5 | P2 | 标题流程 | 原来的 boot 直接开新游戏，无法先选档 | `boot` 改为显示标题面板；继续/选档/新游戏后再创建 state | ✅ 已修 |
| S6 | P3 | 浏览器存储不可用 | localStorage 被禁用时存档会抛错 | `hasStorage()` 探测；标题提示；保存失败 toast | ✅ 已修 |
| S7 | P3 | 自动存档频率 | 每 5 分钟无条件写会重复覆盖同一状态 | 仅在空闲时写；MVP 未做 dirty 优化（存档体积小，可接受） | ✅ 记录 |
| S8 | P3 | 接待中存档提示 | 只禁用按钮不够直观 | 槽位面板顶部显示原因；保存按钮 disabled | ✅ 已修 |

## 四、已修明细

**S1（P1）接待中自动存档丢客人**

- 改前：自动存档可在任意时刻写 `state`，但 `state` 不含 `current / basket / offeredPrice / phase`。
- 改后：
  - `canSaveNow()` 只在 `state && !current && phase === "idle"` 时允许写档；
  - 日结在 `closeShop()` 内、当前客人为空时写 auto；
  - 5 分钟定时器与 `beforeunload` 都走 `canSaveNow()`；
  - 接待中打开存档面板会显示「当前正在接待，先送客或收店后再存档」。
- 验证：CDP 点击「下一位客人」后打开存档，保存按钮 `disabled=true`，提示文案正确。

**S2（P1）多槽与旧档迁移**

- 改前：`SAVE_KEY = tobegod_shop_save_v1` 单槽。
- 改后：
  - `save_store.mjs` 管理 `auto` + `slot_1..3`；
  - `migrateLegacy()` 读取旧键，解析为 v10 后写 slot 1，删除旧键；
  - `mostRecentSlot()` 返回最近 `savedAt`，标题「继续上次」使用它。
- 验证：
  - 实际浏览器保存后键为 `tobegod_shop_save_v2_slot_1`；
  - 刷新后标题显示「继续上次」；
  - Node 用例覆盖 v9→v10、旧键删除、slot 1 已存在时备份。

**S3（P2）迁移不覆盖已有新档**

- 改前：未定义旧档与新档冲突行为。
- 改后：slot 1 存在时旧档写入 `tobegod_shop_save_v1_backup`，返回 `backup=true`；标题提示保留备份。
- 验证：smoke 用例 `blocked.migrated === false && blocked.backup === true`。

**S4（P2）元数据单一来源**

- 改前方案曾计划在 payload 里存 meta。
- 改后：payload 只存 `version/slot/savedAt/state`；`listSlots()` 从 `state` 派生 day/level/realm/money。
- 验证：槽位列表与实际存档天数/灵石一致。

**S5（P2）标题与选档流程**

- 改前：`boot()` 直接 `startNewGame()`。
- 改后：`showStartScreen()` 提供继续/选档/新游戏；`openSlotPanel()` 从标题打开时关闭返回标题。
- 验证：CDP 首屏按钮为 `选择存档|新游戏`；保存并刷新后为 `继续上次|选择存档|新游戏`。

## 五、验证证据

```
node --check code/web/ui.mjs
node --check code/web/save_store.mjs
node --check code/web/game.mjs
node --check code/tests/smoke_web.mjs
→ 全部通过

node code/tests/smoke_web.mjs
→ 冒烟测试通过
新增用例：
- slot_1 写入/列表/反序列化、auto 识别、删除
- v9 旧档迁移到 slot_1，旧键删除，版本变为 10
- slot_1 已存在时旧档备份、不覆盖
- 新档 faction 默认 { id:"", chosen:false }

node code/tests/sim_full.mjs
→ 全系统 100 天模拟正常

CDP（开发态）：
start buttons: 选择存档|新游戏
click new: ok
status: 未存档
open save: ok
slots: 自动存档:空槽位 || 存档 1:空槽位 || 存档 2:空槽位 || 存档 3:空槽位
click save slot1: ok
after save status: 上次存档 12/12 14:09
storage keys: tobegod_shop_save_v2_slot_1
slot1 meta: 10|slot_1|1|500|
reload buttons: 继续上次|选择存档|新游戏
continue: true → modal hidden，状态恢复

接待中存档拦截：
note: 当前正在接待，先送客或收店后再存档；自动存档也会跳过接待中的时段。
buttons: 覆盖:true | 保存:true | 保存:true（全部 disabled）

打包：
compiling -> build\TobeGodShop.exe (assets: 74)
done: build\TobeGodShop.exe (6,558 KB)
HTTP：
200 /               200 /ui.mjs
200 /save_store.mjs 200 /assets/art/portraits/owner_happy.png
```

截图：

```
build/save_start.png     标题：选择存档 / 新游戏
build/save_game.png      新游戏开局
build/save_panel.png     存档槽面板
build/save_after.png     保存后的状态栏
build/save_reload.png    刷新后的「继续上次」
build/save_continue.png  继续上次后的游戏
build/save_busy.png      接待中存档拦截
```

## 六、未修与待观察

1. 自动存档只保证「空闲安全点」；接待中关闭页面仍会丢当前客人/篮子。完整快照（session）留到后续。
2. 未记录真实游玩时长（`playMinutes`），槽位只显示天数/等级/境界/灵石/保存时间。
3. 5 分钟定时器未做 dirty 标记，空闲时会重复写同一状态；localStorage 体积小，暂不优化。
4. 自动槽删除需二次确认，但自动槽没有「恢复到手动槽」的快捷操作。
5. `faction` 字段已进入 v10 存档，但势力选择/货品过滤在 M5-2 才接入；当前为空。
6. Godot 多存档槽尚未移植（M5-4）。

## 七、待决策

- 自动存档间隔是否开放为设置项（关闭 / 5 分钟 / 10 分钟）。
- 是否在 M5-2 一并加入「接待中 session 快照」，还是继续保持空闲安全点。
- 自动槽是否允许「复制到手动槽」。