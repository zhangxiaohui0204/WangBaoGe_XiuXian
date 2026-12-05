/**
 * Web 版冒烟测试（Node 直接跑，不需要浏览器）
 *
 *   node code/tests/smoke_web.mjs
 *
 * 覆盖：客流确定性、价格边界、30 天经营模拟、日结清零、存档往返与版本校验。
 */

import { readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import * as Game from "../web/game.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const DATA_ROOT = path.resolve(HERE, "..", "data");

const goodsJson = JSON.parse(readFileSync(path.join(DATA_ROOT, "goods.json"), "utf8"));
const customers = JSON.parse(readFileSync(path.join(DATA_ROOT, "customers.json"), "utf8"));
const goodsList = Object.values(goodsJson);
const goodsById = new Map(goodsList.map((goods) => [goods.id, goods]));

const failures = [];
function check(condition, message) {
  if (!condition) failures.push(message);
}

// 1. 客流确定性
const queueA = Game.buildQueue(customers, 3, 12345);
const queueB = Game.buildQueue(customers, 3, 12345);
check(JSON.stringify(queueA) === JSON.stringify(queueB), "同种子同日期客流应完全一致");
check(queueA.length >= 3 && queueA.length <= 5, `客流应 3~5 人，实际 ${queueA.length}`);
check(Game.buildQueue(customers, 4, 12345).length >= 3, "换天后客流仍应正常生成");

// 2. 价格边界
for (const goods of goodsList) {
  for (let day = 1; day <= 60; day += 1) {
    const price = Game.marketPrice(goods, day, 999);
    if (!(Number.isInteger(price) && price >= 1 && price <= goods.base_price * 2)) {
      check(false, `市价越界：${goods.id} 第 ${day} 天 = ${price}`);
      break;
    }
  }
}

// 3. 三十天经营模拟（每单按市价报价，还价即接受）
const state = Game.newGame(goodsList, 777);
let deals = 0;
let walked = 0;
let rejected = 0;

for (let round = 0; round < 30; round += 1) {
  const dayQueue = Game.buildQueue(customers, state.day, state.seed);

  for (const customer of dayQueue) {
    const candidates = goodsList.filter(
      (goods) => Game.stockOf(state, goods.id) > 0 && Game.wants(customer, goods),
    );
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
      rejected += 1;
      customer.patienceLeft -= 1;
      if (customer.patienceLeft <= 0) {
        Game.recordWalkaway(state);
        walked += 1;
      }
    }
  }

  Game.endDay(state);
}

check(state.day === 31, `跑完 30 天后天数应为 31，实际 ${state.day}`);
check(Number.isFinite(state.money) && state.money >= 0, `灵石异常：${state.money}`);
check(Number.isFinite(state.cultivation), `修为异常：${state.cultivation}`);
check(state.cultivation > 0, "30 天后修为没有增长");
check(Game.realmName(state) !== "练气一层", `30 天后应至少突破一次，实际 ${Game.realmName(state)}`);
check(state.today.revenue === 0 && state.today.deals === 0 && state.today.walked === 0, "日结后今日统计未清零");
check(state.totals.days === 30, `累计营业天数应为 30，实际 ${state.totals.days}`);

for (const goods of goodsList) {
  check(Game.stockOf(state, goods.id) >= 0, `${goods.id} 库存出现负数`);
}

// 4. 存档往返
const payload = Game.serialize(state);
const restored = Game.deserialize(JSON.parse(JSON.stringify(payload)), goodsList);
check(restored !== null, "存档往返失败");
if (restored) {
  check(restored.day === state.day, "存档后天数不一致");
  check(restored.money === state.money, "存档后灵石不一致");
  check(restored.cultivation === state.cultivation, "存档后修为不一致");
  check(restored.realmIndex === state.realmIndex, "存档后境界不一致");
  for (const goods of goodsList) {
    check(restored.inventory[goods.id] === state.inventory[goods.id], `${goods.id} 库存未一致`);
  }
}

// 5. 脏数据防御
check(Game.deserialize(null, goodsList) === null, "空存档应被拒绝");
check(Game.deserialize({ version: 99, state: {} }, goodsList) === null, "版本不符应被拒绝");
const dirty = Game.deserialize(
  { version: 1, state: { day: -5, money: "abc", inventory: { pill_huiling_1: -3 } } },
  goodsList,
);
check(dirty !== null && dirty.day >= 1 && dirty.money >= 0, "脏数据未做兜底");
if (dirty) {
  check(dirty.inventory.pill_huiling_1 === 0, "负库存未归零");
}

// 6. 议价分支（接受 / 还价 / 拒单 / 不符需求 / 没耐心）
const alchemist = customers.find((item) => item.identity_key === "alchemist");
const buyer = { ...alchemist, patienceLeft: 4, annoyed: 0 };
const baseValue = Game.valueTo(buyer, goodsById.get("pill_huiling_1"), 10);

check(Game.evaluate(buyer, goodsById.get("pill_huiling_1"), Math.round(baseValue * 0.9), 10).outcome === "accept",
  "低于心里价应直接成交");
const counterCase = Game.evaluate(buyer, goodsById.get("pill_huiling_1"), Math.round(baseValue * 1.2), 10);
check(counterCase.outcome === "counter", "略高于心里价应还价");
check(
  counterCase.counter === Math.max(1, Math.round(baseValue * Game.RULES.counterDiscount)),
  "还价应为心理价的 80%，实际 " + counterCase.counter + "（心理价 " + baseValue.toFixed(1) + "）",
);
check(counterCase.counter < Math.round(baseValue * 1.2), "还价必须低于玩家报价");
check(Game.evaluate(buyer, goodsById.get("pill_huiling_1"), Math.round(baseValue * 2), 10).outcome === "reject",
  "远高于心里价应拒单");
check(Game.evaluate(buyer, goodsById.get("weapon_qingfeng_1"), 100, 10).outcome === "not_needed",
  "丹师对剑胚应表现为不需要");
check(Game.evaluate({ ...buyer, patienceLeft: 1 }, goodsById.get("pill_huiling_1"), Math.round(baseValue * 1.2), 10).outcome === "reject",
  "耐心为 1 时不应还价而应直接拒单");

// 7. 当日客流也要进存档，否则读档能重复刷同批客人
state.queue = Game.buildQueue(customers, state.day, state.seed);
const withQueue = Game.deserialize(Game.serialize(state), goodsList);
check(withQueue !== null && withQueue.queue.length === state.queue.length, "存档应保留当日剩余客流");
const badQueue = Game.deserialize({ version: 1, state: { queue: "not-an-array" } }, goodsList);
check(badQueue !== null && badQueue.queue.length === 0, "非法客流字段应被兜底为空数组");

const sample = goodsById.get("pill_huiling_1");
console.log(
  `模拟结果：成交 ${deals} 单 · 走客 ${walked} 人 · 拒单 ${rejected} 次 · ` +
    `灵石 ${state.money} · 修为 ${state.cultivation} · 境界 ${Game.realmName(state)}`,
);
console.log(`样例市价：${sample.name} 第 1 天 = ${Game.marketPrice(sample, 1, 777)} 灵石`);

if (failures.length > 0) {
  for (const item of failures) console.log(`FAIL ${item}`);
  process.exit(1);
}
console.log("冒烟测试通过");