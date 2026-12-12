# Web 可玩版落地方案（M0-W）

> 目标：让没有 Godot 的机器也能通过浏览器跑通 M0 单日营业闭环。
> 版本：v1.0 · 2026-12-05 · 状态：已自检，进入实现

---

## 一、目标与边界

| 项 | 内容 |
|---|---|
| 目的 | **可玩验证**：验证议价手感与数值循环，不是发布形态 |
| 范围 | 与 Godot M0 1:1 的功能：3 货品 / 3 顾客 / 报价还价 / 日结 / 存档 |
| 不做 | 美术资源、音效、动画、多存档、移动端适配、联机 |
| 验收 | 浏览器打开 `http://127.0.0.1:8080` 能完整玩完 2~3 天；刷新后能读档续玩 |
| 长期定位 | 正式版仍以 Godot 为准；Web 版作为**规则试验田**，两头共用同一份 JSON 数据 |

## 二、关键技术结论

### 2.1 为什么不用 Godot Web 导出

1. 本机没有 Godot，且 `winget` 下载 GitHub 安装包时网络被拦（`0x80072efd`）。
2. 即便装上，Godot Web 导出还需要导出模板包（额外下载，同样受网络限制）。
3. 导出产物是 30MB+ 的 wasm，迭代反馈慢，不适合"快速验证手感"。

**结论：改用独立 Web 复刻，规则常数与 GDScript 一一对齐。**

### 2.2 为什么需要"服务器"而不是直接双击 HTML

`file://` 协议下 `fetch()` 请求本地 JSON 会被 CORS 拦截，ES Module 也会被 `file://` 拒绝加载。
所以必须走 `http://`。用一个 **Node 内置模块写的零依赖静态服务器**解决，不需要 npm、不需要联网。

### 2.3 零依赖约束

本机无 npm registry 访问，因此：

- 只用 `node:http` / `node:fs` / `node:path` / `node:url`；
- 前端原生 ES Module，不引入任何框架与 CDN；
- 字体走系统字体栈（`Microsoft YaHei` 等），不引外链。

---

## 三、文件清单

```
code/
├─ tools/
│  └─ serve.mjs            # 零依赖静态服务器（端口可配）
├─ web/
│  ├─ index.html           # 页面骨架
│  ├─ styles.css           # 灰盒配色（沿用 GDD 色板）
│  ├─ game.mjs             # 纯逻辑：行情/客流/议价/结算（无 DOM）
│  └─ ui.mjs               # DOM 渲染与交互编排
└─ tests/
   └─ smoke_web.mjs        # Node 冒烟测试：模拟 30 天经营
```

**分层原则**：`game.mjs` 绝不 import 任何 DOM API，这样浏览器与 Node 测试可以跑同一份逻辑，避免"两套实现漂移"。

---

## 四、服务端设计

| 项 | 设计 |
|---|---|
| 启动 | `node code/tools/serve.mjs`，默认 `127.0.0.1:8080` |
| 端口 | 支持 `--port=8081` 或环境变量 `PORT` |
| 路由 | `/` → `web/index.html`；`/data/*` → `code/data/*`；其余 → `web/*` |
| MIME | 手工映射；**`.mjs` 必须返回 `text/javascript`**，否则浏览器拒绝加载模块 |
| 安全 | 解码 + `path.normalize` 后 `path.resolve`，校验结果仍在根目录内，防路径穿越 |
| 缓存 | `Cache-Control: no-store`，改代码刷新即生效 |
| 错误 | 404 返回纯文本；端口占用给出可读提示而不是抛栈 |

**数据共享策略**：`/data/` 直接映射到 `code/data/`，**不复制 JSON**。这样 Godot 与 Web 两端读的是同一份货品与顾客配置，改数值只需改一处。

---

## 五、前端结构

### 5.1 状态机（与 Godot 版一致）

```
idle  ──下一位客人──▶ serving ──报价──▶ accept → 成交 → idle
                        │                  ├─▶ counter → 接受还价 → idle
                        ├─报价──▶ reject ──┴─▶ 耐心↓ → 0 则 idle
                        └─送客──▶ idle
queue 空 & 无客人 ──结账收店──▶ 日结 → idle（新一天）
```

### 5.2 规则常数（与 GDScript 对齐）

| 常数 | 值 | 出处 |
|---|---|---|
| 起始灵石 / 声望 | 500 / 10 | `game_state.gd` |
| 打坐修为 | 12 | `MEDITATE_GAIN` |
| 商道感悟系数 | 利润 × 0.4 | `record_deal()` |
| 接受带 / 还价带 | 1.02 / 1.45 | `trade.gd` |
| 还价价 | 心理价 × 0.80 | `trade.gd` / `game.mjs` |
| 声望修正 | 声望 / 400，夹在 [-0.1, 0.25] | `trade.gd` |
| 情绪折损 | 每次 -6%，下限 0.6 | `trade.gd` |
| 日客流 | 3~5 人 | `customer_ai.gd` |

### 5.3 存档

`localStorage["tobegod_shop_save_v1"]`，结构 `{ version, savedAt, state }`。
**与 Godot 的 `user://save_slot1.json` 不互通**，两边各自独立（这一点必须写进 README，避免误解）。

---

## 六、验证方案

| 层级 | 手段 |
|---|---|
| 逻辑 | `node code/tests/smoke_web.mjs` 模拟 30 天：库存不出现负数、灵石不出 NaN、修为单调不减、境界能推进、同种子同客流 |
| 服务 | 启动服务器后逐一请求 `/`、`/styles.css`、`/ui.mjs`、`/game.mjs`、`/data/goods.json`，确认 200 与 MIME |
| 语法 | `node --check` 逐个检查 `.mjs` |
| 页面 | 浏览器手测清单见 §八 |

---

## 七、方案自检（写代码前自审）

| # | 自查项 | 发现 | 处置 |
|---|---|---|---|
| 1 | Godot Web 导出可行性 | 无引擎 + 无网络，不可行 | 改独立 Web 复刻（§2.1） |
| 2 | `file://` 直开 | fetch 与 ESM 都会被拦 | 必须起 http 服务（§2.2） |
| 3 | 依赖安装 | npm 不可用 | 全零依赖（§2.3） |
| 4 | 两端逻辑漂移 | 手抄两套规则必然走样 | 逻辑收敛到 `game.mjs`，测试直接 import（§三） |
| 5 | 数据双份不一致 | 复制 JSON 会分叉 | `/data/` 直接映射 `code/data/`（§四） |
| 6 | 模块加载失败 | `.mjs` 若返回 `application/octet-stream` 浏览器直接报错 | MIME 表显式包含 `.mjs`（§四） |
| 7 | 路径穿越 | 拼接 `../` 可读工程外文件 | normalize + resolve + 根目录前缀校验 |
| 8 | 端口冲突 | 8080 常被占用 | 支持 `--port` / `PORT`，占用时打印提示 |
| 9 | XSS | 顾客名来自 JSON，若用 `innerHTML` 拼接有风险 | 全站用 `textContent` 渲染 |
| 10 | 存档损坏 | localStorage 可能被写坏 | 读取用 try/catch + version 校验，失败回退新档 |
| 11 | 数值边界 | 价格可能被调成 0 或负数、库存可能变负 | 报价 `max(1, ...)`，库存 `max(0, ...)`，成本缺失按 0 |
| 12 | 中文字体 | 无外链字体时可读性 | CSS 系统字体栈（微软雅黑 / 苹方 / Noto） |
| 13 | 刷新丢进度 | 玩家会误以为卡死 | 日结自动存档 + 显式「存档」按钮 + 顶部提示 |
| 14 | 与正式版混淆 | 有人会以为 Web 是发布版 | README 与页面标题都标注「Web 验证版」 |

**自检结论**：方案可行，风险集中在"静态服务器细节"（MIME、路径、端口）与"两端数值漂移"，已在设计中给出对策。可以进入实现。

---

## 八、浏览器手测清单（实现后执行）

1. 打开页面 → 顶部显示「第 1 天 · 待开场」，灵石 500
2. 点「下一位客人」→ 中间出现姓名、身份、需求、问候
3. 点货架任一货 → 报价区出现价格（默认市价）
4. 连续点 `+5%` 把价格拉高 → 点「报价」→ 顾客还价（思考表情）
5. 点「接受还价」→ 成交，灵石增加，库存 -1
6. 再报价一次过高 → 顾客走人，声望 -1
7. 客流走完 → 「结账收店」可点 → 弹出日结，天数 +1
8. 刷新页面 → 点「读档」→ 回到上一状态
9. 缩窄窗口 → 三栏自动堆叠，不出现横向滚动

---

## 九、后续

- Web 版仅用于验证；正式版仍走 Godot，两边共用 `code/data/*.json`。
- 若后续要合并，把 Web 版得到的数值结论回写到 `docs/BALANCE.md`，再同步到 GDScript 常数。

---

## 十、追加：单文件 exe 交付（2026-12-05）

使用者不想碰命令行，因此把 Web 版打包成双击即玩的 `build\TobeGodShop.exe`。

| 项 | 做法 |
|---|---|
| 技术 | C# 5 + WinForms，用 Windows 自带的 `csc.exe`（.NET Framework 4.8）编译，零外部依赖 |
| 服务 | 自写 `TcpListener` 的最小 HTTP/1.1 服务，**不用 HttpListener**（后者绑定前缀可能要管理员权限） |
| 资源 | `web/` 与 `data/` 全部 `csc /resource:` 嵌入 exe（46 KB），运行时不读磁盘 → 天然无路径穿越 |
| 地址 | 固定 `127.0.0.1`。监听只绑 IPv4 回环，`localhost` 可能先解析到 `::1` 而连接失败 |
| 单实例 | 端口占用时先探测 `/` 的 `X-TobeGod-Shop` 响应头，是自家实例就只开浏览器后退出 |
| 托盘 | `NotifyIcon` + 运行时生成的「宝」字图标，菜单为「打开页面 / 退出」 |
| 关闭 | 响应后先 `Shutdown(Send)` 再关连接，并且**读干净请求头**——否则内核缓冲区残留会让 close 变成 RST，浏览器报 connection reset |

**踩坑记录**

1. PowerShell 5.1 会把无 BOM 的 `.ps1` 按 ANSI 解码 → 打包脚本必须纯 ASCII。
2. `csc` 默认按系统代码页读源码 → 中文注释与字面量必须加 `/codepage:65001`。
3. 探测用 `HEAD` 时，服务端返回非零 `Content-Length` 却没有 body，客户端会判为异常 → 改用 `GET`。

---

## 十一、追加：Web 接入外部 PNG 美术（2026-12-12）

**目标**：Web 验证版与 Godot 共用 `code/assets/art/` 的新 PNG 素材；立绘、店铺背景、货品图标优先用 PNG，缺失时逐张回退现有 SVG，保证不空图、不报错。

| 项 | 方案 |
|---|---|
| 资源服务 | `serve.mjs` 增加 `/assets/` → `code/assets/`；exe 外壳与打包脚本递归嵌入 `assets/art/**/*.png`，逻辑名 `art_<相对路径用下划线>` |
| 渲染 | `art.mjs` 生成 PNG URL；`ui.mjs` 用 `<img>`，`onerror` 回退 SVG |
| 立绘 | 目前只有 6 套 `happy` PNG；其他表情继续用 SVG（与 Godot 一致） |
| 店铺 | PNG 背景 + 叠加「万宝阁」招牌，按 Godot `SIGN_ANCHORS` 的图像坐标换算 cover 位置 |
| 图标 | 45 个货品图标优先 PNG，缺失回退 SVG |
| 验证 | Node 服务与 exe 的 `/assets/art/...` 均返回 200；截图走查；`smoke_web.mjs` 数值不变 |

**自检**：

- 不改 `game.mjs` 的任何数值或存档字段；
- 素材单一来源 `code/assets/art/`，不复制第二份；
- PNG 缺失时自动回退 SVG，离线 exe 仍可玩；
- 打包脚本仍保持 ASCII，新增逻辑不引入外部依赖。

**实现结果（2026-12-12）**：

- 开发态 `/assets/` 与 exe 内嵌资源均可用；exe 资源数 17 → 73，体积 250 KB → 6.5 MB。
- 立绘/店铺/图标优先 PNG，`onerror` 逐张回退 SVG；店铺 PNG 招牌按 `SIGN_ANCHORS` 叠加。
- 验证截图见 `build/web_cdp.png`、`build/web_guest.png`、`build/web_exe_preview.png`；
  详细问题与证据见 `docs/reviews/REVIEW-2026-12-12-web-png-art.md`。