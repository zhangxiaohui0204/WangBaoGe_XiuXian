/**
 * Web 版冒烟测试（Node 直接跑，不需要浏览器）
 *
 *   node code/tests/smoke_web.mjs
 *
 * 覆盖：数据完整性、客流确定性、价格边界、预算生效、议价四分支、
 *      每日补货、店铺升级、货品解锁、100 天经营、存档 v2 与 v1 迁移。
 */

import { readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import * as Game from "../web/game.mjs";
import { portraitSvg, shopSvg, goodsIconSvg } from "../web/art.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const DATA_ROOT = path.resolve(HERE, "..", "data");

const goodsJson = JSON.parse(readFileSync(path.join(DATA_ROOT, "goods.json"), "utf8"));
const customers = JSON.parse(readFileSync(path.join(DATA_ROOT, "customers.json"), "utf8"));
const shopLevels = JSON.parse(readFileSync(path.join(DATA_ROOT, "shop_levels.json"), "utf8"));
const goodsList = Object.values(goodsJson);
const goodsById = new Map(goodsList.map((goods) => [goods.id, goods]));

const failures = [];
function check(condition, message) {
  if (!condition) failures.push(message);
}

// 1. 数据完整性
check(goodsList.length === 15, `货品应为 15 种，实际 ${goodsList.length}`);
check(customers.length === 5, `顾客身份应为 5 类，实际 ${customers.length}`);
check(shopLevels.length === 5, `店铺等级应为 5 级，实际 ${shopLevels.length}`);

for (const goods of goodsList) {
  check(goods.unlock_level >= 1 && goods.unlock_level <= 5, `${goods.id} 解锁等级越界`);
  check(goods.base_price > goods.cost, `${goods.id} 售价应高于成本`);
}
for (const customer of customers) {
  check(customer.min_shop_level >= 1 && customer.min_shop_level <= 5, `${customer.id} 等级门槛越界`);
  check(Boolean(customer.realm), `${customer.id} 缺少修为展示字段`);
}
for (const level of shopLevels) {
  check(level.stock_cap > 0 && level.customers_per_day > 0, `等级 ${level.level} 配置异常`);
}

// 2. 客流确定性 + 等级过滤
const queueA = Game.buildQueue(customers, 3, 12345, 1, shopLevels);
const queueB = Game.buildQueue(customers, 3, 12345, 1, shopLevels);
check(JSON.stringify(queueA) === JSON.stringify(queueB), "同种子同日期客流应完全一致");
check(queueA.every((guest) => guest.min_shop_level <= 1), "1 级铺子不应出现高阶客人");
const highQueue = Game.buildQueue(customers, 3, 12345, 5, shopLevels);
check(highQueue.length >= 5, `5 级铺子客流应更多，实际 ${highQueue.length}`);

// 3. 价格边界
for (const goods of goodsList) {
  for (let day = 1; day <= 60; day += 1) {
    const price = Game.marketPrice(goods, day, 999);
    if (!(Number.isInteger(price) && price >= 1 && price <= goods.base_price * 2)) {
      check(false, `市价越界：${goods.id} 第 ${day} 天 = ${price}`);
      break;
    }
  }
}

// 4. 预算生效
const poor = { ...customers[0], patienceLeft: 3, annoyed: 0, budget: 40 };
const cheapPill = goodsById.get("pill_huiling_1");
const priceySword = goodsById.get("weapon_qingfeng_1");
check(Game.valueTo(poor, cheapPill, 10) <= 40, "心理价不应超过预算");
const thinWallet = { ...customers[1], patienceLeft: 3, annoyed: 0, budget: 50 };
check(
  Game.evaluate(thinWallet, goodsById.get("pill_yusui_1"), 320, 10).outcome === "cannot_afford",
  "成本超过预算应判定买不起",
);

// 5. 议价分支
const buyer = { ...customers[1], patienceLeft: 4, annoyed: 0 };
buyer.budget = 5000;
const baseValue = Game.valueTo(buyer, cheapPill, 10);
check(baseValue > 0, "心理价应大于 0");
check(Game.evaluate(buyer, cheapPill, Math.round(baseValue * 0.9), 10).outcome === "accept", "低于心理价应成交");

const counterCase = Game.evaluate(buyer, cheapPill, Math.round(baseValue * 1.2), 10);
check(counterCase.outcome === "counter", "略高于心理价应还价");
check(
  counterCase.counter === Math.max(1, Math.round(baseValue * Game.RULES.counterDiscount)),
  `还价应为心理价的 80%，实际 ${counterCase.counter}`,
);
check(counterCase.counter < Math.round(baseValue * 1.2), "还价必须低于玩家报价");

check(Game.evaluate(buyer, cheapPill, Math.round(baseValue * 2), 10).outcome === "reject", "远高于心理价应拒单");
check(Game.evaluate(buyer, priceySword, 100, 10).outcome !== "accept", "不想要的品类不应成交");
check(
  Game.evaluate({ ...buyer, patienceLeft: 1 }, cheapPill, Math.round(baseValue * 1.2), 10).outcome === "reject",
  "耐心为 1 时不应还价",
);

// 6. 补货与库存上限
const fresh = Game.newGame(goodsList, shopLevels, 42);
check(Game.stockOf(fresh, "pill_huiling_1") === 3, "开局库存应等于 1 级上限");
check(Game.stockOf(fresh, "pill_taiyi_1") === 0, "未解锁货品库存应为 0");

fresh.money = 100000;
fresh.inventory.pill_huiling_1 = 0;
const spent = Game.restock(fresh, goodsList, shopLevels);
check(spent > 0, "补货应花钱");
check(Game.stockOf(fresh, "pill_huiling_1") === Game.capFor(fresh, shopLevels), "补货应补到上限");
check(Game.stockOf(fresh, "pill_taiyi_1") === 0, "锁定货品不应被补货");

const broke = Game.newGame(goodsList, shopLevels, 43);
broke.money = 0;
for (const goods of goodsList) broke.inventory[goods.id] = 0;
check(Game.restock(broke, goodsList, shopLevels) === 0, "没钱时不应进货");

// 7. 店铺升级
const climber = Game.newGame(goodsList, shopLevels, 44);
const failMoney = Game.upgradeShop(climber, goodsList, shopLevels);
check(!failMoney.ok, "灵石不足时不应升级成功");

climber.money = 50000;
climber.cultivation = 500;
const upgrade = Game.upgradeShop(climber, goodsList, shopLevels);
check(upgrade.ok, `条件满足时应升级成功：${upgrade.reason ?? ""}`);
check(climber.shopLevel === 2, "升级后应为 2 级");
check(climber.money < 50000, "升级应扣灵石");
check(Game.unlockedGoods(climber, goodsList).length === 6, "2 级铺子应解锁 6 种货");

const lowCult = Game.newGame(goodsList, shopLevels, 45);
lowCult.money = 50000;
lowCult.cultivation = 0;
check(!Game.upgradeShop(lowCult, goodsList, shopLevels).ok, "修为不足时不应升级");

const maxed = Game.newGame(goodsList, shopLevels, 46);
maxed.shopLevel = 5;
maxed.money = 1e9;
maxed.cultivation = 1e6;
check(!Game.upgradeShop(maxed, goodsList, shopLevels).ok, "满级后不应再升级");
check(Game.unlockedGoods(maxed, goodsList).length === 15, "5 级铺子应解锁全部货品");

// 7.5 按比例补货（修复"新货抢不到钱"）
const thin = Game.newGame(goodsList, shopLevels, 46);
for (const goods of goodsList) thin.inventory[goods.id] = 0;
thin.money = 200;

const forecast = Game.restockQuote(thin, goodsList, shopLevels);
check(forecast.fullCost === 384, `1 级补满应需 384 灵石，实际 ${forecast.fullCost}`);
check(forecast.affordable === false, "灵石不足时应标记未补满");
check(forecast.cost === 200, "预览花费应受现有灵石限制");

const spentThin = Game.restock(thin, goodsList, shopLevels);
check(spentThin <= 200, `补货不得超支，实际 ${spentThin}`);
check(thin.money >= 0, "补货后灵石不得为负");

let stockedKinds = 0;
for (const goods of goodsList) {
  if (Game.stockOf(thin, goods.id) > 0) stockedKinds += 1;
}
check(stockedKinds >= 2, `按比例补货应让多种货都有库存，实际只有 ${stockedKinds} 种`);

const emptied = Game.newGame(goodsList, shopLevels, 47);
for (const goods of goodsList) emptied.inventory[goods.id] = 0;
check(Game.shortageIds(emptied, goodsList, shopLevels).size === 3, "1 级铺子应报 3 种缺货");

// 7.6 购物篮
const shopper = { ...customers[1], patienceLeft: 4, annoyed: 0, budget: 2000, wantCount: 2 };
const basketItems = [
  { goods: goodsById.get("pill_huiling_1") },
  { goods: goodsById.get("pill_juqi_1") },
];

const basketValue = Game.basketValue(shopper, basketItems, 10);
check(basketValue > 0, "整单心理价应大于 0");
check(Game.evaluateBasket(shopper, basketItems, Math.round(basketValue * 0.9), 10).outcome === "accept", "整单低价应成交");

const basketCounter = Game.evaluateBasket(shopper, basketItems, Math.round(basketValue * 1.2), 10);
check(basketCounter.outcome === "counter", "整单略高应还价");
check(
  basketCounter.counter === Math.max(1, Math.round(basketValue * Game.RULES.counterDiscount)),
  `整单还价应为心理价的 80%，实际 ${basketCounter.counter}`,
);

check(Game.evaluateBasket(shopper, [], 100, 10).outcome === "empty", "空篮子不应报价成功");
check(
  Game.evaluateBasket(shopper, [{ goods: goodsById.get("weapon_qingfeng_1") }], 100, 10).outcome === "not_needed",
  "不想要的品类应拒收",
);
check(
  Game.evaluateBasket({ ...shopper, budget: 30 }, basketItems, 60, 10).outcome === "cannot_afford",
  "整单成本超预算应买不起",
);

const dealState = Game.newGame(goodsList, shopLevels, 48);
const moneyBefore = dealState.money;
const stockBefore = Game.stockOf(dealState, "pill_huiling_1");
Game.recordBasketDeal(dealState, basketItems, 100);
check(dealState.money === moneyBefore + 100, `整单成交应入账 100，实际 ${dealState.money - moneyBefore}`);
check(Game.stockOf(dealState, "pill_huiling_1") === stockBefore - 1, "整单成交应逐件扣库存");
check(dealState.today.deals === 2, `成交件数应为 2，实际 ${dealState.today.deals}`);

// 8. 一百天经营（含升级）
const state = Game.newGame(goodsList, shopLevels, 777);
let deals = 0;
let walked = 0;
const capHistory = [];
const levelLog = [];

for (let round = 0; round < 100; round += 1) {
  const dayQueue = Game.buildQueue(customers, state.day, state.seed, state.shopLevel, shopLevels);

  for (const customer of dayQueue) {
    const candidates = goodsList
      .filter((goods) => Game.isUnlocked(goods, state.shopLevel) && Game.stockOf(state, goods.id) > 0 && Game.wants(customer, goods))
      .sort((a, b) => b.base_price - a.base_price);
    if (candidates.length === 0) break;

    const goods = candidates[0];
    const price = Game.marketPrice(goods, state.day, state.seed);
    const result = Game.evaluate(customer, goods, price, state.reputation);

    if (result.outcome === "accept") {
      Game.recordDeal(state, goods, price);
      deals += 1;
    } else if (result.outcome === "counter") {
      Game.recordDeal(state, goods, result.counter);
      deals += 1;
    } else {
      customer.patienceLeft -= 1;
      if (customer.patienceLeft <= 0) {
        Game.recordWalkaway(state);
        walked += 1;
      }
    }
  }

  Game.endDay(state, goodsList, shopLevels);
  capHistory.push(Game.capFor(state, shopLevels));

  let upgradeResult = Game.upgradeShop(state, goodsList, shopLevels);
  while (upgradeResult.ok) {
    capHistory.push(Game.capFor(state, shopLevels));
    levelLog.push(`第 ${state.day} 天升到 Lv.${state.shopLevel}`);
    upgradeResult = Game.upgradeShop(state, goodsList, shopLevels);
  }
}

check(state.day === 101, `跑完 100 天后天数应为 101，实际 ${state.day}`);
check(Number.isFinite(state.money) && state.money >= 0, `灵石异常：${state.money}`);
check(Number.isFinite(state.cultivation), `修为异常：${state.cultivation}`);
check(state.cultivation > 0, "修为没有增长");
check(Game.realmName(state) !== "练气一层", `应至少突破一次，实际 ${Game.realmName(state)}`);
check(state.shopLevel >= 2, `100 天后铺子应至少升到 2 级，实际 ${state.shopLevel}`);
check(state.today.revenue === 0 && state.today.deals === 0, "日结后今日统计未清零");

const capNow = Game.capFor(state, shopLevels);
for (const goods of goodsList) {
  const stock = Game.stockOf(state, goods.id);
  check(stock >= 0, `${goods.id} 库存为负`);
  check(stock <= capNow, `${goods.id} 库存超过上限：${stock} > ${capNow}`);
}

// 9. 存档 v2 与 v1 迁移
state.queue = Game.buildQueue(customers, state.day, state.seed, state.shopLevel, shopLevels);
const restored = Game.deserialize(JSON.parse(JSON.stringify(Game.serialize(state))), goodsList, shopLevels);
check(restored !== null, "存档往返失败");
if (restored) {
  check(restored.day === state.day, "存档后天数不一致");
  check(restored.shopLevel === state.shopLevel, "存档后等级不一致");
  check(restored.money === state.money, "存档后灵石不一致");
  check(restored.queue.length === state.queue.length, "存档应保留当日客流");
}

const legacy = Game.deserialize(
  { version: 1, state: { day: 5, money: 700, cultivation: 50, inventory: { pill_huiling_1: 2 } } },
  goodsList,
  shopLevels,
);
check(legacy !== null && legacy.shopLevel === 1, "v1 存档应迁移为 1 级");

check(Game.deserialize(null, goodsList, shopLevels) === null, "空存档应被拒绝");
check(Game.deserialize({ version: 99, state: {} }, goodsList, shopLevels) === null, "版本不符应被拒绝");
const dirty = Game.deserialize(
  { version: 2, state: { day: -5, money: "abc", shopLevel: 99, inventory: { pill_huiling_1: -3 } } },
  goodsList,
  shopLevels,
);
check(dirty !== null && dirty.day >= 1 && dirty.money >= 0, "脏数据未做兜底");
check(dirty.shopLevel >= 1 && dirty.shopLevel <= 5, "非法等级未夹取");
if (dirty) check(dirty.inventory.pill_huiling_1 === 0, "负库存未归零");

// 10. 立绘结构（标签配对 + 表情组齐全，避免生成坏 SVG）
const castKeys = ["owner", "scattered", "alchemist", "sword", "artificer", "yao"];
const moods = ["happy", "thinking", "angry", "confused", "ashamed"];

for (const key of castKeys) {
  for (const mood of moods) {
    const svg = portraitSvg(key, mood);
    const open = (svg.match(/<g /g) ?? []).length;
    const close = (svg.match(/<\/g>/g) ?? []).length;
    check(svg.startsWith("<svg"), `${key}/${mood} 未返回 svg`);
    check(open === close, `${key}/${mood} g 标签不配对（${open} / ${close}）`);
    check(svg.includes(`data-mood="${mood}"`), `${key}/${mood} 缺少 data-mood`);
    check(svg.includes("eyes-happy") && svg.includes("mouth-ashamed"), `${key}/${mood} 表情组不全`);
  }
}

for (let level = 1; level <= 5; level += 1) {
  const svg = shopSvg(level);
  const open = (svg.match(/<g /g) ?? []).length;
  const close = (svg.match(/<\/g>/g) ?? []).length;
  check(svg.startsWith("<svg") && open === close, `店铺 ${level} 级 svg 结构异常（${open} / ${close}）`);
}

for (const category of ["pill", "talisman", "weapon", "artifact", "beast"]) {
  const svg = goodsIconSvg(category, "rare");
  check(svg.includes("<svg") && svg.includes("</svg>"), `${category} 图标结构异常`);
}

const sample = goodsById.get("pill_huiling_1");
console.log(
  `模拟结果：100 天 · 成交 ${deals} 单 · 走客 ${walked} 人 · 灵石 ${state.money} · ` +
    `修为 ${state.cultivation} · 境界 ${Game.realmName(state)} · 铺子 Lv.${state.shopLevel}`,
);
console.log(`样例市价：${sample.name} 第 1 天 = ${Game.marketPrice(sample, 1, 777)} 灵石`);
console.log(`库存上限变化：${Array.from(new Set(capHistory)).join(" -> ")}`);
console.log(`升级节奏：${levelLog.length > 0 ? levelLog.join(" · ") : "100 天内未升级"}`);

if (failures.length > 0) {
  for (const item of failures) console.log(`FAIL ${item}`);
  process.exit(1);
}
console.log("冒烟测试通过");