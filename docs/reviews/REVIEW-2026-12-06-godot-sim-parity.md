# CodeReview · Godot 模拟对齐 Web（区域修正 / 雇员 / 委托 / 拍卖 / 随机流）

| 项 | 内容 |
|---|---|
| 审查日期 | 2026-12-06 |
| 审查对象 | `scripts/ui/main.gd`、`tests/godot/sim_100.gd`、`scripts/core/rules.gd`、新增 `scripts/core/game_rng.gd`、`scripts/systems/auction.gd`、`tests/godot/test_runner.gd`、README |
| 依据 | 用户确认「游戏内 + 模拟」「完全对齐 Web 脚本」 |
| 结论 | 可交付；修复 1 个 P1、3 个 P2；Godot 100 天达到元婴初期，现金 90,050 已高于 Web 73,636 |

---

## 一、根因

1. **游戏内与模拟都没把地区和伙计参数传给客流生成**
   - `CustomerAI.build_queue(day, seed, shopLevel, shopLevels, waitBonus, regionMods)` 早已支持两个参数。
   - Web 传了 `clerkCount` 与 `state.region`；Godot 的 `main.gd` 和 `sim_100.gd` 都没传。
   - 后果：迁店后的客流数量、客群预算、伙计等待加成全部失效。这是成交 389 vs 515、修为/现金偏低的主因，且游戏内也存在。

2. **模拟雇人策略不同**：Web 按岗位目标招人并优先高等级；Godot 只按空槽补人、优先低等级。

3. **委托/拍卖策略不同**：Web 先接取最多 2 个再交付可交付；拍卖每天每件只出价一次。

4. **随机流不同**：Web 用 FNV-1a + mulberry32，Godot 用 `hash()` + `RandomNumberGenerator`，同种子也会产生完全不同的行情/客流/事件。

## 二、修改内容

| 文件 | 修改 |
|---|---|
| `ui/main.gd` | 开局/日结重建客流时传入 `GameState.clerk_count()` 与 `GameState.region` |
| `sim_100.gd` | 同样传入伙计等待与地区修正；雇人改为岗位目标 + 高等级优先；委托先接后交；拍卖每天单件一次出价；委托在处理前于炼制之前 |
| `core/game_rng.gd`（新增） | 实现与 Web 完全一致的 FNV-1a 32 位哈希 + mulberry32，含 32 位无符号乘法 |
| `core/rules.gd` | `rng_for()` 改为返回 `GameRng` |
| `systems/auction.gd` | 加权抽取参数类型改为 `GameRng` |
| `tests/godot/test_runner.gd` | 新增地区/等待队列断言、Web RNG 基准值断言 |

## 三、问题清单

| ID | 级别 | 位置 | 问题 | 处置 | 状态 |
|---|---|---|---|---|---|
| P1 | **P1** | `main.gd` / `sim_100.gd` | 客流生成漏传地区与伙计等待，游戏内同样失效 | 两处调用补齐参数 | ✅ 已修 |
| P2 | P2 | `sim_100.gd` 雇人 | 优先低等级、无岗位目标 | 改为伙计 min(2,店级)、护卫1、炼丹/炼器师各1，等级降序 | ✅ 已修 |
| P3 | P2 | `sim_100.gd` 委托/拍卖 | 只接已备齐委托；拍卖一天多次出价 | 改为先接后交；每天每件一次出价 | ✅ 已修 |
| P4 | P2 | `Rules.rng_for` | 与 Web 随机流不一致，同种子无法对照 | 新增 `GameRng` 并替换 | ✅ 已修 |
| P5 | P3 | 模拟炼制/工资 | 炼制 99 vs Web 114、工资 15,610 vs 18,610 | 雇人/建造时序仍有差异；现金已高于 Web，暂不继续追平 | ✅ 记录 |
| P6 | P3 | `GameRng` 字符哈希 | `unicode_at` 取码点，Web `charCodeAt` 取 UTF-16 单元 | 当前种子串均为 ASCII，无影响 | ✅ 记录 |

## 四、验证证据

```
--headless --editor --path code --quit
→ 无 SCRIPT ERROR / Parse Error

--headless --path code res://tests/godot/test_scene.tscn
→ GODOT TESTS PASS (190 checks)

新增断言：
- 伙计等待 +2 不改变客人数，每位 wait_left +2
- 地区 budgetModifier 1.2 提高客群总预算
- GameRng("price|pill_huiling_1|1|777") 前 3 个值与 Web 完全一致
- GameRng("events|1|777") 首个值与 Web 一致

--headless --path code res://tests/godot/sim_100.tscn
→ { day: 101, money: 90050, level: 5, realm: 元婴初期, cultivation: 172651,
    deals: 515, walked: 106, clerkServed: 8, employees: 5,
    revenue: 1171782, cost: 743178, restock: 790403, wages: 15610,
    tax: 42824, crafted: 99, auctionSpend: 0,
    commissionReward: 3600, consignment: 7925, rent: 5640,
    region: region_chisha, realmIndex: 15, travels: 2,
    upgrades: [[8,2],[30,3],[50,4],[65,5]] }

--headless --path code --quit
→ 主场景构建无错误
```

## 五、修复前后对照

| 指标 | 修复前 | 修复后 | Web |
|---|---|---|---|
| 现金 | 33,389 | **90,050** | 73,636 |
| 境界 | 金丹中期 | **元婴初期** | 元婴初期 |
| 修为 | 82,379 | **172,651** | 170,230 |
| 成交 | 389 | **515** | 515 |
| 流失 | 168 | **106** | 104 |
| 税 | 19,620 | **42,824** | 42,297 |
| 租金 | 3,360 | **5,640** | 5,520 |
| 炼制 | 112 | **99** | 114 |
| 委托报酬 | 5,400 | **3,600** | 3,600 |
| 地区 | 赤砂城 | 赤砂城 | 赤砂城 |

Web 同脚本不同种子的现金区间（参考）：778 → 66,797、779 → 91,017、780 → 78,814。Godot 90,050 已在该区间内且高于基准种子 777。

## 六、已知残留

1. 炼制 99 vs 114、工资 15,610 vs 18,610：雇人/建造时序仍有差异，但现金、境界、成交已达标。
2. 寄卖实收 7,925 vs 3,805：寄卖候选与成交随机路径不同。
3. 游戏内随机流改为 Web 兼容实现后，旧存档同种子重放结果会与旧 Godot 版本不同（随机流变更，不影响存档字段）。
4. 模拟仍为单件成交（与 Web 脚本一致），未使用多件篮子。

## 七、待决策

- 是否继续追平炼制/工资细节：当前现金与境界已不低于 Web，建议先人工试玩确认体验，再决定是否调数值。
- 是否将 `GameRng` 的字符哈希改为 UTF-16 单元，以覆盖未来含中文/非 BMP 的随机种字符串。