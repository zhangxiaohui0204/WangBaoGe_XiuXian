# 万宝阁（WangBaoGe_XiuXian）

> 修仙售货铺经营模拟。你是一个五行缺灵根的散修，靠一间破杂货铺"以财证道"——
> 赚灵石换修为，升境界换更大的生意，在九洲坊市里把买卖做成修行。

**当前状态**：Web 验证版 M5 全功能可玩；Godot 4 移植版（G0~G4 + M5-4 多存档/三势力）已落地。详细的运行方式、系统清单与操作说明见 [`code/README.md`](code/README.md)。

## 一分钟上手

**最省事**：双击 `build/TobeGodShop.exe`（自动起本地服务并打开浏览器，托盘常驻）。exe 不进版本库，在本机执行一次下面的脚本即可生成：

```powershell
powershell -ExecutionPolicy Bypass -File code/tools/build_web_exe.ps1
```

**开发态**：

```powershell
node code/tools/serve.mjs          # 打开 http://127.0.0.1:8080
node code/tests/smoke_web.mjs      # 冒烟测试
node code/tests/sim_full.mjs       # 全系统 100 天模拟
```

**Godot 版**：Godot 4.4 打开 `code/project.godot`，F5 运行；或双击 `build/TobeGodShopGodot.exe`。headless 测试见 `code/README.md`。

## 目录

```
code/
├─ web/        Web 验证版（纯逻辑 game.mjs / 立绘 art.mjs / 渲染 ui.mjs / exe 外壳 host/）
├─ scripts/    Godot 4 工程（core 单例 / systems 纯逻辑 / ui 面板）
├─ data/       23 张 JSON 配置表：货品、势力专属货、势力、顾客、等级、行商、雇员、雇员特性、雇员等级、建筑、配方、宗门、事件、拍品、委托、地区、主线、商会、结局、成就、成就阶段奖励、每日任务、装修
├─ tests/      Web 冒烟 + 全系统模拟；Godot headless 测试
├─ tools/      静态服务器、exe 打包脚本
docs/
├─ GDD.md                 总设计
├─ M1~M8_PLAN.md          里程碑方案（含方案自检）
├─ GODOT_PORT_PLAN.md     Godot 移植方案
├─ DEV_CONVENTIONS.md     工程约定（每次编码后必须 CodeReview）
└─ reviews/               41 份 CodeReview 报告
build/                    交付产物（不入库）
```

## 系统一览

55 种货品 / 9 类 · 三势力（玄清道/血河道/幽都道）· 多存档（3 手动槽 + 自动槽）· 7 类修为分层顾客 · 多件购物篮议价 · 手动进货（按昨日需求）·
行商易物（赝品/赃物）· 雇员与时辰接待 · 炼丹房/炼器房 · 宗门税赋/豁免/供货 ·
骚扰事件与修为威慑 · 拍卖/委托/寄卖 · 三地区迁店 · 主线第一~五章（每步灵石奖励）、万通商会坊市份额、三结局与二周目 · 雇员修为/炼制/售卖/特性/培养 · 标题二周目与全局结局图鉴 · 50 项跨系统成就（含 5 个隐藏彩蛋）与阶段奖励 · 每日 3 条任务 · 9 项装修与店面风格 · 手动突破至元婴中期。

## 工程约定

任何代码改动在提交前必须完成 CodeReview，报告写入 `docs/reviews/`——
范围、方法、问题清单（P0/P1/P2/P3）、已修明细、未修理由、验证证据缺一不可。
