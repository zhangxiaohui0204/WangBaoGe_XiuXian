# 万宝阁 · M1 验证版

Web 版（`code/web/`）：单日营业闭环 + 店铺等级 + 货品阶梯 + Q 版 SVG 立绘。
Godot 版（`code/scripts/`）：M0 灰盒，规则与 Web 版共用数据表，M1 内容待移植。

## 运行

1. 用 Godot 4.x（建议 4.4+）打开本目录的 `project.godot`
2. F5 运行，主场景 `res://scenes/main.tscn`

命令行（已安装 Godot 时）：

```
godot --path . --headless --quit
```

## Web 验证版（双击 exe 就能玩）

**首选：双击 `build\TobeGodShop.exe`** —— 自动起本地服务并打开浏览器，托盘常驻（右键可退出）。
不需要 Node、不会弹命令行窗口。

改了前端或数据表后需要重新打包，否则跑的还是旧内容：

```
powershell -ExecutionPolicy Bypass -File code\tools\build_web_exe.ps1
```

exe 支持两个参数：`--port=8090`（换端口）、`--no-browser`（只起服务不开浏览器）。
重复双击不会开第二份服务：第二个实例检测到已有实例后会直接打开浏览器并退出。

**备选：Node 直跑（开发用，改完刷新即生效）**

```
node code/tools/serve.mjs
# 打开 http://127.0.0.1:8080
```

端口被占用时：`node code/tools/serve.mjs --port=8090`

> `build/` 是交付产物目录，不进版本库；换机器后跑一次上面的打包脚本即可重新生成 exe。

自检：

```
node code/tests/smoke_web.mjs     # 100 天经营模拟 + 预算/补货/升级/存档迁移用例
```

- 规则常数与 GDScript 版对齐，数据表共用 `code/data/*.json`（服务端把 `/data/` 映射过去，不复制）
- 存档用浏览器 `localStorage`，**与 Godot 的 `user://` 存档不互通**
- 定位是"可玩验证版"，正式版仍以 Godot 为准；方案见 `docs/WEB_BUILD_PLAN.md`、`docs/M1_PLAN.md`

## 目录

| 路径 | 职责 |
|---|---|
| `web/game.mjs` | 纯逻辑：行情、客流、议价、补货、升级、存档（无 DOM） |
| `web/art.mjs` | SVG 立绘：店主、顾客、店铺 5 级、货品图标 |
| `web/ui.mjs` | 渲染与交互编排 |
| `web/host/Program.cs` | 单文件 exe 外壳（内嵌资源 + 托盘） |
| `scripts/core/` | Godot 单例：`EventBus` / `Data` / `SaveManager` / `GameState` |
| `scripts/systems/` | Godot 纯逻辑：`Economy` / `CustomerAI` / `Trade` |
| `data/*.json` | 货品 / 顾客 / 店铺等级配置，改数值不用改代码 |

## 当前已实现（M1 · Web）

- 15 种货品（5 档）× 5 类顾客身份，货架按店铺等级解锁
- 店铺等级 5 级，升级条件 = 灵石 + 修为，升级后解锁货品与库存上限
- 每日自动补货（按成本扣灵石），日结显示备货支出
- 预算生效：心理价不超过顾客预算；成本超预算判定「买不起」
- 报价 / 还价（心理价 × 0.8）/ 耐心 / 声望
- Q 版 SVG 立绘：店主与顾客对峙，顾客随心情换表情
- 存档 v2，兼容 v1 旧档

## 尚未实现

装修、雇工、事件系统、炼丹炼器、多城地图、Godot 侧 M1 移植。

## 操作

| 按钮 | 作用 |
|---|---|
| 下一位客人 | 从今日客流中招呼一位到柜台 |
| 货架条目 | 把该货放上柜台（默认按市价报价） |
| -5% / +5% / 按市价 | 调整报价 |
| 报价 | 递交价格，顾客会接受 / 还价 / 拒绝 / 买不起 |
| 接受还价 | 以顾客出的价成交 |
| 送客 | 放弃这单，声望 -1 |
| 升级铺子 | 顶栏按钮，灵石与修为都达标时可点 |
| 结账收店 | 客流走完后日结，自动进货、存档并进入下一天 |
| 存档 / 读档 | 手动存读（单槽） |