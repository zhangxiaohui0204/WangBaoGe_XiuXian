# 万宝阁 · M0 灰盒

Godot 4 工程。M0 目标：跑通**单日营业闭环**——招呼客人 → 挑货上柜 → 报价议价 → 成交 → 日结 → 存档。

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
node code/tests/smoke_web.mjs     # 30 天经营模拟 + 存档往返 + 分支用例
```

- 规则常数与 GDScript 版对齐，数据表共用 `code/data/*.json`（服务端把 `/data/` 映射过去，不复制）
- 存档用浏览器 `localStorage`，**与 Godot 的 `user://` 存档不互通**
- 定位是"可玩验证版"，正式版仍以 Godot 为准；方案见 `docs/WEB_BUILD_PLAN.md`

## 目录

| 路径 | 职责 |
|---|---|
| `scripts/core/` | 单例：`EventBus`（事件总线）、`Data`（数据表）、`SaveManager`（存档）、`GameState`（全局状态） |
| `scripts/systems/` | 纯逻辑：`Economy`（行情）、`CustomerAI`（客流生成）、`Trade`（议价判定） |
| `scripts/ui/main.gd` | 灰盒 UI 与流程编排 |
| `data/*.json` | 货品与顾客配置，改数值不用改代码 |

## M0 已实现

- 3 种货品、3 类顾客身份、每日 3~5 位客人
- 报价 / 还价 / 耐心消耗 / 声望影响成交
- 日结结算、打坐修为、境界成长（商道感悟）
- 手动存档 + 日结自动存档（`user://save_slot1.json`）

## M0 未实现（M1 范围）

进货渠道、库存扩容、装修、雇工、事件系统、炼丹炼器、成品美术。

## 操作

| 按钮 | 作用 |
|---|---|
| 下一位客人 | 从今日客流中招呼一位到柜台 |
| 货架条目 | 把该货放上柜台（默认按市价报价） |
| -5% / +5% / 按市价 | 调整报价 |
| 报价 | 递交价格，顾客会接受 / 还价 / 拒绝 |
| 接受还价 | 以顾客出的价成交 |
| 送客 | 放弃这单，声望 -1 |
| 结账收店 | 客流走完后日结，自动存档并进入下一天 |
| 存档 / 读档 | 手动存读（单槽） |